extends Node
## AFTERGLOW | 32-bar score, modular percussion, positional feedback and quiet UI.
## All buses belong to this instance, so the player's master volume and other scenes are unaffected.

const TRACKS := ["dusk", "drive", "flare", "eclipse", "wind"]
const MIX := {
	"menu":    [0.58, 0.00, 0.00, 0.00, 0.153],
	"combat":  [0.34, 0.41, 0.05, 0.00, 0.078],
	"boss":    [0.32, 0.42, 0.12, 0.34, 0.067],
	"upgrade": [0.45, 0.07, 0.08, 0.00, 0.124],
	"pause":   [0.23, 0.00, 0.00, 0.00, 0.044],
	"win":     [0.31, 0.00, 0.00, 0.00, 0.092],
	"lose":    [0.18, 0.00, 0.00, 0.00, 0.093],
}
# Trim (dB), pitch variation, variant count, maximum overlap, steal priority.
const CUES := {
	"shot":    [-10.8, 0.036, 5, 5, 4],
	"charge":  [-15.1, 0.000, 1, 1, 5],
	"blast":   [-6.0,  0.026, 1, 2, 5],
	"reload":  [-8.6,  0.000, 1, 1, 4],
	"ready":   [-13.0, 0.000, 1, 1, 3],
	"dry":     [-11.0, 0.044, 1, 1, 2],
	"hit":     [-12.4, 0.035, 3, 3, 2],
	"crit":    [-12.2, 0.014, 1, 2, 3],
	"kill":    [-9.1,  0.000, 1, 2, 4],
	"boom":    [-12.7, 0.062, 3, 4, 2],
	"hurt":    [-7.8,  0.031, 3, 2, 5],
	"shield":  [-13.5, 0.000, 1, 1, 3],
	"shatter": [-9.2,  0.022, 1, 1, 5],
	"charged": [-9.8,  0.000, 1, 1, 5],
	"dash":    [-8.0,  0.034, 1, 2, 4],
	"jump":    [-15.4, 0.068, 1, 1, 2],
	"land":    [-13.3, 0.062, 1, 1, 2],
	"step":    [-17.2, 0.064, 6, 3, 1],
	"hostile": [-12.6, 0.064, 3, 5, 2],
	"alarm":   [-14.2, 0.000, 1, 1, 4],
	"pickup":  [-12.1, 0.000, 1, 2, 4],
	"spawn":   [-16.7, 0.045, 1, 3, 1],
	"pulse":   [-7.7,  0.000, 1, 1, 5],
	"release": [-11.9, 0.000, 1, 1, 4],
	"wave":    [-9.2,  0.000, 1, 1, 5],
	"hover":   [-20.6, 0.018, 1, 1, 1],
	"select":  [-13.5, 0.000, 1, 1, 4],
	"win":     [-7.6,  0.000, 1, 1, 6],
	"lose":    [-7.6,  0.000, 1, 1, 6],
}
const VOICE_COUNT := 24
const PAN_STEPS := 4

