# iPhone design rules

What to keep true when changing a screen. Follow the
[Apple design rules](docs/design/APPLE_HIG_CODEX.md) first. Past test logs are in
[`docs/history/`](docs/history/); don't add new ones here.

## Every screen

- Check a small iPhone first, then a large one. Include long names, the largest text size
  and controls near the bottom edge.
- Check Arabic (right to left), and German, Hindi and Japanese for length.
- Touch targets are at least 44 points, and the whole button responds, not only its words.
- Support VoiceOver, Dynamic Type, Reduce Motion and Reduce Transparency.
- Text on dark or coloured panels needs an explicit colour. Don't rely on the saved
  light or dark setting.
- On iPad, window buttons cover the top left corner. Keep Close and Back clear of them.
- Animate only position, scale and opacity, so detection and network work stay smooth.
- Use standard iOS 17 SwiftUI. No Liquid Glass.
- `ProBadge` is the only Pro mark: `PRO` when locked, `PRO ACTIVE` for subscribers. No
  crown or sparkle.
- Use `SkeletonPlaceholder` for first loads, and progress indicators for actions someone
  started.
- Green is for value and active states. Text on a green button is black.

## Scanner

- The camera stage is a steady 3:4 frame. Photos and overlays stay clipped inside it, and
  never move the mode picker, shutter or tabs.
- The Single/Bulk picker is a native segmented control, at least 56 points tall and at
  most 340 wide. The lightning mark must not touch long labels.
- After a failed single scan, show the live camera again with the message and Try again.
  Nothing may cover Try again.
- Show one status message at a time.
- Processing text wraps and never clips. Reduce Motion replaces the moving beam with a
  still mark.

## Results

- The product photo comes first and is the largest thing on screen.
- Missing prices read "Price unavailable", never $0.
- Say "Average sold price" or "Average asking price" beside every price.
- Show where the price comes from without a link that does nothing.

## Bulk results

- Show the whole photo, with black bars if needed. Boxes and prices use that same fitted
  frame.
- Every priced figure keeps its price on the photo, even with 60 figures. Shrink the
  labels; never replace a price with a number marker.
- Prices stay inside the photo, near their figure, and clear of the summary and result
  rail. Selecting one doesn't move the others.
- The currency code appears once in the summary. VoiceOver reads it with every price.
- Figures without a match keep a neutral outline with a question mark.
- Tapping a box or card opens correction with up to three matches, the current one first.
- Header, photo and Add stay reachable on a small iPhone.
- The reveal plays once, in order across the photo, and waits for slow prices. Reduce
  Motion uses short fades.

## Charts

- Changing 1M, 3M or 6M is instant and makes no request.
- Curves pass through real sales and never go above or below them.
- Say how much of the collection the chart covers.

## Sound

- Sounds never block a result, and still play when the silent switch is on.
- Each bulk result has its own sound; the final total has a different one.
