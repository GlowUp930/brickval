# BrickValue Web Design System

## Project Identity

| Property | Value |
|----------|-------|
| Product | BrickValue - LEGO set & minifigure value scanner |
| Platform | iOS, Web |
| Audience | LEGO collectors, resellers, and buyers |
| Look | Light, clear and premium, with one yellow accent |

## Brand Tokens

### Colours

Use the tokens in `src/app/globals.css` (`--background`, `--surface`, `--accent` and so on).
Never copy their values into a component. The look is light, with a yellow accent.
One accent per page. No colour drift across sections.

### Corner Radius System
- Buttons: `rounded-xl` (12px)
- Cards: `rounded-2xl` (16px)
- Large containers: `rounded-3xl` (24px)
- Pills/badges: `rounded-full`
- **Rule:** exactly one radius per component type, applied everywhere.

## Typography

| Role | Font | CSS variable |
|------|------|-------------|
| Headlines | Bricolage Grotesque | `--font-display` |
| Body and data | Manrope | `--font-body` |

### Scale
- Hero H1: `text-5xl md:text-6xl lg:text-7xl font-black tracking-tight leading-[1.05]`
- Section H2: `text-3xl sm:text-4xl font-black tracking-tight`
- Card H3: `text-xl font-black`
- Body: `text-base leading-relaxed`
- Small/Meta: `text-xs`
- Eyebrows: `text-[11px] font-semibold uppercase tracking-[0.2em]` (max 1 per 3 sections)

**Banned fonts:** Inter, generic serifs, generic system fonts.

## Layout Rules

### Spacing
- Between major sections: `py-24 md:py-32` (minimum) or `py-32 md:py-48` (gallery spacing)
- Hero top padding: max `pt-24` (~6rem) at desktop
- Navbar height: max 80px desktop, default 64px
- Content max-width: `max-w-[1400px]` centered, or section-specific (`max-w-5xl`, `max-w-4xl`)
- Mobile: `min-h-[100dvh]` never `h-screen`

### Grid Rules
- Use CSS Grid over flexbox percentage math
- Bento grids MUST use `grid-flow-dense` and perfect cell count (fill every cell)
- Max 2 consecutive zigzag (image+text split) sections
- Each section uses a different layout family

### Section Identity
Every section must have a distinct layout from adjacent sections. Layout families include:
- Full-bleed cinematic (hero)
- Continuous marquee/scroll (logos)
- Bento grid (features, mixed cell sizes)
- Two-column split (data sources)
- Structured grid (FAQ, 2x2)
- Centered card (CTA)
- Simple row (footer)

## Component Patterns

### Cards
- Background: `var(--surface)` or `var(--surface-2)`
- Border: `1px solid var(--border)`
- Radius: `rounded-2xl` (standard)
- Shadow: use sparingly; prefer borders for elevation

### Buttons
- Primary: fill with `var(--accent)`, text `var(--accent-fg)`
- Active state: `scale-[0.98]`
- CTA labels: max 3 words, must not wrap at desktop
- One CTA intent label per page (e.g., "Get started" everywhere)

### Forms
- Label above input (never placeholder-as-label)
- Input: border `var(--border)`, focus border `var(--accent)`
- Error: below input, `var(--red)` text

### Navigation
- Single line at desktop, max 80px height
- Glass effect: `backdrop-blur-xl`, semi-transparent bg
- Mobile: condense or hamburger

## Motion Guidelines

### Motion Intensity: 6/10

| Priority | Technique | Scope |
|----------|-----------|-------|
| Entry | `initial/animate/whileInView` (framer-motion) | Hero, section headers, cards |
| Hover | `group-hover:scale-105` inside `overflow-hidden` | Cards, images |
| Scroll reveal | `whileInView` staggered cascade | Bento grid cards, feature list |
| Marquee | CSS animation for continuous scroll | Logo wall below hero |

### Hard Rules
- Animate ONLY `transform` and `opacity` (never `top`, `left`, `width`, `height`)
- `prefers-reduced-motion` must collapse all animations to static
- GPU-heavy effects on `pointer-events-none` elements only
- No `window.addEventListener('scroll')` - use framer-motion or CSS

## Hero Rules (Section 4.7 compliance)

- Max 4 text elements: (1) badge, (2) headline, (3) subtext, (4) CTAs
- Headline max 2 lines on desktop
- Subtext max 20 words / 4 lines
- No trust strip, stats, logos, or social proof inside the core hero copy block
- Launch-platform banners belong below the hero copy block, not inline with the headline
- NO eyebrow above headline
- Hero needs a real visual (gradient + texture + pattern counts)
- CTAs: 1 primary + max 1 secondary

## Anti-Patterns (Banned)

- No emojis anywhere in UI
- No "SECTION 01", "QUESTION 05" or numbered section labels
- No em-dashes as design elements
- No `#000000` pure black or `#ffffff` pure white
- No "AI Purple" gradients
- No 3-column equal card feature rows
- No centered hero sections (EXCEPT for launch announcements per 4.3 override)
- No duplicate CTA intent on same page
- No "Scroll to explore" / bouncing chevrons
- No fake-precise numbers (92%, 4.1x) without real data
- Don't add another icon library; `lucide-react` is already installed
- No placeholder-as-label in forms

## Homepage (since December 2026)

The homepage has its own light look and does not follow the colour, type or layout rules above. See
`docs/superpowers/specs/2026-12-29-website-homepage-design.md` for the approved design.

- White background, near-black buttons (`ink`), one green for sold prices (`sold`), Figtree.
- Order: guess the lot, badges, video, set price history, sold prices, call to action (no prices), footer.
- The BrickLink notice must stay, word for word. BrickLink appears as text, never as a partner.
- Example prices come from `/api/home-prices` and are never written into the code.

## Search pages (since January 2027)

`/lego-minifigure-scanner`, `/lego-minifigure-value`, `/lego-set-value` and `/lego-collection-tracker` answer
what people search for. They follow the colour, type and layout rules above and share
`src/components/guide/GuidePage.tsx`.

- Each page answers one question, with a working example beside the first section.
- Say only what the app does today. It can't read the code on a sealed box, and sets are looked up by number.
- Titles, descriptions and sitemap dates live in `src/lib/site.ts`. Change a page's date only when its content changes.
- The closing call to action matches the homepage: "Try It Free" and "Cancel anytime.", with no prices.
