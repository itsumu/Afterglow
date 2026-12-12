extends SceneTree
var g
var out = "/private/tmp/afterglow-test/"
func _initialize():
	call_deferred("review")
func snap(tag:String):
	for i in 4: await process_frame
	await RenderingServer.frame_post_draw
	var im = root.get_texture().get_image()
	var code = im.save_png(out+tag+".png")
	print("CAPTURE ",tag," ",im.get_size()," ",code," fps ",Engine.get_frames_per_second()," draws ",Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
func review():
	DirAccess.make_dir_recursive_absolute(out)
	g = load("res://main.tscn").instantiate()
	root.add_child(g)
	g.testing = true
	for i in 26: await process_frame
	await snap("menu")
	g.start()
	g.review_freeze=true
	for i in 198: g.step(1./60.)
	await snap("battle")
	g.held = true
	for i in 11: g.step(.016)
	await snap("hit")
	g.held = false
	g.swarm.clear()
	g.fx.clear()
	g.wave = 3
	g.next_wave()
	for i in 171: g.step(1./60.)
	g.charging=true
	g.charge=.72
	g.step(.016)
	await snap("boss")
	g.wave = 2
	g.upgrade()
	await snap("upgrade")
	g.act("1")
	g.transition("pause")
	g.act("settings")
	await snap("settings")
	g.finish(true)
	await snap("result")
	await g.sound.shutdown()
	g.queue_free()
	await process_frame
	await create_timer(.22).timeout
	quit()
