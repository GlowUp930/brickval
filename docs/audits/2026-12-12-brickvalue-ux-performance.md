# BrickValue UX and performance review

12 December 2026 · Native iOS and the Next.js routes it calls · Source revision `78f0769`, based on 1.15 (196)

**Start by making the scanner predictable and the prices trustworthy.** Then let people act on results as soon as they arrive. The largest provable delay is the bulk reveal. The largest accuracy risk is that a price can influence which figure the app says it saw.

The original review examined the source. Its durations describe scheduled waits. Swift references below are relative to `apps/ios-swift/BrickVal/`. Backend references are relative to the repository root.

## Implementation follow-up for 1.16 (198)

The [native build notes](../../apps/ios-swift/CONTEXT.md) track this local iteration. The numbered findings below describe the earlier version.

| Review items | Implemented locally | Checks still needed |
| --- | --- | --- |
| 1–3 | Auto-scan follows Profile. Superseded attempts cannot replace a new scan. Temporary failures offer photo reuse or a retry of only the failed regions. | Physical camera, real network interruption and provider throttling |
| 4–5 | Confidence determines the match before pricing. Uncertain variants stay out of the subtotal. Review opens with the first response and partial saves track each physical figure. | Real lots at different densities, variant accuracy and time to interaction |
| 6–7 | Crop generation reuses an oriented source. The app records detection and request durations. The server measures recognition, pricing and full response time. Matching requests can share a lookup. The new database function checks existing Pro access and records rate usage together. | Compare timing and recall on labelled photos before changing detector coverage. Verify concurrent transactions on a standalone PostgreSQL server. |
| 8–10 | Launch waits for readiness. First use skips the extra tour screens and goal prompt. Sign-in and restore are available before scanning. Profile and the access screen report restore outcomes. | Purchase, cancellation, restore and account transitions with real test accounts, plus physical iOS 17 hang checks |
| 11–13 | Refresh merges condition-specific quotes with current quantities and pauses on throttling. Replaceable sales rows live separately from holdings. The app offers a JSON export and requires a choice before assigning an older collection to an account. | Test an in-place upgrade with an existing device collection, save a file in Files and verify remote account deletion with a disposable test account. |

### Rollout

Apply [the request migration](../../supabase/migrations/20261212000000_authorize_pro_request.sql) before the backend. The schema update keeps the same request keys, limits and windows. The server uses the previous access checks if the database reports the function is missing. Other errors stop the request. A history response without a new quote preserves the saved price.

No production database, provider, paywall or release settings changed. No detector tiles were removed. The timing targets remain unverified on hardware.

## Recommended release order

| Priority | User outcome | Scope | How to judge success |
| --- | --- | --- | --- |
| 1 | Scans happen only when intended | Auto-scan setting, in-flight work, retry | No automatic requests with the switch off. No result from a previous photo or mode. |
| 2 | Users can trust the figure and price they save | Bulk candidate ranking, review, saved value | A missing price never changes identity. Unconfirmed variants never enter the confirmed total. |
| 3 | Users can work while a bulk scan finishes | Immediate results, optional reveal, accurate progress | Target under 0.5 seconds from first confirmed response to usable row and from last response to full review. |
| 4 | Returning users reach the scanner quickly | Launch, access checks, restore feedback | One normal collection load. No artificial hold after readiness. Every restore has an explicit outcome. |
| 5 | Large collections stay responsive and current | Valuation, history refresh, write scheduling | Every refreshed value has an age and source. User edits survive simultaneous background updates. |

These are proposed targets. Start measuring before changing provider concurrency or reducing detector coverage.

## Scanning and recognition

### 1. Smart auto-scan can keep submitting when switched off

Profile persists the switch, but the live scanner creates a store with detection enabled by default. The automatic capture decision never reads the preference. The normal recognition request sends a JPEG to the server. The separate feedback consent gates an additional feedback upload.

Apply the preference at scanner creation and on changes. Reset pending detections and check it again immediately before automatic submission. Keep the manual shutter and intentional bulk scans usable. Explain in Profile that scanning sends the image for recognition and that contributing feedback is optional.

Evidence — `Features/Settings/SettingsView.swift:249`, `Features/Scan/ScannerView.swift:31`, `Features/Scan/ScanStore.swift:151, 390, 908, 931, 1580`, `Core/Networking/BrickValAPIClient.swift:65`.

