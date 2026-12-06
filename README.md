# LockMusic18 (v2.0.0 — Full iOS 18 Lock Screen)

Complete modern iOS 18 Lock Screen experience for iOS 6 (32-bit `armv7`, tailored for iPhone 4S & iPhone 5).

## Features
- **Full-Screen Wallpaper**: Cleanly hides the bulky iOS 6 dark clock box, Slide-to-Unlock bar, giant album art, and giant green charging battery.
- **Bold iOS 18 Clock & Localized Date**: Padlock icon, localized date (`Chủ Nhật, 6 tháng 12`), and crisp bold rounded clock floating directly over your wallpaper.
- **Live Lock Screen Widgets Row**:
  - **Battery Pill** with live percentage, charging bolt, and progress bar.
  - **Weather Circles** reading live data from `Weather.framework` / WeatherX (temperature, vector weather icon, High/Low — with clean Calendar fallback if cache is empty).
- **Frosted Glass Now Playing Music Card**:
  - 1:1 aligned blurred wallpaper backdrop, animated 6-bar waveform, interactive pill scrubber, Play/Pause/Prev/Next, AirPlay & inline volume slider.
  - Smooth `0.48s / 0.44s` tap-to-expand **Full-Screen Album Art** mode (keeps expanded seamlessly across track skips with cross-dissolve).
- **Zero-Freeze Unified Notification Scroll**:
  - Notifications sit cleanly below the Music Card; scrolling up smoothly pushes the Music Card & Widgets upward so you can read the full notification list without layout-loop freezes.
- **Bottom iOS 18 Controls**:
  - **Real LED Flashlight** toggle (illuminates solid white when torch is ON).
  - **Camera** shortcut button.
  - **Swipe-Up Home Bar** to unlock smoothly (compatible with stock iOS 6 Passcode and `Passcode18`).

## Note
Uninstall any external Lock Screen weather tweaks (e.g. Forecast / LockWeather) to avoid visual overlap.

## Build (GitHub Actions / Theos)
- `TARGET = iphone:clang:10.3:6.0`
- `ARCHS = armv7`
- `THEOS_PACKAGE_COMPRESS = gzip`
