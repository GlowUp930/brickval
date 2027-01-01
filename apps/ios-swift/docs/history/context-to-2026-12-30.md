# CONTEXT.md as it was on 30 December 2026

> History, kept word for word. It is not current guidance and parts of it are out of date.
> Open it only to look up a past build or investigation.

# BrickVal Native iOS Context

## Version 1.17.1 (205): paywall and offer code fixes — 2026-12-30

Uploaded to App Store Connect from commit `75864d1`; not submitted to App Review.
The Release archive succeeded, and all 339 unit tests, all 46 screen tests and the
localization audit passed. Apple's processing and the TestFlight groups have not
been checked, because the site asked for sign-in. Real purchase, trial, restore,
a real offer code and a physical iPhone were not tested. The archive is
`~/Library/Developer/Xcode/Archives/2026-12-30/BrickVal 1.17.1 (205).xcarchive`.

It fixes the two faults below, and tags purchases with the paywall they started
from, in app events and as the RevenueCat attribute `purchase_paywall`
([ADR 0006](../decisions/0006-native-paywall.md)).

## After 1.17 (204): silent wait before the offer code form — 2026-12-30

Fixed in 1.17.1 (205). After "Redeem offer code", Apple's form can
take many seconds to appear: about 1 to 3 seconds on an iPhone simulator, and 6 to
more than 13 on an iPad simulator that had just started. The app showed nothing in
that time. One customer on an iPad redeemed four times, tapped "Replay app tour" two
to three seconds later each time, and never got in. The form is not lost when that
happens; it opens late, on top of the tour.

- `OfferCodeRedemptionStatusView` now says "Opening Apple’s code form…" while it waits.

This came from a check of the 15 payment and 35 struggle findings that PostHog Replay
Vision had listed. When reading PostHog screen names:

- Apple's form is logged as `SKRemoteEngagement…` up to iOS 26 and not at all on
  iOS 27, so a missing form screen proves nothing there.
- `UI` on iOS 27 is Clerk's emailed code step. Versions after 204 also log it when
  the paywall's own window opens.
- `-showHardAccessDemo` starts without Apple's form attached, so it never opens there.

## After 1.17 (204): stuck paywall — 2026-12-30

Fixed in 1.17.1 (205). In 204 the paywall could open and then
ignore Close, Restore and Buy until the app was restarted. The access screen
opens it at the end of onboarding or right after sign-in. If the sign-in sheet was
still closing, UIKit held the paywall back, so the app recorded
`paywall_presentation_failed` with `not_presented` and lost track of it. By 29
December this had happened to six people, one of them on TestFlight.

- `PaywallPresenter` now shows the paywall in its own window.
- Pro that arrives before the paywall's first frame now closes it.

This came from a check of all 326 failures that PostHog Replay Vision had listed.
Recordings paint every picture black, so its "black screen" findings need another
source before anyone acts on them. Its "onboarding loop" findings are mostly 1.15,
where the access screen had a second Get Started button.

## Version 1.17 (204): audit before App Review — 2026-12-28

Uploaded to App Store Connect from commit `a61c7c8` and meant for App Review. The
Release archive succeeded; all 335 unit tests and all 45 screen tests passed on
the 204 code, and the paywall and onboarding screen tests also passed on an iPad
simulator. Real purchase, trial and restore, live camera and a physical iPhone
were not tested.

It fixes what an audit of 203 found:

- The app's own privacy manifest never reached the app: `project.yml` excluded it.
  It now ships, with the file timestamp and system boot time reasons added.
  Product interaction is declared as linked, because PostHog events carry the user ID.
- Leaving the app in the middle of a scan left the photo over the live camera.
  Leaving and coming back quickly could also stop the camera that had just
  started; only the newest camera loop may stop it now.
- A collection filter with no matches hid the filter menu, so the collection
  looked empty until the app was reopened.
- A bulk photo above 4,096 pixels is reduced before detection. A 48-megapixel
  photo peaked at 810 MB in the simulator and now peaks at 406 MB, with the same
  figures found. Crops sent for identification still come from the full photo.
- Starting audio blocked the main thread for 0.33 seconds at the first price
  reveal. Sounds now play from their own actor.
- iPadOS draws window buttons over the top left corner of an iPhone app, which hid
  Close on the paywall and Back in onboarding. Both rows now move aside.
- Session replay takes one picture every three seconds instead of every second.
  Each one held the main thread for about 24 ms in the simulator.

The App Store text and review notes are in
[docs/release-1.17-204.md](../release-1.17-204.md).

## Version 1.17 (203): guess replies and trial terms — 2026-12-28

Uploaded to TestFlight from commit `3424c71`; not submitted to App Review. The
Release archive succeeded and all 330 unit tests passed on the 203 code. The
paywall and onboarding screen tests passed before the build number changed. Real
purchase, trial and restore, live camera and a physical iPhone were not tested,
and no native speaker has checked the new translations.

- The lot demo answers every guess. A wrong one says how far off it was, and the
  line below depends on the goal (`PrimaryGoal.lotReply`). Build 202 answered only
  the right range.
- The paywall says "7-day free trial" on yearly, "No free trial" on monthly, and
  when the first payment is taken. Someone who has already had the trial reads
  "7-day trial used" (`PaywallTrial`). Build 202 showed that person nothing about
  trials at all. `-paywallTrialUsed` shows that state with `-showPaywallDemo`.

## Version 1.17 (202): new onboarding, "flow C" — 2026-12-27

Uploaded to TestFlight from commit `464d9df`; not submitted to App Review. The
Release archive succeeded and all 330 unit tests passed. One cache test
(`failedDownloadsCanRetryAndDiskCacheIsBounded`) failed once while the archive
was building, because it waits about 200 ms for a low-priority cleanup, and
passed on an idle machine. Real purchase, live camera and a physical iPhone
were not tested.

First launch and Replay app tour now show a longer story built from the approved
design. The order is in `OnboardingStep`: video, goal, personal, method, answer,
lot, timeSaved, marketData, personalScan, then account and referral.

- `PrimaryGoal` has a fourth answer, `old_box`. The answer picks the character,
  the personal screen and the headline word ("You do the collecting…"). All of
  that text is in `OnboardingFlow.swift`.
- Screens are white with black buttons, like Welcome. Only `personal`,
  `timeSaved` and the paywall are coloured (`OnboardingStep.isColoured`).
- `OnboardingStage` draws the character once and moves it between screens. The
  screens only leave room for it with `onboardingAnchor`.
- `marketData` slide 3 draws the real `ScanResultView` through its `sample`
  initialiser, with `LookupResult.sampleSet`. The prices are examples and say so.
- "60x faster" is an estimate: a minute per figure by hand against a minute per
  photo of 60. There is no usage data behind it, so keep the "Our estimate" line.
- Skip goes to the scan step, not to the end. Back works on every step.
- The locked preview no longer opens the offer by itself. People tap "Unlock
  names and prices" (`bulkPreview.unlock`).
- Step analytics now include the goal and the pricing answer.
- `OnboardingPage.swift` and `OnboardingPageView.swift` belong to the older
  walkthrough and are unused.
- The Hindi, Arabic, Japanese and other translations were not checked by native
  speakers.

## Paywall on the access screen (in build 202) — 2026-12-25

Build 201 still showed the old upgrade screen to anyone who updated. Updating
keeps onboarding marked as finished, so they landed on `HardScanAccessView`. Its
main button led to sign-in, and the native paywall opened by itself only after an
onboarding scan.

- The access screen now opens the native paywall by itself for everyone without
  Pro, once each time the screen is entered. `hasOpenedPaywall` stops it reopening
  when it is closed: closing a UIKit full-screen cover runs `.task` again.
- The screen behind it uses the paywall's backdrop, card and headline. View Pro
  options opens the paywall again.
- Signing in is no longer required before buying. This replaces the sign-in-first
  order in `docs/audits/2026-10-18-hard-paywall.md`.
- If someone buys signed out and then signs in to an account without Pro,
  `AppSDKCoordinator` asks RevenueCat to sync the purchase to that account. This
  has not been tested with a real purchase.

## Version 1.17 (201): onboarding polish — 2026-12-25

Build 201 replaces 200. People who updated to 1.17 still saw the old
walkthrough, because updating keeps onboarding marked as finished and Replay app
tour opened the three older screens. Replay now shows the same flow as a first
launch. The older screens and the `-showOnboardingDetailsDemo` argument are gone;
their images and translations are still in the catalogs but unused.

Onboarding changes:

- Get Started responds across its whole width. Its size was set outside the
  button, so only the words took taps. Sign In and the invite-code Skip had the
  same fault.
- Every step now fades into the next. Leaving screens used to vanish because
  SwiftUI drew them under an opaque backdrop in the same `ZStack`; the backdrop is
  now a `.background`. Keep it there.
- The scan step is dark, to match the reveal before it and the results after it.
  The captured photo stays in place while the preview is prepared.
- The locked preview is shown inside the scan step instead of as a full-screen
  cover, so it fades into the Pro offer and no longer returns to the scan step.
  `BulkScanResultsView.close()` handles both cases.
- A Pro member who replays the tour goes back to the app without an offer.
- Reduce Motion replaces the movement with short fades.

## Version 1.17 (200): native paywall — 2026-12-25

Version 1.16 went live on the App Store on 24 December, so this work ships as
1.17. It adds the native collector-card paywall and a "Last sold" date on
collection item pages to the build 199 onboarding. The date is the newest completed BrickLink sale for the selected
condition; the line is hidden when there is none.

The simulator loaded live US prices: $49.99 a year with a seven-day trial and
$5.99 a month, shown as "Save 30%". The unit suite (328 tests), the UI suite and
the localization audit passed. A real purchase, trial, restore and physical
device were not tested. A native speaker has not reviewed the new translations.

Xcode uploaded 1.17 (200) to App Store Connect on 25 December. Apple's
processing and the TestFlight groups have not been checked, because the site
asked for sign-in. The archive is
`~/Library/Developer/Xcode/Archives/2026-12-25/BrickVal 1.17 (200).xcarchive`.

The Release settings in `project.yml` name a signing identity that is no longer
on this Mac. The archive used automatic signing, passed to `xcodebuild` as
`DEVELOPMENT_TEAM=4CQHLZBSU7 CODE_SIGN_STYLE=Automatic
CODE_SIGN_IDENTITY="Apple Development" PROVISIONING_PROFILE_SPECIFIER=` with
`-allowProvisioningUpdates`. The export used `method` `app-store-connect`,
`destination` `upload` and `signingStyle` `automatic`.

Three fixes landed after that upload. They are in build 201, not 200:

- The onboarding preview screen has a "Skip for now" button, so someone without
  a minifigure photo can go on.
- Deleting an account from Clerk's profile screen always removes that account's
  collection from the phone. Clerk signs the user out before it reports the
  deletion, so the app remembers the last signed-in collection.
- Retrying failed figures no longer counts as a second bulk scan.

## Local build 1.16 (199) — 2026-12-24

Build 199 replaces the first-use path from 198. It has not been archived or
uploaded. TestFlight still has 198.

Get Started now opens a sample lot of six figures. The collector picks a price
range and the app reveals fixed sample prices. The total is $93.09, from average
BrickLink sold prices dated 24 December 2026. The next screen previews
detections from the camera or a library photo using only the on-device detector.
It sends no recognition request and uses no scan allowance. After the preview,
onboarding completes and the Pro offer opens. Replay app tour keeps the three
walkthrough screens.

The preview screen has no skip. Without a photo containing a minifigure, a new
user can only leave by relaunching and signing in from the first screen. Give
App Review a sample photo, or add an exit before submitting. The review notes
drafted for 198 do not cover this step.

