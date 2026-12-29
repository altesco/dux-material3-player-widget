# Material 3 Player Widget

An Android 16 / Material 3 YouTube Music-style desktop media widget for [Dux Shell](https://github.com/duxlabs-dev/dux-shell). It uses DMS's built-in MPRIS and artwork stack (`MprisController`, `TrackArtService`, `MediaAccentService`).

Any MPRIS player works: YouTube Music, Spotify, Firefox/Chromium tabs, VLC, mpv, and so on.

<p align="center">
  <img src="screenshots/circle.jpg" width="220" alt="Circle shape with rhythm indicator" />
  <img src="screenshots/squircle.jpg" width="220" alt="Squircle shape with album art colors" />
</p>

<p align="center">
  <img src="screenshots/demo_1.gif" width="220" alt="Animated demo 1" />
  <img src="screenshots/demo_2.gif" width="220" alt="Animated demo 2" />
</p>

## Features

- Album art clipped to official AndroidX `MaterialShapes` silhouettes (Circle, Squircle, Rounded square, Square, Hexagon, Cookie 9-sided, Clover 4-leaf, and Dynamic)
- Dynamic rhythm mode: the album cover morphs and rotates smoothly through Material 3 Expressive shapes to the beat
- Top-right circular rhythm indicator with morphing M3 Expressive shapes that collapses into its own center on pause and can be toggled off
- Overlapping bottom-left play/pause button with animated bar-to-triangle morphing and adjustable icon corner radius
- Optional smooth rotation for the Cookie shape (pauses in place with playback)
- Color themes: System Material You, soft Album Art containers, vibrant Album Art accent, or custom colors
- Real-time tempo-locked beat detection via `parec` + `libaubio` (no pip packages or compilation required)
- Mouse wheel over the cover adjusts system volume
- Configurable left-click command (defaults to opening the media player in the DMS panel)

## Requirements

- Dux Shell >= 2.0.0
- An MPRIS-compatible media player
- Optional (for beat detection / Dynamic mode): `python3`, `aubio` (`libaubio.so.5`), and `parec` (PipeWire/PulseAudio)

## Installation

```bash
git clone https://github.com/altesco/dux-material3-player-widget.git \
    ~/.config/dms/plugins/m3PlayerWidget

dms ipc call plugin-scan scan
dms ipc call plugins enable m3PlayerWidget
```

Then open **Settings → Widgets** and place **Material 3 Player Widget** on your desktop.

## Configuration

| Setting | Default | Description |
| --- | --- | --- |
| Widget Shape | `Circle` | Silhouette for the album cover (`Circle`, `Squircle`, `Rounded square`, `Square`, `Hexagon`, `Cookie`, `Clover`, `Dynamic`) |
| Rotate Cookie Shape | `on` | Smoothly spin the Cookie frame while music plays |
| Buttons Color Theme | `System Theme` | `System Theme`, `Album Art (Soft Container)`, `Album Art (Vibrant Accent)`, or `Custom Color` |
| Custom Button Color | `#D8E2FF` | Play/pause and badge background when using `Custom Color` |
| Custom Icon Color | `#2E476E` | Play/pause and badge icon color when using `Custom Color` |
| Icon Corner Radius | `65%` | Corner rounding for the play/pause icon (`0%`–`100%`) |
| Show Rhythm Indicator | `on` | Show the top-right beat badge (hidden automatically in `Dynamic` mode) |
| Click Action Command | `dms ipc call dash toggle media` | Command run on clicking the cover (empty to disable; includes a Reset to Default button) |
| Hide When Idle | `off` | Hide the widget when no MPRIS player is active |

## License

MIT
