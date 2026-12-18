# The Gecko design system (locked 24 Nov 2026, rebranded 17 Dec 2026)

**17 Dec 2026, Working notes (reworked to match gecko-creative.com).** `src/styles/brand-2026.css`, loaded last:
the (gecko) serif logo; an off-white sidebar on faint grid paper with ink pill navigation (current page: ink pill
with a purple dot); Instrument Serif page titles followed by the purple `***`; Instrument Sans for everything else;
the website's pills (purple for the main action, outlined ink for the rest, ink for "selected"); white cards with a
hairline; Home on two columns with the actions first and a rail for shortcuts and the studio's numbers (zeros hidden).
Five colours: white, ink, off-white `#F6F3ED`, pastel blue `#B9D3EC`, pastel purple `#AEB1E3`; green only for
"done / approved". Old token names point at the new colours. Where the notes below say otherwise, this wins.

**18 Dec 2026, the client portal in Powder room (the website's newest look).** `src/styles/portal-2026.css`, loaded
after brand-2026 and scoped to `.portal-v2`, so it changes the client portal only. It follows the workspace the
website shows ("Your whole month, in one place"): a light rail `#FBFBFC` with a hairline, the open page as a white
raised tab, ink counts; a soft grey canvas `#F6F7F9` with white cards (radius 16, soft shadow, no frame); ink pill
buttons (an ink outline for the second action, filling with linen); ink `***` after titles. Pastels are soft fields
behind ink type, never type: powder `#CFE0F2` / `#E6F0FA` for ready and approved, lilac mist `#DAD4F3` / `#EEEEF9`
for in review, linen `#F4EEE4` for step numbers. Black carries white only. Lines only inside boxes. In the portal,
this wins over the notes below.

One look for the team app and the client portal. Clean, premium, with one creative touch per screen.
The tokens live in `src/styles/system.css`, loaded last. New screens use the pieces below and don't invent their own.

## Colour

- **White first.** Pages and cards are `#fff`. No warm or yellowish canvas.
- **Black text, never grey.** Secondary text is quieter by size and weight, not by colour.
- **Hairlines, not boxes.** Cards are a 1px `--hair` ring (`box-shadow: 0 0 0 1px var(--hair)`), no thick borders,
  no one-sided bars.
- **Blue-soft (`--quiet`)** for quiet surfaces: a brief, a summary line, a segmented control's track.
- **Pink (`--picked`)** means "picked / yours / rising". Pink-soft is the team's view of what the client chose.
- **Black fill** is the one strong action on a card (Use this, Save, Lay out).
- **Yellow** stays a brand accent for highlights only, never a page background.

## Type

- Archivo for everything, tight and narrow on headings. The `&` comes from the system grotesque (Helvetica Neue
  or Arial) so "Gear & studios" reads as words, not a glyph.
- Five sizes: `--t-xs` 12, `--t-s` 13, `--t-m` 15, `--t-l` 18, `--t-xl` 24, plus the page title (32–44).
- Numbers use tabular figures.

## Shape

- Three radii: `--r-sm` 12 (fields, small controls), `--r` 16 (cards), `--r-lg` 22 (panels). Pills are 999.
- Spacing on a 4px grid; cards pad 18–20, sheets 28.

## Pieces

| Piece             | Class                   | Use                                                                 |
| ----------------- | ----------------------- | ------------------------------------------------------------------- |
| Side sheet        | `Sheet` component       | Any big picker or panel. One per screen. Esc and the veil close it. |
| Segmented control | `.seg-row`              | 2–5 mutually exclusive choices.                                     |
| Toggle chip       | `.chip-toggle`          | One on/off filter.                                                  |
| Tabs              | `.wtab`                 | Sections of one page; underline only.                               |
| Card              | `.cb-card`, `.lab-card` | Hairline ring, white, hover lifts by shadow only.                   |
| Empty state       | `.empty-state`          | One quiet sentence and, if there is one, the next action.           |

## Never

- Eyebrow labels above headings, section numbers (except real steps), glyph or emoji icons.
- Grey text, grey shadows on white, tinted page backgrounds.
- The same entrance animation on everything; never animate `transform` on page containers.
- A new colour, radius or font size that isn't a token above.
