# Epic Prestige — Garmin Epix (Gen 2) 47mm Watch Face

A premium, luxury-chronograph-inspired analog watch face for the **Garmin Epix
(Gen 2)**, 47mm AMOLED (416×416, device id `epix2`), built with the Connect IQ
SDK (Monkey C).

## What makes it premium

- **AMOLED-native design** — true-black background, no wasted light, tuned
  for the always-on OLED panel.
- **Baked "sunburst" dial** — the brushed-metal radial texture, vignette,
  chapter ring, and applied hour indices are rendered once into an offscreen
  `BufferedBitmap` and simply blitted every frame, instead of being redrawn
  (and re-costing battery) every second.
- **Six built-in themes** — Onyx & Gold, Rose Gold, Sapphire Blue, Titanium
  Silver, Emerald Racing, Carbon Sport — switchable from the on-device
  settings menu or the Garmin Connect app, no reinstall needed.
- **Faceted dauphine hands** with a genuinely sweeping second hand, drawn
  efficiently via `onPartialUpdate` with a clipped-region redraw so it
  doesn't burn power redrawing the whole face every second. Automatically
  falls back to a static face if the system reports the power budget is
  exceeded (`onPowerBudgetExceeded`), so it always stays store-compliant.
- **Data rings**: battery level (color-coded), step-goal progress, live
  heart rate (from `SensorHistory`), and current temperature (from
  `Weather`) — all optional, toggle "Show Data Rings" off for a clean
  dress-watch look.
- **Recessed date window** at 3 o'clock, **decorative moon-phase indicator**
  at 9 o'clock (real synodic-month calculation, not a static asset).
- **Burn-in-safe Always-On mode** — when the system reports
  `requireBurnInProtection`, the face switches to a minimal, low-brightness
  digital readout instead of the full bright dial, per Garmin's AMOLED
  design guidelines.

## Project layout

```
garmin-epix2-watchface/
├── manifest.xml                  # app id, epix2 product target, permissions
├── monkey.jungle                 # build config
├── source/
│   ├── EpicPrestigeApp.mc         # Application entry point
│   ├── EpicPrestigeDelegate.mc    # WatchFaceDelegate (power-budget handling)
│   ├── EpicPrestigeView.mc        # all rendering logic
│   └── Theme.mc                   # the 6 color themes
└── resources/
    ├── strings/strings.xml
    ├── properties/properties.xml  # default setting values
    ├── settings/settings.xml      # on-device / Garmin Connect settings menu
    └── drawables/
        ├── drawables.xml
        └── launcher_icon.png
```

## Building & running it

This container doesn't have the Garmin Connect IQ SDK installed, so the code
here has been written carefully against the documented Monkey C / Connect IQ
4.x APIs but has **not** been compiled or run in the simulator. Before you
ship it, build it once locally:

1. Install the **Connect IQ SDK Manager** and, inside it, the SDK + the
   **Epix (Gen 2)** device (Garmin's docs: https://developer.garmin.com/connect-iq/sdk/).
   The easiest path is the **Monkey C extension for VS Code**, which bundles
   the SDK Manager UI.
2. Generate a developer key once (SDK Manager does this, or):
   ```
   openssl genrsa -out developer_key.der 4096
   ```
3. Compile:
   ```
   monkeyc -f monkey.jungle -o bin/EpicPrestige.prg \
     -y /path/to/developer_key.der -d epix2
   ```
4. Run in the simulator:
   ```
   connectiq &            # launches the simulator
   monkeydo bin/EpicPrestige.prg epix2
   ```
5. Sideload to a physical watch: connect the Epix (Gen 2) over USB (Mass
   Storage mode) and copy `bin/EpicPrestige.prg` into
   `GARMIN/APPS/`, or use the SDK's device-push button in VS Code.

If the SDK reports the device id `epix2` as unrecognized (Garmin
occasionally renames device ids between SDK releases), open the SDK
Manager's device list and swap the id in `manifest.xml`'s `<iq:product id=".."/>`
to whatever it lists for "Epix (Gen 2), 47mm".

### Things worth a look in the simulator before you ship

- The battery/step arc **angle constants** in `EpicPrestigeView.drawDial()`
  and `drawComplications()` (the `200, 340` / `20, 160` pairs, and the
  matching label angles) were chosen from the documented `Dc.drawArc`
  convention but not visually verified — nudge them a few degrees in the
  simulator if the arcs don't sit exactly where you want.
- Swap in a custom TrueType/OTF font (via `resources/fonts`) instead of the
  system fonts used here (`Graphics.FONT_XTINY`, `FONT_NUMBER_MEDIUM`) for
  an even more distinctive numeral style — the SDK converts `.ttf`/`.otf` at
  build time.

## Customizing

All user-facing options live in `resources/settings/settings.xml` /
`resources/properties/properties.xml`:

| Setting | Values |
|---|---|
| Dial Theme | Onyx & Gold, Rose Gold, Sapphire Blue, Titanium Silver, Emerald Racing, Carbon Sport |
| Sweep Seconds Hand | on/off |
| Show Data Rings | on/off |
| Temperature Unit | °C / °F |
| Time Format | 12h / 24h |

To add a 7th theme, add a case to each function in `source/Theme.mc`, a
string + list entry in `strings.xml`/`settings.xml`, and bump the
`ColorTheme` property's implicit range.

## Permissions used

- `SensorHistory` — recent heart-rate samples for the HR complication.
- `Weather` — current temperature for the temperature complication.

Both are read defensively (`Toybox has :X` checks, null checks) so the face
degrades gracefully — it will not crash — on devices/firmware where either
API is unavailable; those complications just stay blank.
