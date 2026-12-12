extends SceneTree
func _initialize():
	call_deferred("run")
func run():
	var g=load("res://main.tscn").instantiate()
	root.add_child(g)
	g.testing=true
	g.start()
	g.review_freeze=true
	for i in 40: await process_frame
	for level in [1,2,0]:
		g.world.quality(level)
		g.start()
		for i in 38:
			g.step(1./60.)
			await process_frame
		var start=Time.get_ticks_usec()
		for i in 224:
			if i%30==0: g.held=not g.held
			g.step(1./60.)
			await process_frame
		print("QUALITY ",level," ",root.size," MEAN FPS ",snapped(224000000./(Time.get_ticks_usec()-start),.1)," draw calls ",Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
	g.set_process(false)
	await g.sound.shutdown()
	g.queue_free()
	await process_frame
	await create_timer(.22).timeout
	quit()