var _phase := "menu"
var _heat := 0.0
var _gain := 1.0
var _duck := 0.0
var _bus := ""
var _music_bus := ""
var _filter := AudioEffectLowPassFilter.new()
var _pulse := 0.0
var _muffle := 0.0
var _pans: Array[String] = []
var _voices: Array[AudioStreamPlayer] = []
var _score: Array[AudioStreamPlayer] = []
var _levels: Array[float] = []
var _charging: AudioStreamPlayer
var _releasing := false
var _closing := false
var _bank := {}
var _previous := {}
var _rng := RandomNumberGenerator.new()
var _order := 0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_bus = "Afterglow_%d" % get_instance_id()
	_add_bus(_bus, "Master")
	var limiter := AudioEffectHardLimiter.new()
	limiter.ceiling_db = -1.2
	AudioServer.add_bus_effect(AudioServer.get_bus_index(_bus), limiter)
	set_volume(_gain)
	_music_bus = _bus + "_Score"
	_add_bus(_music_bus, _bus)
	_filter.cutoff_hz = 19500.0
	_filter.resonance = 0.44
	AudioServer.add_bus_effect(AudioServer.get_bus_index(_music_bus), _filter)
	for i in range(-PAN_STEPS, PAN_STEPS + 1):
		if i == 0:
			_pans.append(_bus)
			continue
		var name_pan := "%s_%d" % [_bus, i]
		_add_bus(name_pan, _bus)
		_pans.append(name_pan)
		var effect := AudioEffectPanner.new()
		effect.pan = float(i) / PAN_STEPS * 0.86
		AudioServer.add_bus_effect(AudioServer.get_bus_index(name_pan), effect)
	for id: String in CUES:
		var bank: Array[AudioStream] = []
		var n: int = CUES[id][2]
		for i in n:
			var path := "res://audio/sfx/%s%s.wav" % [id, str(i) if n > 1 else ""]
			var sound := load(path) as AudioStreamWAV
			if id == "charge":
				# The first 850 ms are the rising tone. Sustain the crossfaded last second.
				sound.loop_begin = roundi(0.85 * sound.mix_rate)
				sound.loop_end = roundi(1.85 * sound.mix_rate)
				sound.loop_mode = AudioStreamWAV.LOOP_FORWARD
			bank.append(sound)
		_bank[id] = bank
	for i in VOICE_COUNT:
		var voice := _player("Voice%d" % i)
		voice.set_meta("cue", "")
		_voices.append(voice)
	_charging = _player("Charge")
	for id: String in TRACKS:
		var song := load("res://audio/score/%s.ogg" % id) as AudioStreamOggVorbis
		song.loop = true
		var stem := _player(id.capitalize())
		stem.bus = _music_bus
		stem.stream = song
		stem.volume_db = -80.0
		_score.append(stem)
		_levels.append(0.0)
	# A single start frame keeps the independently faded parts on the same downbeat.
	for stem in _score:
		stem.play()


func _add_bus(bus_name: String, send: String) -> void:
	# Godot 4.7 Web can insert add_bus(-1) before Master in its sample mixer.
	# Grow the array in place so both mixers keep Master at index zero.
	var idx := AudioServer.bus_count
	AudioServer.bus_count = idx + 1
	AudioServer.set_bus_name(idx, bus_name)
	AudioServer.set_bus_send(idx, send)


func _player(label: String) -> AudioStreamPlayer:
	var player := AudioStreamPlayer.new()
	player.name = label
	player.bus = _bus
	add_child(player)
	return player


func set_volume(linear: float) -> void:
	_gain = clampf(linear, 0.0, 1.0)
	if _bus.is_empty():
		return
	var idx := AudioServer.get_bus_index(_bus)
	AudioServer.set_bus_mute(idx, _gain <= 0.0)
	AudioServer.set_bus_volume_db(idx, linear_to_db(maxf(_gain, 0.0001)))


func set_heat(t: float) -> void:
	_heat = clampf(t, 0.0, 1.0)


func set_pulse(seconds_left: float) -> void:
	if _pulse > 0.0 and seconds_left <= 0.0:
		play_sfx("release")
	_pulse = maxf(0.0, seconds_left)


func set_phase(id: String) -> void:
	if not MIX.has(id) or id == _phase:
		return
	_phase = id
	if id != "combat" and id != "boss":
		stop_charge()
		_heat = 0.0
		_pulse = 0.0
	# Cut long tails when the player immediately retries or returns to the title.
	if id == "combat" or id == "menu":
		for voice in _voices:
			if voice.get_meta("cue") in ["win", "lose"]:
				voice.stop()


func stop_charge() -> void:
	_releasing = true


