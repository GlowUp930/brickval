import Image from "next/image";
import { appStoreUrl } from "@/lib/site";

export function AppStoreBadge({ campaign }: { campaign: string }) {
  return (
    <a
      href={appStoreUrl(campaign)}
      aria-label="Download BrickValue on the App Store"
      className="block rounded-[14px]"
    >
      <Image
        src="/home/app-store-badge.webp"
        alt=""
        width={654}
        height={219}
        unoptimized
        className="h-[60px] w-auto"
      />
    </a>
  );
}
