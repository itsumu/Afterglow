extends SceneTree

var g
var checks = 0
var failures = 0
var dt=1./60.

func _initialize():
	call_deferred("run")

func check(value:bool,label:String):
	checks+=1
	if not value:
		failures+=1
		printerr("FAIL ",label)

func frames(n:int):
	for i in n:
		if g.state!="play": break
		g.age+=dt
		g.step(dt)

func mouse(b:int,down:bool):
	var e=InputEventMouseButton.new()
	e.button_index=b
	e.pressed=down
	g._input(e)

func press(k:Key):
	var e=InputEventKey.new()
	e.keycode=k
	e.physical_keycode=k
	e.pressed=true
	g._input(e)

func run():
	seed(9019)
	g=load("res://main.tscn").instantiate()
	root.add_child(g)
	g.testing=true
	g.review_freeze=true
	await process_frame
	check(g.state=="menu","opens to title")
	check(g.geom.cover.size()==12,"map collision count")
	for b:AABB in g.geom.cover:
		var start=b.get_center()-Vector3.RIGHT*(b.size.x*.5+1.)
		check(absf(g.geom.ray(start,Vector3.RIGHT,4.)-1.)<.001,"cover intercept")
		check(not g.geom.visible_between(start,b.get_center()+Vector3.RIGHT*(b.size.x*.5+1.)),"line of sight")
		check(g.geom.resolve(b.get_center(),.41).distance_to(b.get_center())>.41,"player obstruction")
		check(is_equal_approx(g.geom.floor_at(b.get_center()+Vector3.UP*3.,.41),b.end.y),"land on top")
	press(KEY_ENTER)
	g.feet=Vector3(0,0,-10)
	g.swarm.spawn("boss")
	check(g.feet.distance_to(g.swarm.boss.pos)>12., "boss gate separation")
	g.start()
	check(g.state=="play" and g.wave==1,"start")
	mouse(MOUSE_BUTTON_LEFT,true)
	frames(18)
	mouse(MOUSE_BUTTON_LEFT,false)
	check(g.ammo==27,"primary auto")
	press(KEY_R)
	frames(10)
	mouse(MOUSE_BUTTON_LEFT,true)
	mouse(MOUSE_BUTTON_LEFT,false)
	frames(90)
	check(g.ammo==30,"reload")
	mouse(MOUSE_BUTTON_RIGHT,true)
	frames(54)
	check(g.charge>.99,"full charge")
	mouse(MOUSE_BUTTON_RIGHT,false)
	frames(2)
	check(g.ammo==25 and not g.charging,"charged release")
	var a=g.feet
	press(KEY_SHIFT)
	g.hurt(70.,a)
	frames(12)
	check(g.hp==100. and g.shield==50. and g.feet.distance_to(a)>4.,"dash distance and i-frames")
	press(KEY_SPACE)
	frames(22)
	check(g.feet.y>1.4 and not g.grounded,"jump")
	frames(50)
	check(g.grounded,"land")
	press(KEY_ESCAPE)
	check(g.state=="pause","pause")
	var before = g.elapsed
	g.act("settings")
	press(KEY_ESCAPE)
	check(g.state=="pause" and is_equal_approx(before,g.elapsed),"settings back")
	press(KEY_ESCAPE)
	g.gain(100.)
	press(KEY_Q)
	var t=g.swarm.clock_s
	frames(30)
	check(g.pulse>4. and g.swarm.clock_s-t<.16,"time field")
	g.act("menu")
	g.start()
	frames(6000)
	check(g.state=="lose","idle player dies")
	print("IDLE ",g.state," after ",snapped(g.elapsed,.1)," seconds")
	press(KEY_ENTER)
	check(g.hp==100. and g.loot.is_empty() and g.kills==0 and g.wave==1 and g.ammo==30 and g.shield==50.,"retry resets")
	# Play via the normal aim, primary fire, skill, reload and upgrade path.
	# No direct damage, wave skips, resource injections or invulnerability.
	for mode in [0,1,2]:
		seed(378+mode)
		g.difficulty=mode
		g.start()
		var phase=0
		var peak=0
		var target=0
		var wait=0
		var min_hp=100.
		for frame in 10800:
			if frame%90==0: await process_frame
			if g.state=="upgrade":
				var j=0
				for perk in [0,4,1,5,3,2,6]:
					if perk in g.choices:
						j=g.choices.find(perk)
						break
				press(KEY_1+j)
				check(g.perks.size()==g.wave-1,"upgrade slots")
			if g.state!="play": break
			if g.energy>=100. and g.pulse<=0.: press(KEY_Q)
			if g.swarm.boss!=null: phase=maxi(phase,g.swarm.boss.stage)
			peak=maxi(peak,g.swarm.shots.size())
			min_hp=minf(min_hp,g.hp)
			var best=null
			var best_cost=INF
			for d in g.swarm.drones:
				if not d.seen or d.t<.3: continue
				var cost=d.pos.distance_to(g.cam.position)+(0 if d.n==target else 20.)
				if cost<best_cost:
					best_cost=cost
					best=d
			if best!=null:
				if target!=best.n:
					target=best.n
					wait=15
				var rel:Vector3=(best.pos-g.cam.position).normalized()
				var ty=atan2(-rel.x,-rel.z)
				var tp=asin(rel.y)
				g.yaw=rotate_toward(g.yaw,ty,dt*5.)
				g.pitch=move_toward(g.pitch,tp+sin(frame*.081)*.018,dt*3.)
				wait-=1
				g.held=wait<=0 and absf(angle_difference(g.yaw,ty))<.1
			else:
				g.held=false
				if g.ammo<10 and g.reload_time<=0.: press(KEY_R)
			for ring in g.swarm.rings:
				if absf(ring.center.distance_to(g.feet)-ring.r)<2.: press(KEY_SPACE)
			if frame%137==0 and not best and not g.swarm.drones.is_empty(): press(KEY_SPACE)
			frames(1)
		print("PLAY ",mode," ",g.state," time=",snapped(g.elapsed,.1)," kills=",g.kills," points=",g.score," phase=",phase," accuracy=",snapped(100.*g.hits/maxi(g.rounds,1),.1)," peak shots=",peak," min hp=",min_hp," choices=",g.perks)
		if mode!=2:
			check(g.state=="win" and g.wave==4,"four waves completed")
			check(g.kills==36,"all enemies")
			check(phase==2,"boss stages")
			check(g.best[mode]==g.score and g.score>0,"local ranking")
		else: check(g.state in ["win","lose"],"extreme complete")
		g.go_menu()
		await process_frame
	print("TESTS ",checks," FAILED ",failures)
	await g.sound.shutdown()
	g.queue_free()
	await process_frame
	await create_timer(.22).timeout
	quit(1 if failures else 0)
