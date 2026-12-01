# Capybaras' Almanac — brand guide

![Capybaras' Almanac](png/logo-horizontal.png)

## The idea

A capybara has dozed off on an open almanac, a peach balanced on its head, under a sky with a guiding star. Capybaras are the calmest animals around, which is what the addon is for: it does the looking-up for you, so you can enjoy the game without grinding past the fun. The almanac is the book of good advice (the next step, the gear worth chasing, what to do with every item, how to make gold), the star is "your next step", and the peach is for **Peaches**, the Capybara Gang's goblin paladin. The pink bookmark ribbon is the paladin class colour.

**Tagline:** *Your next step, without the grind.*

Other tagline options we considered:
- *A calm guide for the road to 60.* Warm, but only about leveling; the addon also covers gear, bags and gold.
- *Slow down, level up.* Catchy and capybara-ish, but says less about what the addon does.

## Files

| File | Use |
|---|---|
| `icon.svg` | Primary mark. CurseForge project avatar, app-style icon, favicon. 400 × 400. |
| `icon-round.svg` | The same mark in a round frame, for places that crop avatars to a circle. |
| `logo-horizontal.svg` / `logo-horizontal-dark.svg` | Icon + wordmark side by side. README header. The `-dark` version is for dark backgrounds. |
| `logo-stacked.svg` / `logo-stacked-dark.svg` | Icon above the wordmark. Square-ish spaces, posters, Discord. |
| `banner-curseforge.svg` | 1200 × 300 header for the CurseForge description. |
| `social-preview.svg` | 1280 × 640 GitHub social preview (link previews on Discord, Reddit, etc.). |
| `palette.svg` | The colour palette at a glance. |
| `review/` | Before/after comparison of the latest icon changes (not for publishing). |
| `png/` | Ready-to-upload PNGs of all of the above. |
| `source/` | `build.py` rebuilds every SVG and PNG from `icon.svg`; edit words and colours there. |

All text in the SVGs is already converted to shapes, so they look the same everywhere without any fonts installed.

## Colour palette

![Colour palette](png/palette.png)

| Name | Hex | Use |
|---|---|---|
| Almanac Gold | `#E2B04A` | Main accent: icon frame, "ALMANAC", rules, buttons on dark. |
| Gilt Highlight | `#F5D27A` | Stars, highlights, small text on dark teal. |
| Old Gold | `#9C6B22` | Gold on light backgrounds (passes 4.5:1 on white); frame shadow. |
| Parchment | `#F6E7C1` | Book pages; wordmark and body text on dark. |
| Parchment Shade | `#E6CC93` | Page edges, cards and panels on light pages. |
| Capybara Brown | `#A2643A` | The capybara. Warm brand accent. |
| Capybara Light | `#C48A55` | Fur highlight. |
| Capybara Dark | `#6E4325` | Ears, fur shade. |
| Ink Brown | `#3B2414` | Outlines; wordmark and text on light backgrounds. |
| Dusk Teal | `#1E4650` | Main background. Calm, and makes the browns and golds glow. |
| Deep Teal | `#143039` | Darkest background, chips, shadows. |
| Teal Glow | `#2E6A75` | Centre of background gradients. |
| Peach Blush | `#F07F7C` | Peaches' peach: Peach Cream `#FFEDB5` blushing into Peach Blush and `#D2465A` on one side. Use sparingly: one small accent per layout. |
| Leaf Green | `#6FA557` | Peach leaf; "good news" accents. |
| Paladin Pink | `#F58CBA` | WoW's paladin class colour. Bookmark ribbon only. |

**Outside the game** (CurseForge, GitHub, Discord) use Dusk Teal backgrounds with Parchment text and Almanac Gold accents, or Parchment backgrounds with Ink Brown text and Old Gold accents.

**Inside the game** the addon should look like part of WoW, not like the website: WoW's own dark stone and parchment frames, WoW's gold text (`#FFD100`, `NORMAL_FONT_COLOR`), white for body text, and the player's class colour for accents. The brand shows up in-game only as the icon (minimap button, addon list) and the name.

## Typography

| Role | Font (free, SIL Open Font License) | Fallbacks |
|---|---|---|
| Wordmark | Georgia Bold, outlined in the logo files. "ALMANAC" is Georgia Bold in capitals, letter-spaced 0.44 em. | Already shapes; no font needed. |
| Headings on web pages, banners, slides | **Fraunces** (Google Fonts), semibold. Soft, storybook serif that sits well next to Georgia. | `Georgia, "Times New Roman", serif` |
| Small engraved capitals (section labels, "NEW", chips) | **Cinzel** (Google Fonts), used rarely and short. | `Georgia, serif`, in capitals with letter-spacing |
| Body text | **Nunito Sans** (Google Fonts). Rounded and friendly, very readable. | `system-ui, -apple-system, "Segoe UI", Roboto, sans-serif` |
| Tagline | Georgia Italic (or Fraunces Italic). | `Georgia, serif` italic |
| In game | WoW's own fonts (`GameFontNormal`, `GameFontHighlight` and friends). Never ship a font in the addon. | — |

The wordmark is set in Georgia, which ships with Windows and macOS. If you ever want the wordmark itself in an open-licensed font, re-set it in Fraunces Bold: change the font name in `source/build.py` once Fraunces is installed, and run it again.

## Voice and tone

The addon sounds like a calm, friendly guildmate who has played a lot: short sentences, plain words, one clear suggestion, the reason in a few words. It suggests, it never scolds. No guilt, no urgency, no "you're doing it wrong", no min-max jargon unless the player asked for it. Celebrate small wins quietly. Assume the player is new unless they say otherwise, but never talk down to them.

| Do | Don't |
|---|---|
| "Next up: hand in your 3 finished quests in Crossroads." | "You're falling behind! Turn in your quests NOW." |
| "This sells for more at the auction house than at a vendor." | "You're wasting gold by vendoring this!" |
| "No upgrade for this slot yet. Your next one comes in a few levels." | "Your gear is terrible. Farm Deadmines until it drops." |
| "We've set aside gold for your next training." | "WARNING: you can't afford training. Stop spending." |
| Description copy: "Tells you the next good thing to do, so you can enjoy the game." | "The ultimate min-max leveling optimizer. Never waste a second again." |

A few more habits:
- Say what to do first, then why: "Equip this. +12 Intellect for your spec."
- Name things the way the game does (item names, zone names, "auction house").
- Numbers come from WoW: Forever itself, never from Classic guides.
- One exclamation mark is plenty, and only for real celebrations ("Level 30!").

## Logo usage

**Clear space.** Keep empty space around any logo at least as wide as the peach: one eighth of the icon's width (50 px around a 400 px icon).

**Minimum sizes.**
- Icon: 32 px (tested at 64 and 32 px). Below that, use it only where there is no alternative.
- Horizontal logo: 280 px wide on screen.
- Stacked logo: 160 px wide on screen.

**Backgrounds.** Use `logo-horizontal.svg` and `logo-stacked.svg` on light backgrounds, and the `-dark` versions on dark ones. The icon has its own frame and works on both.

**Don't:**
- stretch, squash, tilt or rotate any logo;
- recolour the capybara, the peach or the frame, or change the teal background of the icon;
- retype the wordmark in another font, or drop the apostrophe (it's *Capybaras'*, the almanac of many capybaras);
- add drop shadows, glows, outlines or gradients on top of the logo;
- put the light logo on a dark or busy background (use the `-dark` version);
- crop the icon so the peach or the book is cut off (use `icon-round.svg` for circles);
- use the logo to suggest that Blizzard, CurseForge or the authors of other addons made or endorse Capybaras' Almanac.

## Exporting PNGs

Everything is already exported in `png/`:

| PNG | Where it goes |
|---|---|
| `icon-400.png` | CurseForge project avatar (Project settings → Avatar). |
| `icon-64.png`, `icon-32.png` | Small previews; Discord emoji. |
| `icon-round-400.png` | Places that show a round avatar. |
| `banner-curseforge.png` (and `@2x`) | Top of the CurseForge description. |
| `social-preview.png` | GitHub → repo Settings → General → Social preview → Edit → Upload. |
| `logo-*.png` | Logos at 2× size, with transparent backgrounds. |

To export again after changing anything, on a Mac:

```
python3 branding/source/build.py
```

It rebuilds every SVG from `icon.svg` and renders all PNGs at the right sizes (it needs Xcode's command line tools; run `xcode-select --install` once if it complains about `swiftc`).

Other ways:
- **Inkscape** (free, any computer): `inkscape icon.svg -w 64 -h 64 -o icon-64.png`
- **Quick Look** (Mac, square images only): `qlmanage -t -s 400 -o png icon.svg`
- **Any browser:** open the SVG, zoom to the size you want, and take a screenshot (Cmd+Shift+4 on a Mac).

**In-game icon.** The addon list currently shows WoW's own book icon (`## IconTexture` in the `.toc`). To show the capybara instead, save `icon-64.png` as an uncompressed 32-bit `.tga` (for example in GIMP, with RLE compression turned off) into the addon folder, and point `IconTexture` at it. Check it in game, because WoW is picky about texture formats.
