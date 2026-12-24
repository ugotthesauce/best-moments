# best moments · soft bloom design handoff

This is the look zoë chose for best moments (a Mac app): **soft bloom**, part of her **Pearlescent** style. Follow it exactly. When something here doesn't cover a case, ask zoë and show her a mockup before changing code.

**Preview files that come with this:** soft-bloom-main-screen.html and soft-bloom-top-moments.html. Open them in a browser to see the two screens, and read their CSS for exact values. They are mockups (HTML), not app code. The real app is SwiftUI, so match the look, not the HTML.

## 1. The big idea: layers that take turns

Every screen is built from four layers. Each layer alternates between **shimmer** (soft pastel color blooms) and **frosted** (matte, fogged white glass). Never put shimmer on shimmer or frosted on frosted.

| layer | what it is | looks like | used for |
|---|---|---|---|
| 0 | background | **shimmer**, the richest and darkest layer, with several pastel blooms | the whole window behind everything |
| 1 | panels | **frosted glass**, white at 70% with blur and a faint grain | sidebar, center panel, right panel (they float with gaps between them) |
| 2 | boxes inside panels | **shimmer**, a lighter, softer version of the background | drop area, sample row, option groups, selected nav item, moment cards, timeline track, clip scrubber track, segmented-control tracks |
| 3 | controls on top | **frosted white**, the lightest thing on screen | every button, chip, text box, icon tile, selected segment, timeline markers, video overlay labels |

Contrast comes from the layers taking turns, not from loud colors.

## 2. Colors

### Layer 0: background shimmer (CSS)
```css
background:
  radial-gradient(38% 55% at 8% 18%,  #f2b9c4 0%, transparent 70%),  /* rose bloom */
  radial-gradient(40% 50% at 92% 12%, #f5e3c3 0%, transparent 70%),  /* vanilla bloom */
  radial-gradient(45% 55% at 70% 95%, #f5c9a4 0%, transparent 70%),  /* peach bloom */
  radial-gradient(35% 45% at 30% 92%, #b7dccb 0%, transparent 70%),  /* mint bloom */
  radial-gradient(30% 40% at 55% 40%, #f3e3a9 0%, transparent 75%),  /* butter bloom */
  linear-gradient(135deg, #e7b8bd 0%, #e9c6b3 50%, #e9d8cc 100%);   /* base wash, warm vanilla on the right */
```

### Layer 1: frosted panel
```css
background: rgba(255,255,255,0.70);
backdrop-filter: blur(30px) saturate(1.15);
border: 1px solid rgba(255,255,255,0.75);
box-shadow: inset 0 1px 0 rgba(255,255,255,0.6), 0 18px 40px rgba(150,90,100,0.16);
border-radius: 20px;
/* plus a very faint white noise/grain overlay (about 35% opacity, soft-light blend) so it reads as fogged glass */
```

### Layer 2: inner shimmer
```css
background:
  radial-gradient(60% 80% at 0% 0%,    #fbe3e8 0%, transparent 70%),
  radial-gradient(60% 80% at 100% 0%,  #fbf0db 0%, transparent 70%),
  radial-gradient(70% 90% at 80% 100%, #fbe7d8 0%, transparent 70%),
  radial-gradient(60% 80% at 15% 100%, #e1f1e8 0%, transparent 70%),
  linear-gradient(135deg, #fbeef0, #f7f1ea 50%, #f8f1e6);
border: 1px solid rgba(255,255,255,0.70);
```

### Layer 3: frosted white controls
```css
/* regular control */
background: rgba(255,255,255,0.84);
backdrop-filter: blur(16px);
border: 1px solid rgba(255,255,255,0.90);
box-shadow: 0 1px 2px rgba(40,30,40,0.06), 0 4px 12px rgba(40,30,40,0.06);

/* main action (choose a video, export clip, open video at the bottom, selected chip) */
background: rgba(255,255,255,0.94);
border: 1px solid #ffffff;
box-shadow: 0 1px 2px rgba(40,30,40,0.08), 0 8px 22px rgba(40,30,40,0.10);
```
The main action is never darker. It stands out by being whiter, a little bigger and bolder.

### Text colors
| name | hex | use |
|---|---|---|
| ink | `#2a2229` | headings, button text, selected items |
| body | `#3f363d` | nav items, body text |
| label | `#5d5259` | small section labels |
| soft | `#62575f` | secondary text on shimmer boxes |
| muted | `#72686f` | captions, counts, icons |
| on mac dot | `#5f9b72` | the small green "original on mac" dot only |

Dark ink on light frosted or pastel shimmer is what keeps the contrast readable.

## 3. Type

- **Font:** Plus Jakarta Sans (Google Fonts), falling back to the Apple system font. No serif fonts anywhere.
- **All words lowercase**, including buttons, titles and labels.
- **One italic accent word** per headline, same font, italic, weight 700, same ink color (not a different color). Example: drop a video *here*, your *best* moments.

| element | size | weight | letter-spacing |
|---|---|---|---|
| drop area headline | 42px | 750 | -1.6px |
| panel titles (your video, find best moments) | 15px | 700 | -0.2px |
| right panel title on top moments (your best moments) | 17px | 750 | -0.4px |
| app name in sidebar | 14.5px | 700 | -0.3px |
| body, nav, buttons | 13.5–14px | 500–650 | 0 |
| small labels | 12px | 650 | 0.1px |
| captions | 11.5–12.5px | 400–500 | 0 |

