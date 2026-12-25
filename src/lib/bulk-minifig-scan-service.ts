import { Jimp } from "jimp";

import { BrickognizeUnavailableError, identifyNonSet } from "./brickognize";
import {
  MAX_LIBRARY_BULK_REGIONS,
  assignDetectionsToRegions,
  mergeBulkDetections,
  planAccuracyBulkRecoveryCrops,
  planPerRegionRecognitionCrops,
  planPhotoLibraryFallbackCrops,
  unresolvedBulkRegions,
  type BulkManifestRegion,
  type GuidedBulkCrop,
  type NormalizedRegionBox,
} from "./bulk-identify";
import { hasMinifigLookupResult, lookupBulkMinifigures } from "./bulk-minifig-lookup";
import type { NonSetDetection } from "./identify-nonset";
import { identityOnlyMinifigLookupPayload, type MinifigLookupPayload } from "./minifig-lookup";

export type BulkScanTimings = {
  preprocessing_ms: number;
  identification_ms: number;
  pricing_ms: number;
  total_ms: number;
  provider_requests: number;
};

export type BulkMinifigScanResult = {
  items: Array<{
    detection: NonSetDetection;
    result: MinifigLookupPayload;
  }>;
  reviewItems: Array<{
    detection: NonSetDetection;
    candidates: Array<{
      id: string;
      score: number;
      result: MinifigLookupPayload;
    }>;
  }>;
  unresolvedRegions: BulkManifestRegion[];
  unresolvedCount: number;
  partial: boolean;
  timings: BulkScanTimings;
};

export type BulkScanSource = "camera" | "photoLibrary";

