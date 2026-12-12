# Sound design for AFTERGLOW

[简体中文](README.md) · **English**

“Aperture” is a 32-bar score in D minor at 120 BPM. A lowered second scale degree adds color to the harmony. Oscillators, filtered noise and synthetic impulse responses generate every sound. The game plays the rendered files directly, so it needs no Python installation, internet connection or sample library.

| File | Role |
| --- | --- |
| `score/dusk.ogg` | Main melody, glassy overtones and sustained strings |
| `score/drive.ogg` | Close-up drums and a pulsing bass line |
| `score/flare.ogg` | Sixteenth-note arpeggios that grow louder as combat intensifies |
| `score/eclipse.ogg` | Low brass and heavy metallic hits for the boss fight |
| `score/wind.ogg` | Wind and the resonance of the structure on a separate loop |
| `sfx/` | 46 stereo WAV files, including variations on shots, footsteps, explosions and damage sounds |

The four 64-second music stems play in sync. Transitions between the menu, combat, upgrades and the boss fight change only the stem levels, keeping each musical phrase intact. The ambience loops independently every 24 seconds.

When the time field activates, the high frequencies in the score gradually fade and enemy cues drop in pitch. The sound returns to normal over the final 0.68 seconds of the effect. The charge sound reaches its sustain loop after 0.85 seconds.

## Audition the mix

After Godot imports the project, run the following command from the project root. The script uses Godot’s mixer to render a short demo covering the menu, combat, the time field and victory. It also checks the audio assets, the charge loop and audio bus cleanup. You can change the WAV output path at the end of the command.

```sh
godot --headless --path . -s res://audio/audition.gd -- /tmp/afterglow-mix.wav
```

## Edit the sounds

In `director.gd`, edit `MIX` to adjust the gain of each music stem for each phase of the game. Edit `CUES` to set the gain, random pitch range, number of variants, maximum simultaneous voices and priority for each effect.

To regenerate the audio, run these commands in an isolated Python environment. The generator overwrites the corresponding audio files. Replace `all` with `sfx` to render only the effects or `score` to render only the music and ambience.

```sh
python3 -m pip install numpy scipy 'soundfile>=0.13'
python3 audio/build_sound.py all
godot --headless --path . --import
```
