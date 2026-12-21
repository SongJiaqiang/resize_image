# ResizeImage

Native macOS studio utility for cropping and pixel-resizing images. Built with SwiftUI for macOS 14 Sonoma and later.

## Requirements

- macOS 14.0+
- Xcode 15.0+
- Swift 5.9+

## Open and run

1. Open `ResizeImage.xcodeproj` in Xcode.
2. Select the **ResizeImage** scheme and a Mac destination.
3. If Xcode asks for a signing team, choose your team or **Sign to Run Locally**.
4. Press **Run** (`⌘R`).

The app target links the local `ResizeImageCore` Swift package in this repository. App Sandbox is disabled so one-click export can write next to the original image.

## Tests

Core math, presets, crop geometry, and filename rules live in `Sources/ResizeImageCore` and are covered by unit tests:

```bash
swift test
```

In Xcode you can also run the same package tests from the Test navigator after opening `Package.swift`, or from Terminal on a Mac.

## Keyboard shortcuts

| Shortcut | Action |
| --- | --- |
| `⌘O` | Open local image |
| `1` / `2` | Switch Crop / Resize |
| `L` | Toggle aspect lock |
| `R` | Reset crop or scale |
| `⌘E` | One-click export to the original folder |
| `⇧⌘E` | Custom export sheet |

## Export names

Original files are never overwritten by default:

- Crop: `IMG_4820_ig-4x5_1080x1350.jpg`
- Resize: `IMG_4820_0.5x_2016x1512.jpg`
- Crop + resize: `IMG_4820_ig-4x5_0.5x_540x675.jpg`

If a file already exists, ResizeImage appends `-1`, `-2`, and so on.

## Supported formats

Load PNG, JPG, WebP, and HEIC. Export JPG (quality slider), PNG, HEIC, or WebP when the running macOS version can encode that type. If WebP encoding is unavailable, the app reports a clear error and you can switch to JPG or PNG.