export async function runBulkMinifigScan(
  imageFile: File,
  regions: BulkManifestRegion[],
  options: { guided?: boolean; source?: BulkScanSource } = {}
): Promise<BulkMinifigScanResult> {
  const startedAt = performance.now();
  const imageBuffer = Buffer.from(await imageFile.arrayBuffer());
  const source = await Jimp.read(imageBuffer);
  const imageWidth = source.bitmap.width;
  const imageHeight = source.bitmap.height;
  const guided = options.guided !== false;
  const scanSource = options.source ?? "camera";
  const regionLimit = MAX_LIBRARY_BULK_REGIONS;
  const perRegionCrops = guided && regions.length
    ? planPerRegionRecognitionCrops(regions, regionLimit)
    : [];
  const perRegionMode = perRegionCrops.length > 0;
  const accuracyRecoveryCrops = scanSource === "photoLibrary"
    ? planPhotoLibraryFallbackCrops()
    : planAccuracyBulkRecoveryCrops();
  const maxGuidedProviderRequests = 8;
  const coverageCrops = !perRegionMode && regions.length < 4
    ? accuracyRecoveryCrops
      .slice(0, maxGuidedProviderRequests)
      .map((boundingBox) => ({ boundingBox, regions: [] }))
    : [];
  const preprocessingFinishedAt = performance.now();

  const jobs: Array<() => Promise<NonSetDetection[]>> = perRegionMode
    ? perRegionCrops.map((crop, index) => () => identifyPerRegionCrop(
      source,
      crop,
      index,
      imageWidth,
      imageHeight
    ))
    : [
      () => identifyNonSet(imageFile, {
        bulk: true,
        skipRecovery: true,
        throwOnFailure: true,
        timeoutMilliseconds: 9_000,
      }).then((response) => response.detections),
      ...coverageCrops.map((crop, index) => () => identifyCrop(
        source,
        crop,
        index,
        imageWidth,
        imageHeight,
        5_000
      )),
    ];
  const firstWave = await allSettledWithConcurrency(jobs, perRegionMode ? 4 : 3);
  const fulfilled = firstWave.filter(
    (result): result is PromiseFulfilledResult<NonSetDetection[]> => result.status === "fulfilled"
  );
  if (!fulfilled.length) throw new BrickognizeUnavailableError();

  const collected = fulfilled.flatMap((result) => result.value);
  let providerRequests = jobs.length;
  let partial = firstWave.some((result) => result.status === "rejected");
  const unresolved = guided ? unresolvedBulkRegions(regions, collected) : [];
  const detectedCount = mergeBulkDetections(collected, regionLimit).length;
  const shouldRunCoverageRecovery = !perRegionMode && (regions.length < 4 || detectedCount < Math.min(4, regions.length));
  const recoveryBudgetMilliseconds = 10_000;
  if (shouldRunCoverageRecovery && coverageCrops.length === 0 && performance.now() - startedAt < recoveryBudgetMilliseconds) {
    const recoveryCrops = accuracyRecoveryCrops
      .slice(0, maxGuidedProviderRequests)
      .map((boundingBox) => ({
      boundingBox,
      regions: [],
    }));
    const retries = await allSettledWithConcurrency(
      recoveryCrops.map((crop, index) => () => identifyCrop(
        source,
        crop,
        coverageCrops.length + index,
        imageWidth,
        imageHeight,
        5_000
      )),
      4
    );
    providerRequests += retries.length;
    partial ||= retries.some((result) => result.status === "rejected");
    collected.push(...retries.flatMap((result) => result.status === "fulfilled" ? result.value : []));
  }

  // Library requests already spend their guided budget across the eight
  // spatial groups. Leave remaining regions for the in-app recovery flow
  // instead of turning a dense photo into one provider request per figure.
  if (!perRegionMode && scanSource === "camera" && unresolved.length && performance.now() - startedAt < recoveryBudgetMilliseconds) {
    const guidedRequestsUsed = coverageCrops.length;
    const retries = await allSettledWithConcurrency(
      unresolved
        .slice(0, Math.max(0, maxGuidedProviderRequests - guidedRequestsUsed))
        .map((region, index) => () => identifyCrop(
          source,
          { boundingBox: paddedRegionBox(region.boundingBox, 0.4), regions: [region] },
          coverageCrops.length + index,
          imageWidth,
          imageHeight,
          4_000
        )),
      3
    );
    providerRequests += retries.length;
    partial ||= retries.some((result) => result.status === "rejected");
    collected.push(...retries.flatMap((result) => result.status === "fulfilled" ? result.value : []));
  }

  const explicitlyAssignedRegionIDs = new Set(
    collected.map((detection) => detection.regionId).filter((value): value is string => Boolean(value))
  );
  const unassignedRegions = regions.filter((region) => !explicitlyAssignedRegionIDs.has(region.regionId));
  const assignedRecoveryDetections = assignDetectionsToRegions(
    collected.filter((detection) => !detection.regionId),
    unassignedRegions
  );
  const assignedRecoveryKeys = new Set(assignedRecoveryDetections.map(detectionKey));
  const detections = mergeBulkDetections([
    ...collected.filter((detection) => Boolean(detection.regionId)),
    ...assignedRecoveryDetections,
    ...collected.filter((detection) => !detection.regionId && !assignedRecoveryKeys.has(detectionKey(detection))),
  ], regionLimit);
  const identificationFinishedAt = performance.now();
  // Spend the lookup budget on each physical figure before its alternatives.
  const candidateIDs = [
    ...detections.map((detection) => detection.id),
    ...detections.flatMap((detection) => (detection.alternatives ?? []).map((candidate) => candidate.id)),
  ];
  const lookupRows = await lookupBulkMinifigures(candidateIDs, 5, regionLimit);
  const resultByIdentifier = new Map(
    lookupRows.filter(hasMinifigLookupResult).map((row) => [row.figNumber.toLowerCase(), row.result])
  );
  const clearItems: BulkMinifigScanResult["items"] = [];
  const reviewItems: BulkMinifigScanResult["reviewItems"] = [];
  for (const detection of detections) {
    const candidates = [
      { id: detection.id, score: detection.score },
      ...(detection.alternatives ?? []),
    ]
      .sort((a, b) => b.score - a.score)
      .filter((candidate, index, all) => all.findIndex((item) => item.id.toLowerCase() === candidate.id.toLowerCase()) === index)
      .slice(0, 3)
      .map((candidate) => ({
        ...candidate,
        result: resultByIdentifier.get(candidate.id.toLowerCase()) ?? identityOnlyMinifigLookupPayload(candidate.id),
      }));
    const runnerUpScore = candidates.find(
      (candidate) => candidate.id.toLowerCase() !== detection.id.toLowerCase()
    )?.score ?? null;
    const primaryCandidate = candidates.find(
      (candidate) => candidate.id.toLowerCase() === detection.id.toLowerCase()
    );
    const isAmbiguous = detection.score < 0.8 || !primaryCandidate || Boolean(
      runnerUpScore !== null && detection.score - runnerUpScore < 0.08
    );
    if (isAmbiguous) {
      if (candidates.length) reviewItems.push({ detection, candidates });
    } else if (primaryCandidate) {
      clearItems.push({ detection, result: primaryCandidate.result });
    }
  }
  const resolvedDetections = [...clearItems, ...reviewItems].map((item) => item.detection);
  const unresolvedRegions = unresolvedBulkRegions(regions, resolvedDetections);
  const finishedAt = performance.now();

  return {
    items: clearItems,
    reviewItems,
    unresolvedRegions,
    unresolvedCount: unresolvedRegions.length,
    partial,
    timings: {
      preprocessing_ms: Math.round(preprocessingFinishedAt - startedAt),
      identification_ms: Math.round(identificationFinishedAt - preprocessingFinishedAt),
      pricing_ms: Math.round(finishedAt - identificationFinishedAt),
      total_ms: Math.round(finishedAt - startedAt),
      provider_requests: providerRequests,
    },
  };
}