Fixes made during verification: the status bar is readable on the dark reveal,
disabled buttons are dimmed while a photo is processed, and the lot total fits
at large text sizes and reads correctly in Arabic. Nine strings that were
missing translations now have all 13 languages. A native speaker has not
reviewed them.

### Verification

On the final code, all 33 UI tests passed. The unit suite had one failure in
the image disk cache test while two simulators were running. That test waits
0.2 seconds for a background cleanup. The unit suite then passed three
consecutive runs alone. The 89 backend tests, 75 reliability assertions,
TypeScript, lint and localization audit passed.

The flow was checked by hand on an iPhone 17e simulator in English, including
camera denial, a photo without figures and the Pro offer. The lot demo was also
checked in Arabic at a large accessibility text size. A live camera, purchase,
restore and physical devices were not tested.

## TestFlight 1.16 (198) — 2026-12-23

Build 198 combines the next changes from the
[December improvement plan](../../../../docs/audits/2026-12-12-brickvalue-ux-performance.md).
It follows the separate 197 archive. The subscription requirement is unchanged.

First use goes from the demo to the existing access screen. The three extra
walkthrough screens are available through Replay app tour. A successful save
can prompt for a rating. Single mode offers a photo picker, set-number entry
and another look at available matches. Temporary failures can reuse the same
photo. In bulk mode the first completed region opens review. The app keeps
confirmed matches separate from uncertain variants, retries failed requests
and tracks saved figures so partial saves cannot add them twice.

Profile explains local storage and exports the active collection as JSON.
Each account uses a separate collection file. The collector must choose
whether to claim an existing unassigned collection or start empty. Claiming
moves the original and its recovery files to that account. Starting empty
leaves them on this device for another account. The app does not sync those
files across devices. A missing or damaged sales cache triggers a refresh
without removing quantities, saved quotes or recorded values.

The backend changes and
[request migration](../../../../supabase/migrations/20261212000000_authorize_pro_request.sql)
are local. Apply the migration before deploying the matching backend. It
combines the Pro check, pending-deletion check and rate accounting into one
transaction for signed-in subscribers. Older databases use the existing
checks when the function is absent. The last entitlement check still runs
before returning a metered result.

### Verification on 13 December 2026

The small iPhone simulator launched 1.16 (198). All 306 native unit tests
and 32 UI tests passed across the runs, including a 200-holding portfolio,
60 price labels and language changes. The final run repeated the unit suite
and three language checks after removing a global test language override.
The simulator ZIP in `build/BrickVal-1.16-198-simulator.zip` passed integrity
checks. The app signature verified and both Core ML models and 13 locales
were present. The ZIP contains no test bundle.

TypeScript, lint, 89 backend tests, 75 reliability assertions and the
localization audit passed. In-memory PostgreSQL 17.5 covered a clean schema,
a repeat migration, function permissions and all three request budgets.
The standalone PostgreSQL suite could not start because macOS denied shared
memory creation. Multi-connection validation and physical-device tests for
camera timing, account migration, purchases and restores remain open.
The production SQL function and backend were deployed with policy 6 active.
Apple processed the signed upload. Build 198 is attached to the 1.16 draft.
See [release checks](../release-1.16-198.md) before submitting for review.

## Local build 1.16 (197) — 2026-12-12

This build combines the scanner reliability and responsiveness work from the
[December review](../../../../docs/audits/2026-12-12-brickvalue-ux-performance.md)
on the native build 196 code line. Launch no longer waits on the two fixed
logo timers or reloads the collection after migration. The scanner honors the
auto-scan switch, supports single-photo import and manual set lookup, and
keeps a compressed photo for explicit retry after temporary failures.

Bulk review can start with the first completed region. Unconfirmed matches
stay out of the subtotal until selected. Saving while later results arrive
keeps saved region IDs separate. Photo crops share a session-scoped image.
Pro restores report the outcome. The app waits for server deletion before
clearing the device collection. Price-history refreshes merge into the latest
quantities in a single write and stop on rate limits.

The matching backend changes are local. Deploy them for provider outage
classification, deferred alternative pricing and updated collection quotes.
An older history response without a quote keeps the saved value. The Pro
requirement and metering policy are unchanged.

Xcode Organizer contains the unsigned 1.16 (197) iPhone Release archive.
The arm64 binary and dSYM share UUID `4CFA73AA-0F0C-3207-972A-738A0D9DBB78`.
Both scanner models and all 13 localizations are present. The two local ZIPs
are under `apps/ios-swift/build/`. Distribution signing must be restored on
the Mac for a TestFlight build. The project retains its original certificate
and provisioning profile settings. The archive completed at 11:45 pm
Melbourne time. Further changes to bulk retry and result tracking in the
working tree after that time are outside these two packages.

The small iPhone simulator launched build 197. The bulk demo showed the
original crop and correction choices together in Traditional Chinese.
TypeScript compilation and the 13-language catalog audit passed. Physical
camera, purchase and restore, live provider and device timing checks remain
open. Xcode warned about ambiguous plural selection for the existing
two-count “Comparing” message. No TestFlight upload, App Review submission or
backend deployment was made.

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

