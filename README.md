# 余晖协议 · AFTERGLOW

**简体中文** · [English](README.en.md)　|　[创作提示词](PROMPTS.md) · [Prompts in English](PROMPTS.en.md)

## [▶ 立即在线游玩](https://itsumu.github.io/Afterglow/)

[下载单文件离线版](https://github.com/itsumu/Afterglow/releases/download/v1.0.1/Afterglow.html) · 电脑键鼠 · WebGL 2

[![日食下的 09 号太阳观测站与首领「日蚀」](docs/afterglow.jpg)](https://github.com/itsumu/Afterglow/releases/download/v1.0.1/Afterglow-Gameplay-Guide.mp4)

**[下载 Mac 版](https://github.com/itsumu/Afterglow/releases/download/v1.0.1/Afterglow-macOS-arm64.zip)**　·　**[75 秒玩法演示](https://github.com/itsumu/Afterglow/releases/download/v1.0.1/Afterglow-Gameplay-Guide.mp4)**　·　[32 秒短片](https://github.com/itsumu/Afterglow/releases/download/v1.0.1/Afterglow-Gameplay.mp4)　·　[版本与校验值](https://github.com/itsumu/Afterglow/releases/tag/v1.0.1)

日食开始，09 号太阳观测站的守卫失控。你只有一座平台、一台双模式能量投影器和两次可恢复的冲刺。穿过弹幕，击碎无人机的发光核心，在日冕风暴中夺回观测站。

这是一款用 Godot 4.7 制作的单人第一人称射击短篇。四波战斗共 36 个目标，三档难度分别记录最高分。游戏可离线运行，界面为简体中文。

## [玩法演示 · 1 分 15 秒](https://github.com/itsumu/Afterglow/releases/download/v1.0.1/Afterglow-Gameplay-Guide.mp4)

从一次蓄力双杀到守住观测站，跟着亮起的按键看完四波战斗。视频剪自一局由脚本操控的实机通关录像，保留游戏原声，附中英文操作提示和章节标记。

`00:00` 蓄力与暴击　·　`00:06` 冲刺躲光束　·　`00:12` 强化三选一　·　`00:17` 展开时隙　·　`00:39` 冲刺回盾　·　`00:52` 跳过首领冲击波

[![实机片段，包含连射、蓄力攻击和首领战](docs/footage.gif)](https://github.com/itsumu/Afterglow/releases/download/v1.0.1/Afterglow-Gameplay-Guide.mp4)

## 开始游戏

**浏览器版** · 点击「开始行动」以启用鼠标控制和声音，按 Esc 暂停并释放鼠标。也可以直接用新版桌面 Chrome 打开下载的 HTML。引擎、游戏、字体和声音都已内嵌，关闭本地文件后最高分可能不会保留。

**Mac 版** · 在 Apple 芯片的 Mac 上解压下载包，打开 `Afterglow.app`，按回车开始。发行版使用本地临时签名，未经 Apple 公证，macOS 可能阻止首次打开。也可以用下面的源码运行方式。

| 操作 | 按键 |
| --- | --- |
| 移动、转向 | WASD、鼠标 |
| 持续射击 | 按住左键 |
| 蓄力范围攻击 | 按住右键或 E，松开释放，消耗 5 格 |
| 跳跃、冲刺 | 空格、Shift |
| 更换能量匣 | R，耗尽后自动更换 |
| 时隙 | 能量满后按 Q，暂时减缓敌人与弹幕 |
| 选择强化 | 鼠标或数字 1、2、3 |
| 暂停、全屏 | Esc、F11 或 Alt + 回车 |

**观察核心。** 游隼追击，刺针用红线预告光束，重装机发射扇形弹幕。击中核心可以暴击。右下方投影器上的数字就是剩余能量。

**保留一次冲刺。** 冲刺能短暂免伤。脱离伤害后护盾会恢复，绿色十字补给可以补充生命、护盾和时隙能量。前三波结束时各从三项强化里选一项，一共有七种强化。

**留意地面。** 首领「日蚀」会召集增援并放出扩散的冲击波。跳过波前，或在它扫过时冲刺。

![首领战，日冕风暴与增援](docs/helios.jpg)

## 从源码运行

使用支持 Forward+ 的 Godot 4.7 打开 [project.godot](project.godot)。本次构建使用 4.7 RC 和 Metal，在 Apple 芯片 Mac 上验证。把 Godot 可执行文件放在 PATH 中后，也可在仓库根目录执行以下命令。

```sh
godot --headless --path . --import
godot --path .
```

| 路径 | 内容 |
| --- | --- |
| [game/](game/) | 移动、命中判定、敌群行为、波次、界面和特效 |
| [arena/](arena/) · [models/](models/) | 程序化生成的观测站、峡谷、投影器与无人机 |
| [shaders/](shaders/) | 日食、辉光和受击效果 |
| [audio/](audio/) | 46 个音效文件、5 条配乐与环境声分轨、[合成和试听方法](audio/README.md) |
| [packaging/](packaging/) | 应用图标、macOS 描述文件和打包脚本 |

## 测试与录制

```sh
godot --headless --path . --script res://tests/playthrough.gd
godot --path . --script res://tests/demonstration.gd --fixed-fps 30 --write-movie ../Afterglow.avi -- --review
```

[自动对局](tests/playthrough.gd)检查掩体、伤害、换能、冲刺、暂停、强化和胜负流程。发行页的 32 秒视频剪自一局通关录像，由[演示脚本](tests/demonstration.gd)控制移动、瞄准和选项，使用游戏内的战斗逻辑和声音。录制参数 `--review` 可避免锁定鼠标和改动个人纪录。随机出场位置和战斗节奏可能因运行环境而异。

打包需要来自同一 Godot 源码版本的编辑器和 macOS ARM64 发布模板。脚本从编辑器源码目录读取引擎许可文件。

```sh
GODOT_BIN=/path/to/godot/bin/godot \
GODOT_TEMPLATE=/path/to/godot/bin/godot.macos.template_release.arm64 \
zsh packaging/build_macos.sh
```

构建结果默认写入仓库旁的 `Afterglow-Release/`。游戏使用 [Godot 引擎](https://godotengine.org/license/)，发行包中附有引擎和第三方依赖的许可文本。

## 生成单文件网页版

首次导入后，把 Godot 4.7 的单线程模板 `web_nothreads_release.zip` 放到 `.godot/` 中。将下方引擎路径替换为提供许可文本的 Godot 源码目录。

```sh
mkdir -p ../web-export
godot --headless --path . --export-release Web ../web-export/index.html
python3 packaging/single_file.py ../web-export docs/index.html --godot-source /path/to/godot
```

打包脚本把 gzip 压缩的 WebAssembly 和游戏资源、引擎加载器、音频模块与许可文本写入同一个 HTML。[在线版](https://itsumu.github.io/Afterglow/)与离线下载版使用同一份文件。浏览器使用兼容渲染器，内嵌的 [Noto Sans SC 字体子集](fonts/OFL-NotoSansSC.txt)覆盖游戏内中文。

[浏览器音效测试](tests/web_audio.cjs)会在临时浏览器中隔离其他声音，分别检测连射和蓄力攻击到达 Web Audio 输出端的信号。装好 `playwright-core` 后运行 `CHROME_BIN=/path/to/chrome node tests/web_audio.cjs`。在命令末尾加上网址即可检测线上版本。