function detectionKey(detection: NonSetDetection): string {
  const box = detection.bounding_box;
  if (!box) return `${detection.id}:no-box:${detection.score}`;
  return [
    detection.id.toLowerCase(),
    box.left,
    box.top,
    box.right,
    box.bottom,
    box.imageWidth,
    box.imageHeight,
  ].join(":");
}

async function identifyCrop(
  source: Awaited<ReturnType<typeof Jimp.read>>,
  crop: GuidedBulkCrop,
  index: number,
  imageWidth: number,
  imageHeight: number,
  timeoutMilliseconds = 7_000
): Promise<NonSetDetection[]> {
  const rect = pixelRect(crop.boundingBox, imageWidth, imageHeight);
  const cropped = source.clone().crop({ x: rect.left, y: rect.top, w: rect.width, h: rect.height });
  if (Math.max(cropped.bitmap.width, cropped.bitmap.height) < 896) cropped.scaleToFit({ w: 896, h: 896 });
  if (Math.max(cropped.bitmap.width, cropped.bitmap.height) > 1280) cropped.scaleToFit({ w: 1280, h: 1280 });
  const data = await cropped.getBuffer("image/jpeg", { quality: 84 });
  const arrayBuffer = data.buffer.slice(data.byteOffset, data.byteOffset + data.byteLength) as ArrayBuffer;
  const file = new File([arrayBuffer], `bulk-${index + 1}.jpg`, { type: "image/jpeg" });
  const response = await identifyNonSet(file, {
    skipRecovery: true,
    throwOnFailure: true,
    timeoutMilliseconds,
  });
  const localRegions = crop.regions.map((region) => ({
    ...region,
    boundingBox: boxRelativeToCrop(region.boundingBox, crop.boundingBox),
  }));
  const assigned = localRegions.length
    ? assignDetectionsToRegions(response.detections, localRegions)
    : response.detections;
  const fallbackAssigned = assigned.length || localRegions.length !== 1
    ? assigned
    : response.detections
      .filter((detection) => detection.item_type === "minifig")
      .slice(0, 1)
      .map((detection) => ({
        ...detection,
        regionId: localRegions[0].regionId,
        bounding_box: detection.bounding_box ?? normalizedBoxToPixel(
          crop.regions[0].boundingBox,
          imageWidth,
          imageHeight
        ),
      }));

  return fallbackAssigned.map((detection) => {
    const box = detection.bounding_box;
    if (!box) return detection;
    const scaleX = rect.width / box.imageWidth;
    const scaleY = rect.height / box.imageHeight;
    return {
      ...detection,
      bounding_box: {
        left: rect.left + box.left * scaleX,
        top: rect.top + box.top * scaleY,
        right: rect.left + box.right * scaleX,
        bottom: rect.top + box.bottom * scaleY,
        imageWidth,
        imageHeight,
      },
    };
  });
}

