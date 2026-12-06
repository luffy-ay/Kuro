<div align="center">

<img src="assets/icon/logo_mark.png" alt="Kuro Emblem" width="110" />

# Kuro

### Unofficial Windows Desktop (PC) Fork of Zangetsu

Watch anime, movies, series, live TV, and read manga & novels natively on **Windows 10/11 (x64)** — built with Flutter, Win32, `libmpv`, and a customizable **Obsidian & Ember** desktop shell.

<p>
  <img src="https://img.shields.io/badge/Platform-Windows%2010%2F11%20(x64)-0078D4?style=for-the-badge&logo=windows&logoColor=white" alt="Platform Windows" />
  <img src="https://img.shields.io/badge/Flutter-3.44.7-02569B?style=for-the-badge&logo=flutter&logoColor=white" alt="Flutter 3.44.7" />
  <img src="https://img.shields.io/badge/License-GPL--3.0%20(%2B%20Sec.%207)-FF6B35?style=for-the-badge" alt="GPL-3.0 License" />
  <img src="https://img.shields.io/badge/Upstream-Spyou%2FZangetsu-1C202B?style=for-the-badge&logo=github" alt="Upstream Spyou/Zangetsu" />
</p>

> **Fork & Attribution Notice:** **Kuro** is an **independent, unofficial Windows PC fork** of [**Zangetsu**](https://github.com/Spyou/Zangetsu) created by [**Spyou**](https://github.com/Spyou).
> It uses a distinct name, emblem (`KuroMark`), splash (`ApertureSplash`), and desktop shell in compliance with GPL-3.0 Section 7 Additional Terms, and is **not affiliated with, endorsed, or supported by upstream Zangetsu**.

</div>

---

## Table of Contents

- [Visual Showcase](#visual-showcase)
- [What Changed for PC & Kuro](#what-changed-for-pc--kuro)
- [How It Was Built & How It Works](#how-it-was-built--how-it-works)
- [Desktop Keyboard & Mouse Controls](#desktop-keyboard--mouse-controls)
- [Windows Feature Parity](#windows-feature-parity)
- [Building from Source (Windows)](#building-from-source-windows)
- [Running Tests & Analysis](#running-tests--analysis)
- [Credits, License & Disclaimer](#credits-license--disclaimer)

---

## Visual Showcase

### Obsidian & Ember Desktop Workspace

<p align="center">
  <img src=".github/screenshots/home-sidebar.png" alt="Kuro Desktop Home with Left Sidebar" width="100%" />
</p>

### Desktop Navigation & Live Theme Switching

Switch instantly between a **Left Sidebar**, **Top Bar**, or **Floating Dock**, plus live corner roundness, surface contrast, density, and custom accent colors without restarting the app:

| Left Sidebar · Balanced Glass · Ember | Top Bar · Outlined Sharp · Cyan |
| :---: | :---: |
| <img src=".github/screenshots/home-sidebar.png" alt="Left Sidebar Layout" /> | <img src=".github/screenshots/home-topbar.png" alt="Top Bar Layout" /> |

### Brand Identity & Boot Animations

| `ApertureSplash` Boot Reveal | Icon, Splash & Home Banner Customizer |
| :---: | :---: |
| <img src=".github/screenshots/boot-aperture.png" alt="Aperture Splash Animation" /> | <img src=".github/screenshots/settings-app-face.png" alt="App Face Customizer" /> |

### Live UI & Navigation Customization

| Appearance, Hex Accent & Surface/Shape | Navigation Layout & Liquid Glass Tuning |
| :---: | :---: |
| <img src=".github/screenshots/settings-appearance.png" alt="Appearance Settings" /> | <img src=".github/screenshots/settings-nav-layout.png" alt="Navigation Bar Settings" /> |

### Player HUD Customization & Upstream Attribution

| Configurable Video Player Controls | About Screen (`Powered by Zangetsu`) |
| :---: | :---: |
| <img src=".github/screenshots/settings-player-controls.png" alt="Player Controls Customizer" /> | <img src=".github/screenshots/about-credits.png" alt="About & Upstream Attribution" /> |

---

## What Changed for PC & Kuro

Kuro starts from Zangetsu (`v2.3.7` upstream core) and adapts both the native Windows layer and Flutter UI for desktop ergonomics and distinct visual identity:

- **Native Win32 Runner (`windows/runner/`):**
  - **Custom Desktop Window Chrome & Fullscreen (`win32_window.cpp`, `flutter_window.cpp`):** Sets `DWMWA_USE_IMMERSIVE_DARK_MODE` dark title bars, enforces a `480x360` minimum window size via `WM_GETMINMAXINFO`, and handles borderless fullscreen toggling over the `zangetsu/desktop_window` `MethodChannel`.
  - **Single-Instance Routing & Protocol Registration (`main.cpp`):** Registers HKCU URL schemes (`kuro://`, `kuro-remote://`, plus upstream-compatible `zangetsu://`, `zangetsu-remote://`) and forwards secondary launch links cleanly via `SendAppLinkToInstance`.
  - **Supersampled App Icon (`Runner.rc`, `windows/runner/resources/app_icon.ico`):** Multi-resolution Windows icon derived directly from the geometric `KuroMark` vector paths.
- **Kuro Visual Identity:**
  - Centralized product identity in `lib/core/app_config.dart` (`kAppName = 'Kuro'`), geometric vector emblem & wordmark (`lib/core/brand/kuro_mark.dart`), custom **Aperture** and **Pulse** boot painters (`lib/features/onboarding/aperture_splash.dart`), and **Obsidian & Ember** palette defaults (`#0A0C10` canvas, `#13161E` / `#1C202B` surfaces, `#FF6B35` Ember accent in `lib/core/theme/app_colors.dart`).
- **Desktop Navigation & Live UI Customizer:**
  - `DesktopSideRail` (collapsible sidebar with inline content-mode selector) and `DesktopTopBar` (`lib/features/shell/desktop_nav_chrome.dart`), dynamically switched inside `RootShell` (`lib/features/shell/root_shell.dart`).
  - Persistent live style engine (`lib/core/theme/ui_style_prefs.dart`) controlling **Desktop navigation layout** (`Left sidebar` / `Floating dock` / `Top bar`), **Corner roundness** (`Sharp` / `Balanced` / `Soft`), **Surface style** (`Obsidian glass` / `Solid slate` / `Outlined`), **Interface density** (`Comfortable` / `Compact`), and **Custom hex accent** (`lib/features/settings/appearance_screen.dart`).
  - Pointer drag scrolling across horizontal carousels and mouse hover states (`_DesktopDragScrollBehavior` in `lib/main.dart`, hover elevation in `PosterCard`).
- **Desktop Runtime Fixes:**
  - Mobile-only calls (`Firebase.initializeApp()`, `SystemChrome.setPreferredOrientations`, `SystemChrome.setEnabledSystemUIMode`, `ScreenBrightness`, `FlutterVolumeController`) safely guarded behind `Platform.isAndroid || Platform.isIOS`.
  - Native Windows folder selection via `FilePicker.getDirectoryPath` (`lib/features/settings/download_location_screen.dart`) alongside foreground Dio/HLS downloads (`lib/core/download/download_manager.dart`).
  - Off-UI-isolate QuickJS execution enabled for Windows as well as Android (`JsEngine.runsOffUiIsolate` in `lib/core/provider/js_engine.dart`).

---

## How It Was Built & How It Works

```mermaid
flowchart LR
  Boot["main.dart + initDependencies()"] --> Prefs["Hive + UiStylePrefs + ThemeController"]
  Prefs --> Shell["RootShell (DesktopSideRail / DesktopTopBar / Dock)"]
  Shell --> Browse["HomeScreen + Search + Library + Readers"]
  Shell --> Settings["Appearance + NavTabs + AppFace + PlayerControls"]
  Browse --> Extensions["JsEngine (Off-UI QuickJS Isolate)"]
  Browse --> Player["PlayerScreen (media_kit / libmpv)"]
  Player --> WinChannel["DesktopWindow ('zangetsu/desktop_window')"]
  WinChannel --> Win32["Win32 FlutterWindow / DWM Dark Chrome"]
  Browse --> Downloads["DownloadManager (Dio / HLS + FilePicker)"]
```

### Architecture Walkthrough

1. **Bootstrap & Platform Gating (`lib/main.dart`, `lib/core/di/injector.dart`):**
   At startup, Hive boxes (`app_prefs`, `ui_style_prefs`, `theme`, `playback_prefs`, etc.) are opened before the first frame so colors, typography, and layout geometry (`UiStylePrefs`, `ThemeController`) are read synchronously during widget builds. Mobile-only telemetry (`Firebase.initializeApp()`) runs strictly on Android/iOS, keeping desktop offline-safe on boot.

2. **Live Theme & Geometry Pipeline (`lib/core/theme/ui_style_prefs.dart`, `lib/core/theme/app_theme.dart`):**
   `UiStylePrefs` caches user choices (`DesktopNavMode`, `CornerPreset`, `SurfaceStyle`, `UiDensity`, `sidebarCollapsed`) in static memory and bumps a `ValueNotifier<int> revision` whenever a setting updates in `AppearanceScreen` or `NavTabsScreen`. `MaterialApp` listens to both `ThemeController.revision` and `UiStylePrefs.revision`, rebuilding `ThemeData` and shared UI helpers (`UiStylePrefs.radius`, `cardBorderSide`, `cardFill`, `SettingsCard`, `PosterCard`) immediately with zero restart.

3. **Adaptive Desktop Navigation (`lib/features/shell/root_shell.dart`, `lib/features/shell/desktop_nav_chrome.dart`):**
   Instead of forcing a touch-first floating capsule onto wide windows, `RootShell` checks `UiStylePrefs.isDesktop` and renders either `DesktopSideRail` (docked collapsible rail with content-mode switcher on narrow headers or desktop workspaces), `DesktopTopBar` (single-row header bar), or the floating dock pill.

4. **Native Win32 Integration (`windows/runner/` & `lib/core/platform/desktop_window.dart`):**
   - `FlutterWindow` registers a Win32 method handler on channel `zangetsu/desktop_window` handling `isFullscreen`, `setFullscreen`, and `toggleFullscreen` by saving `WINDOWPLACEMENT` / `GWL_STYLE` and switching cleanly to borderless monitor bounds.
   - `Win32Window` enables dark title bar chrome via `DwmSetWindowAttribute(DWMWA_USE_IMMERSIVE_DARK_MODE)` and clamps resizing at `480x360`.
   - `wWinMain` registers protocol handlers in `HKCU\Software\Classes` and uses `SendAppLinkToInstance` so `kuro://` and `zangetsu://` OAuth callbacks route back into the single running window.

5. **Media Engine, Extensions & Offline Storage:**
   - **Playback:** Powered by `media_kit` / `libmpv` (`media_kit_libs_windows_video`), with mouse-hover OSD activation, right-half drag or key-driven 0–200% software volume boost, and customizable bar actions.
   - **JS Extensions:** `JsEngine` (`flutter_js` QuickJS bridge) spawns a worker `Isolate` on Windows (`Platform.isAndroid || Platform.isWindows`), keeping heavy HTML/regex provider scraping completely off the UI frame thread.
   - **Downloads:** Direct streams and decrypted HLS `.m3u8` segments download via Dio / `HlsDownloader` into the desktop folder selected through native `FilePicker`.

---

## Desktop Keyboard & Mouse Controls

### Video Player (`lib/features/player/player_screen.dart`)

| Key / Input | Action |
| :--- | :--- |
| `Space` / `K` | Play / Pause |
| `Left Arrow` / `J` | Seek backward (using configured seek increment) |
| `Right Arrow` / `L` | Seek forward |
| `Up Arrow` / `Down Arrow` | Adjust volume (`0%–200%` with OSD) |
| `M` | Toggle mute / restore previous volume |
| `F` / `F11` | Toggle borderless Win32 fullscreen |
| `Esc` | Exit fullscreen -> exit watch page -> navigate back |
| `Mouse Hover` / `Right Drag` | Auto-show overlay controls / vertical drag adjusts `0–200%` volume |

### Manga & Novel Readers (`lib/features/reader/manga_reader_screen.dart`, `novel_reader_screen.dart`)

| Key | Manga Reader | Novel Reader |
| :--- | :--- | :--- |
| `Left` / `Right Arrow` | Prev / Next page (RTL-aware) or Prev / Next chapter in vertical mode | Prev / Next page (paged) or Prev / Next chapter (scroll) |
| `Up` / `Down` / `PgUp` / `PgDn` / `Space` | Scroll or turn page depending on reading direction | Scroll vertically or turn page |
| `[` / `]` | Previous / Next chapter | Previous / Next chapter |
| `M` | Toggle reader top/bottom chrome | Toggle reader top/bottom chrome |
| `F` / `F11` | Toggle borderless fullscreen | Toggle borderless fullscreen |
| `Esc` | Exit fullscreen -> hide chrome -> leave reader | Exit fullscreen -> hide chrome -> leave reader |

---

## Windows Feature Parity

| Capability | Windows PC Status | Notes |
| :--- | :---: | :--- |
| Core Browsing, Search, History, My List & Trackers | Supported | Full desktop layout with `DesktopSideRail` / `DesktopTopBar` / Dock |
| Video Playback (`libmpv` via `media_kit`) | Supported | Keyboard shortcuts, hover OSD, subtitles, volume boost up to `200%` |
| Manga & Novel Readers | Supported | Keyboard-driven paged/vertical reading & reader comfort settings |
| Zangetsu JS & LNReader Providers (QuickJS) | Supported | Off-UI-isolate `JsEngine` execution on Windows |
| Stremio / Metadata Catalogues (AniList / TMDB / MAL / Simkl) | Supported | Protocol redirect handlers registered (`kuro://`, `zangetsu://`) |
| Downloads (Direct & HLS) | Supported | Foreground Dio/HLS downloads + native Windows folder picker |
| Kuro Branding & Live UI Style Customizer | Supported | Accent presets, custom hex, corner radius, surface style, density |
| Windows In-App Updates (GitHub Releases) | Supported | Detects `.exe`/`.msi` installers or `kuro-windows-x64.zip` (`KURO_UPDATE_REPO`) |
| Aniyomi / Mihon APK DEX Extensions | Android Only | Requires Android APK/DEX runtime; safely gated out on Windows |
| Mobile System Brightness, PiP & Firebase Telemetry | Mobile Only | Guarded behind `Platform.isAndroid \|\| Platform.isIOS` on desktop |

---

## Building from Source (Windows)

### Prerequisites

- **Windows 10 or Windows 11 (x64)**
- **Flutter SDK `3.44.7`** (`stable` channel)
- **Visual Studio 2022** or **Visual Studio Build Tools 2022** with:
  - *Desktop development with C++* workload (MSVC v143 + CMake)
  - *Windows 10/11 SDK* (e.g. `10.0.26100.0`)
  - *C++ ATL for latest build tools (`atlstr.h`)* — required by Windows plugins (`flutter_inappwebview_windows`, etc.)
- **Git**

> **Tip (Low C: Drive Space):** You can relocate Flutter caches off `C:` before running `flutter` by setting `PUB_CACHE` and `NUGET_PACKAGES` (for example `D:\Dev\pub-cache` and `D:\Dev\nuget-packages`).

### Build & Run

```powershell
# 1. Clone the repository
git clone https://github.com/<your-username>/Kuro.git
cd Kuro

# 2. Fetch Dart & Flutter dependencies
flutter pub get

# 3. Run in debug mode on Windows desktop
flutter run -d windows

# 4. Build a standalone Release binary (set KURO_UPDATE_REPO to enable in-app updates)
flutter build windows --release --dart-define=KURO_UPDATE_REPO=<your-username>/Kuro
```

The compiled executable and bundled runtime (`flutter_windows.dll`, `mpv-2.dll`, assets) will be emitted to:

```text
build\windows\x64\runner\Release\kuro.exe
```

---

## Running Tests & Analysis

```powershell
# Static analyzer across Kuro desktop & core customizations
dart analyze `
  lib/core/app_config.dart `
  lib/core/brand/kuro_mark.dart `
  lib/core/platform/desktop_window.dart `
  lib/core/theme/app_colors.dart `
  lib/core/theme/app_theme.dart `
  lib/core/theme/theme_controller.dart `
  lib/core/theme/ui_style_prefs.dart `
  lib/core/ui/splash_style.dart `
  lib/features/onboarding/aperture_splash.dart `
  lib/features/shell/desktop_nav_chrome.dart `
  lib/features/shell/root_shell.dart `
  lib/features/settings/appearance_screen.dart `
  lib/features/settings/nav_tabs_screen.dart `
  lib/features/settings/app_face_screen.dart `
  lib/features/settings/settings_about.dart

# Desktop UI, branding, splash & settings widget tests
flutter test `
  test/core/brand `
  test/core/theme/ui_style_prefs_test.dart `
  test/core/ui/splash_style_test.dart `
  test/core/ui/poster_palette_test.dart `
  test/core/ui/featured_banner_edge_test.dart `
  test/core/ui/poster_card_customization_test.dart `
  test/features/shell/desktop_nav_chrome_test.dart `
  test/features/settings/nav_tabs_screen_test.dart `
  test/features/settings/settings_screen_test.dart
```

---

## Credits, License & Disclaimer

### Upstream Attribution

- **Original Project:** [**Zangetsu**](https://github.com/Spyou/Zangetsu)
- **Lead Developer:** [**Spyou (Krishna Vishwakarma)**](https://github.com/Spyou)
- **Upstream Contributors Recognized in Source:** `NeighborhoodNerd`, `Ombryal`, `Riyoc`, and the wider Zangetsu community
- **Third-Party Libraries & Notices:** Full dependency attributions (`media_kit`, `libmpv`, `sherpa-onnx`, Lucide icons, fonts, and companion protocol notices) are maintained in [`NOTICE.md`](NOTICE.md).

### License

This project is distributed under the **GNU General Public License v3.0 (GPL-3.0)** along with **Section 7 Additional Terms (Specific to Zangetsu)** — see [`LICENSE`](LICENSE).

Per Section 7 Terms A–D:
- **Kuro** carries its own name, icons, splash animation, and documentation clearly identifying it as a Windows PC fork of Zangetsu.
- Upstream copyright notices and attribution links to [`Spyou/Zangetsu`](https://github.com/Spyou/Zangetsu) remain intact in the app UI, `NOTICE.md`, and this README.

### Disclaimer

Kuro is strictly a **client-side media viewer and reader interface**. It does not host, upload, or distribute any media content or extensions. Users are responsible for the third-party sources they choose to install and for complying with all applicable laws in their jurisdiction.
