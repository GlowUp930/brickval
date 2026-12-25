# BrickVal — LEGO Scan & Value App (Native MVP)

## Onboarding replay from the Pro screen — 2026-11-28

Build 196 used “Get Started” for both starting onboarding and replaying it
from the black Pro screen. The Pro screen action explicitly reopened the tour
even after onboarding completion was saved. The recovery action is now
labelled “Replay app tour” across all 13 app languages. The primary
“Sign in to upgrade” action opens account sign-in for signed-out users.
On the iPhone 16e simulator, the regression failed on the old label and
passed after the change. The replay still opens on request, sign-in remains
responsive, and the localization audit passes.
The reported PostHog observation is consistent with this route. The session's
build, replay flags, and Google sign-in outcome still need direct verification.

## Legacy Expo scanner termination — 2026-11-28

[BRICKVAL-16](https://areyouok-4x.sentry.io/issues/7826260270/) groups three
terminations on Expo 1.0.1 builds 28 and 29. All three reported a missing
`palette` value immediately before Sentry recorded the termination. The latest
component stack points to `ScanHome`. Running the historical scanner style
function reproduced the error from an out-of-scope color reference. A one-line
scope correction passed, as did the subsequent Expo revision and the archived
Expo source. The reports lack an OS termination reason or a native stack, so
memory pressure and the exact reason iOS killed the process remain unverified.
The current native Swift scanner does not execute this Expo code. Apple lists
[BrickValue 1.15](https://apps.apple.com/au/app/brickvalue-minifig-scanner/id6771715475)
as live for iOS 17 and later. Upgrading in place is the recovery path for old
installs. The Expo production channel has no update for runtime 1.0.1. Recovery
on the affected devices is unverified.

## TestFlight build 196 — 2026-11-23

Apple processed [1.15 (196)](https://appstoreconnect.apple.com/apps/6771715475/testflight/ios/f08f0d11-1f95-4c15-86c4-d21e16161060).
TestFlight lists both existing internal groups, Team (Expo) and v1.
This build includes the reinstall onboarding fix, the larger Skip tap target,
and the existing hang diagnostics. The signed archive passed strict signature
verification and matched dSYM UUID `28616159-F0EA-34AA-9146-900F117E3822`.
Localization passed for all 13 languages. Physical-device onboarding and
iPadOS 17 hang verification remain pending. This build was not submitted for
App Review.

## Onboarding after reinstall — 2026-11-23

Native launch previously accepted the old Expo Keychain onboarding flag without
checking whether the Expo install still existed. Since Keychain can survive an
uninstall, a reinstall could open directly on the Pro gate. Migration now checks
Expo's original local launch marker before accepting the flag, preserving
onboarding completion for in-place upgrades. The native gate offers a way to
open onboarding again for affected installs. Completing onboarding still returns
unsubscribed users to the hard gate. The source fix requires a new App Store
release. The affected device's stored flag has not been independently inspected.

A fresh iPhone 17 Pro simulator running iOS 26.5 verified the 1.15 (195)
source build on November 23. The UI test followed Get Started, the five intro
screens, goal selection, and Skip for now to the Pro gate. It confirmed no app
tabs were available and that the gate returned on relaunch. The skip button now
uses the full row as its tap target. Both legacy migration cases passed.
Production Superwall showed the active hard-access campaign and recent
hard-paywall activity. App Store 1.14 remains live, and a clean physical-device
run of that binary is outstanding.

## iPad authentication-adjacent hang — 2026-11-23

[Sentry BRICKVAL-18](https://areyouok-4x.sentry.io/issues/7861215570/) records
three foreground hangs on one ninth-generation iPad running iPadOS 17.0.3,
App Store 1.14 (194). Apple and Google icon requests succeeded about two to
three seconds before each event. The sampled main thread is in SwiftUI and
AttributeGraph, and the only app frame matches BRICKVAL-12's entry-point
offset, previously resolved to `main` with the matching dSYM. Sign-in
presentation is a lead. Neither the responsible view nor the underlying
trigger is established.

The current source passed the hard-gate sign-in smoke test on a
ninth-generation iPad simulator with iPadOS 26.5. The test reached the
Clerk identifier field and enabled Continue after typing. Apple's runtime
catalog did not offer iOS 17.0.3, so this test does not reproduce the reported
environment. The 1.15 source already records launch, gate and authentication
breadcrumbs. Build 195 is available in internal TestFlight, and 1.14 remains
the public release. Reproduction on iPadOS 17 or a fresh
hang with those breadcrumbs is needed before changing the sign-in flow
or closing the issue.

## Fatal launch hang investigation — 2026-10-20

Sentry BRICKVAL-12 records two fatal SwiftUI update hangs on one physical
iPhone 11 running iOS 17.6.1 in release 1.14 (194). Sign-in icon downloads
precede both events, but the logs do not identify the responsible app view.
The matching local dSYM resolves the sole app frame to `main`; it does not
establish a cause. Approved diagnostics in source for 1.15 (195) add fixed
screen names and monotonic startup/presentation timings to Release Sentry
breadcrumbs, with no account/input/photo data. Reproduction and a verified
fix remain pending. Signature, focused native/UI and 13-language checks pass.
[Build 195](https://appstoreconnect.apple.com/apps/6771715475/testflight/ios/0b0aa423-1a73-413e-9028-3fff19b86b72)
was uploaded October 20 and is available to Team (Expo) and v1. It predates
the November onboarding fixes. See the
[investigation audit](docs/audits/2026-10-20-fatal-launch-hang.md).

## Existing free user transition — 2026-10-18

Native build 1.14 (194) adds a one-time explanation for returning users who had
soft access before subscription-only access. Their collection remains saved on
this device; Pro unlocks viewing saved items and scanning. New users, users who
already had a hard gate, and verified Pro users skip the explanation. It does
not modify collection data or imply cloud sync. Apple closed version 1.13 to new
uploads. Version 1.14 (194) is available to the internal TestFlight groups
Team (Expo) and v1. See the
[transition audit](docs/audits/2026-10-18-existing-free-transition.md).

## Subscription-only access — 2026-10-18

Superwall Production now routes `onboarding_hard_access` and `brickval_upgrade`
to `hardpaywall` for 100% of unsubscribed users, without the seed split or holdout.
The old soft campaign is paused and has no placements. Production policy 6 now
enrolls new users at 100% hard access and disables locked bulk previews, verified
at the public endpoint after redeployment. Previously enrolled soft users still
need the replacement native release. Native/backend policy 7
requires Pro for all users, including existing soft cohorts; referral and introductory
credits no longer unlock access. Free previews, referral promotion and scan-reset
reminders are disabled. Trials, restores, offer codes and account management remain.
Source verification and release status are tracked in the
[rollout audit](docs/audits/2026-10-18-hard-paywall.md). A replacement native release
is required to change installed app access; dashboard routing alone is insufficient.
This section supersedes historical soft-access guidance below.

## First-week activation reminders — 2026-10-09

Native source replaces the optional 7/21-day reminders with one consent-anchored
1/3/7-day campaign and inline first-demo opt-in. Copy follows first-scan,
recognition-failure and repeat-scan state; taps resume onboarding before Single
or Bulk Scan. Version-2 migration preserves invitation/assignment/frequency history
and requires fresh higher-frequency consent. Rollout remains disabled pending a
new native release, physical-iPhone checks and live funnel reconciliation. See
[implementation audit](docs/audits/2026-10-09-first-week-activation.md).

## Onboarding analytics correction — 2026-09-27

The historical install funnel is renamed **Historical install funnel — invalid
conversion metric** and its warning description is saved and reload-verified.
The observed planning baseline is 98/118 Get Started installations (83.1%) and
94/118 completions (79.7%) among app-ready first-run installations; it does not
measure downloads or startup loss. Replacement installation-based SQL reports
use retained first-readiness history, chronological 24-hour outcomes, mature
UTC cohorts and explicit production/device/TestFlight/replay filters. Synthetic
query checks pass. Live reconciliation and dashboard publication remain pending
because concurrent Chrome activity interrupted SQL access. See the
[correction audit](docs/audits/2026-09-27-onboarding-analytics.md).

## Feature usage review — 2026-09-26

The [PostHog feature usage review](docs/audits/2026-09-26-feature-usage.md)
records a rolling 14-day physical App Store snapshot: 151 app-ready users,
69 scan users, 59 single-scan users, and 34 bulk-scan users. Single scanning
leads measured core-feature reach. Only 13 scan users scan on multiple dates;
bulk results and collection saves are concentrated in a small group. Counts
exclude simulator and TestFlight events but are not audited retention or
attempt-success rates. No live analytics or paywall configuration changed.


## Optional retention reminders — 2026-09-26

Native source adds an explicitly opted-in seven/21-day scan and collection
sequence with persistent equal holdout assignment, local frequency limits,
activity cancellation, and notification measurement. Both dates are reserved
locally to support users who keep the app closed. Backend policy defaults
`BRICKVALUE_RETENTION_NOTIFICATIONS_ENABLED` to false. A new native release
and physical delivery checks are required before activation. See
`docs/audits/2026-09-26-notification-retention.md`.

## TestFlight build 192 — 2026-09-26

Signed version 1.13 (192), including optional retention reminders, uploaded to
App Store Connect for TestFlight processing. Strict signature verification
passed; arm64 dSYM UUID is `45FA4946-DC43-39D2-9555-E95D3AA1F412`. Retention
policy remains disabled. Physical-iPhone notification checks and Sentry symbol
upload remain pending. See `apps/ios-swift/CONTEXT.md`.

## TestFlight build 190 — 2026-09-24

Signed native version 1.12 (190) was uploaded successfully to App Store
Connect/TestFlight and is processing. It includes the failed-scan photo guide,
post-purchase cancellation survey repair, purchase restriction guide, and
PostHog journey instrumentation. The fresh small-iPhone simulator suite passed
281 of 283 checks; the remaining two guide checks passed after their DEBUG
fixture route was fixed. Localization passed across all 13 languages. Physical
camera, Photos import, purchase/cancellation, and analytics identity checks
remain open. Build 190 has not been submitted for App Review or released.

## Failed-scan photo guide — 2026-09-24

Native source now offers an image-led pop-up only after a minifigure
recognition/no-figures failure. It compares the supplied separated and piled
photos edge-to-edge, gives brief lighting/library tips, and offers retake or
Photo Library import in Single and Bulk modes. Camera, network, permission,
and subscription failures keep their existing recovery instead. The guide is
localized across all 13 app languages and included in uploaded build 190.
See `apps/ios-swift/design-qa.md` for simulator checks and remaining device QA.

## Post-purchase cancellation survey repair — 2026-09-24

Native source now requires RevenueCat's `unsubscribeDetectedAt` before showing
the cancellation survey. A new purchase is recorded before subscription state
observers run, and its feedback context defers other surveys. Focused simulator
regressions pass; this is in uploaded build 190 and still needs a real
purchase/cancellation check. See `apps/ios-swift/CONTEXT.md`.

## Purchase restriction guide — 2026-09-24

Native source now shows a three-step Screen Time guide only for a
purchase-not-allowed result when `AppStore.canMakePayments` is false. It notes
that family, school, or work management may also block purchases, and checks
StoreKit again before reopening the upgrade flow. This is in uploaded
build 190; physical-device verification remains pending. The guide copy is
localized across all 13 supported locales. See
`apps/ios-swift/CONTEXT.md`.

## PostHog journey repair — 2026-09-23

The [journey audit and repair status](docs/audits/2026-09-23-posthog-journey-audit.md)
tracks the live funnel changes and native schema 5. The first-run funnel now
excludes simulators and TestFlight, uses a one-day window, and breaks down by
build; the broken historical install tile is off the growth dashboard. A
purchase-outcome-filtered paywall funnel is saved. Native source adds per-view
paywall correlation, confirmed inactive-to-active Pro transitions, and the
RevenueCat PostHog ID attribute. This source is in uploaded build 190. Do not
use new event data until build 190 is processed and physical purchase,
restore, offer-code, and identity checks pass.

## TestFlight build 189 — 2026-09-23

App Store Connect accepted version 1.11 (189) at 11:30 AM Melbourne time.
Processing completed, and TestFlight lists it as Ready to Submit with the
existing Team (Expo) and v1 internal groups. Build 189 is saved as the selected
build on the 1.11 App Store version page. The version has not been added for
App Review or released.

## TestFlight build 188 — 2026-09-18

Build 1.0.10 (188) includes the scanner mode localization/layout fix. The
Small iPhone simulator build passed, along with the two `ScanIntentTests` and
the focused `testScannerModeLabelsRefreshAfterLanguageSwitch` UI regression.
The exported IPA at `/tmp/BrickVal188-export/BrickVal.ipa` passed deep
signature verification under Apple Distribution for `com.brickval.app`; its
dSYM UUID is `615B7F6F-47FA-367B-8616-BF8DEF478C82`. Xcode uploaded the build
successfully to App Store Connect/TestFlight, where Apple processing is now
in progress. Physical-device verification remains pending.

## Arabic tab navigation order — 2026-09-19

Arabic correctly uses right-to-left layout inside each screen, but the global
direction was also reversing the bottom `TabView` order. `AppShellView` now
keeps the product navigation visually ordered Collection → Scan → Profile in
every language while reapplying the locale direction to each tab's content.
The new Arabic UI regression first reproduced the reversed order, then passed
after the fix on the BrickVal Small iPhone simulator; the existing language
switch and scan intent checks also pass. This source fix needs a new TestFlight
build before device rollout.

## Bulk fill drafts and audible feedback — 2026-09-18

The Single → Bulk handoff now uses the selected Lightning Lead treatment: a
smooth left-to-right green charge over the actual Bulk segment with a bright
leading edge and the supplied lightning mark. Smooth Charge and Power Bands
remain available together in the DEBUG gallery launched with
`-showBulkFillAnimationDrafts`. The supplied Icons8 lightning SVG is compiled
as the `BulkLightningBolt` vector asset and sits to the left of the Bulk label.
The effect is direction-aware for RTL localizations, uses composited
fill/opacity/transform work only, keeps the segmented control layout unchanged,
and hides its decoration from VoiceOver.

Each resolved minifigure in the progressive bulk reveal plays the supplied
`bulk-result-cash-register.mp3` once when its result commits. The existing
single-scan/final-summary cue remains separate, and the sound service retains
overlapping players so rapid bulk results do not cut one another off. The audio
session now uses playback plus mixing so scan feedback remains audible when
the iPhone silent switch is enabled; missing resources, rejected playback,
and session failures are logged for device verification.

The signed Release archive `/tmp/BrickVal187-lightning-lead.xcarchive` is
version 1.0.10 (187), contains the animation and audio resources, and has dSYM
UUID `51B7B281-505A-3B01-9E02-5AA9615A662F`. Xcode Organizer reports the build
as **Uploaded to Apple** for App Store Connect/TestFlight. Apple processing is
asynchronous; physical-device audio and motion verification remains pending.

## Scanner mode localization and layout — 2026-09-18

The Single/Bulk picker now resolves its labels from the live SwiftUI locale, so
an in-app language change updates the mode bar together with the rest of the
scanner. Scanner-specific translations replace misleading cargo wording and
awkward bulk labels. The lightning mark is measured against the localized Bulk
label and clamped inside its segment, preventing overlap in long labels and
RTL layouts. The exact German-to-Simplified-Chinese switch, all supported Bulk
translations, German spacing, Arabic RTL layout, and the existing scanner
geometry regression pass on the small simulator. This fix is source-complete
but needs a new TestFlight build before device rollout.

## Reliability check follow-up — 2026-09-16

The failed GitHub reliability run was reproduced and its two UI failures were
separated by cause. The dense bulk layout assertion was coupled to the timed
progressive reveal, so it could observe only the first revealed price on the
iPhone 16e runner. It now uses a DEBUG-only completed-results fixture for the
60-label layout check; separate tests keep the real reveal and wait using the
production schedule. The failed-scan retry was underneath the camera stage's
accessibility surface and clipped geometry; the retry banner is now a visible
sibling with its own 44-point hit target, while the camera surface is
non-hit-testing and the live-camera recovery behavior is unchanged. The full
native UI fixture also supplies saved demo pricing so collection-navigation
checks do not trigger a misleading removal alert.

The workflow explicitly boots and reports its selected small iPhone simulator,
stores the native result bundle and log, and captures a failure screenshot for
every run. Local small and large simulator unit/UI suites, backend, database,
type-check, and localization checks pass; the final focused retry/reveal checks
also pass on both simulator sizes. The camera surface now explicitly reports
that it does not respond to accessibility interaction, preventing it from
occluding the retry banner on the iOS 26.2 runner. Hosted reliability run
[35120005141](https://github.com/GlowUp930/brickval/actions/runs/35120005141)
passed all backend, database, localization, and 19 native UI checks on the
iPhone 16e / iOS 26.2 runner. The retry UI test now relies on XCTest confirming
the banner disappears after the tap; its duplicate wall-clock assertion was
removed because hosted accessibility synchronization can exceed that bound
without indicating an app stall. The dense reveal timing test keeps its
schedule-derived budget plus an explicit hosted startup margin, while the
60-result layout test uses a completed DEBUG fixture. Signed Release build
1.0.9 (184) is archived at `/tmp/BrickVal184-reliability.xcarchive` with dSYM
UUID `D9FE19F2-4916-3028-8BED-3BB54E52EAFE`; it has not been uploaded to
TestFlight.
Physical iPhone camera verification remains pending.
See [`docs/audits/2026-09-16-reliability-check.md`](docs/audits/2026-09-16-reliability-check.md).

## BrickLink maintenance resilience — 2026-09-16

The maintenance-response fix is implemented in the backend and native scan
flow. BrickLink redirects/HTML, timeouts, rate limits, and 5xx responses are
classified as temporary; authentication, configuration, and genuine not-found
responses remain distinct. Recognized minifigures now survive a temporary
pricing outage: a successful saved price up to 30 days old is labelled stale,
otherwise the app returns an identity-only 200 response with empty pricing and
does not spend a single-scan allowance. Bulk results retain recognized but
unpriced figures. The result screen keeps collection actions, labels stale or
unavailable prices clearly, and retries by identifier without uploading the
photo or repeating recognition. Sentry/PostHog record privacy-safe pricing
path outcomes and older BrickLink/lookup cache rows are rehydrated into the
snapshot store. See [`docs/audits/2026-09-16-bricklink-maintenance-resilience.md`](docs/audits/2026-09-16-bricklink-maintenance-resilience.md).

Backend, native, localization, and focused simulator verification passes. The
signed Release archive for build 181 is prepared at
`/tmp/BrickVal181-maintenance.xcarchive` with dSYM UUID
`083434E9-E1E9-3039-9FDB-A4237D410B35`; it has not been uploaded to TestFlight.
A production smoke test and physical-device maintenance recovery check remain
required; build 180 itself is unchanged.

## Build 1.0.9 (180) — 2026-09-15

The PostHog native session-replay fix is included in signed Release build
1.0.9 (180). Archive `/tmp/BrickVal180-109.xcarchive` passed strict deep
signature verification and contains the matching BrickVal dSYM (UUID
`B40E6B3E-60C7-314F-9F34-FDC0A52A9E70`). The native unit suite passed 241 tests
in 39 suites on the BrickVal Small iPhone simulator. Xcode uploaded the build
to App Store Connect successfully. The TestFlight Build Uploads page now
reports **Complete**, and build 180 is listed under version 1.0.9 as **Ready to
Submit** for testing. A physical-device session is still required to confirm
that a real masked replay appears in PostHog.

## PostHog native session replay — 2026-09-15

The PostHog project is configured for all mobile sessions at 100% sampling with
no triggers. Native `PostHogAnalytics` now enables session replay with SwiftUI
screenshot mode and explicit masking for text inputs, images, and sandboxed
system views. Network capture remains timing/metadata only and console logs are
disabled. A new build and a real device session are required before the replay
dashboard can be considered verified; simulator sessions must be excluded from
product reports. See `docs/audits/2026-09-15-posthog-session-replay.md`.

## PostHog onboarding identity repair — 2026-09-14

The apparent install-to-onboarding drop-off was a confirmed analytics join defect: a fresh signed-out launch reset PostHog after its automatic `Application Installed` event, rotating the anonymous ID before `onboarding_started`. Native analytics now keeps a fresh anonymous identity stable, persists the last identified Clerk ID for safe account switching after restart, and records `app_ready` plus `onboarding_screen_shown` with schema version `3`, install/session context, launch kind, replay flag, and completion path. The saved [First-run onboarding funnel](https://us.posthog.com/project/568935/insights/mlbWS207) is on the [Mobile app growth dashboard](https://us.posthog.com/project/568935/dashboard/2041521) with production, `launch_kind=first_run`, and non-replay filters. The historical 2.42% funnel is not comparable; a new released build and real production installs are still required before using the corrected rate for revenue decisions. See `docs/audits/2026-09-14-posthog-onboarding.md`.

## Live camera recovery and figure-anchored bulk prices — 2026-09-13

Recognition failures in a single minifigure scan now release the captured photo and stale detection boxes immediately while keeping the error message visible over the live camera. The camera loop stays active, automatic submissions remain paused, and the shutter is available for an explicit new capture; Try again still resumes automatic scanning. Permission, authentication, allowance, and bulk retry states keep their existing behavior.

Completed bulk results keep every full price on the annotated photo. Labels adapt their visual size to result density, stay near the top of their matching figure, avoid the summary/result rail, use stable positions when selected, and no longer draw price-to-figure lines. VoiceOver keeps the full price and currency, and the 44-point hit target remains available.

Verification: the actual no-match response regression, ScanStore lifecycle checks, bulk planner cases for 2/10/30/60 figures, dense 60-price UI checks, and the focused failed-scan UI check pass on the BrickVal Small iPhone and iPhone 17 Pro simulators. The native unit target reports 238 test cases (243 parameterized runs) with zero failures on both sizes; localization passes with 807 app strings plus four Info.plist strings. Physical-camera confirmation remains required.

## Native performance follow-up — 2026-09-11

Captured photos now use one background, orientation-correct preview shared by the scanner, processing overlay, and bulk results. Imported-photo and capture/retry work is cancellation-owned and generation-checked so stale detector or provider responses cannot reopen a screen. Country-aware history partitions rows once for charts and snapshots, and product-image decoding is bounded while disk trimming runs in the background. The 234-test native suite and 17 focused scanner UI checks pass on both simulator sizes. A Release physical-iPhone trace and constrained-device detector measurement remain required before claiming the reported lag is resolved on hardware. See [`docs/audits/2026-09-11-performance-followup.md`](docs/audits/2026-09-11-performance-followup.md).

## Build 178 — 2026-09-11

The performance follow-up is archived as signed Release build 1.0.8 (178) at `/tmp/BrickVal178.xcarchive`. Code-signature verification passed and the archive contains the BrickVal dSYM (UUID `E34108CE-5CD5-3456-833A-4A16804C4DDF`). Xcode uploaded build 178 to App Store Connect on 12 Sep 2026; Apple processing/TestFlight availability remains asynchronous. Physical-device verification remains pending.

## Build 177 — 2026-09-11

Release build 1.0.8 (177) was archived successfully from the failed-scan retry fix with the Apple Distribution profile. The archive is `/tmp/BrickVal177.xcarchive`; App Store Connect upload is still pending because no command-line upload credentials are configured in this environment. The archive passed Xcode validation. Physical-device retry verification remains required.

## Failed-scan retry — 2026-09-11

The failed single-scan screen no longer traps taps behind its transparent camera-stage accessibility surface. Try again is directly hittable and accessible, and a deterministic UI regression verifies immediate recovery on small and large simulators. The focused scan lifecycle suite passes. Physical-camera confirmation remains required.

## Collection listing fallback — 2026-09-11

Collection history now uses the same per-condition fallback as the headline price: BrickLink completed rows first, then BrickLink active listings when no sold rows exist. Listing rows are marked separately, anchored to the fetch time because they have no transaction date, and shown in the chart as a current asking-price observation plus in the Market snapshot table. Sold and listing rows are never mixed; listing tables use “Active listings” instead of “Times sold,” and the chart explains when dated sales history is unavailable. The cache key is `collection-history:v3` so existing rows refresh for the source metadata.

## Onboarding startup and preview cleanup — 2026-09-10

The first onboarding surface now opens directly on the demo and keeps Get Started available as soon as that surface appears. The old roughly one-second branded gate was removed; the launch logo still provides the branded handoff. The Get Started action advances to the first detail screen immediately, while the production account, referral, paywall, and subscription paths remain unchanged.

Settings no longer exposes the temporary hard-paywall onboarding preview. Its isolated preview sheet and mode were removed, and the remaining debug-only Settings fixture was renamed to `-showSettingsRootDemo` so no production path depends on the preview.

Focused onboarding/Settings checks pass on both simulator sizes. The 229-test unit suite passes on both sizes, while the full UI run still has two existing collection-navigation failures on each size caused by the fixture's “Could not remove item” alert; they are unrelated to onboarding and are recorded separately. The signed 1.0.8 (176) archive passed validation and was uploaded to App Store Connect; delivery `5ee44d02-2242-440f-9e4d-6e89ad84f49f` is processing for TestFlight. Physical-device verification remains pending.

## Dense bulk price labels — 2026-09-11

Completed bulk scans keep the full localized price on every resolved figure, including dense 60-result photos. Labels adapt between regular, compact, and micro sizes using result count and photo area, then use deterministic lanes around the detected figure. The planner reserves the summary and result rail, keeps chips inside the photo stage, and draws a short leader line when a label moves away from its figure. There is no numbered-only fallback, so the amount remains visible; VoiceOver labels retain the currency code and the 44-point tap target remains available.

Focused layout tests cover 2, 10, 30, and 60 figures, bounds, spacing, reserved areas, stable placement, and leader anchors. The dense bulk UI check passed on the small simulator and was visually inspected on the iPhone 17 Pro simulator. The full 229-test unit suite passed on the small simulator; the iPhone 17 Pro run had one pre-existing time-dependent `portfolioHistoryUsesAddedItemMarketHistory` expectation (`216` versus `240`) and is unrelated to the bulk layout. The large dense UI run reached the completed screen and captured all prices, but its 35-second readiness assertion timed out on the slower simulator; the screenshot shows the full-price chips. Physical-device confirmation remains pending.

## Smooth market charts and first-launch guidance — 2026-09-10

Collection and item charts now use bounded monotone Hermite sampling before the existing Swift Charts monotone interpolation. The line has a smoother live-app shape while preserving stable sample identities, real date spacing, the 240 ms transition, Reduce Motion behavior, touch inspection, and the rule that values cannot overshoot recorded sales. Pricing and history sources are unchanged.

The first-launch Collection and Scan tips now use shorter action-focused copy, numbered icon tiles, a clearer card hierarchy, 44-point dismissal targets, and reduced-motion-safe transitions. The copy reuses the existing 13-language catalog. The full multi-step onboarding flow and scan behavior are unchanged.

Verification: the 229-test native unit suite passes on both the BrickVal Small iPhone and BrickVal iPhone 17 Pro simulators; the focused chart regression passes 11 tests; the 13-language audit passes with 807 app strings plus four Info.plist strings; and the Release archive succeeds. The full UI run retains two existing collection-navigation fixture failures on each size. Final tip cards were visually inspected on the small simulator. Build 1.0.8 (176) was uploaded to App Store Connect and is processing for TestFlight; physical iPhone confirmation remains pending.

## Regional history release — build 175 — 2026-09-10

The seller-country market filter is now included in native release 1.0.8 (175). The backend is live at `brickvalue.live` from Vercel deployment `dpl_5gjKSf8pA9CrnHoioMJEQsTchzTG`; a live 75192 request returned 42 New and 26 Used dated rows across 17 seller countries, and an expired bearer session returned 401. Guest history access remains bounded by the existing request budget. The signed archive `/tmp/BrickVal175.xcarchive` passed code-signature verification, and Xcode Organizer shows build 175 as Uploaded to Apple for TestFlight processing. Physical-device verification and Sentry symbol ingestion remain explicit follow-up checks; no simulator result is treated as device sign-off.

## Seller-country market filters — 2026-09-10

Regional history is seller-country driven rather than US-only. The history response keeps a normalized two-letter `seller_country_code`; the native cache contract is `collection-history:v3`. Collection and item charts prepare All regions plus every seller country present in saved BrickLink rows in one background pass. Users can choose a country from the globe menu, and the choice is remembered separately for Collection and each item. The filter changes only dated graphs, snapshots, coverage, and graph-derived change; current headline prices, valuation, retail comparisons, ownership, and scan pricing stay unchanged. Rows without a country remain in All regions and are never treated as belonging to a country. Backend/native regression coverage passes and the implementation is shipped in build 175; physical-device verification remains pending.

## Collection Used-history recovery — 2026-09-10

Build 174 can show a valid Used sold-price headline while leaving the graph empty when an earlier incomplete history response saved a fresh timestamp. The live 75192 cache contains 17 Used sales in the 3M window, and its New counts exactly match the affected screen, so the provider and public history payload are healthy. Native refresh now treats empty dated rows as incomplete whenever the saved pricing source says completed sales exist, and refetches those rows without rescanning or consuming scan/referral credits. The regression and all 224 native unit tests pass on the small simulator; this source fix still needs a later TestFlight build and physical-device confirmation.

## Collection performance — 2026-09-09

Build 172 work removes synchronous history reconstruction from Collection/item rendering, prepares all timeframes off the main actor, shares chart data, and caches/downsamples public product images. Sentry BRICKVAL-M confirms build 171's 14–15 second main-thread hang in date parsing through `PortfolioSummaryView`; this is a real production defect. Keep history preparation out of view computed properties and preserve genuine dated sales, coverage, current valuation separation, and Pro rules. The large-screen navigation test and follow-up prepared-fixture rerun pass locally; a fresh CI run is in progress. See `docs/audits/2026-09-09-collection-performance.md` for measurements and current release status. Device confirmation remains required; simulator timings do not establish recovery on the owner's phone.

## Purchase diagnostics — 2026-09-09

Build 171 adds correlated purchase/restore attempts in PostHog and Sentry, with hashed RevenueCat identity, Apple permission/storefront, OS, elapsed time and original error codes. Purchase behavior, products and pricing remain unchanged; no automatic retries. Full native verification passes 222 tests / 448 runs on small and large simulators, plus all 13 locales. The original build-162/166 Apple purchase-not-allowed case remains unresolved: its customer is unidentified, and no physical test device is available. See `docs/audits/2026-09-09-purchase-attempts.md` for release status and recovery criteria. Never treat no new errors as proof that this customer recovered.

Release: 1.0.8 (171) is processed and available to both internal TestFlight groups; matching Sentry symbols are verified. Final GitHub run `34310113931` passes purchase/unit, graph, backend and database checks but fails an older bulk-summary UI assertion, also seen before this task. Keep that separate verification gap explicit; local passing suites do not mean the whole CI run passed.

## Collection chart regression — 2026-09-08

Build 170 replaces build 169's insufficient saved-value placeholder with real dated BrickLink sales. Collection automatically loads and persists history for existing items through `/api/mobile/collection-history`, separately from scan prices. Graphs use quantity-weighted daily observations, current holdings and explicit coverage; a single point is not a historical graph. History has a separate request budget and never spends scan/referral credits. See `docs/audits/2026-09-08-real-market-history.md` and native CONTEXT.md for verification and release status.

## Live reliability rollout — 2026-09-08

The production database repair and signed Clerk deletion integration are live. Backend deployment `dpl_FWhpwtHFCcRj7doPKRgYb1dJz3qi` was promoted after authentication/signature checks. Thirteen verified RevenueCat provider records were seeded while preserving all 15 existing Pro flags. Build 168 includes restart-safe local account-deletion cleanup. Version 1.0.8 (168) is processed and available to both existing internal TestFlight groups. GitHub run 34185416653 passed backend, database and native checks; local native verification passed 206 tests across two simulator sizes (416 runs). Physical iPhone referral, purchase, camera and deletion journeys remain unverified. See the September 8 remediation report for evidence and remaining checks. This section supersedes earlier pending-production notes below.


## Reliability remediation status — 2026-09-08

The [remediation report](docs/audits/2026-09-08-reliability-remediation.md) tracks the implemented fixes and rollout evidence. Production database repair, verified provider reconciliation and signed Clerk deletion delivery are complete. Local verification passes 69 backend tests, 27 reliability assertions and 206 native tests on two simulator sizes (416 runs), plus isolated database, type checking and 13-language checks. Physical-device journeys remain unverified; source and simulator coverage are not full reliability sign-off.

## Reliability audit status — 2026-09-05

The [whole-app audit](docs/audits/2026-09-05-whole-app.md) is the latest reliability assessment for build 167. Automated suites pass, but reliability sign-off is withheld: production lacks required referral/intro-credit and notification schema; targeted tests reproduce lost concurrent referral rewards, scan authorization bypasses, subscription errors, invented pricing/history, and collection recovery data loss. Physical-device referral and Apple purchase verification remain blocked. This audit made no product fixes or production changes; implementation and release are separate work.

Older implementation-status notes below are historical, not verification evidence. In particular, `scan-gate.ts` contains implemented metering with failure paths; it is not merely a stub. The audit report and evidence should guide the next reliability task.

## Active Development Branch
**Current restructuring work happens on `codex/swift-repo-structure`.**
Do NOT push to or edit the `codex/loveable-design-practices-ihFVU` branch.

## Repository Source Of Truth
The active repository for the native app and backend is `/Users/holamchan/brickval`.
The native SwiftUI source is `/Users/holamchan/brickval/apps/ios-swift/` and is the source used for TestFlight builds.
`/Users/holamchan/Desktop/brickval-mobile/ios` is a separate legacy Expo checkout and must not be used as the source for native builds or releases.
When building, testing, committing, or pushing the current app, work from `/Users/holamchan/brickval` on `codex/swift-repo-structure`.

## Default Focus
If a task does not explicitly say otherwise, assume we are working on the native Swift iOS app in `apps/ios-swift/`.

The previous Expo/React Native app now lives in `apps/expo-previous/` as a migration reference only. Do not add new product work there unless the task explicitly asks for Expo.

## Design Source
For mobile UI work, follow `apps/ios-swift/design-qa.md` and the SwiftUI implementation already in `apps/ios-swift/BrickVal/`.

The Collection tab follows the Robinhood-style portfolio direction for layout and visual hierarchy, except where BrickVal product rules, business requirements, available data, or platform constraints require adaptation. Robinhood green (`#00C805`) is the active/value color for the mobile Collection direction.

Keep product-language notes separate from implementation notes. Do not let archived Expo docs override the active Swift app direction.

## What we're building
Native mobile app: scan a LEGO set photo → get its current market value from canonical **USD** data, with optional locale-aware display conversion.
Current default scope is iOS publish-readiness using the native Swift app and bundle identifier `com.brickval.app`.
The existing Next.js app remains the hosted API/web backend at `brickvalue.live`. Build only what is in the plan. No extras, no abstractions.

### What's working
- ✅ SwiftUI app shell in `apps/ios-swift/BrickVal/App`
- ✅ Collection, Scan, Onboarding, and Settings feature folders
- ✅ Local persistence modules for collection and preferences
- ✅ Camera module and auto-scan session logic
- ✅ Progressive bulk results session with bounded four-request pricing, spatial reveal ordering, compact result rail, contextual cached-candidate correction, and exact-region retry for unidentified detections
- ✅ Design system and interactive stock chart
- ✅ Unit tests for collection storage and auto-scan session behavior
- ✅ XcodeGen project source in `apps/ios-swift/project.yml`
- ✅ Hosted backend: Codex Vision set detection, BrickLink, eBay, Brickset, Frankfurter, Supabase cache, Clerk, Stripe webhook

### What's NOT working / stubbed
- ⏸️ Native paywall opens a live Superwall placement with localized StoreKit pricing variables, but the dashboard campaign still needs to stay in sync with the app placement name and product state in App Store Connect
- ⏸️ Paywall flow still needs final on-device verification through purchase completion after the recent pricing-template fix
- ⏸️ Collection storage is local-device only for the MVP; backend sync is future work
- ⏸️ eBay Marketplace Insights: awaiting Application Growth Check approval, falls back to Browse API (active listings)
- ⏸️ Brickset free tier: 100 requests/day limit — may throttle under high load
- ⏸️ Expo app has been moved to `apps/expo-previous/` and should not be treated as current

## Tech Stack
- SwiftUI native iOS app in `apps/ios-swift`
- Xcode project generated from `apps/ios-swift/project.yml`
- Clerk iOS SDK, RevenueCat, Superwall, Sentry, and PostHog
- Next.js hosted backend at `brickvalue.live` for server-side API calls and web fallback screens
- Codex Sonnet Vision API for set identification
- eBay API, BrickLink API, Brickset API, Frankfurter API, Supabase cache, Clerk, and Stripe remain backend concerns

## Codebase Structure

```
apps/
├── ios-swift/
│   ├── BrickVal.xcodeproj/
│   ├── BrickVal/
│   │   ├── App/                  # App shell, tabs, routing
│   │   ├── Core/                 # Camera, models, persistence, design system
│   │   ├── Features/             # Collection, scan, onboarding, settings
│   │   └── Resources/            # Assets, Info.plist, launch screen
│   ├── BrickValTests/            # Unit tests
│   ├── project.yml               # XcodeGen source of truth
│   └── design-qa.md              # Visual QA notes
├── expo-previous/                # Previous Expo app, reference only

src/                              # Hosted Next.js backend and web fallback screens
supabase/                         # Table definitions + increment_scan() RPC
```

## Required Environment Variables

```
# Codex Vision
BRICKVAL_ANTHROPIC_API_KEY          ← named to avoid clash with Codex shell env

# BrickLink OAuth 1.0
BRICKLINK_CONSUMER_KEY
BRICKLINK_CONSUMER_SECRET
BRICKLINK_TOKEN_VALUE
BRICKLINK_TOKEN_SECRET

# eBay (production)
EBAY_APP_ID
EBAY_CERT_ID
EPN_CAMPAIGN_ID                     ← eBay Partner Network affiliate campaign ID
EBAY_SANDBOX                        ← "true" for sandbox mode (default: false)
EBAY_SANDBOX_APP_ID                 ← only needed when EBAY_SANDBOX=true
EBAY_SANDBOX_CERT_ID

# Brickset API
BRICKSET_API_KEY

# Auth + Payments
NEXT_PUBLIC_CLERK_PUBLISHABLE_KEY
CLERK_SECRET_KEY
STRIPE_SECRET_KEY
NEXT_PUBLIC_STRIPE_PUBLISHABLE_KEY
STRIPE_WEBHOOK_SECRET

# Supabase
NEXT_PUBLIC_SUPABASE_URL
SUPABASE_SERVICE_ROLE_KEY           ← server-only, never expose to client

# Sentry Error Tracking
SENTRY_DSN              ← backend/web Sentry DSN; Swift Sentry config belongs in the iOS app configuration

# Product analytics
POSTHOG_API_KEY         ← PostHog project key beginning with phc_; keep it in the ignored native Secrets.xcconfig

# App
NEXT_PUBLIC_APP_URL

# Native iOS rollout
BRICKVALUE_MINIMUM_IOS_BUILD       ← optional forced-update gate; set only after the replacement build is live
BRICKVALUE_IOS_UPDATE_URL          ← optional App Store/TestFlight update URL
BRICKVALUE_LOCKED_BULK_PREVIEW_ENABLED ← legacy setting; ignored by subscription-only policy v7

# Legacy (not active in current flow)
RAPIDAPI_KEY
```

## Codex Vision Prompt Strategy
Send the LEGO box image with this prompt:

  "Look at this LEGO box image. Find the LEGO set number — it is typically a 4–6 digit
  number printed on the front lower-right corner, back panel, or near the barcode.
  Return ONLY valid JSON: {"set_number": "75192"} or {"set_number": null} if you cannot
  find a set number with confidence. Do not guess. Do not include hyphens or suffixes."

Parse the JSON response. If set_number is null or parsing fails → show the
"couldn't find set number" error and offer manual entry.

Model: Codex-sonnet-4-5, max_tokens: 64, base64 image source.

## Non-negotiable rules
- Build ONLY what is in the current task. Nothing extra.
- No helper functions, utilities, or abstractions for one-time operations.
- No "future proofing." No unused fields. No optional features.
- When working on Swift UI, check existing views and `apps/ios-swift/design-qa.md` before inventing new states or visual patterns.
- All external API calls (Anthropic, eBay, BrickLink, Frankfurter, Brickset) must be
  made server-side via Route Handlers or Server Actions. API keys must NEVER use
  NEXT_PUBLIC_ prefix.
- Configure serverActions.bodySizeLimit: '10mb' in next.config.ts. ✅ Done.
- Web image uploads should compress images client-side to <1.15 MP before upload using canvas.toBlob().
- Swift image uploads should compress before sending to the hosted API using native image processing.
- Increment scan counter with an atomic Postgres RPC — never read-then-write:
    supabase.rpc("increment_scan", { p_user_id: userId, p_free_limit: 5 })
- Stripe webhook MUST update is_pro in Supabase on every subscription lifecycle event:
  customer.subscription.updated, customer.subscription.deleted, invoice.payment_failed.
- Every external API call must be cached in Supabase before going live.
  Run DELETE FROM api_cache WHERE expires_at < now() before every cache write.
- Web screens must be tested at 390px width.
- Swift screens must be checked on a small iPhone simulator size before release.
- Every API call must have a clear user-facing error state. No silent failures.
- Manual typed input is only for LEGO set numbers. Do not show a minifigure ID input path in the native scanner.
- After each task, explain what you built and what comes next.
- Never start the next task without confirmation.

## Hero Price Priority
The "new" hero price shown in the native result card follows this backend waterfall:

  heroNewAvgUsd = blNewAvg ?? ebayNewAvgUsd ?? blStockNewAvg

1. BrickLink sold (last 6 months) — primary, most accurate
2. eBay sold average (Marketplace Insights or Browse API)
3. BrickLink stock (active store listings) — fallback

## Price Formula
gain_pct = ((heroNewAvgUsd - rrp_usd) / rrp_usd) * 100
Show "RRP: ~$X" with tilde to indicate approximation.
rrp_aud = rrp_usd * usd_to_aud (from Frankfurter, 24hr cache)

## ComputedPricing key fields (src/types/market.ts)
- `rrp_usd`, `rrp_aud` — from Brickset US retailPrice
- `gain_pct` — based on BrickLink sold new avg vs RRP
- `ebay_new_avg_usd`, `ebay_used_avg_usd` — eBay averages (USD)
- `bricklink_new_avg_usd/min/max/qty` — BrickLink sold new (last 6 months)
- `bricklink_used_avg_usd/min/max/qty` — BrickLink sold used
- `bricklink_stock_new_avg_usd/qty` — BrickLink active store listings (new)
- `bricklink_stock_used_avg_usd/qty` — BrickLink active store listings (used)
- `bricklink_sold_new/used_details[]` — individual transaction rows
- `bricklink_stock_new/used_details[]` — individual listing rows
- `data_source: "sold" | "listing"` — "sold" = real transactions, "listing" = asking prices
- `exchange_rate_stale` — true if Frankfurter was down and fallback rates were used

## Database Schema (supabase/schema.sql)

```sql
CREATE TABLE users (
  id             text PRIMARY KEY,     -- Clerk userId
  scans_used     int  DEFAULT 0,
  is_pro         boolean DEFAULT false,
  hit_paywall_at timestamp,            -- first time user hit the free scan gate
  created_at     timestamp DEFAULT now()
);

CREATE TABLE api_cache (
  cache_key  text PRIMARY KEY,         -- e.g. "brickset:75192", "fx:EUR-USD-AUD"
  data       jsonb NOT NULL,
  expires_at timestamp NOT NULL
);
-- Index: api_cache_expires_at_idx on (expires_at)

CREATE TABLE waitlist (
  email      text PRIMARY KEY,
  created_at timestamp DEFAULT now()
);
```

RLS is enabled on all tables. Service role key bypasses RLS — no public policies needed.
**CRITICAL:** `SUPABASE_SERVICE_ROLE_KEY` must be the **service role** key (secret, longer),
NOT the anon/public key. Using the anon key will cause 42501 RLS errors on waitlist inserts.

The `increment_scan(p_user_id, p_free_limit)` RPC:
- Atomically increments scans_used (handles free limit and pro users)
- Returns `{ allowed, scans_used, is_pro }` jsonb
- If user row does not exist → returns `{ allowed: false, scans_used: 0, is_pro: false }`

## Cache Key Conventions
- Brickset set data: `brickset:{setNumber}` — 24hr TTL
- BrickLink market data: `bricklink:{setNumber}` — 24hr TTL
- eBay market data: `ebay:{setNumber}` — 24hr TTL
- Exchange rates (including legacy eBay normalization): `fx:all-rates-v3` — 7-day TTL, refreshed after 24 hours
- RapidAPI bulk dataset: `rapidapi:all` — 7-day TTL (legacy)

## Error states to handle
- Codex Vision can't identify the set → "We couldn't find a set number in this photo.
  Try a clearer shot of the box or enter the set number manually."
- Minifigure scan can't identify the figure → "We couldn't identify the minifigure.
  Try a clearer front-facing shot." Do not offer typed ID input for minifigure mode.
- Set not found → "We don't have data for this set number.
  Double-check the number and try again."
- No market pricing available → Show set info + USD RRP but note
  "Market price not available for this set."
- Non-LEGO photo uploaded → "This doesn't look like a LEGO set.
  Try uploading a photo of a LEGO box."
- API rate limit / failure → "Something went wrong. Please try again in a moment."
- Exchange rate fetch fails → Show the canonical USD price with the `USD` code and a note
  "Currency conversion unavailable — showing USD price."
- Retirement status unknown → Show "Status unknown" badge, not "Active."
- Paywall hit → 402 response: "You've used all 5 free scans. Upgrade to BrickVal Pro."

## The wow moment
The price reveal animation is the core emotional beat of the product.
Animate the USD market value counting up from $0 to the final number over ~900ms.
Use cubic ease-out and target smooth 60fps native animation.
Implement this in SwiftUI in `apps/ios-swift/BrickVal/Features/Scan/ScanResultView.swift`.
This is not optional — it is in the success criteria.

## Integration Status
- Native app: Swift iOS project lives in `apps/ios-swift/`.
- Native paywall: RevenueCat and Superwall are Swift Package dependencies in `apps/ios-swift/project.yml`.
- Native auth/error tracking: Clerk and Sentry are Swift Package dependencies in `apps/ios-swift/project.yml`.
- Native product analytics: PostHog is a Swift Package dependency in `apps/ios-swift/project.yml`; it starts during native app initialization, captures lifecycle/screen events, identifies Clerk users by stable ID, and resets on logout. The project key is local-only in `Configuration/Secrets.xcconfig`.
- Previous Expo app: kept at `apps/expo-previous/` for reference only.
- Backend scan gate: `src/lib/scan-gate.ts` implements metering and durable bulk authorization. See the remediation report for production rollout dependencies.
- eBay API: OAuth active (Browse API working). EPN partner.
  Awaiting Marketplace Insights scope via Application Growth Check.
  Falls back to Browse API (active listings) until approved.
  EPN tracking + sandbox toggle + retry logic implemented.
  Set EBAY_SANDBOX=true to demo in sandbox for eBay review.
- BrickLink API: ✅ ACTIVE — OAuth 1.0 connected.
  Price guide (sold last 6 months + active stock) for new + used conditions in USD.
  Item info (name, pieces, image) also fetched. Cache key: `bricklink:{setNumber}`, 24hr TTL.
  Handles "-1" set number suffix variant automatically.
  Falls back gracefully if API is down — eBay data still works independently.
- Brickset API: ✅ ACTIVE — provides RRP (US/UK/CA/DE), theme, pieces, minifigs,
  retirement status, set images. Appends "-1" suffix for Brickset format.
  Free tier limit: 100 requests/day.
- Frankfurter API: ✅ ACTIVE — ECB-sourced daily USD rates for the 24 display currencies; refreshed after 24 hours, retained for up to seven days, with stale and USD fallback handling.
- RapidAPI bulk dataset: LEGACY — integrated but not active in current lookup flow.
  Replaced by eBay + BrickLink as primary data sources.
- Stripe: webhook handler active, Stripe SDK singleton in place on the hosted backend.

## Key File Locations
- `apps/ios-swift/BrickVal/App` — Swift app shell, tabs, and routing
- `apps/ios-swift/BrickVal/Core` — camera, models, persistence, and design system
- `apps/ios-swift/BrickVal/Core/Analytics/PostHogAnalytics.swift` — PostHog setup, identity/reset, events, and feature flags
- `apps/ios-swift/BrickVal/Features` — collection, scan, onboarding, and settings UI
- `apps/ios-swift/BrickVal/Resources` — iOS assets, Info.plist, and launch screen
- `apps/ios-swift/BrickValTests` — Swift unit tests
- `apps/ios-swift/project.yml` — XcodeGen project source
- `apps/expo-previous` — previous Expo app, reference only
- `src/lib/ebay.ts` — eBay OAuth 2.0, Browse API + Marketplace Insights, multi-marketplace
- `src/lib/bricklink.ts` — BrickLink OAuth 1.0, price guide (sold + stock), item info
- `src/lib/brickset.ts` — Brickset API v3, set metadata + RRP + retirement
- `src/lib/frankfurter.ts` — Frankfurter USD-based rates plus legacy eBay normalization fields
- `src/app/api/mobile/exchange-rates/route.ts` — mobile USD-based display-rate contract for the 24 supported currencies
- `src/lib/scan-gate.ts` — paywall/scan limits and durable bulk authorization
- `src/lib/cache.ts` — Supabase api_cache getCached() / setCached() helpers
- `src/lib/anthropic.ts` — Codex SDK singleton (lazy, server-only)
- `src/lib/supabase.ts` — Supabase service-role client singleton (lazy, server-only)
- `src/lib/stripe.ts` — Stripe SDK singleton (lazy, server-only)
- `src/lib/rapidapi.ts` — RapidAPI bulk dataset (legacy, not in active flow)
- `src/app/api/identify/route.ts` — Codex Vision POST endpoint
- `src/app/api/lookup/route.ts` — market data aggregation POST endpoint
- `src/app/api/webhook/route.ts` — Stripe webhook POST endpoint
- `src/app/result/[setNumber]/page.tsx` — hosted full result page used by WebView
- `src/components/result/PriceReveal.tsx` — hosted web price reveal animation
- `src/types/market.ts` — ComputedPricing and all market data types
- `supabase/schema.sql` — table definitions + increment_scan() RPC
- `AGENTS.md` — this file, at `/Users/holamchan/brickval/AGENTS.md`

## Dev Commands
- From `apps/ios-swift`: `xcodegen generate` — regenerate the Xcode project after project.yml changes
- From `apps/ios-swift`: `xcodebuild -project BrickVal.xcodeproj -scheme BrickVal -destination 'platform=iOS Simulator,name=BrickVal Small iPhone' test` — run Swift unit tests
- From `apps/expo-previous`: `npm test` — check the previous Expo app only when using it as reference
- From repo root: `npm run dev` — start hosted Next.js backend/web app when needed

## Localization
- Native localization uses `apps/ios-swift/BrickVal/Resources/Localizable.xcstrings` and `InfoPlist.xcstrings` for English (`en`), Spanish (`es`), French (`fr`), German (`de`), Italian (`it`), Brazilian Portuguese (`pt-BR`), Dutch (`nl`), Japanese (`ja`), Korean (`ko`), Simplified Chinese (`zh-Hans`), Traditional Chinese (`zh-Hant`), Arabic (`ar`), and Hindi (`hi`).
- English is the source and fallback. System default selects the best supported device language; Profile → Language offers an in-app picker for System default or any supported language and persists that choice locally. Unsupported device languages fall back to English.
- Keep API identifiers, analytics events, logs, set numbers, and upstream LEGO names unchanged. Keep market values canonical USD, then format the selected display currency, dates, percentages, and quantities with the active locale; use POSIX only for machine-readable dates and identifiers.
- Every customer-facing market value includes the actual active ISO currency code beside the localized amount; unavailable conversion explicitly falls back to and identifies `USD`.
- Every displayed market price is identified as an average. Sold data uses “Average sold price” with a completed-sales explanation; active-listing fallback uses “Average asking price” and says it is not a completed sale. Onboarding, scan processing, result, collection-detail, bulk, share-card, and VoiceOver copy must keep this distinction clear.
- Strings created outside SwiftUI views use `BrickValLocalization.localized(...)` so an in-app override applies immediately to alerts, model state, accessibility values, and notifications.
- Run `npm run test:localization` before native releases. It checks all 13 locales, non-empty values, interpolation placeholders, plural forms, and permission strings. Arabic mirroring, Dynamic Type, and sensitive-copy native review remain part of release QA.
- Currency display supports USD, EUR, GBP, AUD, CAD, NZD, JPY, CNY, HKD, TWD, KRW, SGD, INR, BRL, MXN, CHF, SEK, NOK, DKK, PLN, CZK, AED, SAR, and ZAR. Profile → Currency offers these codes plus System default; the override is independent from language and persists locally.
- Market data and analytics remain canonical USD. The app refreshes USD-based rates daily, keeps successful rates for up to seven days, marks retained rates stale, and temporarily shows USD with a localized notice when no usable rate exists. StoreKit, RevenueCat, and Superwall subscription prices always come directly from Apple and are not converted.