Sentry BRICKVAL-12 records two fatal SwiftUI/AttributeGraph update hangs on
one physical iPhone 11 running iOS 17.6.1, release 1.14 (194). Authentication
icon downloads precede both events, but no feature-level app frame identifies
the cause. The local build-194 dSYM matches Sentry's missing UUID and resolves
the sole app frame to `main`. Only iOS 26.5 is available in the local simulator;
reproduction and a verified fix remain pending. Approved source diagnostics
for 1.15 (195) record fixed screen names and monotonic startup/presentation
timings in Release Sentry breadcrumbs. Diagnostic state is excluded from
Observation; entered text, account identifiers and photos are excluded.
Six focused unit checks, three UI checks and all 13 locales pass. Signed
archive `/tmp/BrickVal195-hang-diagnostics.xcarchive` and exported IPA
`/tmp/BrickVal195-export/BrickVal.ipa` pass strict signature verification and
share dSYM UUID `DBA9D482-2AB5-3287-B062-F15FDA367018`. [Build 195](https://appstoreconnect.apple.com/apps/6771715475/testflight/ios/0b0aa423-1a73-413e-9028-3fff19b86b72)
was uploaded October 20 and is available to Team (Expo) and v1. It predates
the November onboarding fixes. See the
[investigation audit](../../../../docs/audits/2026-10-20-fatal-launch-hang.md).

## Existing free user transition — 2026-10-18

Native build 1.14 (194) adds a one-time explanation before the hard gate for
returning users whose stored cohort was `legacy_soft`, `experiment_soft`, or
not yet assigned after completing onboarding. It says their collection remains
saved on this device and Pro restores access to saved items and scanning. New
users, previous hard-gate users, and verified Pro users skip it. The screen
keeps restore, offer-code and signed-in account actions. It does not touch
collection storage or promise cloud sync. See the
[transition audit](../../../../docs/audits/2026-10-18-existing-free-transition.md).
Apple closed version 1.13 to new uploads. Version 1.14 (194) is available to
the internal TestFlight groups Team (Expo) and v1.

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
[rollout audit](../../../../docs/audits/2026-10-18-hard-paywall.md). A replacement native release
is required to change installed app access; dashboard routing alone is insufficient.
This section supersedes historical soft-access guidance below.


## First-week activation reminders — 2026-10-09

Native source replaces the optional 7/21-day reminders with one consent-anchored
1/3/7-day campaign and inline first-demo opt-in. Copy follows first-scan,
recognition-failure and repeat-scan state; taps resume onboarding before Single
or Bulk Scan. Version-2 migration preserves invitation/assignment/frequency history
and requires fresh higher-frequency consent. Rollout remains disabled pending a
new native release, physical-iPhone checks and live funnel reconciliation. See
[implementation audit](../../../../docs/audits/2026-10-09-first-week-activation.md).

## TestFlight build 192 — 2026-09-26

Version 1.13 (192), including the optional retention reminder sequence, is
signed and uploaded to App Store Connect for TestFlight processing. Archive:
`/tmp/BrickVal192-v113-retention.xcarchive`. Signature verification passed;
the arm64 dSYM UUID is `45FA4946-DC43-39D2-9555-E95D3AA1F412`. The remote
retention policy remains disabled. Physical-iPhone delivery checks remain
pending. Sentry symbol upload is pending because Sentry credentials are not
available in this environment.

## TestFlight build 190 — 2026-09-24

Version 1.12 (190) was archived, signed, and uploaded successfully to App
Store Connect/TestFlight; Apple processing is asynchronous. The archive is
`/tmp/BrickVal190-v112.xcarchive`, with matching arm64 dSYM UUID
`3C6D3A66-D1B2-3202-8D2E-7222D28BA329`. Signature verification passed.
The fresh Small iPhone run passed 281/283 checks; the two remaining photo-guide
UI checks passed in a focused rerun after adding the missing DEBUG fixture
route. Localization passed across 13 languages. Physical-device camera,
Photos, purchase, and analytics verification remains pending. The version 1.11
upload train is closed because 1.11 was approved; build 190 therefore uses
version 1.12. No App Review submission or App Store release was made. Sentry
dSYM upload remains pending because credentials are unavailable here.

## Failed-scan photo guide — 2026-09-24

The scanner shows a dismissible photo comparison only for recognition failures
that a clearer image may solve. The supplied good and piled examples meet at
one seamless edge. Retake returns to the camera; Choose from Library imports
into the current Single or Bulk flow. The failure banner retains Try again and
can reopen Photo tips. Other failure classes do not show the guide. New copy
is translated in all 13 locales. Source and focused simulator checks pass;
physical camera and Photos picker QA remain open in uploaded build 190.

## Post-purchase cancellation survey repair — 2026-09-24

The cancellation feedback sheet could appear immediately after a successful
subscription because `willRenew == false` was treated as proof of cancellation.
RevenueCat also reports false for billing issues and other nonrenewing access.
The survey now requires `unsubscribeDetectedAt`, and a fresh purchase is
recorded before subscription observers run. The pending post-purchase context
defers other surveys; skipping or submitting it starts the 30-day survey
cooldown. The exact false-survey regression first failed, then passed alongside
the purchase ordering and genuine-cancellation checks (19 focused tests on the
Small iPhone simulator). This source is in uploaded build 190; the live
purchase and cancellation sequence still needs physical-device verification.

## Purchase restriction guide — 2026-09-24

When StoreKit reports a purchase-not-allowed failure and `AppStore.canMakePayments`
is false, the app closes the Superwall paywall and shows a native three-step
Screen Time guide. It also covers managed devices without assuming Screen Time
is the cause. “Check again” only reopens the upgrade flow after StoreKit says
purchases are allowed; it does not retry or grant a purchase automatically.
The existing DEBUG purchase-failure root fixture now previews this guide.
The guide copy is localized across all 13 supported locales and passes the
localization audit. This source is in uploaded build 190. Real-device
behavior remains to be verified before release.

## PostHog journey repair — 2026-09-23

Schema 5 source adds `paywall_view_id` to actual presentation, dismissal, and
purchase attempts; emits `pro_access_activated` only when confirmed Pro access
changes from inactive to active; sets RevenueCat `$posthogUserId`; and stops
the redundant `onboarding_started` event. Focused simulator tests pass, but
this source is in uploaded build 190. See the root AGENTS.md and journey audit for
live dashboard changes and physical-device verification still required.

## TestFlight build 189 — 2026-09-23

App Store Connect processed version 1.11 (189) after its 11:30 AM Melbourne
upload. TestFlight shows Ready to Submit and both existing internal groups.
Build 189 is saved on the 1.11 App Store version page. It has not been added
for App Review or released.

## TestFlight build 188 — 2026-09-18

Build 1.0.10 (188) contains the scanner mode localization/layout fix. The
Small iPhone simulator build passed, plus the two `ScanIntentTests` and the
focused language-switch UI regression. The exported IPA at
`/tmp/BrickVal188-export/BrickVal.ipa` passed deep signature verification
under Apple Distribution; dSYM UUID `615B7F6F-47FA-367B-8616-BF8DEF478C82`.
Xcode uploaded it successfully to App Store Connect/TestFlight and Apple is
processing the build. Physical-device verification remains pending.

## Bulk fill drafts and audible feedback — 2026-09-18

The scanner now uses the selected Lightning Lead treatment: a smooth
left-to-right green charge from Single into the Bulk segment with a bright
leading edge and the supplied lightning mark. Smooth Charge and Power Bands
remain available in the DEBUG gallery launched with `-showBulkFillAnimationDrafts`. The supplied Icons8
lightning SVG is compiled as the `BulkLightningBolt` vector asset and sits to
the left of the Bulk label. The overlay is direction-aware for RTL
localizations, keeps the 56-point segmented control geometry unchanged, uses
composited fill/opacity/transform work, hides decoration from VoiceOver, and
reduces to a short crossfade under Reduce Motion.

The provided `bulk-mode-power-up.mp3` still plays on the successful mode
change. Each resolved bulk minifigure plays the supplied
`bulk-result-cash-register.mp3` when its reveal commits, while the existing
final summary cue remains separate. Active players are retained so rapid
results do not cancel one another. The sound session now uses playback plus
mixing so feedback remains audible when the iPhone silent switch is enabled;
missing resources, rejected playback, and session failures are logged for
device verification.

The small-simulator Debug build, native unit suite, and focused scanner checks
pass. Signed Release build 1.0.10 (187) is archived at
`/tmp/BrickVal187-lightning-lead.xcarchive` and uploaded to Apple for
App Store Connect/TestFlight processing. Physical-device audio verification
remains pending.

Each resolved bulk minifigure now plays the supplied
`bulk-result-cash-register.mp3` when its reveal commits. The existing final
summary cue remains separate, and the sound service retains active players so
rapid results do not cancel one another. Signed Release build 1.0.10 (186) is
archived at `/tmp/BrickVal186-bulk-audio.xcarchive`, contains both audio
resources, and was uploaded to Apple for App Store Connect/TestFlight. Its
dSYM UUID is `B3BF4D4B-BF24-3F4C-9FA9-26D24D16FB05`; physical-device audio
verification remains pending.

## Scanner mode localization and layout — 2026-09-18

The Single/Bulk segmented picker now resolves its labels from the live SwiftUI
locale instead of the launch-time UserDefaults value. This keeps the mode bar
in sync when users change language in Settings. Scanner-specific Bulk
translations replace misleading cargo wording, and the lightning overlay now
measures the localized label and clamps its position inside the segment. The
German-to-Simplified-Chinese switch regression, all supported Bulk title
translations, German spacing, Arabic RTL layout, and the existing scanner
geometry regression pass on the small simulator. The source fix is not yet in
a new TestFlight build.

## Reliability check follow-up — 2026-09-16

The CI UI regressions are covered independently. Dense bulk pricing layout
tests launch a completed DEBUG fixture with all 60 real fixture entries, assert
each stable callout identifier and full price, and no longer depend on
accessibility traversal order. The production progressive reveal remains
covered by a separate test with a timeout derived from the reveal schedule.
Failed single-scan recovery exposes `scanner.retry` outside the camera-stage
accessibility surface, keeps a 44-point target, and leaves the preview live
without resubmitting the failed photo. The collection history demo carries a
saved pricing snapshot so navigation tests do not enter a fixture-only error
state.

The reliability workflow now boots the selected simulator, prints its runtime,
and uploads result bundles, logs, and failure screenshots. Local small and
large simulator UI/unit suites pass, including the final focused retry and
reveal checks. The camera stage is explicitly marked as non-interactive for
accessibility hit testing so it cannot occlude the retry banner. Hosted run
[35120005141](https://github.com/GlowUp930/brickval/actions/runs/35120005141)
passes all backend, database, localization, and 19 native UI checks on the
iPhone 16e / iOS 26.2 runner. The retry check waits for the banner to disappear
instead of applying a duplicate wall-clock assertion; the dense reveal check
uses the production schedule plus a bounded hosted startup margin, while the
60-entry layout test uses a completed DEBUG fixture. Signed Release build 1.0.9
(184) is archived at `/tmp/BrickVal184-reliability.xcarchive` with dSYM UUID
`D9FE19F2-4916-3028-8BED-3BB54E52EAFE`; TestFlight upload remains separate.
Physical camera verification remains open. See
[`docs/audits/2026-09-16-reliability-check.md`](../../../../docs/audits/2026-09-16-reliability-check.md).

## BrickLink maintenance resilience — 2026-09-16

Minifigure pricing now carries explicit availability (`available`, `stale`, or
`unavailable`) and resolution metadata. When BrickLink is temporarily down,
the native result keeps the recognized figure and collection actions, shows a
saved price only when it is no more than 30 days old, or shows a clear
temporary-unavailable state with a `Check prices again` identifier lookup.
Identity-only results do not upload the image again, repeat recognition, or
spend a single-scan allowance. Bulk results keep recognized figures with no
price, while totals count only priced rows. Older raw BrickLink and lookup
cache entries are rehydrated into the snapshot store for the emergency
fallback. Authentication, configuration, not-found, permissions, and existing
pricing behavior remain unchanged. See
[`docs/audits/2026-09-16-bricklink-maintenance-resilience.md`](../../../../docs/audits/2026-09-16-bricklink-maintenance-resilience.md).

Native payload and scanner tests pass on both simulator sizes. Signed Release
build 1.0.9 (181) is archived at `/tmp/BrickVal181-maintenance.xcarchive` and
contains dSYM UUID `083434E9-E1E9-3039-9FDB-A4237D410B35`; TestFlight upload is
still a separate release step. Physical-device provider recovery remains
pending.

## PostHog UX instrumentation and replay visibility — 2026-09-16

The native analytics setup now keeps session replay privacy-first while making
safe product surfaces useful: onboarding demo cards, scanner controls/status,
Collection headers/tips/status, and market charts/snapshots use the narrow
`postHogNoMask()` allowlist. Photos, collection rows/thumbnails, account and
text-entry content, paywalls, StoreKit sheets, and offer-code forms remain
masked. Automatic element autocapture remains off so replay is paired with a
small set of deliberate interaction events.

Analytics schema version 4 adds onboarding-step, tab, scan-control, recovery,
Collection, chart, condition/region, bulk-result, save, and offer-code events.
Scan starts receive a fresh attempt ID; explicit retries receive a new ID plus
the prior ID, and `scan_failed` also records `scan_error_shown`. This makes
failure → retry → success journeys joinable without sending photos, receipts,
emails, passwords, credentials, or raw error payloads. Surveys and performance
timing were intentionally left out of this change. Saved PostHog funnel/trend
definitions and the verification evidence are in
[`docs/audits/2026-09-16-posthog-ux-instrumentation.md`](../../../../docs/audits/2026-09-16-posthog-ux-instrumentation.md).

Verification: the native unit target passed 244 tests in 39 suites and all 18
focused UI tests passed on the BrickVal Small iPhone simulator. A real
physical-device replay and production event check are still required after a
new build is installed; simulator sessions must remain excluded from reports.

## Offer-code redemption presentation fix — 2026-09-16

The offer-code flow had a confirmed presentation-order defect. The
`showPromoRedeem` Superwall custom action opened StoreKit immediately while
the Superwall paywall was still presented. On repeated taps, iOS could leave a
monthly purchase sheet above the Redeem Offer Code form, matching the supplied
screen capture.

`AppSDKCoordinator` now enters a short `preparing` state, clears the active
purchase placement and pending feature-dismissal callback, awaits
`Superwall.shared.dismiss()`, and only then presents the StoreKit redemption
sheet. The preparation state is busy, so duplicate taps cannot start another
handoff. If the root presentation is dismissed during preparation, the
pending task is ignored and no sheet is reopened. Normal monthly/yearly
purchases, products, pricing, and RevenueCat entitlement sync are unchanged.

Verification: the regression was red before the fix (the custom action did not
dismiss the paywall) and now passes. The focused offer/paywall suite passes 21
tests on the BrickVal Small iPhone and iPhone 17 Pro simulators. The full
native unit target passes 242 tests in 39 suites on both. The active Superwall
paywall editor was inspected and its Redeem offer code control is configured
as the `showPromoRedeem` custom action without a purchase action. Real Apple
offer-code redemption still needs a physical TestFlight device check because
the simulators cannot reproduce the App Store purchase sheet.

See [`docs/audits/2026-09-16-offer-code-redemption.md`](../../../../docs/audits/2026-09-16-offer-code-redemption.md).

## One-year Pro offer code — 2026-09-16

App Store Connect has an active **BrickValue Yearly Gift 2026** offer for
`com.brickval.app.pro.yearly` (subscription ID `6775651631`). It grants a free
year to new, existing, and expired subscribers in all enabled storefronts and
does not auto-renew after the gift period. The custom-code batch has a
500-redemption limit and no expiry. The code is intentionally not stored in
the repository; its redemption URL is built from the App Store offer-code
template. Existing StoreKit redemption and RevenueCat entitlement sync in the
current build require no binary change. See
[`docs/audits/2026-09-16-yearly-offer-code.md`](../../../../docs/audits/2026-09-16-yearly-offer-code.md).

## Build 1.0.9 (180) — 2026-09-15

The native PostHog session-replay configuration is included in signed Release
build 1.0.9 (180). The archive is `/tmp/BrickVal180-109.xcarchive`; its app
signature passed strict verification and its BrickVal dSYM UUID is
`B40E6B3E-60C7-314F-9F34-FDC0A52A9E70`. Xcode uploaded the build successfully,
and App Store Connect now shows the upload as **Complete** with build 180
**Ready to Submit** under version 1.0.9. The 241-test / 39-suite native unit run
passed on the BrickVal Small iPhone simulator.
Install the processed build on a physical iPhone and use the app before
confirming a real PostHog replay; simulator activity is not production replay
evidence.

## PostHog native session replay — 2026-09-15

The PostHog project replay switch is on with 100% mobile sampling and no
triggers. Native `PostHogAnalytics` now enables the PostHog replay integration
and SwiftUI screenshot mode during app startup. Text inputs, images, and
sandboxed system views are explicitly masked; network capture keeps timing and
status metadata only, and console-log capture is off. The host and ignored
`Secrets.xcconfig` key are unchanged. A new build must be installed and used
before a real recording can be confirmed; the dashboard's waiting state is not
an app-usage metric. See
[`docs/audits/2026-09-15-posthog-session-replay.md`](../../../../docs/audits/2026-09-15-posthog-session-replay.md).

## App Store metadata localization — 2026-09-14

App Store Connect version 1.08 now has localized metadata for the first high-value, non-English storefront tier: Arabic, Brazilian Portuguese, Simplified Chinese, Traditional Chinese, Dutch, French, German, Italian, Japanese, Korean, and Spanish (Spain). Each locale has a translated description, promotional text, What's New text, keywords, app name, and subtitle. Terms, privacy, and marketing URLs remain the same so every storefront keeps the same legal and support destinations. The English (U.S.) primary metadata and screenshots were left unchanged. Apple will show a matching localization when the customer’s App Store language is supported; otherwise it falls back to the primary language. This is metadata-only and does not require a new binary.

## PostHog onboarding identity repair — 2026-09-14

The apparent install-to-onboarding drop-off was a confirmed analytics join defect. On a fresh signed-out launch, the identity sync called `reset()` after PostHog had emitted its automatic `Application Installed` event; that rotated the anonymous ID before `onboarding_started`, so the two events were counted as different people. The reset is now guarded: a fresh anonymous launch keeps its install identity, while sign-out and account changes still reset. The last identified Clerk ID is persisted so switching accounts after an app restart cannot merge two accounts.

Analytics now records `app_ready` and `onboarding_screen_shown`, adds a stable local install ID, session ID when available, `analytics_identity`, and schema version `3` to custom events. Onboarding events include a session ID, launch kind, replay flag, entry point, and completion path. Event properties contain no email addresses, receipts, payment details, passwords, provider credentials, or raw provider/error payloads; the existing opaque Clerk account ID remains the PostHog identity key and is not copied into event properties. The saved PostHog insight [First-run onboarding funnel](https://us.posthog.com/project/568935/insights/mlbWS207) is on the [Mobile app growth dashboard](https://us.posthog.com/project/568935/dashboard/2041521), filtered to `environment = production`, `launch_kind = first_run`, and `is_replay = false`.

Verification: 237 native tests across 38 suites passed on the BrickVal Small iPhone and iPhone 17 Pro simulators; the focused onboarding Get Started UI regression passed on both; localization passed with 807 app strings plus four Info.plist strings. The old `Application Installed → onboarding_started` funnel and its 2.42% value remain historical and are not comparable or backfilled. The corrected funnel needs a new production/TestFlight build and real installs before it can report current conversion. Physical-device analytics delivery remains pending.

## TestFlight build 179 — 2026-09-13

Build 1.0.8 (179) includes the revenue funnel instrumentation and trial activation prompt. The signed archive `/tmp/BrickVal179.xcarchive` passed native tests and Release compilation, and Xcode uploaded it successfully to App Store Connect. Apple processing and TestFlight availability are asynchronous. Physical-device verification remains pending.

## Live camera recovery and figure-anchored bulk prices — 2026-09-13

When a single minifigure recognition response has no match, the captured image and stale boxes are cleared immediately while the failure message remains visible. The live camera continues underneath, the shutter is enabled for an explicit new capture, and automatic recognition stays paused until the user taps Try again. Camera permission, authentication, allowance, and bulk retry behavior are unchanged.

Bulk result prices remain visible for every resolved figure on one screen. Regular, compact, and micro labels are selected from local crowding, figure geometry, and price length; labels prefer the top edge of their matching figure, keep stable positions when focused, avoid the summary/result rail, and never draw connecting lines. Full amounts remain in VoiceOver labels and 44-point controls.

Verification: actual no-match recovery, lifecycle, and planner tests pass; focused failed-scan and dense 60-price UI checks pass on both simulator sizes. The native unit target reports 238 test cases (243 parameterized runs) with zero failures on both sizes, and localization passes with 807 app strings plus four Info.plist strings. Physical camera recovery and real-device dense-photo layout remain pending.

## Revenue funnel instrumentation — 2026-09-13

PostHog custom events now include a schema version plus app version/build, OS, environment, simulator flag, and monetization cohort. Onboarding records the Get Started action, and the shared paywall coordinator records requested, presented, dismissed, and skipped/error outcomes. Feature-specific upgrade actions use the same request event. Prices, products, paywall campaigns, scan allowances, and purchase behavior are unchanged. See [`docs/audits/2026-09-13-revenue-optimization-implementation.md`](../../../../docs/audits/2026-09-13-revenue-optimization-implementation.md). Production dashboards must filter to production, non-simulator events before revenue decisions; mature trial and D14/D30 cohorts remain required.

## Native performance follow-up — 2026-09-11

The scanner, bulk processing overlay, and bulk results now share one background, orientation-correct display preview while recognition retains original bytes. Picker/capture/retry work is cancellation-owned and generation-checked. Portfolio history partitions each condition's rows once for All regions and observed seller countries, and ProductImage bounds concurrent decoding while deferring disk trimming. The 234-test unit suite and 17 focused scanner UI checks pass on the small and iPhone 17 Pro simulators. A physical Release trace and constrained-device detector measurement remain pending. See [`docs/audits/2026-09-11-performance-followup.md`](../../../../docs/audits/2026-09-11-performance-followup.md).

## Build 178 — 2026-09-11

The performance follow-up is archived as signed Release build 1.0.8 (178) at `/tmp/BrickVal178.xcarchive`. Strict code-signature verification passed and the BrickVal dSYM UUID is `E34108CE-5CD5-3456-833A-4A16804C4DDF`. Xcode uploaded build 178 to App Store Connect on 12 Sep 2026; Apple processing/TestFlight availability remains asynchronous. Physical-device verification remains pending.

## Build 177 — 2026-09-11

Release archive `/tmp/BrickVal177.xcarchive` completed successfully for version 1.0.8 (177), signed with the Apple Distribution profile. It includes the failed-scan retry input-routing fix. Upload to App Store Connect remains pending because no command-line App Store Connect credentials are configured here; physical-device verification remains required.

## Failed-scan retry fix — 2026-09-11

The apparent freeze after an unsuccessful single-minifigure scan was an input-routing defect: a transparent camera-stage accessibility surface covered the visible Try again control. The surface now ignores touch input and is hidden from accessibility during failure, while the failure overlay and retry button are exposed directly. The retry button has a stable UI-test identifier and a DEBUG-only failed-scan fixture. The red test reproduced a visible but non-hittable retry button; the same test now passes on BrickVal Small iPhone and iPhone 17 Pro simulators. Scan lifecycle tests pass 12/12. Physical-camera confirmation remains pending.

## Collection listing fallback — 2026-09-11

The collection-history response now includes active BrickLink listing rows when a condition has no completed-sale rows. Native history marks those rows as asking data, keeps them separate from sold rows, and prepares them with the existing chart/snapshot pass. The chart shows a current asking-price point with an honest “dated sales history is unavailable” note; the snapshot table reports Active listings, quantity, and price statistics. Existing local histories refresh through cache metadata version 3. Timeframe and region changes still make zero history requests.

## Sentry app-hang and detector diagnosis — 2026-09-11

The supplied Sentry issue `BRICKVAL-T` groups two build-166 production hangs (4.8–8.2 seconds) on a physical iPhone 11 Pro Max with roughly 64.5 MiB free memory and serious thermal state. The main stack is unsymbolicated SwiftUI/UIKit transaction work; the build-166 app dSYM is missing. PhotosUI picker/background transitions are present, while Core ML appears only on a worker thread. Do not retrain the detector from this evidence. The current imported-photo pipeline still performs 102 serial tile inferences (a controlled simulator benchmark measured 8.5 seconds), so detector workload and main-thread photo decoding should be profiled separately. See [`docs/audits/2026-09-11-sentry-app-hang-model.md`](../../../../docs/audits/2026-09-11-sentry-app-hang-model.md). Physical iPhone reproduction, exact source mapping, and current-build constrained-device verification remain blocked.

## Dense bulk price labels — 2026-09-11

Completed bulk results now retain a readable, full price for every resolved figure at every density. Result count and available photo area select regular, compact, or micro chips. A deterministic lane planner keeps chips in bounds, separated from one another, clear of the summary/result rail, and connected to moved figures with short leader lines. The old numbered-only dense marker is no longer used. Price tags remain 44-point controls with full VoiceOver price and currency labels; unavailable prices still announce their state.

Focused planner coverage passes for 2, 10, 30, and 60 figures, including stable coordinates, bounds, reserved areas, spacing, and leader anchors. The dense UI flow passed on the small simulator and the captured iPhone 17 Pro screenshot shows all 60 full prices. The full small-simulator unit suite passed 229 tests. The large-simulator unit run has one unrelated, time-sensitive collection-history assertion (`portfolioHistoryUsesAddedItemMarketHistory`), and the large dense UI readiness assertion timed out before its completed screen; the resulting screenshot still contains all full-price chips. Physical-device confirmation remains pending.

## Onboarding startup and preview cleanup — build 176 source — 2026-09-10

Onboarding now starts on the demo screen, so Get Started is available as soon as the onboarding surface is shown. The old roughly one-second branded step and its delayed transition were removed; the launch logo remains the branded handoff. The CTA advances to the first detail screen immediately. Settings no longer contains the temporary hard-paywall onboarding preview, its isolated sheet, or its run mode; the debug-only Settings fixture is now named `-showSettingsRootDemo`.

Production onboarding, referral, account, paywall, subscription, and scan behavior are unchanged. Focused onboarding/Settings checks pass on both simulator sizes. The 229-test unit suite passes on both sizes. The full UI run still has two existing collection-navigation failures on each size because the fixture presents the pre-existing “Could not remove item” alert; this is separate from onboarding. The signed 1.0.8 (176) archive passed validation and was uploaded to App Store Connect; delivery `5ee44d02-2242-440f-9e4d-6e89ad84f49f` is processing for TestFlight. Physical-device verification remains pending.

## Smooth charts and first-launch guidance — 2026-09-10

Collection and item charts keep their stable prepared samples and now use bounded monotone Hermite sampling so the line reads as a smooth live-app curve without inventing prices or overshooting real BrickLink observations. The existing 240 ms transition, actual date spacing, touch inspection, timeframe behavior, and Reduce Motion path remain intact.

First-launch Collection and Scan guidance now presents a clearer Quick start / scan-mode card with concise action copy, numbered icon tiles, a large dismiss target, and reduced-motion-safe presentation. Existing localized strings are reused across all 13 languages; the active multi-step onboarding flow is unchanged.

Verification: the 229-test native unit suite passes on both simulator sizes, the focused chart suite passes 11 tests, localization passes with 807 app strings plus four Info.plist strings, and the Release archive succeeds. The full UI run retains two existing collection-navigation fixture failures on each size. The final Collection tip card was inspected on the small simulator. Build 1.0.8 (176) was uploaded to App Store Connect and is processing for TestFlight; physical iPhone confirmation remains pending.

## TestFlight build 175 — 2026-09-10

Build 1.0.8 (175) contains the general seller-country market filters and the 75192 Used-history recovery. The Release archive `/tmp/BrickVal175.xcarchive` is signed with the BrickVal App Store profile and passes strict code-signature validation. The native unit suite reports 230 tests with zero failures on both the BrickVal Small iPhone and BrickVal iPhone 17 Pro simulators; backend tests, type checking, and the 13-language audit also pass. Xcode Organizer completed the upload and shows `Uploaded to Apple`; Apple processing is asynchronous. The production backend is Vercel deployment `dpl_5gjKSf8pA9CrnHoioMJEQsTchzTG`, and the live history route returns seller-country metadata while rejecting expired sessions. Physical-device verification and Sentry symbol ingestion remain pending.

## Seller-country market filters — shipped in build 175

Market history now preserves BrickLink seller-country codes and exposes a globe menu with All regions plus every country present in the saved sales. This is intentionally general; the earlier US option was only an example. Collection and each item detail screen remember their own selection. The selected country filters dated charts, snapshots, coverage, and chart-derived change while current prices and ownership valuation remain unchanged. Missing-country rows are included only in All regions. The native cache metadata version is `3`, so existing local rows refresh once to obtain country metadata. Backend and native tests pass; the implementation is included in build 175 and physical-device verification remains pending.

## Collection Used-history recovery — after build 174

The affected 75192 screen showed the current Used sold average but no Used graph. Direct BrickLink evidence returned 27 Used rows; the live `collection-history:v1:set:75192:none` cache held 26 valid Used rows, including 17 in 3M. Its New 3M counts (10 sales, 19 units) exactly matched the screenshot, proving the endpoint payload reached the app. The reproducible native defect was freshness handling: a prior empty history plus a recent fetch timestamp suppressed recovery for 24 hours even when the pricing snapshot said completed sales existed.

`CollectionStore` now considers that state incomplete and refreshes it on Collection/detail opening. Complete cached histories keep their existing 24-hour behavior. The exact Used 75192 save/reopen path and the stale-empty recovery both have regressions; the complete small-simulator unit suite passes 224 tests across 36 suites, the collection-history backend tests pass, and all 13 locales pass. No backend, database, pricing, or allowance change was needed. The fix is included in build 175; confirmation on the affected device remains pending.

## TestFlight build 174 — 2026-09-10

The native Release archive is version 1.0.8 build 174, signed with the BrickVal App Store profile and passing strict code-signature validation. The full small-iPhone suite passed after making the collection-history fixture use a stable test clock; localization passed with 802 strings plus four Info.plist strings. App Store Connect accepted the IPA upload with delivery ID `3a379c51-c08e-4fbd-9d65-918f4bc94a4b`; package processing is asynchronous. Physical-device verification remains pending.

## Collection item market snapshot — 2026-09-09

Item detail now keeps the rainbow outlined `Average sold price` badge with its tick icon and removes only the standalone grey `Average sold price` title plus the grey `Estimated market history` heading. The completed-sales explanation, market-change percentage, current valuation, graph, and timeframe controls remain.

The new Market snapshot panel presents New and Used completed-sale statistics for the selected 1M, 3M, or 6M window: times sold, total quantity, minimum, arithmetic average, quantity-weighted average, and maximum. It reads saved BrickLink sale rows, filters invalid/future/out-of-window rows, formats values in the active currency, and shows an explicit empty state. Snapshot preparation shares the chart calculation, so timeframe changes make zero history requests and Reduce Motion updates immediately. The rainbow badge accessibility label and animation are unchanged.

Verification: focused UI coverage confirms the badge remains and both grey labels are gone, with 3M snapshot values available after a local timeframe switch. The full native suite passed 240 tests on the small simulator and 240 on the large simulator; the 13-language audit passed with 802 strings plus four Info.plist strings; Release compilation passed. This change is committed on `codex/swift-repo-structure`; physical-device verification and the separate TestFlight upload remain pending.

## Collection condition quote recovery — 2026-09-09 (after build 173)

Reproduced 75192-1: save a New holding from a result containing New $682.58 and Used $520.82, restart, then select Used. The old detail conversion returned nil: only the owned condition quote was persisted, and the detail screen required an owned slot. The fix persists the complete pricing snapshot, displays the selected condition independently of ownership, and recovers absent snapshots for legacy items through the authenticated lookup on detail opening. This lookup uses the existing provider-request rate limit; it does not grant or spend referral credits. Failed recovery surfaces the existing alert and retains saved data; reopening retries. Both conditions' dated sales now persist, with alternate detail windows prepared off-thread and excluded from portfolio ownership totals. No invented history or duplicate holdings.

Regression command: `xcodebuild -project apps/ios-swift/BrickVal.xcodeproj -scheme BrickVal -destination 'platform=iOS Simulator,id=D72A48E4-D384-47D8-8A5E-E9EE9C0B0668' -only-testing:BrickValTests/CollectionStoreTests test`. Red log `/tmp/falcon-red2.log` records two nil-versus-520.82 failures. Green `/tmp/falcon-green2.log` passes 220 tests across 36 suites, including legacy recovery/offline reuse and alternate-history persistence. These are controlled fixtures matching the screenshot amounts, not a live provider quote. Physical-device verification and a new TestFlight release remain pending. The prevention gap was missing cross-condition save/reopen coverage; the regression now exercises persistence plus the actual detail condition conversion.

## Purchase attempt diagnostics — build 171

Purchase and restore now emit correlated start/finish events to existing PostHog analytics and Sentry breadcrumbs; failures include matching attempt/customer-hash tags and context. The customer field is a SHA-256 RevenueCat ID, captured before the operation; no raw identity or payment/receipt payload is added. Apple permission, cached storefront, OS, build, product and monotonic elapsed time accompany separate purchased/cancelled/pending/failed/restored outcomes. Existing SDK behavior and product configuration are unchanged. Full small/large native verification passes 222 tests / 448 runs, including seven new controller/diagnostic tests, plus the 13-language audit. Original customer recovery and physical Apple restriction testing remain blocked. Release evidence and correlation instructions: `docs/audits/2026-09-09-purchase-attempts.md`.

Release complete: Apple processed **1.0.8 (171)** (`cc796f1e-f5ff-4ec3-8c47-b12b157dc738`); both existing internal groups have access and testing notes are saved. Sentry visibly lists the matching BrickVal debug UUID `c77f9720-642f-3f18-b34b-1ab037d34678`, plus framework symbols. Product source `bfabdf7`. Graph UI checks exposed a fresh-install tips panel covering the controls. The tests now force first-launch tips and dismiss “Got it” before asserting graph interaction; local red/green tests and final GitHub run `34310113931` confirm the correction. All purchase/unit/backend/database checks pass. The overall CI run still failed a pre-existing bulk-correction test waiting for its summary, also seen before this task in run `34197294396`; its cause remains unverified. Shipped product code is unchanged by the graph test correction. See the report for evidence and follow-up.

## Responsive charts and image loading — build 172

Build 172 is archived as version 1.0.8 (172) from the normal Release configuration. History preparation now waits off the main actor, chart timeframe selection reuses prepared windows, and public product images use shared memory/disk caching with background downsampling. The production Sentry hang report for build 171 points to the exact synchronous date-parsing path removed here. Local focused small/large interaction checks pass; physical-device confirmation remains required. Sentry has all three build 172 debug files. Xcode Organizer uploaded build 172 successfully; App Store Connect processed it as Ready to Submit (build ID `f69f63a0-77e2-48e5-9629-7b86b423620e`) and attached both internal groups. Testing notes are saved.

## Real market-history restoration — build 170

Collection now requests real dated sales automatically, including for existing items with empty history. `/api/mobile/collection-history` is deployed and promoted at `dpl_F4aceFoU4FMhHuMd9okhhdw8g3qV`. Live checks returned 20 New/2 Used sales for Joker 70919 and 22 New/0 Used for Tintin 21367, without per-item errors; invalid bearer authentication returns 401. History uses an independent request budget, not scan or referral credits.

Native `marketSales` persists separately from recorded scan prices. Daily weighted averages use real date spacing and current quantities; fixed-subset coverage and a common known start avoid invented past prices. Current valuation and historical return are separate. The 1M/3M/6M controls retain Pro gates; empty/single-point history uses a compact status. Apple's built-in chart selection preserves touch inspection and vertical scrolling.

Release complete: Apple processed 1.0.8 (170), build ID `21a1b47e-4cda-4faf-9634-1b7bbf60625a`; both Team (Expo) and v1 internal groups have access and testing notes are saved. Signed archive `/tmp/BrickVal170Final.xcarchive`, successful upload log `/tmp/brickval170-upload-api.log`. Local full suite passed 215 tests / 434 runs on small and large simulators; strengthened visible-detail checks also passed on both sizes. GitHub run `34197294396` has passed backend and isolated database setup and is still running native verification at handoff. Physical-device confirmation remains pending. Full evidence: `docs/audits/2026-09-08-real-market-history.md`.

## Historical collection chart fix — build 169 (superseded)

The build 168 audit fix hid every chart without two dated observations, while normal lookup responses often contain no historical series. Build 169 restores a clearly labelled single saved-value reference chart in Collection and item detail, keeps unavailable prices unavailable, and preserves recorded prices across rescans/restart (including Used slots). A missing series no longer blanks a fully priced portfolio. Historical movement is shown only from dated observations; historical data is not backfilled or invented.

Verification: `/tmp/BrickValChartRed.xcresult` reproduced missing chart data; `/tmp/BrickValChartFinal.xcresult` passes 198 native unit tests (200 runs). Localization passes 788 strings plus four permission strings across 13 locales. Old Robin fixture without history was inspected on the small simulator in Collection and item detail (`/tmp/brickval-chart-small-fixed.png`, `/tmp/brickval-chart-detail-fixed.png`).

Release: source `defcd86`, signed archive `/tmp/BrickVal169.xcarchive`, upload log `/tmp/brickval169-upload.log` reports success. Apple processing is complete; 1.0.8 (169), build ID `7fc0b0f6-f10b-4657-861d-b5247a05cb90`, is available to internal groups Team (Expo) and v1. Testing notes were saved. GitHub run `34190868867` passed backend, isolated database and native simulator verification.

## Live reliability rollout — 2026-09-08

The production database repair and signed Clerk deletion integration are live. Backend deployment `dpl_FWhpwtHFCcRj7doPKRgYb1dJz3qi` was promoted after authentication/signature checks. Thirteen verified RevenueCat provider records were seeded while preserving all 15 existing Pro flags. Build 168 includes restart-safe local account-deletion cleanup. Version 1.0.8 (168) is processed and available to both existing internal TestFlight groups. GitHub run 34185416653 passed backend, database and native checks; local native verification passed 206 tests across two simulator sizes (416 runs). Physical iPhone referral, purchase, camera and deletion journeys remain unverified. See the September 8 remediation report for evidence and remaining checks. This section supersedes earlier pending-production notes below.


## Reliability fixes — 2026-09-08

See [remediation status](../../../../docs/audits/2026-09-08-reliability-remediation.md). Collection recovery, real price/history contracts, pending referrals, recipient messaging and accessible bulk layout have local regression coverage. The final Xcode result reports 206 tests across small and large iPhones (416 runs) with zero failures. Largest-text small-screen action reachability was visually inspected. Production configuration and signed Clerk delivery are verified; real-device deletion, purchases and referrals remain pending. See the live rollout status above for release progress.


## Reliability audit — 2026-09-05

Build 167 was uploaded, but **reliability is not signed off**. The [whole-app report](../../../../docs/audits/2026-09-05-whole-app.md) records 15 prioritized findings and an ordered remedy backlog. Production schema is missing fields/RPCs expected by referral, introductory-credit, and notification code. Local isolated tests also reproduce lost simultaneous referral rewards, scan authorization bypasses, subscription state errors, incorrect market values/history, and destructive collection recovery. Earlier statements that new users cannot claim legacy credit describe intent; the audit reproduces a server validation gap.

Verification: 186 Swift tests, 2 XCTest photo-import tests, and 11 UI tests passed on each small and large simulator; 68 backend tests, type-checking, and 13-language checks passed. Bulk contrast and largest Dynamic Type failed visual review. Real TestFlight referral, account switching/deletion, and Apple purchase/restore journeys remain blocked by unavailable devices/test identities. No product fixes, production migrations, or new release were performed during the audit.

Last verified: 2026-09-05

Latest release status (2026-09-05): native build `1.0.7 (167)` was archived, signed, and uploaded to App Store Connect after the collection branding and compact bulk pricing changes; App Store Connect reports the delivery and import as valid and the build is present for TestFlight processing. Build `1.0.7 (165)` contains the production currency-route deployment fix and explicit ISO-code display on every converted or fallback value; it was signed, uploaded, processed, and is assigned to the existing `TE Team (Expo)` and `V1 v1` internal groups for testing. Previous build `1.0.6 (162)` remains Ready for Distribution. Purchase incident status (2026-09-02): the first live physical-device yearly purchase attempt produced RevenueCat code `3` with `StoreKit.Product.PurchaseError` code `2`, which is Apple's account/device purchase-not-allowed result. The app's product IDs and RevenueCat/Superwall configuration remain unchanged; verify the affected Apple account/device settings and a second unrestricted account before changing purchase configuration.

This is the working context for the canonical BrickVal mobile app. It is intentionally specific to the native SwiftUI app. Repository-wide rules remain in [`AGENTS.md`](../../../../AGENTS.md).

## Active App

- Native app: `apps/ios-swift/`
- Branch for current native work: `codex/swift-repo-structure`
- Bundle identifier: `com.brickval.app`
- Minimum iOS version: 17.0
- Swift version: 6.0 with strict concurrency enabled
- Current marketing version: `1.0.7`
- Source/UI baseline: native SwiftUI build `46` (`1f58cec`).
- Current source release build number: `167`. Build `100` was uploaded from the wrong Expo project and cannot be deleted through the available App Store Connect API, so later native builds must continue from that App Store sequence. Build `151` re-exported the seed-29 YOLOv8 weights with Core ML NMS enabled and restored Vision object detections. Build `152` briefly removed the bulk manifest caps; the current source-aware contract is restored at 60 camera regions and 60 photo-library regions across the native and hosted request boundaries. Build `153` includes the staged bulk scan and value-transfer reveal. Build `154` contains the referral onboarding and locked bulk preview implementation and was uploaded to App Store Connect on 2026-08-28; version `1.0.6` is processing for TestFlight. Build `155` enables the locked preview by default for new soft users and was archived locally on 2026-08-28; it has not been uploaded. Build `156` adds a temporary Settings entry for previewing the hard-paywall onboarding flow, was uploaded to App Store Connect on 2026-08-28, and is processing for TestFlight. Build `157` limits native Sentry automatic HTTP-failure capture to the configured BrickVal API host; it was Release-compiled locally and was not uploaded. Build `158` fixes the temporary hard-paywall onboarding preview button by routing Settings sheets through one presentation state, adds UI regression coverage, and was uploaded to App Store Connect on 2026-08-28; it is processing for TestFlight. Build `159` isolates the Settings hard-paywall preview from production onboarding state, broadens locked bulk preview eligibility to every app-accessible non-Pro user with no usable introductory or referral credit, adds the frozen-photo fallback for server bulk-limit responses, passed the full native suite, was signed, and was uploaded to App Store Connect on 2026-08-28; package processing is in progress. Build `160` keeps each resolved bulk figure's USD price callout anchored to its detected region after the reveal completes, passed the full native suite with 153 tests and 155 runs, was signed, and was uploaded to App Store Connect on 2026-09-01; package processing is in progress. Build `161` replaces the green scan-symbol tile in the bulk-scan header with the BrickValue app mark and changes the visible wordmark to `BrickValue`, passed the full native suite with 153 tests and 155 runs, was signed, and was uploaded to App Store Connect on 2026-09-01; App Store Connect reports it Complete and TestFlight marks it Ready to Submit. The current source also standardizes bulk photo geometry: photo-library detection combines source-aspect and padded-square local passes, maps square detections back to the upright photo, and applies the 60-region cap after merging; bulk presentation uses one aspect-fit rectangle and recognition/recovery crops are padded 1:1 JPEGs. Build `162` includes these geometry changes and the Pro purchase-failure normalization, passed the complete native suite, was signed, uploaded to App Store Connect on 2026-09-01, and is Ready to Submit in TestFlight. Build `163` contains the 13-language localization and in-app language picker, passed the native test suite and localization audits, was signed, archived as version `1.0.7`, and was uploaded to App Store Connect on 2026-09-04; package processing is in progress. Build `164` adds the 24-currency display setting, USD-based daily rate endpoint/cache, converted price surfaces, localized stale/unavailable fallback copy, and currency tests; it was uploaded to App Store Connect and remains in processing. Build `165` adds explicit ISO-code labels to every market-value surface and the unavailable-rate USD indicator; build `167` adds the collection detail branding header and compact bulk pricing treatment and is uploaded for TestFlight processing.
- Build `165` adds explicit ISO-code labels to every market-value surface and the unavailable-rate USD indicator; the linked production endpoint is live, and App Store Connect reports the build as processed and available in both existing internal testing groups.
- The Pro purchase path now initializes RevenueCat before Superwall, routes both `com.brickval.app.pro.yearly` and `com.brickval.app.pro.monthly` through an injectable RevenueCat client, and normalizes StoreKit/RevenueCat failures into retryable user-facing messages. Cancellation and pending purchases remain non-alerting. Release Sentry purchase diagnostics are limited to product ID, placement, app build, RevenueCat code, and StoreKit domain/code; no Apple ID, receipt, token, email, or raw SDK message is recorded. The source fix is included in signed and uploaded build `1.0.7 (163)`. On 2026-09-01, App Store Connect, RevenueCat, and Superwall were verified: both Apple subscriptions are Approved and available in all regions, the Paid Apps Agreement, tax forms, and bank account are Active, RevenueCat's `pro` entitlement maps to both products, and Superwall's active purchase campaign uses the same product IDs. Physical-device purchase verification remains pending.
- Referral rewards are implemented as a signed-in, server-ledger feature: three distinct invited accounts must each claim a code and complete onboarding before the referrer receives three bulk-scan credits. Credits are consumed atomically at the bulk-scan gate and never change Pro entitlement. Invite links use `https://brickvalue.live/r/<code>` Universal Links with an App Store fallback; referral codes, claims, onboarding qualifications, rewards, and credit consumption are stored in Supabase RPC-backed tables. Account and installation uniqueness use a server-side hash of a Keychain-backed installation UUID. Existing anonymous installations sync one unused local introductory credit to a signed-in account once, bound to that installation hash; new soft users cannot use that path.
- Onboarding screen 5 requests the native StoreKit review prompt once when the screen appears and keeps a visible `Leave a review` action available; iOS may suppress the system prompt according to its own review limits.
- The Invite friends screen keeps the referral progress bar, invite code, share flow, and code-claim flow while using a dark BrickVal hero, clearer reward hierarchy, copy-code action, larger native controls, and explicit status messaging.
- The build `115` bulk backend was deployed to production on 2026-08-12 and verified against photographed 0-, 1-, 2-, and 3-figure cases. Failed scans pause live detection so their error message remains visible until the user retries. Build `135` was archived and uploaded to App Store Connect on 2026-08-18 and is processing for TestFlight.
- Build `137` was archived and verified on 2026-08-19 after the rapid valuation sweep changes and uploaded to App Store Connect. Build `139` was archived and uploaded on 2026-08-20; App Store Connect accepted it and it is processing for TestFlight.
- Build `141` was archived, signed, and uploaded on 2026-08-21 after the immersive bulk reveal UI and regression suite passed. App Store Connect accepted the package and it is processing for TestFlight.
- Build `142` was archived, signed, and uploaded on 2026-08-22 after the direct paywall and update-gate changes passed the release checks. App Store Connect accepted the package and it is processing for TestFlight.
- Build `143` was archived, signed, and uploaded on 2026-08-22 after the photo-library bulk import regression fix and full iOS suite passed. App Store Connect accepted the package and it is processing for TestFlight.
- Build `144` was archived, signed, and uploaded on 2026-08-22 after the upgrade-routing and duplicate bulk-status fixes. App Store Connect accepted the package and it is processing for TestFlight.
- Build `145` was archived, signed, and uploaded on 2026-08-24 after the small-iPhone suite passed with 126 unit tests and 2 UI tests. App Store Connect accepted the package and it is processing for TestFlight.
- Build `146` was archived, signed, and uploaded on 2026-08-24 after the simplified bulk reveal regression suite passed. App Store Connect accepted the package and it is processing for TestFlight.
- Build `148` was archived, signed, and uploaded on 2026-08-26 after 129 unit tests and 3 UI tests passed. App Store Connect accepted the package and it is processing for TestFlight.
- Build `149` was archived, signed, and uploaded on 2026-08-26 after the native suite passed. App Store Connect accepted the package and it is processing for TestFlight.
- Build `151` was archived, signed, and uploaded on 2026-08-26 after the model-contract regression, dense-photo Vision harness, and native suite passed. App Store Connect accepted the package and it is processing for TestFlight.
- Camera capture is available only while the session is searching or holding. Camera preparation failures keep the shutter disabled, offer a real retry, and remain user-facing instead of being reported as handled API errors.
- XcodeGen source of truth: `project.yml`
- Profile customization is account-gated: signed-out users keep the Classic default icon in profile surfaces, while signed-in users can choose an icon and background from Manage Account. The signed-out Manage Account screen is a branded Clerk auth surface using the local BrickValue logo, with no profile/avatar prompt.
- Committed Xcode project: `BrickVal.xcodeproj`

The former Expo app is archived at `apps/expo-previous/`. Treat it as migration reference only. Do not add new mobile feature work there unless the task explicitly requests Expo.

The hosted Next.js app under `src/` remains the backend and web fallback. The native app calls the hosted API at `https://brickvalue.live` through the Swift networking layer. The bulk-scan contract accepts up to 60 regions from either camera or photo-library scans at `/api/minifig/bulk-scan`; the source-aware route was deployed on 2026-08-18 after the old production route rejected 11-region photo requests.

## Source Of Truth

Use these files in this order when working on the native app:

1. The current user request and approved implementation plan.
2. Repository rules in [`AGENTS.md`](../../../../AGENTS.md).
3. [`docs/design/APPLE_HIG_CODEX.md`](../design/APPLE_HIG_CODEX.md) for every iOS design, implementation, and review task.
4. [`.impeccable.md`](../../.impeccable.md) for BrickVal's users, brand personality, and aesthetic direction.
5. This file for native app structure, workflows, and decisions.
6. [`design-qa.md`](../../design-qa.md) for visual QA references and simulator expectations.
7. Expo files only when investigating migration behavior or legacy data.

Keep product-language definitions separate from implementation details. The archived Expo [`CONTEXT.md`](../../../expo-previous/CONTEXT.md) is not the authority for native UI or architecture.

## App Structure

```text
apps/ios-swift/
├── BrickVal/
│   ├── App/          # App shell, tabs, routing, SDK/environment setup
│   ├── Core/         # Camera, models, networking, persistence, design system
│   ├── Features/     # Scan, Collection, Onboarding, Settings
│   └── Resources/    # Assets, Info.plist, entitlements, launch screen
├── BrickValTests/    # Swift Testing unit tests
├── project.yml       # XcodeGen source of truth
├── BrickVal.xcodeproj/
├── README.md
└── design-qa.md
```

Important scan files:

- `BrickVal/Features/Scan/ScannerView.swift`: camera screen, scan mode, sheet routing.
- `BrickVal/Features/Scan/ScanStore.swift`: camera lifecycle, capture, identification, lookup, and scan state.
- `BrickVal/Features/Scan/BulkScanResultsView.swift`: frozen-photo real/locked-preview result presentation, correction, condition, totals, and Add.
- `BrickVal/Features/Scan/ScannerSheet.swift`: sheet payloads and detection-to-result association.
- `BrickVal/Core/Networking/BrickValAPIClient.swift`: hosted API client.
- `BrickVal/Core/Persistence/CollectionStore.swift`: local collection persistence and atomic bulk add.
- `BrickVal/Core/DesignSystem/BrickValStyle.swift`: shared visual tokens.
- `BrickVal/Core/Monetization/`: cached policy, usage snapshots, feature names, and placement names.
- `BrickVal/Core/DesignSystem/ProBadge.swift`: shared text-only `PRO` and `PRO ACTIVE` mark.

## Scan Flow

The native single-minifigure scan flow is:

1. `MinifigureDetector.mlmodel` runs locally against the latest camera pixel buffer at no more than six frames per second.
2. Automatic capture requires one fully visible detection across three stable observations. The manual shutter remains available.
3. The exact triggering frame freezes on screen. A focused JPEG with surrounding context is sent once to `/api/minifig/scan`.
4. Brickognize identifies the figure; Core ML only supplies capture geometry.
5. High-confidence results open directly. Low-confidence results present up to three unique alternatives and load their product cards in one minifigure bulk lookup.

The bundled model is `coreml-v3-500`, trained with Create ML. Its source-data attribution and checksum are recorded in [`docs/third-party-notices.md`](../third-party-notices.md).

The native bulk scan flow is:

1. The bundled Core ML model provides live framing boxes at up to three frames per second. A short-lived local tracker retains boxes through detector flicker, so the capture manifest does not lose a visible figure because of one empty frame. Live camera bulk capture remains manual and supports up to 60 front-facing, separated figures.
2. A camera capture sends fresh local boxes as normalized regions with a resized JPEG. A photo-library import first runs the source-aspect model over overlapping 3x3, 4x4, and 5x5 tiles plus a full-image pass, then repeats the bounded pass on a padded 1:1 detector canvas. Square-pass boxes are mapped back to the upright source photo, padding-only proposals are removed, both passes are merged with the existing overlap threshold, sorted spatially, and capped at 60 regions. Photo imports show `Finding minifigures` before recognition.
3. New native clients call `/api/minifig/bulk-scan/start`, which validates the 60-region manifest, optionally merges Google Vision object-localization proposals when the server flag is enabled, and returns a signed ten-minute session. The client then creates one isolated crop per physical region and calls `/api/minifig/bulk-scan/identify-region` with at most four requests in flight. Weak or unresolved crops receive one wider-context retry. Brickognize therefore sees one figure per image rather than a crop containing several neighboring figures. The server prices up to three unique candidates per region and preserves spatial duplicates by region ID. If an app-accessible non-Pro user has no usable introductory or referral bulk credit, the client stops after local detection and cannot create this session; the same frozen-photo preview is used when a stale local allowance reaches a server bulk-limit response.
4. The server returns confirmed results, candidate alternatives, unresolved regions, usage, and a short-lived recovery token. The normal bulk path automatically uses the highest-scoring priced candidate for every region, even when the provider marks it for review; it does not interrupt the user with candidate cards. Candidate review remains only in user-initiated contextual correction. It consumes the introductory bulk allowance only after the first priced region succeeds; referral credits are the fallback after that allowance is exhausted. The compatibility `/api/minifig/bulk-scan` route remains for older builds and uses the same per-region service when a region manifest is present. If an imported photo request fails unexpectedly, the native scanner keeps the frozen photo and regions in place and shows `Try again`; backend and native Sentry events exclude images, request bodies, tokens, and collection data.
5. For a newly enrolled soft user with no introductory or referral credit, the captured image stays local. The on-device detector and scan animation show the real detected count and frames, while identities, prices, cards, and totals remain locked placeholders. No identification, pricing, or scan-consumption request is started, and the user must rescan after subscribing or qualifying.
6. The captured image is frozen over the live camera while real identification runs, with a visible progressive reveal so the user knows the scan is active.
6. Missing, unresolved, non-minifigure, and unpriced results are excluded.
7. The result sheet opens with every priced item selected as Used by default.
8. Selection and New/Used changes update the total immediately.
9. Add saves all selected items through one atomic collection operation. A failed save must not leave a partial collection.
10. Successful Add closes the presentation, resets the scanner, and shows confirmation. Close returns to the live scanner.
11. Tapping any detection frame or result card opens contextual correction with up to three cached candidates. The current match appears first; choosing a replacement updates the frame, card, price, total, selection, and top-find immediately. `None match` leaves the detection visible but unidentified.
12. An unidentified region with no cached candidates may retry once using its original detection box. No free-tap box or nearby detection position is used. Backend recovery compatibility remains for older clients, but the current native UI has no multi-figure missed-selection mode.
13. Referral onboarding applies or skips an optional code after account setup. Completion is acknowledged by `complete_onboarding`; failed acknowledgements persist locally and retry after sign-in or app activation.
14. Hard-cohort users choose Subscribe or Invite 3 friends before entering the app. Every app-accessible non-Pro user with no usable introductory or referral bulk credit can repeat local locked previews without consuming credits; unlocking through purchase or three qualified referrals dismisses the preview and asks for a fresh scan. Pro users and users with a remaining credit take the real scan path.

Older installed builds retain the legacy flow:

1. The user selects Bulk mode and captures one image.
2. The captured image is frozen over the live camera while identification runs, with a visible progress overlay so the user knows the scan is active.
3. The app sends the image to the hosted identification endpoint.
4. Minifigure detections are looked up in `/api/bulk-lookup`.
5. Missing, unresolved, non-minifigure, and unpriced results are excluded.
6. `BulkScanResultItem.make` associates each priced lookup with its detection box.
7. Overlapping detections for the same identifier are treated as one physical item. The highest-confidence detection is kept. Spatially separate copies remain separate.
8. The result sheet opens with every priced item selected as Used by default.
9. Selection and New/Used changes update the total immediately.
10. Add saves all selected items through one atomic collection operation. A failed save must not leave a partial collection.

Bulk result UI requirements:

- Use standard SwiftUI iOS 17 presentation APIs. Do not add Liquid Glass.
- Keep the header, frozen photo, correction affordance, and Add action reachable on a small iPhone without vertical scrolling.
- Bulk result photos use the shared aspect-fit rectangle and black letterboxing so the complete source photo remains visible. Transform detection boxes and price callouts using that exact fitted rectangle.
- Product thumbnails should normalize protocol-relative BrickLink URLs and use an identifier-based fallback when the returned image is missing or unavailable.
- Keep accessibility labels and values for selection, condition, price, and primary actions.

Bulk accuracy decisions and the private evaluation workflow are recorded in [`docs/decisions/0005-bulk-scan-evaluation-and-auto-best-match.md`](../decisions/0005-bulk-scan-evaluation-and-auto-best-match.md). The current product behavior is intentionally recall-first: no normal bulk candidate-review interruption, unresolved regions remain recoverable, and detector/provider changes must pass the documented holdout gates before rollout.

## API And Data Rules

- External service credentials stay server-side. The native app uses hosted route handlers and does not contain provider secrets.
- The primary native endpoints are identification, lookup, bulk lookup, part colors, and minifigure feedback. Confirm exact paths in `BrickValAPIClient.swift` before changing contracts.
- The backend may return BrickLink image URLs beginning with `//`. Normalize these to `https://` before creating a Swift `URL`.
- Build 102 performs single-scan box detection on-device and does not call `/api/minifig/detect`. Keep the hosted route available for older installed builds until they are no longer supported.
- Market data and collection records stay canonical USD. The current product requirement adds a Profile → Currency override for 24 major currencies; System default follows the device region independently from language. Converted values use the cached USD-based daily rate, disclose the rate date on detail/share surfaces, retain stale rates for up to seven days, and fall back to USD with a localized notice when conversion is unavailable. StoreKit, RevenueCat, and Superwall subscription prices remain Apple storefront values.
- Do not change backend endpoints or paid-service behavior for a native-only UI fix without an explicit request.
- The current policy enables three successful single-minifigure scans per UTC day, repeat-bulk, 10-unique-item collection, and appearance gates. The 3M/6M history gate remains implemented but disabled by server policy.
- Anonymous scan usage is local to the device. Signed-in usage is enforced by atomic `user_feature_usage` records across devices. New soft users have a zero bulk limit; existing users are marked with a server-persisted introductory-credit grandfather flag.
- Manual number lookups, failed matches, network failures, cancellations, and retries do not consume scan usage.
- Bulk request `scanSource` defaults to `camera` for older clients. The server caps all bulk requests at 60 regions; imported photo detection never silently falls back to an empty region list.

## Localization

- The native app ships Apple string catalogs for English (`en`), Spanish (`es`), French (`fr`), German (`de`), Italian (`it`), Brazilian Portuguese (`pt-BR`), Dutch (`nl`), Japanese (`ja`), Korean (`ko`), Simplified Chinese (`zh-Hans`), Traditional Chinese (`zh-Hant`), Arabic (`ar`), and Hindi (`hi`).
- English is the source and fallback language. System default chooses the best matching supported device language; unsupported languages fall back to English. Profile → Language provides an in-app picker for System default or any supported language, and the choice persists on the device.
- All user-visible screen, onboarding, scan, collection, settings, validation, error, accessibility, notification, and share-card copy must use the catalogs. API identifiers, analytics events, logs, set numbers, and upstream LEGO names remain unchanged.
- Market prices are customer-facing averages, not guaranteed sale prices. Label completed-sale averages as “Average sold price”; label active-listing fallbacks as “Average asking price” and explain the distinction during onboarding, scan processing, results, collection detail, bulk results, share cards, and VoiceOver.
- Strings produced outside SwiftUI views use `BrickValLocalization.localized(...)` so the in-app language override applies immediately to alerts, model state, accessibility values, and notifications.
- Market values stay canonical in USD; displayed currency, dates, percentages, and quantities use the active locale. POSIX formatting is reserved for machine-readable dates and identifiers. Arabic layouts must mirror naturally and avoid manual left/right assumptions.
- Currency display supports the 24 major ISO codes in Profile → Currency plus System default. The override is persisted independently from language; rates come from `/api/mobile/exchange-rates`, refresh daily, remain usable for up to seven days when stale, and fall back to USD with localized copy if no complete table is available. StoreKit, RevenueCat, and Superwall prices are never converted.
- Superwall receives the same effective app locale as the native UI, so its localized paywall follows the in-app language choice. Keep the 13 corresponding paywall locales and StoreKit metadata synchronized in the dashboard.
- Clerk-owned controls may remain English in Dutch and Traditional Chinese. BrickValue-owned account and settings copy remains translated. Purchase, permission, deletion, privacy, and other sensitive copy requires native-language review before release.
- Run `npm run test:localization` from the repository root to verify locale coverage, non-empty catalog values, placeholder parity, required plural forms, and localized permission keys before every native release.

## Build And Test

Run commands from `apps/ios-swift/`.

After changing `project.yml`, regenerate the project:

```bash
xcodegen generate
```

Run all Swift tests on a simulator:

```bash
xcodebuild test \
  -project BrickVal.xcodeproj \
  -scheme BrickVal \
  -destination 'platform=iOS Simulator,name=BrickVal Small iPhone'
```

Native Clerk sign-in requires `Configuration/Secrets.xcconfig`, which is ignored by git and included automatically by `Configuration/Shared.xcconfig`. Keep the publishable key in that local file; never commit it. Before a Release archive, verify that `xcodebuild -showBuildSettings` reports a non-empty `CLERK_PUBLISHABLE_KEY`. If it is empty, the Account screen intentionally shows the configuration-missing state and sign-in cannot open.

Native upgrades also require `REVENUECAT_API_KEY` and `SUPERWALL_API_KEY` in the ignored `Configuration/Secrets.xcconfig`. The BrickVal target's Release pre-build check must remain enabled so an archive cannot silently ship without either purchase-service key.

Paid access is authoritative in RevenueCat. The backend caches `users.is_pro`, but a denied scan rechecks the authenticated Clerk/RevenueCat identity and repairs the cache before returning a paywall response. Native entitlement sync only promotes local access when the server verifies Pro; an unavailable verification must not revoke a locally known Pro user or discard a captured image.

For visual QA, also use the `BrickVal iPhone 17 Pro` simulator when available. Always check the small iPhone before release, especially for sheets, long names, Dynamic Type, and controls near the bottom edge.

The current native verification run on the BrickVal Small iPhone passed 174 tests (176 runs including four dynamic-parameter runs) with zero failures. The wide-photo processing fixture also passed on the small iPhone after its fresh-simulator route was corrected.

The full 100-test Swift suite passed on the small iPhone simulator on 2026-08-15, including bulk recovery state/layout contracts, direct-tap crop planning, collection capacity, scan usage, access-cohort assignment, cached entitlement handling, stale-policy migration, offer-code policy/coordinator behavior, and captured-image layout regressions. Free and Pro gating states were previously checked on the small iPhone and iPhone 17 Pro simulators.

## Release Workflow

- `project.yml` owns version and build settings; do not edit generated project settings as the lasting fix.
- Increment `CURRENT_PROJECT_VERSION` for a new build. Keep `MARKETING_VERSION` unchanged unless the release version changes.
- Treat the native SwiftUI source/UI baseline and App Store upload number as separate: the current interface is based on build 46, while build 165 is the next native upload because Apple build numbers cannot return to 46 after builds 100 and 101.
- Build and test before committing.
- Commit focused changes with a message that states the behavioral fix.
- Push verified native changes to `codex/swift-repo-structure` when useful and relevant.
- TestFlight upload or App Store submission requires an explicit user request. A normal code task does not authorize submission.

## Known Boundaries

- Collection data is local-device only for the MVP; backend collection sync is future work.
- The Expo app is not the current mobile implementation.
- The hosted backend and its external provider integrations are separate ownership boundaries.
- Native paywall and purchase flows require on-device verification when changed; do not assume a successful compile proves purchase completion.
- Referral rewards require Clerk sign-in and the deployed `20260827000000_referral_rewards.sql` plus `20260827010000_referral_onboarding_and_grandfathering.sql` migrations. Qualification occurs at onboarding completion, and the second migration adds installation uniqueness, grandfathered introductory credit, and the one-time account-link sync for existing anonymous installations. PostHog records funnel metadata only; Supabase is authoritative for eligibility, reward grants, and credit balance. Keep `BRICKVALUE_LOCKED_BULK_PREVIEW_ENABLED` off until the migration and backend deployment are live.

## Key Decisions

- The active mobile implementation is native SwiftUI under `apps/ios-swift/`.
- Expo is archived and retained for migration reference, not new product work.
- The Next.js app remains the hosted API/backend for identity and pricing; single-scan capture detection runs locally through Core ML.
- Local detection uses one in-flight latest-frame policy, a six-frames-per-second ceiling, and three-frame temporal consistency. It must never identify figures or contain provider credentials.
- `project.yml` is the XcodeGen source of truth; the generated Xcode project is committed for direct opening.
- Bulk scan results are detection-based, not identifier-only: duplicate physical copies may remain separate, while overlapping same-identifier detections are collapsed.
- Bulk collection saves are atomic so free-limit, storage, or persistence failures cannot partially add a scan.
- The bulk result sheet uses a frozen image, standard SwiftUI presentation, and a small-screen layout with visible Add and Retake actions.
- The scanner camera stage is aspect-fitted to a stable 3:4 frame. Frozen images and processing overlays must stay clipped to that frame without moving the mode picker, controls, navigation, or tab bar.
- The scan mode control remains a native segmented Picker with Minifigure and Bulk icons, a 56-point minimum touch frame, and a centered maximum width of 340 points.
- Signed-out account access uses Clerk's native AuthView with a local BrickValue logo and an accent-aware ClerkTheme; signed-in users continue into the Manage Account profile editor.
- Onboarding preserves the original value, scan-reveal, collector-goal, market-data, and collector-review sequence. A brief BrickValue brand screen and larger looping product demo precede those pages; the post-demo screens share one segmented progress treatment. Account setup is followed by optional referral-code entry with Apply or Skip. The final Save Your Progress screen offers direct Apple and Google authentication, while "Skip for now" enters as a guest. Hard-cohort users then receive a final Subscribe or Invite 3 friends access choice; onboarding replays do not re-enroll or re-qualify an account.
- Successful scan and manual lookup results play the bundled cash-register sound through an ambient audio session; audio failure never blocks a result.
- Collection history horizons filter stored market points by actual 30-, 90-, and 180-day date windows. Horizon-specific fallback data and chart identity must also change when the selected horizon changes.
- Content-backed screens use `SkeletonPlaceholder` for initial loading and remote image placeholders. Keep operation progress indicators for active captures, saves, and lookups where the user is waiting on an explicit action.
- Free collection capacity counts unique products, not total quantity or condition slots. New and Used copies of one product share one free slot. Existing over-limit users may edit or remove saved items but cannot add another unique product.
- `ProBadge` is the only feature-level Pro mark. Use `PRO` for locked features and `PRO ACTIVE` for subscribers; do not use a crown or sparkle as the Pro logo.
- A successful new purchase presents one dismissible full-screen welcome that summarizes unlocked features; restore and entitlement-refresh callbacks do not. The welcome contains the optional post-purchase growth survey.
- Upgrade entry points open the native SwiftUI paywall. The PostHog flag `superwall_paywall` switches them back to Superwall. See [`docs/decisions/0006-native-paywall.md`](../decisions/0006-native-paywall.md).
- Contextual Superwall placements fall back to the configured `brickval_upgrade` campaign. If purchasing is unavailable, present the native Subscription screen rather than silently ignoring the action.
- New users can be assigned once to the persisted access experiment. The treatment is a full-app Pro gate; the control keeps the metered experience. Existing users and onboarding replays remain soft-access users. RevenueCat entitlement resolution must finish before the treatment gate can appear, and the server policy remains the kill switch. See [`docs/decisions/0001-new-user-access-experiment.md`](../decisions/0001-new-user-access-experiment.md).
- Notifications are event-based and opt-in: soft users may request one daily scan-reset reminder, Pro trial users may request one reminder 48 hours before renewal, and subscribers may opt into billing-action alerts. Hard-gated non-purchasers receive no permission prompt. Local reminders use the iOS scheduler; account alerts use direct APNs. Server notification flags can disable each category without an app release, and notification taps deep-link to Scan or Profile > Subscription. See [`docs/decisions/0002-cohort-notification-sequence.md`](../decisions/0002-cohort-notification-sequence.md).
- Product feedback is intentionally limited to three optional surveys: post-purchase conversion, engaged-user PMF, and subscription cancellation. Their native UI is choice-first with emoji sentiment, single/multiple choice tiles, an optional note, and no required typing. The native store applies local cooldowns and event deduplication; `/api/mobile/feedback/surveys` and the private `product_feedback` table apply server validation and deduplication. No scan images, collection data, or contact details are collected. See [`docs/decisions/0003-product-feedback-loop.md`](../decisions/0003-product-feedback-loop.md).
- Apple Subscription Offer Code redemption uses the native StoreKit SwiftUI sheet at the app root, with `AppSDKCoordinator` owning presentation, confirmation, cancellation, and retry state. RevenueCat `syncPurchases()` remains the source of entitlement truth, and successful sync updates Superwall and `EntitlementStore` without relaunching. The remote monetization policy is version 6, defaults offer-code UI and locked bulk preview on for app-accessible non-Pro users with no usable introductory or referral credit, and supports the `BRICKVALUE_OFFER_CODES_ENABLED` and `BRICKVALUE_LOCKED_BULK_PREVIEW_ENABLED` kill switches. The native client ignores stale policy responses below version 6 and uses its bundled policy, so the preview remains available while an older backend response is still in production. No Apple offer codes are stored or validated by BrickVal; referral codes are handled by the Supabase-backed referral ledger.
- Native Sentry starts during app initialization for Release builds when the local release configuration provides `SENTRY_DSN`. Debug builds clear the DSN and do not initialize Sentry, preventing simulator/UI-test noise from reaching production telemetry. Camera errors remain user-facing and are not sent through handled API-error reporting. Sentry uses the app version/build as the release identifier, `production` as the environment, does not send default PII or scan images, and now limits automatic HTTP-client failure capture to the configured BrickVal API host so auth and purchase SDK failures do not become native app issues. The DSN is intentionally kept out of tracked source configuration. Build 135 adds an injectable `AppErrorReporting` boundary for handled scan failures. The hosted app uses `@sentry/nextjs`, zero tracing, `runtime=backend` tags, and flushes handled bulk-scan events before serverless teardown. Release dSYMs are uploaded with `scripts/upload-sentry-symbols.sh` using environment variables only.
- Native PostHog starts during `BrickValApp` initialization when `POSTHOG_API_KEY` is a valid `phc_...` project key. It uses the US Cloud host, captures application lifecycle and screen views, keeps anonymous events anonymous until Clerk identity is available, identifies users with the stable Clerk ID and a non-PII plan property, reloads feature flags after identification, and resets on logout. Custom events cover onboarding, sign-in, scans, manual lookups, upgrades, and collection saves. The key remains in ignored `Configuration/Secrets.xcconfig`; the tracked example contains only a blank placeholder.
- App Store pricing is US$49.99 / AUD 79.99 annual with a seven-day trial and US$9.99 / AUD 14.99 monthly without a trial. RevenueCat's live `default` offering sells `com.brickval.app.pro.yearly` and, since 29 December 2026, `com.brickval.app.pro.monthly.999`. It replaced `com.brickval.app.pro.monthly` (US$5.99 / AUD 9.99), which is still on the App Store so any existing subscribers keep their price. Superwall campaigns `101303` (`onboarding_hard_access`) and `86740` (`brickval_upgrade`) use the single active paywall `223721` (`Paywall test 1`); the former paywall `254889` is archived. Production remains at a guarded 10 percent hard-access allocation until native build `125` is live, then moves to 50 percent. The paywall retains dynamic localized pricing, a one-week annual introductory offer, and no trial on monthly.

When a future change introduces a major architectural alternative or an irreversible migration, add a separate decision record under `apps/ios-swift/docs/decisions/` and link it here. Keep this section as the concise decision index.

## Maintenance Rule

Update this file when native architecture, build/release settings, current workflow, or a key decision changes. Update `Last verified` whenever current status or simulator/test facts are rechecked. Never add credentials, tokens, private keys, or user data.
# Collection performance work — build 172

CollectionStore now owns background-prepared numeric history for 1M/3M/6M and grouped inventory rows. Collection summary and graph share prepared results; item history comes from the same snapshot. Date-window refresh follows UTC while active. Chart inspection state is isolated from sampling/currency conversion and selection changes no longer restart reveal animation. ProductImagePipeline handles public-photo download sharing, background downsampling and bounded memory/disk caching. Detail history refresh accepts an optional item key and joins/prioritizes existing refresh work. No backend or persisted-schema changes.

Sentry BRICKVAL-M confirms the build-171 production freeze in `NSISO8601DateFormatter.init` through `PortfolioSummaryView` (14.2–15.0 seconds). Initial optimized measurements and Release-config UI tests support the fix; physical-device confirmation and final release status are tracked in `docs/audits/2026-09-09-collection-performance.md`.

## Optional retention reminders — 2026-09-26

Historical version-1 source added seven/21-day reminders; the October 9 first-week campaign supersedes this sequence. Backend rollout remains off by default. Both dates are scheduled together by user-approved design. See `../../docs/audits/2026-09-26-notification-retention.md` for behavior, measurement, tests, and physical-device release gates.
