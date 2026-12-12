extends SceneTree
## Optional direct recording from Godot's digital mixer, independent of device volume.
## godot --headless --path . -s res://audio/audition.gd -- /tmp/afterglow-mix.wav

const Director := preload("res://audio/director.gd")


func _initialize() -> void:
	_audition.call_deferred()


func _audition() -> void:
	var args := OS.get_cmdline_user_args()
	if args.is_empty() or args[0].get_extension().to_lower() != "wav":
		printerr("Provide a WAV destination after --")
		quit(2)
		return
	var initial_count := AudioServer.bus_count
	var effect_index := AudioServer.get_bus_effect_count(0)
	var recorder := AudioEffectRecord.new()
	AudioServer.add_bus_effect(0, recorder)
	recorder.set_recording_active(true)
	var d := Director.new()
	root.add_child(d)
	d._rng.seed = 1901
	d.set_volume(1.0)
	var samples := 0
	for bank: Array in d._bank.values():
		for sound: AudioStream in bank:
			assert(sound.get_length() > 0.0)
			samples += 1
	for i in d._score.size():
		assert(is_equal_approx(d._score[i].stream.get_length(), 24.0 if i == 4 else 64.0))
	await create_timer(2.15).timeout
	d.play_sfx("hover")
	await create_timer(0.35).timeout
	d.play_sfx("select")
	await create_timer(0.52).timeout
	d.set_phase("combat")
	d.set_heat(0.75)
	d.play_sfx("wave")
	await create_timer(0.5).timeout
	for j in 4:
		d.play_sfx("step", 0.12 * (-1) ** j, 0.5)
		await create_timer(0.24).timeout
	d.play_sfx("hostile", -0.7)
	for j in 9:
		d.play_sfx("shot")
		if j > 1:
			d.play_sfx("crit" if j == 5 else "hit", -0.1, 0.7)
		if j == 6:
			d.play_sfx("kill", 0.0, 0.86)
			d.play_sfx("boom", -0.4)
		await create_timer(0.102).timeout
	d.play_sfx("reload")
	await create_timer(1.38).timeout
	d.play_sfx("ready", 0.0, 0.66)
	await create_timer(0.4).timeout
	d.play_sfx("dash")
	await create_timer(0.5).timeout
	d.set_phase("boss")
	d.set_heat(1.0)
	d.play_sfx("charge")
	await create_timer(1.96).timeout
	assert(d._charging.playing)
	d.play_sfx("blast")
	d.play_sfx("kill")
	d.play_sfx("boom", 0.62)
	await create_timer(1.1).timeout
	assert(not d._charging.playing)
	d.play_sfx("hurt")
	d.play_sfx("shatter")
	await create_timer(0.84).timeout
	d.play_sfx("charged")
	await create_timer(0.97).timeout
	d.play_sfx("pulse")
	# Audition a shortened power effect with the same end transition.
	for j in 40:
		d.set_pulse((40 - j) * 0.075)
		if j == 14:
			d.play_sfx("hostile", 0.55)
		await create_timer(0.075).timeout
	d.set_pulse(0.0)
	await create_timer(0.93).timeout
	d.set_phase("win")
	d.play_sfx("win")
	await create_timer(3.10).timeout
	recorder.set_recording_active(false)
	var wave := recorder.get_recording()
	var status := wave.save_to_wav(args[0])
	AudioServer.remove_bus_effect(0, effect_index)
	await d.shutdown()
	d.queue_free()
	await process_frame
	assert(AudioServer.bus_count == initial_count)
	if status != OK:
		printerr("WAV export failed ", error_string(status))
		quit(1)
		return
	print("AUDIO_OK %d effects, 5 stems, %.2f seconds at %d Hz" % [samples, wave.get_length(), wave.mix_rate])
	quit()