## 4. Shape and spacing

- Window padding and gap between the three floating panels: **14px**.
- Panel corner radius **20px**. Inner boxes **13–19px**. Buttons, text boxes and segmented controls **11px**. Chips and overlay labels are fully round.
- Sidebar width about **200–214px**. Right panel width **330px**. The center panel takes the rest.
- Button heights: regular **36–38px**, main action **44px**.
- Icons: thin line icons, 1.7px stroke, 16px. The app icon is a frosted white rounded square with a small play-screen icon in ink.

## 5. Screens

### Main screen (no video yet)
- **Sidebar (frosted panel):** app icon tile and "best moments", with "one video at a time" under it. Then "workspace" and the nav: your video (selected, sitting on a shimmer pill with its icon in a frosted tile), top moments, saved clips 0, set the vibe. At the bottom: export folder ↗, a shimmer box saying "original on mac · only the clips you export get their own files.", and "best moments for mac".
- **Center panel (frosted):** a header with "your video" and an "open video" frosted button. Then a big **shimmer drop area** with a frosted upload icon tile, the headline "drop a video *here*", the line "get up to four short clips. you choose what to keep." and a main frosted button "choose a video". Below it is a shimmer row for the "golden hour" sample (illustrated sample · 1:44) with a frosted "try sample" button, then the line "opening a video never starts a review." with a lock icon.
- **Right panel (frosted):** "find best moments" heading. Below it:
  - a shimmer box "choose one video · drop it here or open a file"
  - a shimmer group with "what should i look for? (optional)", a frosted text box and chips (cute & flirty, natural, best visuals selected)
  - a shimmer group "how many?" (best one / up to 3 / up to 4 selected)
  - a shimmer group "clip length" (5–15 seconds selected / 15–30 seconds)
  
  At the bottom are "chatgpt / on this mac", the openai note, and a full-width main frosted button "open video". In each segmented control, the track is shimmer and the selected segment is frosted white.

### Top moments screen
- **Sidebar:** same as the main screen, but "top moments 4" is the selected item.
- **Center panel:** header "golden hour.mp4" with an "open video" button. The video player keeps the video's own true colors, with no tint. Frosted overlay pills sit on it: "previewing moment 4 · 10s", "10s clip", "1:31.5 – 1:41.5" and "sound off", plus a round frosted play button in the middle. Under the player: "balloon at dusk · moment 4 · top choice · 10s" and a "full video" link. The **timeline** is a shimmer track with frosted white moment markers 1–4. The selected moment is the whitest and has a thin ink outline. Under it: "0:00 · selected 1:31.5 – 1:41.5 · 1:44". Under that is the **clip scrubber** for the selected moment, labeled "this moment": a thin shimmer track from 1:31.5 to 1:41.5, with a frosted white fill for what has played, a round frosted white handle, and a small frosted bubble showing the current time (1:35.2). Clicking or dragging anywhere on it jumps to that exact time inside the clip. At the bottom: a frosted play button, "replay", the hint "space to play or pause · click a clip’s line to jump anywhere in it." and "first moment →".
- **Right panel:** "your *best* moments" with a frosted "4 moments" chip. There are four **shimmer moment cards**, each with a thumbnail, "moment n", a title and a time range. The selected card (moment 4 · top choice) has a white inner ring and a frosted note box with its description. Under the cards: "chatgpt · visual choices only · audio wasn't reviewed". At the bottom is a shimmer box with "moment 4 of 4 · 10s" and two frosted buttons, "keep clip" and "export clip" (main). Under that: "adjust start & end" and "change the vibe" links.

## 6. Changes zoë asked for (must-haves)

- **No word "pick" anywhere in the app.** That covers buttons, labels, menus, help text, alerts, settings and accessibility labels. Use "moment" in most places, "choice" for the favorite ("top choice") and "clip" for the video file. Examples: top picks → top moments, pick 4 → moment 4, 4 picks → 4 moments, first pick → first moment, top pick → top choice, picks only → choices only.
- **Jump anywhere inside a clip.** While a moment is playing or paused, clicking or dragging on its scrubber (and on the selected moment's block in the timeline) moves playback to that exact time inside the clip. It needs a visible handle, the current time while dragging, and arrow keys to step through it for keyboard and VoiceOver users.

## 7. Rules for the AI building this

1. Match these colors, sizes and radii exactly. Don't invent new colors.
2. Never use hot pink, strong pink, magenta or purple. Any pink is pastel and light.
3. Buttons and controls are always lighter than what's behind them: frosted white, never black or dark.
4. Keep the layers taking turns: shimmer, frosted, shimmer, frosted. Never stack the same layer twice.
5. Frosted means matte fogged glass: no gloss, no shiny highlights, no glow, no bright rims, no sparkles, nothing puffy or plastic.
6. No plain flat white boxes. Every box is either frosted glass or shimmer.
7. All words lowercase. No serif fonts. One italic accent word per headline at most.
8. Videos and thumbnails keep their real colors. Never tint media.
9. Keep text dark ink on light layers so it stays easy to read.
10. Don't add a logo with a pink circle or sparkles.
11. Never use the word "pick" in the app.
12. Show zoë a screenshot or mockup before you change code, every time.