### 2. Manual and automatic requests can overlap

The single detector awaits inference. During that wait the user can press the shutter. When the detector resumes, it checks mode and reminder state but does not recheck that the phase still permits detection. It can reset the phase or start a second capture. Switching scan modes also resets the phase while a previous request may still finish. This is a plausible race, with unknown frequency.

Give each capture an attempt ID that controls which result may update the UI. Recheck it after every suspension, cancel superseded work, and give the shutter priority. On dismissal require the prior target to move or leave the frame before automatically scanning it again. Keep deliberate repeat scans available.

Evidence — `Features/Scan/ScanStore.swift:21, 464, 859, 884, 1115`, `Features/Scan/ScannerView.swift:541`, `Features/Scan/AutoScanSession.swift:40`.

### 3. A provider failure can trigger advice to retake a good photo

Single scan calls Brickognize without enabling its failure signal. Timeouts, unsuccessful HTTP responses and invalid JSON become empty detections. The app opens the photo guide and records a recognition miss. Bulk regions have an explicit provider error, but the app groups most failures with unresolved figures and suggests better lighting if none succeeded.

Return distinct outcomes for no match, temporary service failure, throttling and expired access. Offer **Retry this photo** for a temporary error while the screen is open. Keep successful bulk rows and retry only failed regions. Reserve the photo guide for real recognition misses. The single progress label switches to calculating the price after 1.5 seconds regardless of the actual stage. Use neutral wording until the server reports progress.

Evidence — `src/app/api/minifig/scan/route.ts:49`, `src/lib/brickognize.ts:42`, `Features/Scan/ScanStore.swift:1174, 1353, 1388, 1434`, `Features/Scan/ScanProcessingOverlayView.swift:49`.

### 4. An uncertain or lower-ranked variant can be saved automatically

The server distinguishes matched, review and unresolved. The client treats both matched and review as resolved when a candidate exists. It prefers candidates with a price, and resolved rows start selected. For example, a 94% match without a price can lose to a priced 71% alternative. A wider crop retry also replaces the first result even when the new answer is weaker or empty.

Rank by visual evidence before fetching prices. Keep the strongest identification across retries. Show **Confirmed**, **Check variant** and **No price** separately. Let users save confirmed items immediately, then review only uncertain rows with the original crop next to the alternatives. Offer **Wrong figure?** on a confident single result using the alternatives already returned when available.

Evidence — `src/app/api/minifig/bulk-scan/identify-region/route.ts:65`, `Core/Networking/BulkMinifigScanPayload.swift:146`, `Features/Scan/ScanStore.swift:1116, 1336, 1407`, `Features/Scan/BulkScanResultsView.swift:1281, 1371, 1778`.

## Where the time goes

### 5. The reveal determines when people can use completed results

With standard motion, every figure priced, and results ready before the animation needs them, the screen waits 0.16 + 0.45 + 1.60 seconds, then 0.42–0.75 seconds per figure, then 1.40 + 0.45 seconds. The review controls remain disabled through the final transition.

| Figures | Scheduled waits before interaction |
| ---: | ---: |
| 2 | 5.56 s |
| 10 | 11.56 s |
| 30 | 20.86 s |
| 60 | 29.26 s |

Recognition overlaps the reveal. These times cannot be added to network time or treated as guaranteed savings. One slow row stalls all later rows in the spatial sequence. Reduce Motion still retains the per-price interval.

Show a live subtotal and counters such as **18 confirmed · 3 to check · 9 pending**. Place prices on the photo as they arrive. Keep the animated sweep as an option with **Show results now**. Store saved region IDs so subsequent saves cannot double-count earlier rows. Add a mute switch and reuse prepared players. Today each priced figure can trigger main-thread audio setup and playback even in silent mode.

Evidence — `Features/Scan/BulkRevealSession.swift:96, 184`, `Features/Scan/BulkScanResultsView.swift:138, 1115, 1181, 1205, 1258`, `Core/Services/SoundEffectPlayer.swift:29`.

### 6. Imported photos get the full detector workload before recognition starts

The live bulk import path schedules two sets of 51 image regions each. Each set includes the whole image and grids of 9, 16 and 25 tiles. The source and square versions are processed sequentially. Then the client starts a session and runs up to four region requests at once. A 60-figure scan can attempt 60–120 region requests including wider retries, plus the initial session request. Each attempt constructs an image from the original bytes and normalizes it if needed. The exact decode cost depends on image format and orientation.

