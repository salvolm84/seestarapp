<div align="center">
  <img src="docs/icon.png" width="180" alt="Seestar Manager icon" />

  # Seestar Manager

  A native SwiftUI macOS app for managing FITS files captured by the
  **ZWO Seestar S30 Pro** smart telescope.
</div>

---

When you plug the Seestar into your Mac it mounts as an external drive
named `Seestar`. Seestar Manager scans that drive, groups every raw `.fit`
exposure into capture sessions, and lets you copy or delete a whole
session in one click — without first opening Finder, sorting by
filename, or remembering which night was which.

## Features

- **Header-only FITS parsing.** Reads just the primary HDU header from
  each `*_sub/*.fit` — never the full 50 MB. Extracts `DATE-OBS`,
  `EXPTIME`, `OBJECT`, `FILTER`, `IMAGETYP`, `GAIN`, `CCD-TEMP`,
  `INSTRUME`, `TELESCOP`.
- **Session grouping.** Frames more than 2 hours apart start a new
  session, so a night that crosses midnight stays together.
- **Per-target reference thumbnails.** Fetched from Wikipedia's REST
  summary API with automatic name normalization (`M 51` → `Messier_51`,
  `C 6` → `Caldwell_6`, `NGC 7000`, `IC 1396`, …) and disk-cached under
  `~/Library/Caches/SeestarManager/thumbs`.
- **Drive usage.** Free / total space on the Seestar with a usage bar,
  plus on-disk size of every `*_sub` folder and every session.
- **Copy to Mac.** Pick a destination folder; files copy with a live
  byte-level progress bar (`23 of 42 files · 1.2 GB of 2.5 GB`) into a
  date-named subfolder (`20260425_2251-2343`).
- **Delete from Seestar.** Permanently removes every FITS file and its
  matching JPEG preview sidecars for a session, after an explicit
  confirmation dialog. Drive usage refreshes automatically.
- **LP filter callout.** Sessions captured with the light-pollution
  filter get a dark-red border and a small `LP` badge so you can spot
  mixed-filter targets at a glance.
- **Real scan progress.** "Scanning M 51 · target 3 of 12 · 145 frames"
  with a determinate progress bar in the sidebar.

## Screenshots

The sidebar shows every target with a reference thumbnail, frame count,
total exposure, and on-disk size. The detail pane breaks a target into
sessions with full metadata and per-session actions.

## Requirements

- macOS 14 or later
- Apple Silicon (arm64)
- Seestar S30 Pro mounted at `/Volumes/Seestar` (the default name)

## Install

Grab `SeestarManager-v1.0.zip` from the
[latest release](https://github.com/salvolm84/seestarapp/releases/latest),
unzip, and drop `SeestarManager.app` into `/Applications`.

The binary is **unsigned and unnotarized**, so the first launch needs a
right-click → *Open* (or a single trip through System Settings →
Privacy & Security).

## Build from source

```bash
git clone https://github.com/salvolm84/seestarapp.git
cd seestarapp
./build.sh
open build/SeestarManager.app
```

`build.sh` runs `swift build -c release --arch arm64`, lazily
regenerates the `.icns` (`tools/make_icon.sh`) if missing, and assembles
the `.app` bundle under `build/`.

## Project layout

```
.
├── Package.swift                 # SPM executable, macOS 14+
├── Resources/Info.plist          # CFBundle metadata, AppIcon ref
├── Sources/SeestarManager/
│   ├── App.swift                 # @main + WindowGroup
│   ├── ContentView.swift         # Split view, sidebar, drive footer
│   ├── TargetDetailView.swift    # Session cards, copy/delete UI
│   ├── TargetThumbnail.swift     # Wikipedia thumb tile
│   ├── Library.swift             # @Observable state: scan, copy, delete
│   ├── Scanner.swift             # *_sub walk + FITS parse + grouping
│   ├── FitsHeader.swift          # 80-char card header reader
│   ├── SkyImageStore.swift       # Wikipedia REST + on-disk cache
│   └── Models.swift              # Target / Session / FitsFrame / progress
├── tools/
│   ├── make_icon.swift           # Core Graphics icon renderer
│   └── make_icon.sh              # PNG → iconset → .icns
└── build.sh                      # Compile + assemble .app
```

## Acknowledgements

- Reference object thumbnails are served by the
  [Wikipedia REST API](https://en.wikipedia.org/api/rest_v1/) and are
  licensed individually by their authors on Wikimedia Commons.
- FITS metadata is extracted directly from the files produced by the
  Seestar S30 Pro firmware; no third-party FITS library is used.
