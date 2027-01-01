<p align="center">
  <img src="branding/logo.png" width="140" alt="RATEL logo: a stylized honey badger head">
</p>

<h1 align="center">RATEL</h1>

<p align="center"><a href="README.md">Français</a> · <b>English</b></p>

<p align="center">
  Jellyfin, Navidrome and IPTV in a single app,<br>
  for Android, Android TV, Windows and Linux.
</p>

<p align="center">
  <a href="https://github.com/soafone-sketch/ratel/releases/latest"><b>Download the latest version</b></a>
</p>

![Home screen: Jellyfin, Navidrome or Xtream](docs/captures/accueil.jpg)

## Overview

### Six themes, light or dark

| RATEL | Tron |
|---|---|
| ![RATEL theme](docs/captures/theme-ratel.jpg) | ![Tron theme](docs/captures/theme-tron.jpg) |
| **Mint** | **Ubuntu** |
| ![Mint theme](docs/captures/theme-mint.jpg) | ![Ubuntu theme](docs/captures/theme-ubuntu.jpg) |
| **Windows** (light) | **Apple** (light) |
| ![Windows theme](docs/captures/theme-windows.jpg) | ![Apple theme](docs/captures/theme-apple.jpg) |

### Music: visualizer and equalizer overlay

![Music spectrum and ten-band equalizer](docs/captures/egaliseur.jpg)

### Jellyfin: filters and alphabet

![Movie library with filters and an alphabet on the right](docs/captures/filtres.jpg)

### Live TV

![Channel list and playback](docs/captures/direct.jpg)

The **TV guide** shows what is on now and next:

![Guide of the favorite channels](docs/captures/programme.jpg)

On a computer, the other channels of the category appear when the mouse moves to the right edge:

![Channel menu over the video](docs/captures/menu-chaines.jpg)

### In seven languages

![Home screen in Arabic, Chinese and German](docs/captures/langues.jpg)

### On a phone

![Home screen, Navidrome albums and now playing](docs/captures/telephone.jpg)

*Screenshots made with a demo server: titles and covers are made up.*

## Features

**Everywhere**

- Choice of the service at startup, then a bar to switch from one to another
- Automatic updates that keep your settings
- Arabic, English, French, German, Italian, Simplified Chinese and Spanish
- Six themes, light, dark or automatic
- Ten-band equalizer overlay, with presets
- Remote control on Android TV, Xbox-style gamepad on Windows and Linux

**Jellyfin**

- Libraries, resume, automatic next episode
- Search everywhere or in one library, filters (type, genre, years, watched, favorites) and sorting
- Alphabet on the right to jump to a letter
- Choice of audio track and subtitles

**Navidrome**

- Albums, artists, search, shuffle
- Favorites, creation and editing of playlists
- Music visualizer: bars, wave or circle
- Background playback on Android, volume control on a computer

**Xtream and playlists**

- Xtream accounts, M3U/M3U8 and XSPF playlists, from an address or a file
- Live TV, movies and shows, groups, search and favorites
- TV guide: what is on now and the next 24 hours, for favorites, all channels or one group
- Current programme under each channel name (XMLTV guide of the source, or Xtream guide)
- Adjustable buffer against interruptions, and automatic reconnection when a live stream drops
- Other channels of the category over the video: move the mouse to the right edge, or press L

RATEL provides no channels and no content: it plays your own servers and playlists.

## Installation