First measure detection, crop preparation, upload, recognition and pricing separately. Try a coarse pass followed by extra tiles for crowded or ambiguous areas. Preserve a full pass for dense photos until comparisons show equal or better recall. Reuse a bounded, correctly oriented image source for crops and release it on dismissal. Keep full resolution where small details affect variant identification.

Evidence — `Core/Detection/CoreMLMinifigureDetector.swift:75, 141, 254`, `Core/Camera/ImageProcessor.swift:85`, `Features/Scan/ScanStore.swift:552, 1015, 1296, 1411`.

### 7. A single price waits for repeated access checks and provider work

For an existing Pro account under policy 7, a normal priced single scan does four sequential database operations at request entry, two more reads in the feature check and two more on completion. That is eight database operations before counting pricing. The response's server timing excludes the entry checks and final check. Bulk also waits for pricing on up to three candidates per region, even for clear matches.

Consolidate the initial reads and rate accounting in a server transaction. Avoid redundant user creation for existing accounts. Preserve deletion checks, rate limits and final entitlement validation. For bulk, price the strongest match first and defer alternatives until review. Share in-flight price requests for duplicate identifiers while counting each physical figure separately. Compare the full endpoint time with the existing recognition and pricing timers.

Evidence — `src/lib/scan-request-access.ts:10`, `src/lib/monetization-policy.ts:52`, `src/lib/scan-gate.ts:140, 187, 211, 268`, `src/app/api/minifig/scan/route.ts:36, 48, 91`, `src/lib/bulk-minifig-lookup.ts:28`.

## First use and returning subscribers

### 8. Launch repeats collection work and hides the scanner on a timer

Launch loads the collection, runs migration and loads it again even when migration reports it already ran. With standard motion, readiness waits for at least 760 ms in parallel with preparation. The returning Scan route keeps the logo overlay for another 820 ms while the camera can start underneath. The overlay does not intercept touches. These are visual timings, not a measured 1.58-second saving.

Keep one load, let migration supply any update, and show the correct screen when ready. Defer chart preparation until needed. Use the first camera frame to finish the transition. Keep a visible recovery action for permission and access failures.

Evidence — `App/AppRootView.swift:54, 128, 157, 199`, `Core/Persistence/LegacyExpoMigration.swift:25`, `Core/Persistence/CollectionStore.swift:37, 270`.

### 9. First use asks for feedback before the first real scan

The demo leads to five detail steps and an account step. A required goal promises guidance, yet the saved goal has no live scanner consumer. The review step automatically requests a rating and sets the flag that would otherwise allow the first successful save to request it. Skip leads signed-out users to another sign-in request under subscription-only access.

Try **Demo → sign in and view plans → scanner** with restore available throughout. Show an actual example with the item ID, condition and market source. Move the rating request to a successful save. Keep goal selection only if it changes the first action. Expose **Photos** in Single as well as Bulk and **Enter set number** directly on Scan. The current scanner is fixed to minifigures, while onboarding promises set scanning. Set entry currently lives under Collection’s + button. Make the copy match what users can do.

Evidence — `Features/Onboarding/OnboardingView.swift:152, 230, 251, 316, 653, 729`, `Features/Scan/ScanResultView.swift:426`, `Features/Scan/ScannerControlsView.swift:28`, `Features/Scan/ScanStore.swift:20, 613`, `Features/Collection/CollectionView.swift:215`.

### 10. Restore can look unresponsive

Both Pro gate restore buttons discard errors. No active purchase leaves the same screen. If Pro is restored while signed out, the root can still require sign-in and the button still says “Sign in to upgrade.” Identity sync can also be requested by both the app root and account screen. Older iOS 17 hang reports remain unresolved. These overlapping calls do not establish a cause.

Show **Restoring…**, **No active subscription found**, **Try again**, or **Pro restored — sign in to continue** as appropriate. Give one coordinator ownership of identity changes and ignore responses for a previous user. Correlate the existing hang breadcrumbs with current build and OS before changing SDKs.

Evidence — `Features/Scan/HardScanAccessView.swift:167, 268, 301`, `App/AppRootView.swift:35`, `App/SDKEnvironmentRootView.swift:111`, `Features/Settings/ClerkAccountContentView.swift:29`, `Core/Services/AppSDKCoordinator.swift:341`, [hang investigation](2026-10-20-fatal-launch-hang.md).

