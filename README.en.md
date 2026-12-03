# Shenshen · Rice Edition

[简体中文](README.md) · **English** · [Download v1.6](https://github.com/lzr-pkusky/shenshen-rice-pet/releases/tag/v1.6)

![Shenshen eating rice](previews/running.gif) ![Shenshen idling](previews/idle.gif)

Shenshen is a blue-haired whale girl who eats rice while Codex works. Choose the native pet to see her inside Codex. Choose the standalone Mac app to feed her by clicking, pet her with a right-click, and see which conversation needs your reply.

| | Native Codex pet | Standalone macOS companion |
|---|---|---|
| Where she lives | Codex pet overlay | Floating desktop window, menu bar and interaction panel |
| Animation | work-pets v2, 73 frames in 11 rows, including 16 gaze directions | 39 clips: 38 live actions and a full meal sequence in the gallery |
| Work signals | Codex chooses the idle, running, review and alert states | Reads local Codex session events for reasoning, text generation, tool calls, approvals and completion |
| Idle and interaction | Six-frame loop with tail movement, swaying hair, breathing and a blink | Walks, hums or naps when idle. Supports feeding, petting, dragging and affection points |
| At work | Eats rice on row 7 and checks a laptop on row 8 (zero-based) | Picks up her bowl when generation begins, eats while it continues, and pauses for a reply or an error |

[All 11 native rows](previews/atlas.png) · [Mac window screenshot](previews/macos-mini.png) · [Offline demo file](web-preview/index.html)

## Install the native Codex pet

1. Download and unzip [the native pet package](https://github.com/lzr-pkusky/shenshen-rice-pet/releases/download/v1.6/shenshen-rice-codex-pet-v1.6.zip).
2. Copy the entire `shenshen-rice` folder into `$CODEX_HOME/pets/`. With default settings, use `~/.codex/pets/` on macOS or Linux and `%USERPROFILE%\.codex\pets\` on Windows. Create the `pets` directory if needed. On a Mac, press **⌘⇧G** in Finder to enter the path.
3. Check that `pet.json` and `spritesheet.webp` sit directly inside `pets/shenshen-rice/`. Open the Codex pet picker, select **深深 · 干饭版**, and show the pet. Reopen Codex if the list has not refreshed.

If she appears frozen, move the pointer away to leave directional gaze, then check **Reduce Motion** in system accessibility settings and any equivalent client setting. In client build 26.1123.101703, the normal idle loop lasts 6.6 seconds. The overlay plays the eating cycle three times (2.46 seconds total) before showing idle again, even during a longer task. Project release v1.6 ships the accepted 1.6.1 revision of the native artwork.

## Install the Mac companion

1. Download and unzip [the macOS app](https://github.com/lzr-pkusky/shenshen-rice-pet/releases/download/v1.6/shenshen-rice-macos-app-v1.6.zip), then drag **深深.app** to Applications. It requires macOS 12 or later and contains both Apple Silicon and Intel binaries.
2. Open the app. Look for **鲸** in the menu bar and the floating pet on the desktop. The app is ad-hoc signed and has no Apple notarization. If macOS blocks it, verify the download against the release checksum before allowing it in **System Settings → Privacy & Security**. For a verified copy, you can also clear quarantine on that app alone:

   ```sh
   xattr -dr com.apple.quarantine "/Applications/深深.app"
   ```

3. Click to feed, right-click to pet, drag to move, or double-click to open the panel. The **摸摸深深** menu item also pets her. Each completed hand-fed bite earns one affection point. At every fifth point, she puts down the bowl and jumps.
4. Start a Codex task. The companion looks under `$CODEX_HOME/sessions` (default `~/.codex/sessions`) for files updated in the last 24 hours, including conversations resumed from older directories. To pass a custom location, run `CODEX_HOME="/path/to/codex-home" "/Applications/深深.app/Contents/MacOS/Shenshen"`.
5. Recent requests for a reply or approval take priority, followed by active work. You can dismiss waiting, failed or stale cards. The **鲸** menu can pause session monitoring (**Codex 状态联动**) or mute alerts. The app processes logs locally. Cards may show project names, command summaries or errors on screen.

## Offline demo and GitHub Pages

Open `web-preview/index.html` in a browser. Its artwork is embedded. Try feeding Shenshen, stepping through the gallery, or simulating generation and approvals. To host it, serve `web-preview/` as a static site, or publish the repository root with GitHub Pages and navigate to `web-preview/`.

## Build and test

On a Mac, install Xcode Command Line Tools with `xcode-select --install` and use Python 3.9 or later. Run these commands from the repository root:

```sh
python3 scripts/build_preview.py
./macos-app/build_app.sh
open "build/深深.app"
python3 scripts/package_release.py
python3 scripts/check_release.py
```

The app uses Swift, Cocoa and WebKit. The build assembles the approved artwork into `build/深深.app`. The two release archives appear in `dist/`. You can build just the browser demo using Python on other platforms.

```sh
swiftc macos-app/Monitor.swift scripts/tests/main.swift -o build/monitor-tests
./build/monitor-tests
npm install --no-save --package-lock=false playwright
npx playwright install chromium
node scripts/tests/browser.cjs
unzip -q dist/shenshen-rice-macos-app-v1.6.zip -d build/unpacked
"build/unpacked/深深.app/Contents/MacOS/Shenshen" --verify-render
python3 scripts/tests/app_logs.py "build/unpacked/深深.app"
```

The regression tests use synthetic sessions. The WebKit launch check requires a logged-in graphical desktop. Set `CHROME_BIN` to test with an existing Chrome installation.

| Directory | Contents |
|---|---|
| `codex-pet/` | Native manifest, WebP atlas and import instructions |
| `macos-app/` | Swift window and session monitor, web UI sources, approved animation assets, icon and build script |
| `web-preview/` | Standalone offline HTML demo |
| `scripts/` | Assembly, packaging, release checks and regression tests |
| `checks/` | Official structural and quality reports for the native WebP |
| `previews/` | Idle and eating GIFs, atlas overview and Mac window screenshot |
| `THIRD_PARTY_NOTICES/` | Four original upstream license and provenance documents |

## Credits and references

- **上善无形** created the original whale-girl design. [Original artist’s post](https://www.bilibili.com/opus/1231977657712771073)
- **Shenshen Pet contributors** made the original Shenshen sprite pack under CC BY-NC-SA 4.0. This edition builds on its character, costume and animation frames, with rice-eating poses, alerts, directional gaze and interactions. [Upstream asset license](THIRD_PARTY_NOTICES/Shenshen-ASSET_LICENSE.md)
- **YunYueSama** provided a reference for movement and presentation through the DeepSeek pet project. Its attribution license and asset notice accompany both downloads. [YunYueSama/codex-deepseek-pet](https://github.com/YunYueSama/codex-deepseek-pet)
- A supplied pose reference guided the bowl grip, chopsticks and puffed-cheek chewing. The release distributes the adapted animation. The original reference image remains with its provider.

The upstream Shenshen notice also credits these earlier projects in the character’s development. [Upstream provenance statement](THIRD_PARTY_NOTICES/Shenshen-LEGAL_NOTICE.md)

| Earlier reference | Role recorded by the upstream project |
|---|---|
| [PC2005-cloud/dsh-pet](https://github.com/PC2005-cloud/dsh-pet) | Early desktop pet implementation, animation ideas and visual references |
| [MerZlin/dsh-pet-indesktop](https://github.com/MerZlin/dsh-pet-indesktop) | Desktop adaptation based on that project |
| [ianlike-ui/dsh-pet-standalone](https://github.com/ianlike-ui/dsh-pet-standalone/tree/6369388f05acc2fef61abdbd9851d1fec44778c3) | Character appearance reference pinned by the original Shenshen project |

## Licenses

Original software code and build scripts use the MIT License. Character artwork, sprite sheets, animations, previews and videos use CC BY-NC-SA 4.0 to the extent the contributors can license them: credit the authors, use the assets noncommercially, and share adaptations under the same license. Third-party rights remain subject to their original terms. This is an independent community project with no official affiliation with or endorsement by DeepSeek or OpenAI. [Software license](LICENSE) · [Asset license and adaptation notes](ASSET_LICENSE.md) · [Original notices](THIRD_PARTY_NOTICES/)
