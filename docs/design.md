# Design

- `design/screens/`: every screen as a PNG, numbered, per theme and mode. **This is the source of truth for looks.**
- `design/prototypes/`: three working motion prototypes. Open them in any browser, no internet needed.
- `design/source/`: the design files, for exact sizes and colours. They are not app code. They need the design tool to run.
- Online: https://claude.ai/artifact/5QnwWseu6rYibzEEaT7oRj (private to Pritam)

Phone screens are drawn at 390 x 844 and must adapt to other sizes. Names, numbers and the song are sample data.

## Phone themes

Fonts: **Outfit** for Lit keys, **Bricolage Grotesque** for Colour blocks. Both are open source (OFL). Bundle them and their licences.

| | Lit dark | Lit light | Blocks light | Blocks dark |
|---|---|---|---|---|
| Background | `#0A0B0D` | `#E9ECF1` | `#E4E7EC` | `#101216` |
| Surface | `#1C1F25` | `#FFFFFF` | `#FFFFFF` | `#23262D` |
| Text | `#FFFFFF` | `#14151A` | `#14151A` | `#FFFFFF` |
| Muted text | `#B4BAC5` | `#4A4E57` | `#4A4E57` | `#B4BAC5` |
| Main button | `#FFFFFF` on it `#0A0B0D` | `#14151A` on it `#FFFFFF` | `#14151A` on it `#FFFFFF` | `#FFFFFF` on it `#14151A` |
| Good | `#2BE08A` | `#0B6B3F` | `#0B6B3F` | `#BDEB4B` |
| Bad | `#FF8F85` | `#B3172F` | `#B3172F` | `#FF9DB5` |
| Corner radius | 22 | 22 | 26 | 26 |

**Button colours.** The user picks one colour name. Lit keys fills the whole key. Colour blocks colours only the icon.

| Name | Lit fill / text | Blocks icon, light | Blocks icon, dark |
|---|---|---|---|
| Blue | `#1677FF` / `#FFFFFF` | `#1D5FE0` | `#7FA8FF` |
| Green | `#10B26C` / `#04150D` | `#0B7A48` | `#4FD69C` |
| Orange | `#FF8A00` / `#1F0F00` | `#B84A00` | `#FFB25C` |
| Pink | `#F0417C` / `#22030D` | `#C2185B` | `#FF8DB6` |
| Cyan | `#19C5DB` / `#02181B` | `#00728A` | `#5ADCEC` |
| Dark (risky) | `#2A2D34` / `#FF7A6B` | `#8E0F36` on `#FFD3DE` | `#FFB3C4` on `#4A1626` |

Colour blocks tiles: CPU `#FFC933`, song `#FF5C38`, containers `#2B46E5` with white text, volume and live mic `#BDEB4B`.

Icons are 24 x 24 outline icons, about 2.2 stroke, round ends. Paths are in `design/source/`.

## Desktop app

Outfit. Dark: background `#0F1115`, surface `#1A1D23`, raised `#262A32`. Light: `#E9ECF1`, `#FFFFFF`, `#D8DDE6`.
Top menu: Buttons, Templates, Phones, Activity, Settings.

## Motion

Most moves take 100 to 450 ms. Nothing delays a press. Spring curve: `cubic-bezier(.3, 1.45, .5, 1)`. Exact values are in `design/source/motion.js`.

| Moment | Behaviour |
|---|---|
| Press | Lit keys: scale .93 in 90 ms and the glow flares. Colour blocks: squash to 1.05 x .9, then spring back. Short vibration. |
| Running | A short arc circles the key every .9 s until the command ends |
| Worked | Icon pops into a tick for .95 s |
| Failed | Shake for .42 s, red with a cross for 2.6 s |
| Second tap | Red, "Tap again", border drains over 4 s, then resets |
| Hold to lift | After 320 ms: scale 1.1, shadow, tilts up to 9 degrees while moving. Other keys shrink to .95. A dashed outline shows the landing place. |
| Drop | Springs into place in .42 s |
| Swipe | The page follows the finger and changes after 55 px. The tab highlight follows too. Rubber band at the ends. |
| Connect | Keys dim, then return one after another, 55 ms apart |
| Numbers | CPU glides over .6 s |
| Volume | Bar swells slightly while held |
| Mic | The mute line draws itself |
| Music | Record (Colour blocks) or sound bars (Lit keys) move only while playing |
| Theme or mode change | Quick crossfade. Not in the prototype. |

Nothing loops when idle except the music animation. With "Remove animations" on, use simple fades or colour changes.
In the desktop editor, a drag starts after 6 px. Alt and an arrow key moves a focused button.

## Not drawn yet

- Typing an address by hand
- Editing one computer (rename, connection, remove)
- Choosing an icon
- Opening the result of a failed press from its key (tap the red key)

Reuse the existing layouts and show Pritam before building them.

The Connect screen says "Android and iPhone" and "Android only". Drop those labels for the Android-only version.
