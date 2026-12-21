---
name: ui-craft
description: Turn a generic, AI-looking web interface (landing page, dashboard, app screen) into one with its own character. Audits the tell-tale signs, sets a short design direction from the product itself, then fixes spacing, colour, icons, copy, type, layout, details, visuals and motion in that order. Use when a page "looks AI-made", "looks like a template", "needs more polish/character", or when asked to redesign or clean up a vibe-coded UI. Not for scoring against a reference design (use visual-verdict).
---

# ui-craft

A generated screen usually fails in the same predictable ways: everything glows, every label has an icon or emoji, spacing is whatever came out that day, the copy shouts, and the whole thing could belong to any product. Fix the craft, keep the product: features, content and structure stay unless the user says otherwise.

Two ideas drive the result:
- **Quiet chrome, one bright thing.** Navigation, buttons, borders and labels stay calm (tinted neutrals plus one accent). The richness goes into one or two moments that carry the product: a rendered object, a meaningful chart, a scene, a detail only this product has.
- **Specific beats polished.** A clean screen that fits any product is the next template. The finish must be recognisably this product.

## Run it

1. **Look.** Find the files that render the screen. If you can open it in a browser, screenshot it at desktop and phone width and judge what people see, not only the code. A live URL with no code: save the page as a local file and work on a copy, and say the result is a redesign for the site owner to apply. A screenshot only: rebuild it as one static HTML file first.
2. **Audit.** Go through the signs below and list each one found, one line, with where it lives.
3. **Size the job.** Many signs across colour, type, icons and copy: full run. A mostly designed screen with a few signs: polish only (keep the brand's palette, type and layout, fix only what the audit found). No signs: say so, offer at most two or three refinements with exact values, and stop.
4. **Direction, then stop.** Write five lines, show them with the audit, and wait for the user's reply before editing (changing direction later means redoing everything):
   - Product: what it does and for whom, one plain sentence.
   - Character: two or three concrete words (for example "calm, exact, a little warm"). Not allowed: clean, modern, sleek, minimal, premium, because they describe every template.
   - World: the place or material it belongs to (paper and ink, instruments and night shifts, maps and window light). It sets the neutrals' tint, the accent and the visual.
   - Moments: the one or two places that get rich colour and detail, and what they are.
   - Signature: one small detail only this product would have, used consistently.
5. **Nine passes, in order, each across the whole screen before the next:** spacing, colour, icons, copy, type, layout, details, visuals, motion (rules below).
6. **Check.** Re-render, compare with the audit list, fix what is left. Render at most three times in a run.
7. **Report.** The direction, a few lines per pass, anything you left alone and why.

If a visual needs a generated image, show the prompt, tool and size with the direction and ask first, because generation can cost money. Never copy a real brand's look or assets.

## Signs to audit

- **Colour:** purple-to-blue gradients, glows and neon borders on ordinary elements, a different accent colour per card, pure black on pure white, glass blur everywhere.
- **Type:** one default sans at three similar weights, huge gradient headlines, all-caps tracking on every label, tiny low-contrast grey text.
- **Icons:** an icon or emoji in front of every heading, label or list item; icons from three different sets; icons in tinted rounded squares as the only decoration.
- **Spacing:** values that are not on a scale (13, 22, 37 px), cards with different paddings, a gap between sections that changes at random, content that touches an edge.
- **Copy:** "Unlock the power of", "Seamlessly", "Supercharge", three-word slogans with full stops, exclamation marks, vague claims with no number, invented testimonials and stat tiles.
- **Layout:** the same three-card row repeated, centred everything, a hero with a badge pill above the headline, equal visual weight for every block.
- **Details:** identical radius on every element, shadows on everything, borders plus shadows plus glows at once, placeholder data like "John Doe" or round numbers.
- **Visuals:** abstract blobs or stock-style gradient orbs, a mock dashboard screenshot that matches nothing real.
- **Motion:** everything fades up on scroll, hover lifts on every card, looping decorative animation that carries no meaning.

## The nine passes

1. **Spacing:** pick one scale (for example 4, 8, 12, 16, 24, 32, 48, 64) and use only it; tighter inside a group, looser between groups; consistent page and card padding.
2. **Colour:** tinted neutrals from the World line, one accent used for the main action and state, semantic colours only for meaning, contrast at least AA, dark and light both checked if both exist. Remove glows.
3. **Icons:** one set, one stroke weight, only where an icon helps scanning; drop the decorative ones; no emoji as icons.
4. **Copy:** short, specific, plain. Say what it does with a real detail or number. One primary and one secondary action per view, labelled with verbs. Remove hype words and invented proof.
5. **Type:** one or two families chosen for the Character line; a real scale (about 1.2 to 1.25 steps); body 16 px or more, line length 55 to 75 characters, weights that show hierarchy.
6. **Layout:** vary block size and weight so the eye knows where to start; text sits on calm space; align to one grid; check the phone width.
7. **Details:** one radius system, borders or shadows (rarely both), real-looking data, empty and loading states, focus rings, the Signature detail.
8. **Visuals:** the Moments get their richness: a rendered object, a chart whose colours each mean a series, a scene from the World. Use real, plausible product content.
9. **Motion:** only motion that explains something (state change, where an item went); short (150 to 250 ms), respects reduced-motion; remove decorative loops.

## Do not

Change features, flows or data; add dependencies for looks; use trend words as direction; leave glows "just a little"; claim the result is accessible without checking contrast and keyboard focus.

## Checklist before reporting

- One bright element per screen, everything else quiet.
- Spacing and type come from a scale; radius and icon set are consistent.
- Copy has no hype words or invented proof.
- The five direction lines are visible in the result and it would look wrong on a different product.
- Phone width and contrast checked.

---
Idea source (not copied): the unslop skill by Damir Sokolovsky, CC BY 4.0, https://github.com/heydamir/unslop (audit signs, direction, passes). Wording, signs list and passes here are our own; credit given in line with its licence.
