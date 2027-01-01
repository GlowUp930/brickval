# Website homepage: "Try it"

Status: approved 2026-12-29 (direction 1 of three drafts, then revised). Live since 2026-12-29.
Draft: https://claude.ai/artifact/S1vJFqKrQmJc23uvtcPpFY#play-Main (private)

## Why

The homepage still said "iOS app launches 21 June 2026" and used the old name and prices. It should
explain the app by letting people use it: fast, premium and interactive, with a video near the top.

## The page, in order

1. **Hero.** Guess what six figures sell for, then watch each one get a price. The App Store badge is always visible here.
2. **Badges.** TinyLaunch, Uneed and Brickset logos in a scrolling strip, no captions. Pauses on hover; still for reduced motion.
3. **Video.** The app pricing a real group of figures. Plays only while on screen.
4. **Got the box? Use the number.** Eiffel Tower (10307): New / Used, 1M / 3M / 6M, seller country,
   chart, times sold, min and max price.
5. **See what buyers really paid.** Says sold prices come from completed BrickLink sales, lists them,
   and carries BrickLink's required notice.
6. **Call to action.** "Try It Free", the App Store badge and "Cancel anytime." No prices (asked for on 2026-12-29).
7. **Footer.** Contact email, privacy, terms, and links to the web scanner and the four search pages.

## Rules

- **Sales maths matches the iPhone app** (`PortfolioHistoryBuilder.swift`): one quantity-weighted point
  per UTC day; the window starts N days before the start of today; the last earlier price is carried to
  the start of the window; "average" is the plain average of the sales in the window (the app's
  Market snapshot "Avg price").
- **Prices are never more than 24 hours old** (BrickLink API terms). Stored for 23 hours in
  `api_cache`, then at most 1 hour at the CDN, with no serving of stale copies. This covers the six
  hero figures too.
- **No invented numbers.** If prices can't be loaded, the page says so. There is no built-in fallback.
- BrickLink appears as text, not as a logo, and never as a partner.
- Reduced motion: no scan beam, count-up or line animation, and the video waits for a tap.
- Designed for 390px first.

## Approaches considered

| Approach | Trade-off |
|---|---|
| **Static page + one small price address (chosen)** | Fastest first paint, exact control of data age, no network calls during a build. The chart needs a short loading state. |
| Page rebuilt on a timer (ISR) | Chart arrives with the page, but the first visitor after a quiet spell sees old prices, and a failed fetch can be baked into a build. |
| Prices written into the code | Simplest, but breaks BrickLink's 24-hour rule. |

## Parts

- `src/lib/home-prices.ts`: loads the six figures and the set, server side.
- `src/app/api/home-prices/route.ts`: `GET`, no input, cached.
- `src/lib/sales-history.ts`: the window and curve maths.
- `src/lib/lot-guess.ts`: the reply to a guess.
- `src/components/home/`: the page's interactive parts.

## Left for later

- Links for the TinyLaunch and Uneed badges (waiting for the listing addresses).
- A new iPhone recording; the current one is soft and shows the old name in one spot.
- Asking BrickLink about using their data in a paid app (apisupport@bricklink.com).
