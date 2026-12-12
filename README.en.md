# AFTERGLOW · 余晖协议

[简体中文](README.md) · **English**　|　[Creative prompts](PROMPTS.en.md) · [Original Chinese prompts](PROMPTS.md)

## [▶ Play now in your browser](https://itsumu.github.io/Afterglow/)

[Download the offline HTML](https://github.com/itsumu/Afterglow/releases/download/v1.0.1/Afterglow.html) · Desktop keyboard and mouse · WebGL 2

[![The eclipse over Solar Observatory 09 and its guardian, Helios](docs/afterglow.jpg)](https://github.com/itsumu/Afterglow/releases/download/v1.0.1/Afterglow-Gameplay-Guide.mp4)

**[Download for Mac](https://github.com/itsumu/Afterglow/releases/download/v1.0.1/Afterglow-macOS-arm64.zip)** · **[75-second gameplay guide](https://github.com/itsumu/Afterglow/releases/download/v1.0.1/Afterglow-Gameplay-Guide.mp4)** · [32-second trailer](https://github.com/itsumu/Afterglow/releases/download/v1.0.1/Afterglow-Gameplay.mp4) · [Release notes and checksums](https://github.com/itsumu/Afterglow/releases/tag/v1.0.1)

An eclipse has turned the guardians of Solar Observatory 09 against you. You have one platform, a dual-mode energy projector and two rechargeable dashes. Break the glowing cores, slip through the barrage and survive the solar storm.

AFTERGLOW is a short, single-player arena FPS built with Godot 4.7. Fight 36 targets across four waves and chase a separate high score on each of three difficulties. The game runs offline. The in-game interface is in Simplified Chinese.

## [Gameplay guide · 1 min 15 sec](https://github.com/itsumu/Afterglow/releases/download/v1.0.1/Afterglow-Gameplay-Guide.mp4)

Follow the highlighted controls through four waves, from a charged shot that takes out two drones to the final fight for the observatory. The guide cuts together highlights from one scripted run recorded in-engine, with game audio, English and Chinese cues, and chapter markers.

`00:00` Charged shots and critical hits · `00:06` Dodging beams · `00:12` Picking an upgrade · `00:17` Time field · `00:39` Shield on dash · `00:52` Jumping shockwaves

[![Gameplay showing burst fire, a charged shot and the boss encounter](docs/footage.gif)](https://github.com/itsumu/Afterglow/releases/download/v1.0.1/Afterglow-Gameplay-Guide.mp4)

## Play

**Browser.** Click **开始行动** to grant mouse control and enable sound. Press Esc to pause and release the pointer. For offline play, open the downloaded HTML directly in a recent desktop Chrome browser. The engine, game, fonts and audio are all inside this one file. Offline high scores may be lost when you close the tab.

**Mac.** On an Apple silicon Mac, unzip the release and open `Afterglow.app`. Press Enter or choose **开始行动** to start. The app is signed locally with an ad hoc signature and has no Apple notarization. macOS may block the first launch. You can also run the project from source.

| Action | Controls |
| --- | --- |
| Move and look | WASD and mouse |
| Continuous fire | Hold left mouse |
| Charged area attack | Hold right mouse or E, then release. Costs five cells. |
| Jump and dash | Space and Shift |
| Replace the energy cell pack | R, or automatically when empty |
| Time field | Press Q at full charge to slow enemies and their projectiles |
| Choose an upgrade | Click a card or press 1, 2 or 3 |
| Pause and toggle fullscreen | Esc and F11 or Alt + Enter |

**Aim for the core.** Scouts close the distance, Lancers mark their beam with a red line and Brutes fire a fan of projectiles. Hits to a glowing core deal critical damage. The display on the projector shows your remaining charge.

**Keep a dash in reserve.** Dashing grants a brief window of invulnerability. Your shield recovers after a few seconds without taking damage. Green crosses restore health, shield and time-field energy. Each of the first three waves offers a choice of three upgrades from a pool of seven.

**Watch the floor.** Helios summons reinforcements and sends shockwaves across the platform. Jump over the leading edge or dash through it.

![Helios and its reinforcements during a solar storm](docs/helios.jpg)

### Menu and upgrade guide

| Chinese label | Meaning |
| --- | --- |
| 难度 · 漫游 / 标准 / 极限 | Difficulty · Casual / Standard / Extreme |
| 操作与设置 · 返回 | Controls and settings · Back |
| 视角灵敏度 · 总音量 · 镜头震动 | Look sensitivity · Volume · Camera shake |
| 画面质量 · 流畅 / 均衡 / 精细 | Graphics · Performance / Balanced / High |
| 继续行动 · 再来一次 · 返回主界面 · 退出游戏 | Resume · Retry · Main menu · Quit |
| PRISM · 裂变晶体 | Increase direct damage by 30% |
| SIPHON · 应急回路 | Restore 8 health per kill |
| ECHO · 回声脉冲 | Increase charged damage and blast radius by 50% |
| PHASE · 相位引擎 | Recharge dashes 45% faster and recover 10 shield per dash |
| COIL · 超导线圈 | Fire 30% faster and cut reload time by 35% |
| AEGIS · 复合晶盾 | Add 45 maximum shield and start regenerating sooner |
| CHRONO · 时间棱镜 | Fill the time field immediately and extend its duration to 8 seconds |

## Run from source

Open [project.godot](project.godot) with a Forward+ capable build of Godot 4.7. This release was built with 4.7 RC and tested on Apple silicon using Metal. If the Godot executable is on your PATH, run these commands from the repository root.

```sh
godot --headless --path . --import
godot --path .
```

| Directory | Contents |
| --- | --- |
| [game/](game/) | Movement, hit detection, enemy behavior, waves, HUD and effects |
| [arena/](arena/) · [models/](models/) | Procedural observatory, canyon, projector and drone geometry |
| [shaders/](shaders/) | Eclipse, light halos and damage feedback |
| [audio/](audio/) | 46 sound effect files, five music and ambience stems, [synthesis and audition guide](audio/README.en.md) |
| [packaging/](packaging/) | App icon, macOS property list and packaging script |

## Test and record

```sh
godot --headless --path . --script res://tests/playthrough.gd
godot --path . --script res://tests/demonstration.gd --fixed-fps 30 --write-movie ../Afterglow.avi -- --review
```

The [automated playthrough](tests/playthrough.gd) checks cover, damage, reloading, dashes, pause, upgrades and both endings. The 32-second video cuts between moments from one winning run. A [script](tests/demonstration.gd) controls movement, aim and upgrade picks while the game handles combat and audio. The `--review` argument leaves your pointer free and preserves local high scores. Spawn positions and timing can vary across runs.

To package the Mac app, use an editor and an ARM64 release template built from matching Godot sources. The script reads the engine license files from the editor's source tree.

```sh
GODOT_BIN=/path/to/godot/bin/godot \
GODOT_TEMPLATE=/path/to/godot/bin/godot.macos.template_release.arm64 \
zsh packaging/build_macos.sh
```

The default output directory is `Afterglow-Release/` next to the checkout. The game uses the [Godot Engine](https://godotengine.org/license/). The Mac app includes the engine and third-party license notices.

## Build the single-file web version

Place the Godot 4.7 single-threaded template `web_nothreads_release.zip` in `.godot/` after the first import. Replace the source path below with your Godot checkout, which provides the engine license notices.

```sh
mkdir -p ../web-export
godot --headless --path . --export-release Web ../web-export/index.html
python3 packaging/single_file.py ../web-export docs/index.html --godot-source /path/to/godot
```

The packer embeds gzip-compressed WebAssembly and game resources, the engine loader, audio worklets and the license notices. [GitHub Pages](https://itsumu.github.io/Afterglow/) serves the same HTML as the offline download. The browser version uses the Compatibility renderer. The bundled [Noto Sans SC subset](fonts/OFL-NotoSansSC.txt) covers the game text.

The optional [browser audio test](tests/web_audio.cjs) checks the final Web Audio signal for continuous fire and a charged shot while other sounds are silenced in a disposable browser. With `playwright-core` available, run `CHROME_BIN=/path/to/chrome node tests/web_audio.cjs`. Pass a URL as an argument to test a deployed build.