## Collection accuracy and durability

### 11. Refresh changes history while the collection total can stay stale

The headline sums the price saved with each item times its quantity. Pull-to-refresh updates sales rows and timestamps without replacing that price. An item saved with no price contributes zero, even when history arrives later. The saved pricing object can exist with empty prices, so recovery based only on a missing object skips it.

Immediately label the current total **Value at last lookup** and show coverage, for example **48 of 50 items priced**. Then refresh current quotes in batches using the same condition and sold-versus-listing rules as Scan. Preserve the last good price with an age indicator when refresh fails. Keep historical chart changes separate from changes in ownership.

Evidence — `Core/Networking/LookupResult.swift:69`, `Core/Models/CollectionItem.swift:14, 40`, `Core/Persistence/CollectionStore.swift:33, 89, 180`, `Features/Collection/CollectionView.swift:86, 199`.

### 12. Background refresh can interrupt a save

History is fetched in batches of 20 unique requests. Each changed batch can trigger a full JSON rewrite, backup and validation, plus chart rebuilding. A simultaneous edit can fail the busy check. The server allows six history requests per minute. If all requests are fast, a seventh batch for a collection with 121 unique lookups can be throttled. The client continues through the remaining batches on error.

Prioritize user edits. Serialize writes, merge history changes into the latest item versions, coalesce saves and pause on throttling. Cache replaceable history separately from owned quantities. Preserve backup recovery. Measure before considering a database migration.

Evidence — `Core/Persistence/CollectionRepository.swift:32`, `Core/Persistence/CollectionStore.swift:156, 188, 248, 270`, `src/lib/scan-request-access.ts:42`.

### 13. Collection ownership and deletion need clearer boundaries

The app uses one local collection file across sign-ins. A second subscriber using the same installation could see a prior collector's items. The explicit account deletion flow intentionally clears local data first. If the server call fails, the alert says the account was not deleted, but the collection and backup can already be gone. Separately, the item screen promises to remove all copies across conditions while removal filters by one condition-specific ID.

Explain device-only storage and provide an export. Partition by account with an explicit choice for the existing unassigned collection. Keep deletion progress durable and distinguish local cleanup from remote completion. For individual items, name the affected condition or remove both conditions in one confirmed operation matching the displayed count.

Evidence — `Core/Persistence/CollectionRepository.swift:8, 49`, `App/SDKEnvironmentRootView.swift:103`, `Features/Settings/ClerkAccountContentView.swift:43, 53`, `Features/Collection/ItemDetailView.swift:192, 759`, `Core/Models/CollectionItem.swift:31`, `Core/Persistence/CollectionStore.swift:104, 218`.

## How to measure the next release

The [September usage snapshot](2026-09-26-feature-usage.md) counted 59 Single and 34 Bulk users among 69 scanners. The groups overlap and the access policy has changed since then. Treat this as a reason to include Single in the first release, not a current conversion baseline.

The session-based bulk path emits `results_ready` when regions exist, before identifying them. Single can record both review and confirmation for one attempt. Use the existing attempt ID through save. Record first usable result, number confirmed, review opened, last region finished, controls enabled, save succeeded and abandonment. Keep photos and account details out of timing events.

| Journey | Metrics | Comparison |
| --- | --- | --- |
| Launch | Time to visible controls and first camera frame | New and returning users, with and without a large collection |
| Single | Shutter to usable price, error reason, retries, corrected variants | Manual vs automatic, cached vs live pricing |
| Bulk | Detection time, first usable row, last response to interaction, peak memory, confirmed figures per photo | Camera vs import, 2 / 10 / 30 / 60 figures, same labeled photos |
| Collection | Save time, rejected edits, quote age, priced coverage | 10 / 100 / 500 items, idle vs refreshing |
| Pro access | Sign-in to correct destination, restore outcome, hangs | Active, expired and signed-out users, especially iOS 17 |

Compare median and 95th percentile by device and build. Track accuracy alongside speed so a faster detector cannot hide missed figures. Keep simulator, TestFlight and App Store cohorts separate.

Evidence — `Features/Scan/ScanStore.swift:324, 725, 1057, 1170, 1614`, `Features/Scan/BulkScanResultsView.swift:167, 1389`, `Features/Scan/ScanResultView.swift:430`.
