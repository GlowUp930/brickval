# BrickValue: working brief

Scan a LEGO set or minifigure, get its current market value. The product is a native
iPhone app with a hosted Next.js backend. Unless a task says otherwise, it is about the
**iPhone app**.

## Where things live

| Path | What it is |
|---|---|
| `apps/ios-swift/` | The iPhone app, and the only source for TestFlight builds |
| `src/`, `supabase/` | Backend and website at `https://brickvalue.live`. Rules are in `CLAUDE.md` |
| `apps/expo-previous/` | The old Expo app. Reference only; add nothing here unless asked |

- Work from `/Users/holamchan/brickval` on `codex/swift-repo-structure`. Never push to or
  edit `codex/loveable-design-practices-ihFVU`.
- `/Users/holamchan/Desktop/brickval-mobile/ios` and the git-ignored `brickval-mobile/`
  folder are old checkouts. Never build or release from them.

## Read when the task needs it

- iPhone app structure, scan flow, localization and release steps: `apps/ios-swift/CONTEXT.md`
- iPhone design rules: `apps/ios-swift/design-qa.md`
- Backend or website: `CLAUDE.md`
- Website look: `DESIGN.md`
- Why a decision was made: `apps/ios-swift/docs/decisions/`

`docs/history/`, `apps/ios-swift/docs/history/` and `docs/audits/` are records of past
work. Don't treat them as current rules. Don't add release notes to this file; put them in
`apps/ios-swift/docs/`.

## How to work here

- Build ONLY what the current task asks for. No extras, helpers or abstractions for
  one-time operations, no "future proofing", no unused fields.
- Look at existing SwiftUI views and `design-qa.md` before inventing a state or pattern.
- After each task, explain what you built and what comes next.
- Never start the next task without confirmation.
- Uploading to TestFlight or submitting to App Review needs an explicit request.
- Say plainly what was not tested. A simulator pass does not prove a real purchase,
  camera or device works.

## Product rules

- Access is subscription-only. Older notes about free scans, referral credits and soft
  access are out of date.
- Market data stays in USD. Convert only for display, always show the currency code, and
  fall back to USD with a notice when no rate is available.
- Never invent a price, sale or history. Say "Average sold price" for completed sales and
  "Average asking price" for listings, and never mix the two.
- Typed input is for set numbers only. Never offer a typed minifigure ID in the scanner.
- Every API call needs a clear message for the person using it. No silent failures.
- Provider keys stay on the server. The app calls only the hosted API.
- Compress photos before upload.
- The price reveal is the core moment of the product. Keep it smooth, with a Reduce
  Motion version.
- Collections are stored on the device. Don't imply cloud sync.

<!-- BEGIN:nextjs-agent-rules -->

# This is NOT the Next.js you know

This version has breaking changes — APIs, conventions, and file structure may all differ from your training data. Read the relevant guide in `node_modules/next/dist/docs/` (resolved from this file's directory; in monorepos the `next` package may not be visible from the repo root) before writing any code. Heed deprecation notices.

This block is written and re-added by `next dev` — verify at `node_modules/next/dist/server/lib/generate-agent-files.js`. Removing it from a diff only re-creates the uncommitted change; committing it with your work keeps the tree clean.

<!-- END:nextjs-agent-rules -->