The files are on the [Releases](https://github.com/soafone-sketch/ratel/releases/latest) page.

### Android and Android TV

Android 7.0 or later.

1. Download `ratel-android.apk` on the device.
2. Open the file and allow installation from this source.

On Android TV, transfer the file with a USB stick or a file-sending app.

A version older than 0.8.0 must be uninstalled first, because its signature was different.

### Windows

Windows 10 or later, 64-bit.

1. Download `ratel-windows.zip` and extract it completely.
2. Run `ratel.exe` in the `RATEL` folder.

The app is not signed: if SmartScreen appears, choose “More info”, then “Run anyway”.

### Linux

Recent 64-bit distribution with libmpv 2: Ubuntu 24.04, Debian 13, Fedora 40, Arch or later.

1. Install mpv:

   ```sh
   sudo apt install mpv                # Ubuntu, Debian, Mint
   sudo dnf install mpv-libs           # Fedora
   sudo pacman -S mpv                  # Arch, Manjaro
   ```

2. Download `ratel-linux.tar.gz`, then:

   ```sh
   tar -xzf ratel-linux.tar.gz
   ./ratel/install.sh
   ```

RATEL appears in the applications menu. To try it without installing, run `./ratel/ratel`. To remove it: `./ratel/install.sh --uninstall`.

Chinese and Arabic need fonts for these scripts, such as Noto.

**Stuttering video?** The graphics card must be able to decode video. Install `vainfo` (`sudo apt install vainfo`) and run it: lines with `VAProfileH264` and `VAProfileHEVC` should appear. If not, the driver is missing: `intel-media-va-driver` or `i965-va-driver` for Intel, `mesa-va-drivers` for AMD, the proprietary driver for NVIDIA.

## Updates

RATEL looks for a new version at each startup and announces it at the bottom of the screen. **Update** downloads it from GitHub, checks the file and installs it.

- **Windows and Linux**: RATEL restarts by itself.
- **Android**: confirm the installation, then open RATEL again. The first time, Android asks you to allow RATEL to install apps.

Accounts, servers, favorites and settings are kept. The check at startup can be turned off in the settings.

## Gamepad (Windows and Linux)

| Control | Action |
|---|---|
| D-pad or left stick | Move |
| A / B | Select / back |
| LB / RB | Previous / next service |
| LT / RT | Previous / next track or channel |
| X or Menu | Play / pause |
| Y | Favorite |
| Right stick | Volume (vertical), rewind or forward (horizontal) |
| Left stick click | Equalizer |
| View | Home |

These actions can be changed in **Settings > Button mapping**. Typing text requires a keyboard.

## Your data

Accounts and settings stay on the device, unencrypted. For Jellyfin and Navidrome, only a sign-in token is kept, never the password. Xtream credentials and playlist addresses are kept as they are.

The visualizer downloads the song a second time, in reduced quality if the server can convert it. Avoid it on a limited mobile plan.

## Translating

RATEL follows the language of the device, or English if it is not translated. It can be changed in **Settings > Language**.

Each language is a file in [`lib/l10n`](lib/l10n): `app_en.arb` for English, `app_de.arb` for German, and so on.

- **Fix a text**: edit it in the file of the language.
- **Add a language**: copy `app_en.arb` under the code of the language (`app_pt.arb`, for example), change `@@locale` and `languageName`, then translate. It appears in the settings by itself.

Keep the words in braces, such as `{name}`. The tests report missing texts.

The vocabulary follows the translations of [Jellyfin](https://github.com/jellyfin/jellyfin-web), [Navidrome](https://github.com/navidrome/navidrome) and [Finamp](https://github.com/jmshrv/finamp), so that you find the same words as on your servers. The texts have not been reviewed by native speakers: corrections are welcome.

## Building

You need [Flutter](https://docs.flutter.dev/get-started/install) (stable) and Python 3. The folders of each system are generated, for example for Linux:

```sh
flutter create --org fr.soafone --project-name ratel --platforms=linux .
python3 packaging/prepare.py linux
flutter run -d linux
```

Replace `linux` with `android` or `windows` as needed. Run the tests with `flutter test`.

## History and license

RATEL comes from [yuki-iptv](https://github.com/playmepe/yuki-iptv) by yuki-chan-nya, itself based on Astroncia IPTV. It was rewritten in Flutter in December 2026 to run on Android, and extended to Jellyfin and Navidrome. The [French README](README.md) tells the whole story.

RATEL is distributed under the [GPL-3.0 or later](COPYING), like yuki-iptv.

- Copyright 2021-2022 Astroncia
- Copyright 2023 yuki-chan-nya
- Copyright 2026 RATEL contributors

The original notices and the font licenses (Inter, Rajdhani, Ubuntu) are in [`licenses/`](licenses).

RATEL is not affiliated with Disney, Linux Mint, Canonical, Microsoft, Apple, Jellyfin or Navidrome.
