# BrickValue iPhone app: current context

How the native app works now. Shared rules are in [`AGENTS.md`](../../AGENTS.md). Older
build notes are in [`docs/history/`](docs/history/); they are records, not rules.

## Current release

Version and build number are in `project.yml`. Latest upload: **1.18 (207)** on
2 January 2027, from commit `a31ab22`. It was uploaded to App Store Connect and not
submitted to App Review. All 391 unit tests, 55 screen tests and the localization audit
passed on the same app code before the build number changed. It is 206 plus a way out of the
replayed app tour. 206 was the first build with BrickValue's own sign-in switched on, and also
has optional accounts and the gift offer. The App Store has 1.17. Notes for the submission are
in [`docs/release-1.18-207.md`](docs/release-1.18-207.md).

Still open:

- Not tested on a physical iPhone: a real purchase, trial, restore or offer code, and the
  live camera.
- Not tested: buying while signed out, then signing in to an account without Pro.
  `AppSDKCoordinator` asks RevenueCat to move the purchase across.
- Not released: our own sign-in, optional accounts and the gift offer. Next is the rehearsal
  on real iPhones, step 4 of the
  [plan](../../docs/superpowers/plans/2026-12-31-better-auth-migration.md). Not tested with a real purchase:
  scanning with Apple's signed purchase, and buying the gift plan.
- Apple's processing and the TestFlight groups for 207 have not been checked. Its crash
  symbols were not sent to Sentry.
- Launch and sign-in hangs on iOS 17 (Sentry BRICKVAL-12 and BRICKVAL-18) have no confirmed
  cause. See the [investigation](../../docs/audits/2026-10-20-fatal-launch-hang.md).
- No native speaker has checked the newer translations.
- Reminders for the first week are built but switched off on the server
  (`BRICKVALUE_RETENTION_NOTIFICATIONS_ENABLED`). See
  [decision 0002](docs/decisions/0002-cohort-notification-sequence.md).

When you ship a build, update this section. Put longer notes in a new
`docs/release-<version>-<build>.md`.

## Which file to trust

1. The current request and any approved plan.
2. [`AGENTS.md`](../../AGENTS.md).
3. [Apple design rules](docs/design/APPLE_HIG_CODEX.md) for every design or UI task.
4. [`.impeccable.md`](.impeccable.md) for users, personality and look.
5. This file, then [`design-qa.md`](design-qa.md).

## Access and payments

- The app is subscription-only (policy version 7, `MonetizationModels.swift` and
  `src/lib/monetization-policy.ts`). Free scan limits are zero. Referral rewards and the
  locked bulk preview outside onboarding are off. Some of their code remains.
- Upgrade entry points open the native paywall, in its own window. The PostHog flag
  `superwall_paywall` switches back to Superwall. Keep the Superwall campaigns running
  while people use 1.16 or older; pausing them locks those people out. See
  [decision 0006](docs/decisions/0006-native-paywall.md).
- The access screen opens the paywall once each time it is entered.
- An account is optional. Without a sign-in, `RequestAuthorization` sends Apple's signed
  purchase as `Authorization: StoreKit <record>`, and the server checks it in
  `src/lib/apple-purchase.ts`. Deploy that server change before releasing an app that
  relies on it. Account alerts and Pro on other platforms still need an account.
- RevenueCat decides who has Pro. A failed check must never remove Pro from someone known
  to have it, or throw away a captured photo.
- A sign-in can run out by itself, usually 7 days after it started. That keeps Pro and the
  collection. The scanner asks for a new sign-in only when Pro wasn't bought with this
  iPhone's Apple ID. Choosing to sign out does not keep them. To decide whose data to show,
  use `AppSDKCoordinator.accountID`, not `clerk.user`.
- Two sign-ins exist while we leave Clerk. With `GOOGLE_IOS_CLIENT_ID` set, the app shows its
  own `SignInView` and `swapClerkSignIn` quietly trades an older Clerk sign-in at launch;
  without it, Clerk's form. Set it only once the server has Better Auth live,
  with Apple's key (`APPLE_KEY_ID`, `APPLE_PRIVATE_KEY`): deleting an account needs it.
  Ask `AppSDKCoordinator.signedInUserID` who is signed in, never Clerk directly. See the
  [plan](../../docs/superpowers/plans/2026-12-31-better-auth-migration.md).
- `SignInView` saves the sign-in at once but calls `begin` only after "You’re signed in" has
  shown, because a new account rebuilds the app and closes every sheet.
- Prices come from Apple through RevenueCat's `default` offering, so never write them into
  code. It sells `com.brickval.app.pro.yearly` and `com.brickval.app.pro.monthly.999`.
  The older `com.brickval.app.pro.monthly` stays on sale for its existing subscribers.
- Closing Apple's payment sheet opens a gift with a cheaper yearly plan, once per install.
  It stays off until RevenueCat has an offering called `gift`. That product does not exist
  yet. See [decision 0006](docs/decisions/0006-native-paywall.md).
- Offer codes use Apple's own form, opened at the app root. It can take many seconds to
  appear.
- Cancelled and pending purchases are not errors. Never record an Apple ID, receipt,
  token or email in Sentry.

## Onboarding

- The order is in `OnboardingStep`. Replay app tour shows the same flow. Its first page also has a
  Close button, and doesn't ask someone who is signed in to sign in.
- `OnboardingStage` draws the character once and moves it between screens. Keep the
  backdrop as a `.background`, or leaving screens vanish instead of fading.
