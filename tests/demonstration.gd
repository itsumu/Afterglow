extends SceneTree
# A deterministic in-engine full run for video capture. The driver only provides
# input and camera movement. Combat, clocks and all consequences use the normal game.
var g
var target_id = -1
var aim_time = 0.

var t = 0.
var move_key = 0
var frame = 0
var focus = false
const DT = 1./30.
func _initialize():
	call_deferred("run")

func strafe(key:int):
	if key==move_key: return
	for k in [move_key,key]:
		if k==0: continue
		var input=InputEventKey.new()
		input.physical_keycode=k
		input.keycode=k
		input.pressed=(k==key)
		Input.parse_input_event(input)
	move_key=key

func pilot():
	g.held = false
	var chosen=null
	var value=-INF
	for d in g.swarm.drones:
		if not d.seen or d.t<.23: continue
		var delta=d.pos-g.cam.position
		var center=-g.cam.basis.z.dot(delta.normalized())
		var weight=1.35*center-.03*delta.length()+.48*d.wind+(.75 if d.n==target_id else 0.)
		if weight>value:
			value=weight
			chosen=d
	if chosen==null:
		if g.ammo<10 and not g.charging: g.reload()
		strafe(0)
		if g.charging: g.charge_input(false)
		return
	if chosen.n!=target_id:
		target_id=chosen.n
		aim_time=0.
		focus=g.ammo>=5 and (g.kills==0 or (chosen.kind=="brute" and g.kills%2==0) or (chosen.kind=="boss" and chosen.stage==0))
	aim_time+=DT
	var ray:Vector3=(chosen.pos-g.cam.position).normalized()
	var y=atan2(-ray.x,-ray.z)
	var p=asin(ray.y)
	var ydiff=angle_difference(g.yaw,y)
	g.yaw+=clampf(ydiff*.29,-.099,.099)
	g.pitch+=clampf((p-g.pitch)*.24,-.045,.045)+.0019*sin(t*3.5)
	var aligned=absf(ydiff)<.051 and absf(p-g.pitch)<.048
	if focus and not g.charging and g.ammo>=5 and g.reload_time<=0. and absf(ydiff)<.28:
		g.charge_input(true)
	if g.charging:
		if g.charge>=.98 and aligned:
			g.charge_input(false)
			focus=false
	elif aligned and aim_time>.28: g.held=true
	if g.energy>=100. and g.pulse<=0. and (g.swarm.drones.size()>=2 or g.wave==4): g.time_pulse()
	if g.wave==1 and g.elapsed<2.:
		strafe(0)
	else:
		strafe(KEY_A if floori(t*.85)%2==0 else KEY_D)
	if g.wave==1 and g.elapsed>2.84 and g.elapsed<2.88: g.dodge()
	if g.wave==2 and g.elapsed>15. and g.dash>1.99 and not g.charging: g.dodge()
	for ring in g.swarm.rings:
		var dist=ring.center.distance_to(g.feet)-ring.r
		if dist<3.1 and dist>0.: g.jump()
	for d in g.swarm.drones:
		if d.wind>.81 and d.kind=="lancer" and g.dash>1. and g.dash_time<=0.: g.dodge()
	if g.hp<60. and g.dash>1.8: g.dodge()

func run():
	seed(307)
	g=load("res://main.tscn").instantiate()
	root.add_child(g)
	g.testing=true
	g.review_freeze=true
	for i in 66: await process_frame
	g.act("start")
	while frame<4200:
		if g.state=="upgrade":
			strafe(0)
			var pick=0
			for perk in [0,4,1,5,3,6,2]:
				if perk in g.choices:
					pick=g.choices.find(perk)
					break
			for i in 48:
				if i==28: g.hud.hover=str(pick)
				await process_frame
				frame+=1
			g.act(str(pick))
			print("WAVE ",g.wave," frame ",frame+66," t ",(frame+66)/30.," hp ",g.hp," feet ",g.feet)
		if g.state!="play": break
		t+=DT
		pilot()
		g.step(DT)
		frame+=1
		await process_frame
	strafe(0)
	print("COMPLETE ",g.state," frame ",frame+66," kills ",g.kills," hp ",g.hp," score ",g.score," hits ",g.hits,"/",g.rounds)
	for i in 72: await process_frame
	await g.sound.shutdown()
	g.queue_free()
	for i in 15: await process_frame
	await process_frame
	quit()
