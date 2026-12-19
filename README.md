# mpv-social-guides

Real-time ASS composition grids, aspect-ratio framing masks, and social media safe-zone overlays for **mpv**.

> **Standalone:** Works completely independently on its own — no external tools or companion scripts required. When paired with **`mpv-stbx-clip`**, it automatically syncs the active crop aspect ratio and dimensions for instant visual cropping.
>
> **Note:** Built for personal use with AI assistance and shared as-is under the MIT License, without guaranteed ongoing support.

## Features

- **Real-Time ASS Overlays:** Zero re-encoding, non-destructive visual guides:
  - Rule of Thirds
  - Golden Ratio (Phi Grid)
  - Social Media UI (Reels / Shorts / TikTok safe zones)
  - Safe Zones & Symmetry / Center guides
- **Aspect Ratio Presets:** Cycle between `2.40:1 (Cinematic)`, `16:9 (Wide)`, `4:3 (Standard)`, `3:4 (Classic Portrait)`, and `9:16 (Vertical)`.
- **Auto-Scaling & Themes:** Automatically scales line thickness, margins, and labels to display/video height (`auto_scale=yes`), with customizable opacity, line styles (`solid` / `dashed` / `dotted`), and color themes.
- **Direct Crop Sync:** Broadcasts active crop ratios and dimensions (`update-crop-ratio`, `update-crop-dims`) for companion clippers like `mpv-stbx-clip`.

## Requirements

- **mpv 0.35+** (minimum) / **mpv 0.42+** (recommended) — [Official Website](https://mpv.io/) · [Downloads / Installation](https://mpv.io/installation/) · [Direct Release v0.42.0](https://github.com/mpv-player/mpv/releases/tag/v0.42.0)
- Optional (recommended): [uosc](https://github.com/tomasklausen/uosc) for interactive guide & ratio menus

## Installation

1. Copy `social_guides.lua` into your mpv `scripts/` folder.
2. Copy `social_guides.conf` into your mpv `script-opts/` folder.
3. Restart mpv.

## Adding Buttons to `uosc.conf` & `input.conf`

### `script-opts/uosc.conf` (`controls=`)
```ini
command:grid_on:script-binding open-guides-menu?Social Guides
command:aspect_ratio:script-binding open-ratio-menu?Aspect Ratio
```

### `input.conf`
```ini
CTRL+SHIFT+g          script-binding open-guides-menu             #! Studio > Guides > Open Menu
ALT+g                 script-binding disable-guides               #! Studio > Guides > Show / Hide
g                     script-binding cycle-composition-guide      #! Studio > Guides > Next Guide
SHIFT+g               script-binding cycle-composition-guide-back #! Studio > Guides > Previous Guide
CTRL+ALT+r            script-binding open-ratio-menu              #! Studio > Guides > Ratio & Resolution
CTRL+g                script-binding cycle-aspect-ratio           #! Studio > Guides > Cycle Aspect Ratio
ALT+SHIFT+g           script-binding cycle-color-theme            #! Studio > Guides > Cycle Color Theme
CTRL+ALT+g            script-binding toggle-margin-only           #! Studio > Guides > Margin Only
```

## Works Great With (Optional Companion Scripts)

- [**mpv-stbx-clip**](https://github.com/Aimad-LQ/mpv-stbx-clip) — Automatically receives your active aspect ratio and framing dimensions from `social_guides.lua` to cut and crop that exact frame with FFmpeg/NVENC.

## License

MIT License — see [LICENSE](LICENSE).
