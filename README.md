# LockMusic18 (v1.0.0)

Modern iOS 17/18 frosted-glass Lock Screen Now Playing music card for iOS 6 (32-bit `armv7`, tested for iPhone 4S).

## Features
- **True Frosted Glass Card** floating cleanly right above the iOS 6 `Slide to unlock` (`mở khóa`) bar, leaving your Lock Screen clock/weather bar and wallpaper face completely uncovered.
- **1:1 Aligned Blurred Wallpaper Backdrop** via hardware-accelerated `vImageBoxConvolve_ARGB8888`, tinted gently by album artwork with a crisp `0.5pt` Retina specular glass edge.
- **Complete Now Playing Controls** (works with Music.app and third-party audio apps via `SBMediaController` + `MPMusicPlayerController`):
  - Rounded album artwork (tap to smoothly expand/collapse large cover art).
  - Bold title & translucent artist labels + live animated 6-bar waveform.
  - Interactive pill scrubber (expands smoothly while dragging, live elapsed & remaining timestamps).
  - Vector Retina `@2x` Previous / Play-Pause / Next buttons + AirPlay / inline Volume bar toggle.
- **Native iOS 6 Integration**:
  - Automatically hides stock iOS 6 giant square album artwork and legacy top media bar (preserving Forecast/LockInfo weather bars).
  - Automatically pauses progress timers & waveform animation when screen dims to save battery.

## Build (GitHub Actions / Theos)
- `TARGET = iphone:clang:10.3:6.0`
- `ARCHS = armv7`
- `THEOS_PACKAGE_COMPRESS = gzip`