- "60x faster" is an estimate. Keep the "Our estimate" line.
- Skip goes to the scan step, not to the end.
- The personal scan step uses the on-device detector only. It sends no recognition
  request and uses no scan allowance.
- `OnboardingPage.swift` and `OnboardingPageView.swift` are unused.

## Scanning

- The on-device model finds figures. It never identifies them. Identification and prices
  come from the backend.
- **Single:** up to six checks a second, automatic capture after three stable
  observations, and a manual shutter. Uncertain matches show alternatives.
- **Bulk:** manual capture, up to 60 figures from the camera or a photo, one crop per
  figure, and four requests at a time. The first finished figure opens the review.
- Photo-library import checks the photo at its own shape and on a square canvas, then
  merges both. Photos above 4,096 pixels are reduced for detection only; crops come from
  the full photo.
- Uncertain matches stay out of the total until chosen. Unpriced, unresolved and
  non-minifigure results never count.
- Duplicate copies in different places stay separate. Overlapping boxes for the same
  figure count once.
- Saving a bulk scan is all or nothing, and saved figures are tracked so they can't be
  added twice.
- Manual lookups, failed matches, network failures, cancellations and retries don't use a
  scan.
- Temporary failures keep the photo so it can be retried without recognising it again.
- Starting, leaving or replacing a scan cancels older work. Late results must not reopen
  a screen.
- Keep `/api/minifig/bulk-scan` and `/api/minifig/detect` available for older builds.
- Detector or provider changes must pass the checks in
  [decision 0005](docs/decisions/0005-bulk-scan-evaluation-and-auto-best-match.md). The
  bulk model must be exported with NMS, or Vision returns no figures.

## Prices, history and collection

- BrickLink completed sales come first, then active listings. Never mix them in one figure
  or chart.
- Charts use real dated sales. A single price is not a history, so never draw one as a
  trend.
- During a BrickLink outage, a saved price up to 30 days old may be shown, labelled with
  its date. Otherwise show the figure without a price.
- The seller-country filter changes charts and snapshots only, not the headline price.
- Prepare history off the main thread. Doing it in a view caused a 15-second freeze.
- Collections live on the device, in a separate file for each account, with an unassigned
  file for people who are signed out. On signing in, a person chooses whether to claim the
  unassigned items. If the account already has a collection, claiming adds to it.
- BrickLink image addresses can start with `//`. Turn them into `https://`.

## Localization

- 13 languages: `en`, `es`, `fr`, `de`, `it`, `pt-BR`, `nl`, `ja`, `ko`, `zh-Hans`,
  `zh-Hant`, `ar`, `hi`. English is the source and fallback.
- All text people see, including accessibility labels, notifications and share cards, goes
  in `Localizable.xcstrings` or `InfoPlist.xcstrings`.
- Text made outside a SwiftUI view uses `BrickValLocalization.localized(...)`, so the
  in-app language choice applies.
- Don't translate API identifiers, analytics events, logs, set numbers or LEGO names.
- Market values stay in USD and are converted for display. Rates refresh daily and last up
  to seven days, marked as old. After that, show USD with a notice. Always show the
  currency code.
- Subscription prices come from Apple and are never converted.
- Arabic mirrors inside each screen, but the tab order stays Collection, Scan, Profile.
- Purchase, permission, deletion and privacy text needs a native speaker's review.

## Analytics and errors

- Sentry runs in Release builds only. Never send photos, request bodies or personal data.
- PostHog identifies people by Clerk ID and resets on sign-out. Session replay hides text
  fields and pictures, so a "black screen" in a recording proves nothing.
- Exclude simulator and TestFlight events from product reports.
- Apple's offer-code form is not logged as a screen on iOS 27.

## Build, test, release

Run from `apps/ios-swift/`. `project.yml` is the source for the Xcode project; after
changing it, run:

```bash
xcodegen generate
```

Run the tests on a small iPhone. `iPhone 17e` is one on this Mac; use any small one you
have:

```bash
xcodebuild -project BrickVal.xcodeproj -scheme BrickVal -destination 'platform=iOS Simulator,name=iPhone 17e' test
```

- From the repository root, run `npm run test:localization` before every release.
- Keys go in `Configuration/Secrets.xcconfig`, which git ignores. A Release build needs
  `CLERK_PUBLISHABLE_KEY`, `REVENUECAT_API_KEY` and `SUPERWALL_API_KEY`. Keep the build
  check that stops an archive without the purchase keys.
- Raise `CURRENT_PROJECT_VERSION` for every upload. Numbers can't go down.
- The Release signing identity in `project.yml` was missing from this Mac on 25 December.
  That archive used automatic signing instead; the exact settings are in the
  [history](docs/history/context-to-2026-12-30.md) under "Version 1.17 (200)".
- Upload to TestFlight or submit to App Review only when asked.
- Upload crash symbols with `scripts/upload-sentry-symbols.sh`.

## Decisions

- [0001: new-user access experiment](docs/decisions/0001-new-user-access-experiment.md) (ended; everyone needs Pro)
- [0002: reminders](docs/decisions/0002-cohort-notification-sequence.md)
- [0003: product feedback](docs/decisions/0003-product-feedback-loop.md)
- [0004: one crop per figure](docs/decisions/0004-30-figure-bulk-scan-architecture.md)
- [0005: bulk scan evaluation](docs/decisions/0005-bulk-scan-evaluation-and-auto-best-match.md)
- [0006: native paywall](docs/decisions/0006-native-paywall.md)

Add a new file there for a major or hard-to-reverse choice, and link it here.
