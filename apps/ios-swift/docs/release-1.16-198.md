# BrickValue 1.16 (198)

## Release status on 23 December 2026

The Brickval production SQL editor committed authorize_pro_request(text,text)
with an inactive-account check. A separate query verified execute access
for service_role and denial for anon and authenticated. The dashboard history
ended at 20260827000000 despite later schema objects being present. The manual
change did not record a migration version. Compare schema before any bulk push.

Vercel promoted dpl_GmmaciXfxig9FsVTHR9D2e56usX1 to brickvalue.live.
The production domain resolved to that deployment and the public monetization
endpoint returned policy 6 before and after promotion. This build uses 71a78fb
with scanner and collection history changes. Policy 7 and the Pro-only
authorization shortcut remain inactive. Previous deployment for rollback
is dpl_F5YBmhpNFFC4kdxR3fkyZdYRN5Wj.

Xcode uploaded the signed 1.16 (198) archive on 23 December. TestFlight
shows Ready to Submit with Team (Expo) and v1 listed. Build 198 is saved
on the 1.16 draft with localized release notes in 12 languages. All three
subscriptions show Approved. Physical tests and App Review remain pending.

## What's New

Scan a photo from your library or enter a set number directly. If a request fails temporarily, you can retry with the same photo.

Start reviewing bulk scans as soon as the first results arrive. Uncertain matches are grouped separately so you can check variants before saving.

You can also export your collection from Profile. Collections stay on this device and are kept separate for each account.

## App Review notes draft

Follow the demo and sign in from the access screen using the review account provided in App Review Information. In Single mode, choose a photo of a minifigure or enter a LEGO set number. For Bulk mode, photograph several minifigures together and review the matches before saving. Open Profile to export the active collection as JSON. Exported files are local copies. Collections do not automatically sync between devices.

## Internal release checks

Keep this section out of the submission. Record build, device, OS and results for each run.

- [ ] Reconcile the migration history with the live schema. Test concurrent quota requests and pending deletion on an isolated database. Verify access, throttling, prices and provider failures with both the previous app and 198.
- [x] Confirm build number availability, distribution signing and matching provisioning profile. Archive Release for iOS and upload to internal TestFlight.
- [ ] Upgrade in place with a seeded test collection. Compare quantities, quotes and history before and after claiming. On a separate installation choose Start Empty and confirm the original remains available to the intended account. Switch accounts and inspect both exports for isolation.
- [ ] On iOS 17 and a current iPhone, check cold launch, background recovery, onboarding, sign-in, cancellation, sandbox purchase, restore after reinstall and account deletion using disposable test data. Investigate any hang before sign-off.
- [ ] Measure launch to usable screen and capture to first result. Record bulk completions over total attempts. Test camera denial, offline retry, uncertain variants and partial saves. Confirm no duplicates after retry.
- [ ] Verify reviewer sign-in and Pro access on a clean install. Enter credentials only in App Store Connect. Check subscription status, privacy answers and localized metadata. Select the tested build before submission.
