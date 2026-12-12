# 《余晖协议》声音制作

**简体中文** · [English](README.en.md)

音乐《Aperture》采用 D 小调与降二级色彩，每分钟 120 拍，32 小节。所有音色均由振荡器、滤波噪声与合成空间脉冲生成。游戏直接读取成品，无需 Python、网络连接或采样库。

| 文件 | 用途 |
| --- | --- |
| `score/dusk.ogg` | 主旋律、玻璃泛音与弦乐铺底 |
| `score/drive.ogg` | 近场鼓组、低音脉冲 |
| `score/flare.ogg` | 随战斗激烈程度增强的十六分音符琶音 |
| `score/eclipse.ogg` | 首领战的低铜管与金属重击 |
| `score/wind.ogg` | 独立循环的风声与建筑共鸣 |
| `sfx/` | 46 个立体声 WAV 文件，含多种开火、脚步、爆裂和受击变化 |

四条 64 秒配乐分轨同步播放。菜单、战斗、升级和首领战之间只改变音量，保持乐句连续。环境声独立循环 24 秒。时隙开启后，配乐的高频逐渐收敛，敌方提示音降低音高。时隙结束前 0.68 秒逐渐恢复。蓄力音在 0.85 秒进入可持续循环段。

## 试听

在项目根目录完成 Godot 导入后执行以下命令。脚本通过 Godot 的混音器合成一段菜单、战斗、时隙和胜利的声音演示，并检查音频资源、蓄力循环及混音总线的释放。可替换最后的 WAV 输出路径。

```sh
godot --headless --path . -s res://audio/audition.gd -- /tmp/afterglow-mix.wav
```

## 修改声音

在 `director.gd` 中编辑 `MIX` 可调整各阶段的音乐分轨增益。编辑 `CUES` 可调整各类音效的增益、随机音高范围、变体数量、同时发声数和优先级。

如需重新合成，可在独立的 Python 环境中运行以下命令。生成器会覆盖相应音频成品。把 `all` 改成 `sfx` 或 `score` 可单独生成音效或音乐。

```sh
python3 -m pip install numpy scipy 'soundfile>=0.13'
python3 audio/build_sound.py all
godot --headless --path . --import
```