async function identifyPerRegionCrop(
  source: Awaited<ReturnType<typeof Jimp.read>>,
  crop: GuidedBulkCrop,
  index: number,
  imageWidth: number,
  imageHeight: number
): Promise<NonSetDetection[]> {
  const first = await identifyCrop(source, crop, index, imageWidth, imageHeight, 8_000);
  const topScore = Math.max(...first.map((detection) => detection.score), 0);
  if (topScore >= 0.60) return first;

  // A slightly wider second crop is useful for capes, accessories, and
  // figures that were detected close to a neighboring object. It remains a
  // one-figure request and is only spent for a weak or empty first result.
  const region = crop.regions[0];
  if (!region) return first;
  const retry = await identifyCrop(
    source,
    { boundingBox: paddedRegionBox(region.boundingBox, 0.40), regions: [region] },
    index + 10_000,
    imageWidth,
    imageHeight,
    8_000
  );
  const retryScore = Math.max(...retry.map((detection) => detection.score), 0);
  return retryScore >= topScore && retry.length ? retry : first;
}

function paddedRegionBox(box: NormalizedRegionBox, contextRatio: number): NormalizedRegionBox {
  const paddingX = box.width * contextRatio;
  const paddingY = box.height * contextRatio;
  const x = Math.max(0, box.x - paddingX);
  const y = Math.max(0, box.y - paddingY);
  return {
    x,
    y,
    width: Math.min(1, box.x + box.width + paddingX) - x,
    height: Math.min(1, box.y + box.height + paddingY) - y,
  };
}

function boxRelativeToCrop(box: NormalizedRegionBox, crop: NormalizedRegionBox): NormalizedRegionBox {
  return {
    x: (box.x - crop.x) / crop.width,
    y: (box.y - crop.y) / crop.height,
    width: box.width / crop.width,
    height: box.height / crop.height,
  };
}

function pixelRect(box: NormalizedRegionBox, width: number, height: number) {
  const left = Math.max(0, Math.floor(box.x * width));
  const top = Math.max(0, Math.floor(box.y * height));
  const right = Math.min(width, Math.ceil((box.x + box.width) * width));
  const bottom = Math.min(height, Math.ceil((box.y + box.height) * height));
  return { left, top, width: Math.max(1, right - left), height: Math.max(1, bottom - top) };
}

function normalizedBoxToPixel(box: NormalizedRegionBox, width: number, height: number) {
  return {
    left: Math.max(0, Math.floor(box.x * width)),
    top: Math.max(0, Math.floor(box.y * height)),
    right: Math.min(width, Math.ceil((box.x + box.width) * width)),
    bottom: Math.min(height, Math.ceil((box.y + box.height) * height)),
    imageWidth: width,
    imageHeight: height,
  };
}

async function allSettledWithConcurrency<T>(
  jobs: Array<() => Promise<T>>,
  concurrency: number
): Promise<Array<PromiseSettledResult<T>>> {
  const results = new Array<PromiseSettledResult<T>>(jobs.length);
  let nextIndex = 0;
  const workerCount = Math.min(Math.max(1, concurrency), jobs.length);

  async function worker() {
    while (true) {
      const index = nextIndex++;
      if (index >= jobs.length) return;
      try {
        results[index] = { status: "fulfilled", value: await jobs[index]() };
      } catch (reason) {
        results[index] = { status: "rejected", reason };
      }
    }
  }

  await Promise.all(Array.from({ length: workerCount }, () => worker()));
  return results;
}
