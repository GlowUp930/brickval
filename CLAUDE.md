# BrickValue: web app and backend

Scan a LEGO photo, get its current market value in **USD**. This file covers the
Next.js app in `src/`: the website, plus the API the iPhone app calls at
`https://brickvalue.live`.

- **iPhone app work:** start in `apps/ios-swift/` and read its `README.md` and `CONTEXT.md`.
- **Homepage work:** follow `docs/superpowers/specs/2026-12-29-website-homepage-design.md`.
- **Other web screens:** follow `DESIGN.md`.
- `docs/history/` and `docs/audits/` are records of past work, not current rules.

Work on `codex/swift-repo-structure`. Never push to or edit
`codex/loveable-design-practices-ihFVU`.

## How to work here

- Build ONLY what the current task asks for. No extras, helpers or abstractions for
  one-time operations, no "future proofing", no unused fields.
- After each task, explain what you built and what comes next.
- Never start the next task without confirmation.

## Rules the code can't show you

- Call Anthropic, eBay, BrickLink, Brickset, Frankfurter and other providers from the
  server only. ESLint blocks server modules in browser code and secret-looking
  `NEXT_PUBLIC_` names.
- `SUPABASE_SERVICE_ROLE_KEY` must be the service role key, not the anon key. The anon
  key fails with error 42501.
- Every provider call needs a cache before it goes live. Use `getCached` and `setCached`
  in `src/lib/cache.ts`, or the market snapshot store.
- Routes that cost money to run go through `scanRequestAccess`. Never read a usage
  counter and then write it back; use the database functions in `supabase/`.
- Access is subscription-only (`src/lib/monetization-policy.ts`). The metering in
  `src/lib/scan-gate.ts` is live code, not a stub.
- Every Stripe subscription event, including failed payments, must update Pro status in
  Supabase. Verify the signature before reading the event.
- Every API call needs a clear message for the person using it. No silent failures.
- Never invent a price. Say whether it is an average of completed sales or of asking
  prices, and show RRP with a tilde (`RRP: ~$X`).
- Keep BrickLink sold prices first, eBay second and BrickLink listings last.
- Compress photos in the browser to under 1.15 MP before upload.
- Design for 390px wide first.
- The price counting up from $0 over about 900 ms, at 60fps, is a success criterion.
  Don't remove it.

## Checks

```bash
npm test
npm run typecheck
npm run lint
npm run build
```