func play_sfx(id: String, pan: float = 0.0, intensity: float = 1.0, rate: float = 1.0) -> void:
	if _closing or not _bank.has(id):
		return
	if id in ["blast", "reload", "win", "lose"]:
		stop_charge()
	if intensity <= 0.0:
		return
	var cue: Array = CUES[id]
	var voice: AudioStreamPlayer
	if id == "charge":
		if _charging.playing and not _releasing:
			return
		_releasing = false
		voice = _charging
	else:
		voice = _find_voice(id, cue[3], cue[4])
		if voice == null:
			return
	_order += 1
	voice.set_meta("cue", id)
	voice.set_meta("order", _order)
	var n: int = cue[2]
	var variant := 0
	if n > 1:
		var last: int = _previous.get(id, -1)
		variant = _rng.randi_range(0, n - 2 if last >= 0 else n - 1)
		if last >= 0 and variant >= last:
			variant += 1
		_previous[id] = variant
	voice.stream = _bank[id][variant]
	voice.bus = _pans[PAN_STEPS + roundi(clampf(pan, -1.0, 1.0) * PAN_STEPS)]
	voice.volume_db = cue[0] + linear_to_db(clampf(intensity, 0.0001, 1.5))
	var pitch := clampf(rate, 0.5, 2.0)
	if _pulse > 0.0 and id in ["hostile", "alarm", "spawn", "boom"]:
		pitch *= 0.71
	voice.pitch_scale = pitch * (1.0 + _rng.randf_range(-cue[1], cue[1]))
	voice.play()
	if id in ["blast", "hurt", "pulse", "wave", "win", "lose"]:
		_duck = 0.56
	elif id == "shot":
		_duck = maxf(_duck, 0.145)


func _find_voice(id: String, limit: int, priority: int) -> AudioStreamPlayer:
	var available: AudioStreamPlayer
	var same: AudioStreamPlayer
	var steal: AudioStreamPlayer
	var count := 0
	var lowest := priority
	for voice in _voices:
		if not voice.playing:
			available = voice
			continue
		var other: String = voice.get_meta("cue")
		if other == id:
			count += 1
			if same == null or voice.get_meta("order") < same.get_meta("order"):
				same = voice
		var rank: int = CUES[other][4]
		if rank < lowest or (rank == lowest and (steal == null or voice.get_meta("order") < steal.get_meta("order"))):
			lowest = rank
			steal = voice
	if count >= limit:
		return same
	return available if available != null else steal


func _process(delta: float) -> void:
	if _releasing and _charging.playing:
		_charging.volume_db -= 1100.0 * delta
		if _charging.volume_db < -65.0:
			_charging.stop()
	_duck *= exp(-delta * 4.8)
	# Sweep only the score. Keep player feedback clear and stems synchronized.
	var focus := clampf(_pulse / 0.68, 0.0, 1.0)
	if _phase == "pause":
		focus = 0.86
	if absf(_muffle - focus) > 0.0001:
		_muffle = lerpf(_muffle, focus, 1.0 - exp(-14.0 * delta))
		_filter.cutoff_hz = 19500.0 * pow(0.037, _muffle)
	var mix: Array = MIX[_phase]
	for i in _score.size():
		var target: float = mix[i]
		if (_phase == "combat" or _phase == "boss") and i == 2:
			target += _heat * 0.178
		var speed := 2.4 if target > _levels[i] else 4.1
		if _phase == "pause":
			speed = 9.0
		_levels[i] = lerpf(_levels[i], target, 1.0 - exp(-speed * delta))
		_score[i].volume_db = linear_to_db(maxf(_levels[i] * (1.0 - _duck), 0.0001))


## Await before an explicit quit so the background mixer can retire active streams.
func shutdown() -> void:
	_closing = true
	set_process(false)
	for player in get_children():
		if player is AudioStreamPlayer:
			player.stop()
	await get_tree().create_timer(0.14, true, false, true).timeout


func _exit_tree() -> void:
	for pan in _pans:
		if pan != _bus:
			var idx := AudioServer.get_bus_index(pan)
			if idx > 0:
				AudioServer.remove_bus(idx)
	var score_idx := AudioServer.get_bus_index(_music_bus)
	if score_idx > 0:
		AudioServer.remove_bus(score_idx)
	var mix_idx := AudioServer.get_bus_index(_bus)
	if mix_idx > 0:
		AudioServer.remove_bus(mix_idx)
