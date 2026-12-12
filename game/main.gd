extends Node3D

const GOLD = Color(1.,.42,.12)
const ICE = Color(.12,.89,1.)
const MINT = Color(.19,1.,.64)
const WAVE_NAMES = ["前哨接触","交叉火力","重围突袭","日蚀核心"]
const PERKS = [
	["裂变晶体","直击伤害提高 30%","PRISM"],
	["应急回路","每次击毁恢复 8 点生命","SIPHON"],
	["回声脉冲","蓄力爆炸范围与伤害提高 50%","ECHO"],
	["相位引擎","冲刺恢复加快 45% · 冲刺回盾 10","PHASE"],
	["超导线圈","连射加快 30% · 换能加快 35%","COIL"],
	["复合晶盾","护盾上限增加 45 · 回盾延迟缩短","AEGIS"],
	["时间棱镜","时隙持续 8 秒 · 立即充满","CHRONO"]
]
var world = preload("res://game/world.gd").new()
var geom = preload("res://game/geometry.gd").new()
var swarm = preload("res://game/swarm.gd").new()
var fx = preload("res://game/fx.gd").new()
var factory = preload("res://models/factory.gd").new()
var sound = preload("res://audio/director.gd").new()
var hud = preload("res://game/hud.gd").new()
var arena = preload("res://arena/arena.gd").new()
var cam := Camera3D.new()
var view
var sentinel
var visor:ShaderMaterial
var state = "menu"
var previous = "menu"
var difficulty = 1
var sensitivity = 1.
var shake_scale = .74
var volume = .74
var quality = 2
var best = [0,0,0]
var time = 0.
var age = 0.
var elapsed = 0.
var wave = 0
var score = 0
var streak = 0
var combo_time = 0.
var combo_best = 0
var kills = 0
var hits = 0
var rounds = 0
var crits = 0
var new_record = false
var perks: Array = []
var choices: Array = []
var testing := false
var feet := Vector3.ZERO
var vel := Vector3.ZERO
var dir := Vector3.ZERO
var yaw = 0.
var pitch = 0.
var recoil = 0.
var sway := Vector2.ZERO
var kick = 0.
var shake = 0.
var stride = 0.
var walk = 0.
var landing = 0.
var grounded = true
var hp = 100.
var shield = 50.
var max_shield = 50.
var regen = 0.
var immune = 0.
var hurt_fx = 0.
var hurt_dir := Vector3.ZERO
var recovery = 0.
var dash = 2.
var dash_time = 0.
var dash_dir := Vector3.ZERO
var energy = 0.
var pulse = 0.
var ammo = 30
var fire_cd = 0.
var reload_time = 0.
var reload_dur = 1.38
var charging = false
var charge = 0.
var held = false
var trigger = false
var secondary = false
var hit_fx = 0.
var hit_type = 0
var hit_value = 0
var banner_text = ""
var banner_sub = ""
var banner_time = 0.
var banner_dur = 0.
var note = ""
var note_time = 0.
var loot: Array = []
var feed: Array = []
var markers: Array = []
var wave_clear = -1.
var freeze = 0.
var headless = false
var web = OS.has_feature("web")
var review_freeze = false

func _ready():
	headless = DisplayServer.get_name()=="headless"
	testing = headless or "--review" in OS.get_cmdline_user_args()
	Input.use_accumulated_input = false
	if not web and not headless: get_window().min_size = Vector2i(960,540)
	if web: quality = 1
	load_config()
	add_child(world)
	world.build()
	world.quality(quality)
	add_child(arena)
	arena.build()
	geom.cover = arena.get_cover()
	swarm.g = self
	add_child(fx)
	add_child(cam)
	cam.near = .035
	cam.far = 600.
	cam.current = true
	view = factory.make_view()
	cam.add_child(view)
	sentinel = factory.make_enemy("boss")
	add_child(sentinel)
	add_child(sound)
	sound.set_volume(volume)
	get_tree().auto_accept_quit = false
	var ui = CanvasLayer.new()
	add_child(ui)
	var overlay = ColorRect.new()
	overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	visor = ShaderMaterial.new()
	visor.shader = preload("res://shaders/visor.gdshader")
	overlay.material = visor
	ui.add_child(overlay)
	overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	hud.g = self
	ui.add_child(hud)
	hud.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	go_menu()
	_menu_view(0.)

func load_config():
	if testing: return
	var c = ConfigFile.new()
	if c.load("user://station.cfg") != OK: return
	sensitivity = clampf(c.get_value("setup","sensitivity",1.),.2,2.5)
	volume = clampf(c.get_value("setup","volume",volume),0.,1.)
	shake_scale = clampf(c.get_value("setup","shake",shake_scale),0.,1.)
	difficulty = clampi(c.get_value("setup","difficulty",1),0,2)
	quality = clampi(c.get_value("setup","quality",quality),0,2)
	for i in 3: best[i] = c.get_value("best",str(i),0)

func save_config():
	if testing: return
	var c = ConfigFile.new()
	for key in ["sensitivity","volume","difficulty","quality"]: c.set_value("setup",key,get(key))
	c.set_value("setup","shake",shake_scale)
	for i in 3: c.set_value("best",str(i),best[i])
	c.save("user://station.cfg")

func transition(to:String):
	state = to
	age = 0.
	hud.reset_hover()
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED if state=="play" and not testing else Input.MOUSE_MODE_VISIBLE
	held = false
	trigger = false
	secondary = false
	cancel_charge()
	if state in ["win","lose","upgrade","menu"]:
		pulse = 0.
		sound.set_pulse(0.)
	if state == "play": sound.set_phase("boss" if wave==4 else "combat")
	elif state!="settings": sound.set_phase(state)

func go_menu():
	arena.clear_marks()
	swarm.clear()
	fx.clear()
	loot.clear()
	view.visible = false
	sentinel.visible = true
	transition("menu")

func start():
	arena.clear_marks()
	swarm.clear()
	fx.clear()
	loot.clear()
	feed.clear()
	markers.clear()
	perks.clear()
	sentinel.visible = false
	view.visible = true
	elapsed = 0.
	score = 0
	streak = 0
	combo_time = 0.
	combo_best = 0
	kills = 0
	hits = 0
	rounds = 0
	crits = 0
	new_record = false
	wave = 0
	max_shield = 50.
	hp = 100.
	shield = max_shield
	energy = 26.
	pulse = 0.
	feet = Vector3(0,0,12.)
	vel = Vector3.ZERO
	yaw = 0.
	pitch = .028
	walk = 0.
	sway = Vector2.ZERO
	recoil = 0.
	landing = 0.
	immune = 0.
	hurt_fx = 0.
	recovery = 0.
	regen = 0.
	shake = 0.
	hit_fx = 0.
	note_time = 0.
	freeze = 0.
	dash_time = 0.
	grounded = true
	next_wave()
	camera_step(.016)

func next_wave():
	wave += 1
	wave_clear = -1.
	ammo = 30
	reload_time = 0.
	fire_cd = 0.
	kick = 0.
	dash = 2.
	shield = max_shield
	hp = minf(hp+28.,100.)
	swarm.wave(wave)
	transition("play")
	banner(WAVE_NAMES[wave-1],["击毁无人机 · 命中发光核心造成暴击","红线锁定后，冲刺避开光束","蓄力攻击可同时击中多个目标","跃起或冲刺穿越冲击波"][wave-1],2.8)
	sound.play_sfx("wave")

func upgrade():
	var bag := []
	for i in PERKS.size():
		if i not in perks: bag.append(i)
	bag.shuffle()
	choices = bag.slice(0,3)
	swarm.clear()
	fx.clear()
	loot.clear()
	feed.clear()
	markers.clear()
	transition("upgrade")

func pick(i:int):
	var id:int = choices[i]
	perks.append(id)
	if id==5: max_shield += 45.
	if id==6: energy = 100.
	# Reset presentation and input state between waves, keep position and upgrade effects.
	dash_time = 0.
	vel = Vector3.ZERO
	immune = 1.1
	combo_time = 0.
	note_time = 0.
	next_wave()

func finish(won:bool):
	if won:
		score += roundi((1000.+maxf(0.,210.-elapsed)*8.+hp*5.)*[.75,1.,1.4][difficulty])
	new_record = score>best[difficulty]
	best[difficulty] = maxi(score,best[difficulty])
	save_config()
	transition("win" if won else "lose")
	sound.play_sfx(state)

func act(id:String):
	if id=="": return
	sound.play_sfx("select")
	match id:
		"start": start()
		"resume": transition("play")
		"settings":
			previous = state
			transition("settings")
		"back":
			save_config()
			transition(previous)
		"menu": go_menu()
		"quit": quit_cleanly()
		"difficulty":
			difficulty = (difficulty+1)%3
			save_config()
		"quality":
			quality = (quality+1)%3
			world.quality(quality)
		"fullscreen": fullscreen()
		"0","1","2": pick(int(id))

func fullscreen():
	if headless: return
	get_window().mode = Window.MODE_WINDOWED if get_window().mode==Window.MODE_FULLSCREEN else Window.MODE_FULLSCREEN

func _notification(what):
	if what==NOTIFICATION_WM_CLOSE_REQUEST: quit_cleanly()
	if what==NOTIFICATION_APPLICATION_FOCUS_OUT and state=="play" and not testing:
		transition("pause")

func _input(e):
	if e is InputEventKey and e.pressed and not e.echo:
		var key = e.keycode
		if key==KEY_F11 or (key==KEY_ENTER and e.alt_pressed):
			fullscreen()
			return
		if key==KEY_ESCAPE:
			match state:
				"play": transition("pause")
				"pause": act("resume")
				"settings": act("back")
				"lose","win": act("menu")
			return
		if state == "play":
			match e.physical_keycode:
				KEY_SPACE: jump()
				KEY_SHIFT: dodge()
				KEY_R: reload()
				KEY_Q: time_pulse()
		elif key == KEY_ENTER or key == KEY_KP_ENTER:
			match state:
				"menu","win","lose": act("start")
				"settings": act("back")
				"pause": act("resume")
		elif state == "upgrade" and key>=KEY_1 and key<=KEY_3: act(str(key-KEY_1))
	if state != "play":
		hud.handle(e)
		return
	if e is InputEventMouseMotion:
		var m:Vector2 = e.screen_relative
		if m.length_squared() > 400000.: return
		var k:float = sensitivity*.00185*(.78 if charging else 1.)
		yaw = wrapf(yaw-m.x*k,-PI,PI)
		pitch = clampf(pitch-m.y*k,-1.46,1.46)
		sway = (sway+m*.00023).limit_length(.032)
	if e is InputEventKey and not e.echo and e.physical_keycode==KEY_E:
		charge_input(e.pressed)
	if e is InputEventMouseButton:
		if e.button_index==MOUSE_BUTTON_LEFT:
			held = e.pressed
			if held and reload_time<=0.: trigger = true
		if e.button_index==MOUSE_BUTTON_RIGHT:
			charge_input(e.pressed)

func charge_input(pressed:bool):
	if pressed:
		if reload_time<=0. and ammo>=5 and not charging:
			charging = true
			charge = 0.
			sound.play_sfx("charge")
		elif ammo < 5: reload()
	elif charging:
		secondary = true

func _process(dt:float):
	dt = minf(dt,.06)
	time += dt
	age += dt
	if web and not testing and state=="play" and age>.55 and Input.mouse_mode!=Input.MOUSE_MODE_CAPTURED:
		transition("pause")
	if state=="menu" or (state=="settings" and previous=="menu"):
		_menu_view(dt)
	elif state=="play" and not review_freeze:
		step(dt)
	var play = state=="play"
	for pair in [["menu",1. if state=="menu" else 0.],["shade",0. if play or state=="menu" else (.77 if state=="upgrade" else .87)],
		["speed",dash_time*5.],["damage",hurt_fx],["strain",clampf((40.-hp)/38.,0.,1.)],["pulse",minf(pulse*2.,1.)],
		["charge",charge],["recovery",recovery]]:
		visor.set_shader_parameter(pair[0],pair[1] if play or pair[0] in ["menu","shade"] else 0.)
	hud.queue_redraw()

func _menu_view(dt:float):
	cam.position = Vector3(-.2+sin(time*.15)*.46,2.34+sin(time*.22)*.13,11.9)
	cam.fov = 52.
	cam.rotation = Vector3(.088,.224+sin(time*.12)*.021,0.)
	sentinel.position = Vector3(1.36+sin(time*.3)*.34,2.65+sin(time*.8)*.21,1.5)
	sentinel.look_at(cam.position+Vector3(-1.8,0.,0.))
	sentinel.rotate_object_local(Vector3.BACK,.11+.055*cos(time*.68))
	sentinel.scale = Vector3.ONE*2.88
	sentinel.pose(dt,.23+.2*sin(time*1.2),0.,1.)

func step(dt:float):
	elapsed += dt
	freeze = maxf(0.,freeze-dt)
	var game_dt:float = dt*(.22 if freeze>0. else 1.)
	var enemy_dt:float = game_dt*(.28 if pulse>0. else 1.)
	_timers(game_dt)
	fx.begin()
	move_player(game_dt)
	camera_step(game_dt)
	fire_step(game_dt)
	swarm.tick(enemy_dt)
	if hp>0.: _loot(game_dt)
	fx.tick(game_dt)
	fx.finish()
	if hp <= 0.:
		finish(false)
		return
	sound.set_pulse(pulse)
	sound.set_heat(clampf(.11*swarm.drones.size()+.14*wave+.22*hurt_fx,0.,1.))
	if swarm.pending.is_empty() and swarm.drones.is_empty():
		if wave_clear<0.:
			wave_clear = 1.48
			swarm.shots.clear()
			swarm.rings.clear()
			banner("区域肃清" if wave<4 else "核心熄灭","",1.45)
		wave_clear -= dt
		if wave_clear <= 0.:
			if wave == 4: finish(true)
			else: upgrade()

func _timers(dt:float):
	immune = maxf(0.,immune-dt)
	regen = maxf(0.,regen-dt)
	dash_time = maxf(0.,dash_time-dt)
	dash = minf(2.,dash+dt*(1.45 if 3 in perks else 1.)/2.55)
	shake = maxf(0.,shake-dt*3.6)
	landing = move_toward(landing,0.,dt*.85)
	kick = maxf(0.,kick-dt*8.3)
	recoil *= exp(-dt*11.)
	sway *= exp(-dt*9.)
	hit_fx = maxf(0.,hit_fx-dt*4.9)
	hurt_fx = maxf(0.,hurt_fx-dt*2.6)
	recovery = maxf(0.,recovery-dt*2.4)
	pulse = maxf(0.,pulse-dt)
	banner_time -= dt
	note_time -= dt
	combo_time -= dt
	if combo_time<=0.: streak = 0
	if regen <= 0. and shield<max_shield:
		shield = minf(max_shield,shield+dt*17.)
		if shield == max_shield: sound.play_sfx("shield",0.,.42)
	for list in [feed,markers]:
		for i in range(list.size()-1,-1,-1):
			list[i].life -= dt
			if list[i].life <= 0.: list.remove_at(i)

func motion_input() -> Vector3:
	var x = float(Input.is_physical_key_pressed(KEY_D))-float(Input.is_physical_key_pressed(KEY_A))
	var z = float(Input.is_physical_key_pressed(KEY_S))-float(Input.is_physical_key_pressed(KEY_W))
	return Vector3(x,0.,z).normalized().rotated(Vector3.UP,yaw)

func jump():
	if not grounded: return
	vel.y = 9.15
	grounded = false
	sound.play_sfx("jump",0.,.65)

func dodge():
	if dash < 1. or dash_time>.01: return
	dash_dir = motion_input()
	if dash_dir.is_zero_approx(): dash_dir = Vector3.FORWARD.rotated(Vector3.UP,yaw)
	dash -= 1.
	dash_time = .183
	immune = .255
	if 3 in perks: shield = minf(max_shield,shield+10.)
	sound.play_sfx("dash")
	fx.ripple(feet+Vector3.UP*.33,1.7,ICE)

func move_player(dt:float):
	dir = motion_input()
	var goal:Vector3 = dir*(5.1 if charging else 7.45)
	var f = 1.-exp(-dt*(19. if grounded else 7.))
	vel.x = lerpf(vel.x,goal.x,f)
	vel.z = lerpf(vel.z,goal.z,f)
	var motion = dash_dir*(27.8*dt) if dash_time>0. else Vector3(vel.x,0.,vel.z)*dt
	var steps = maxi(1,ceili(motion.length()/.21))
	var old = feet
	for i in steps:
		feet = geom.resolve(feet+motion/steps,.41)
	var floor_y = geom.floor_at(feet,.404)
	vel.y -= dt*23.
	feet.y += vel.y*dt
	if feet.y<=floor_y:
		if not grounded and vel.y < -3.:
			landing = minf(.14,-vel.y*.011)
			sound.play_sfx("land",0.,minf(1.,-vel.y*.085))
		grounded = true
		vel.y = 0.
		feet.y = floor_y
	else: grounded = false
	var dist = feet.distance_to(old) if grounded and dash_time<=0. else 0.
	walk = move_toward(walk,clampf(dist/(dt*7.45),0.,1.) if dt>0. else 0.,dt*6.)
	var before = floori(stride/PI)
	stride += dist*1.61
	if before<floori(stride/PI): sound.play_sfx("step",0.,.5)

func camera_step(dt:float):
	var s:float = shake*shake_scale
	var roll:float = -Vector3.RIGHT.rotated(Vector3.UP,yaw).dot(vel)*.0021
	if dash_time>0.: roll -= .055*Vector3.RIGHT.rotated(Vector3.UP,yaw).dot(dash_dir)
	cam.rotation = Vector3(pitch+recoil+s*randf_range(-.02,.02),yaw+s*randf_range(-.017,.017),roll*shake_scale)
	cam.position = feet+Vector3.UP*(1.66-landing+sin(stride*2.)*.023*walk*shake_scale)
	var target_fov = 72.+walk*1.8+dash_time*57.-charge*10.+minf(1.,pulse)*3.
	cam.fov = lerpf(cam.fov,target_fov,1.-exp(-dt*14.)) if age>.05 else 72.
	view.position = Vector3(-sway.x+.009*sin(stride)*walk,sway.y+.006*sin(2.*stride)*walk-.005*absf(vel.y)+.002*sin(time*2.3),0.)
	view.rotation = Vector3(-sway.y*.7,sway.x,-sway.x*.95)
	view.pose(dt,kick,charge,1.-reload_time/reload_dur if reload_time>0. else -1.,ammo,stride)

func banner(title:String,sub:String,duration:float):
	banner_text = title
	banner_sub = sub
	banner_time = duration
	banner_dur = duration

func notify_player(msg:String):
	note = msg
	note_time = 1.65

func sound_at(id:String,p:Vector3,intensity:float):
	var relative:Vector3 = p-cam.position
	var pan = cam.basis.x.dot(relative.normalized())
	sound.play_sfx(id,clampf(pan,-.9,.9),intensity*clampf(1.4-relative.length()*.04,.24,1.))

func time_pulse():
	if energy < 100. or pulse>0.: return
	pulse = 8. if 6 in perks else 5.
	energy = 0.
	sound.play_sfx("pulse")
	fx.ripple(feet+Vector3.UP*.5,19.,ICE,Vector3.UP,.65)
	notify_player("时隙已展开")

func gain(amount:float):
	if pulse > 0.: return
	var old = energy
	energy = minf(100.,energy+amount)
	if old < 100. and energy >= 100.:
		notify_player("时隙就绪   [ Q ]")
		sound.play_sfx("charged")

func hurt(amount:float,source:Vector3):
	if immune > 0. or hp<=0.: return
	var amount_ = amount*[.62,1.,1.28][difficulty]
	var absorbed = minf(shield,amount_)
	shield -= absorbed
	hp = maxf(0.,hp-amount_+absorbed)
	regen = 2.2 if 5 in perks else 3.85
	immune = .25
	hurt_fx = 1.
	hurt_dir = (source-feet).normalized()
	shake = .53
	sound_at("hurt",source,.88)
	if shield<=0. and absorbed>0.: sound.play_sfx("shatter",0.,.91)

func cancel_charge():
	if charging: sound.stop_charge()
	charging = false
	charge = 0.
	secondary = false

func reload():
	if ammo >= 30 or reload_time>0.: return
	cancel_charge()
	reload_dur = 1.38*(.65 if 4 in perks else 1.)
	reload_time = reload_dur
	sound.play_sfx("reload",0.,1.,1.38/reload_dur)

func fire_step(dt:float):
	fire_cd -= dt
	if reload_time>0.:
		trigger = false
		reload_time = maxf(0.,reload_time-dt)
		if reload_time<=0.:
			ammo = 30
			sound.play_sfx("ready",0.,.66)
		return
	if charging:
		charge = minf(1.,charge+dt/.85)
		var muzzle:Vector3 = view.get_node("Muzzle").global_position
		fx.glare(muzzle,.16+charge*.28,ICE)
		fx.ring(muzzle,.04+charge*.03,ICE,cam.basis.z)
		if secondary and fire_cd <= 0.:
			shoot(true)
			cancel_charge()
			trigger = false
	elif (held or trigger) and fire_cd<=0.:
		if ammo>0: shoot(false)
		else: sound.play_sfx("dry")
		trigger = false
	if ammo<=0: reload()

func shoot(blast:bool):
	ammo -= 5 if blast else 1
	rounds += 1
	var spacing = .42 if blast else .102/(1.3 if 4 in perks else 1.)
	fire_cd = spacing+maxf(fire_cd,-.012)
	kick = 1. if blast else .69
	recoil = minf(.047,recoil+(.033 if blast else .0068)*shake_scale)
	shake = maxf(shake,.54 if blast else .115)
	sound.play_sfx("blast" if blast else "shot")
	var src = cam.global_position
	var aim = -cam.global_basis.z
	var muzzle:Vector3 = view.get_node("Muzzle").global_position
	var depth = geom.ray(src,aim,90.)
	var target = null
	var crit = false
	for d in swarm.drones:
		var hit = geom.sphere_distance(src,aim,d.pos,d.r*.89)
		if hit >= depth: continue
		depth = hit
		target = d
		crit = geom.sphere_distance(src,aim,d.pos,d.r*.36)<INF
	var impact = src+aim*depth
	if target==null and depth<89.9: arena.scorch(impact,blast)
	var col = MINT if blast else ICE
	fx.beam(muzzle,impact,.098 if blast else .025,col,.135 if blast else .074)
	fx.glare(muzzle,.31 if blast else .17,col)
	fx.lamp(muzzle,col,1.85 if blast else .81,2.)
	fx.burst(impact,col if target!=null else GOLD,16 if blast else 6,.87 if blast else .46,-aim)
	var power = (47.+162.*charge*charge) if blast else 24.
	if 0 in perks: power*=1.3
	if blast and 2 in perks: power*=1.5
	var landed = false
	if target != null:
		landed = true
		if crit: crits+=1
		damage(target,power*(1.94 if crit else 1.),crit)
	if blast:
		var radius:float = (2.7+charge*2.25)*(1.5 if 2 in perks else 1.)
		fx.ripple(impact,radius,col,Vector3.UP,.44)
		fx.ripple(impact,radius*.69,col,aim,.42)
		for d in swarm.drones.duplicate():
			if d==target: continue
			var dist:float = maxf(0.,d.pos.distance_to(impact)-d.r*.6)
			if dist<radius and geom.visible_between(impact-aim*.07,d.pos):
				damage(d,power*(1.-.6*dist/radius),false)
				landed = true
	if landed: hits += 1

func damage(d,amount:float,crit:bool):
	if d.hp<=0.: return
	d.hp -= amount
	d.flash = 1.
	hit_value = roundi(amount)
	hit_type = 1 if crit else 0
	hit_fx = 1.
	markers.append({"p":d.pos+Vector3.UP*d.r*.63+Vector3.RIGHT*randf_range(-.24,.24),"val":hit_value,"crit":crit,"life":.46})
	gain(minf(amount*.039,5.))
	if d.hp>0.:
		sound.play_sfx("crit" if crit else "hit",0.,.7)
		return
	hit_type = 2
	streak += 1
	combo_best = maxi(combo_best,streak)
	combo_time = 3.9
	kills += 1
	var points = roundi({"scout":100,"lancer":180,"brute":270,"boss":1500}[d.kind]*(1.35 if crit else 1.)*(1.+minf(9.,streak-1)*.18)*[.75,1.,1.4][difficulty])
	score += points
	feed.push_front({"life":2.2,"points":points,"crit":crit,"kind":d.kind})
	if feed.size()>3: feed.pop_back()
	fx.burst(d.pos,GOLD,97 if d.kind=="boss" else 32,clampf(d.r,.94,2.8),(cam.position-d.pos).normalized())
	fx.ripple(d.pos,d.r*2.2,ICE,(cam.position-d.pos).normalized())
	sound_at("boom",d.pos,1.3)
	sound.play_sfx("kill",0.,.86)
	shake = maxf(shake,.26)
	freeze = .12 if d.kind=="boss" else .045
	if 1 in perks: hp = minf(100.,hp+8.)
	gain(4.)
	if d.kind=="brute" or kills%3==0 or hp<36.:
		var p:Vector3 = d.pos
		p.y = geom.floor_at(p,.19)+.67
		loot.append({"p":p,"t":0.})
	if d.kind=="boss": swarm.boss = null
	d.node.queue_free()
	swarm.drones.erase(d)

func _loot(dt:float):
	for i in range(loot.size()-1,-1,-1):
		var item = loot[i]
		item.t += dt
		var p:Vector3 = item.p+Vector3.UP*.13*sin(time*3.5)
		var to:Vector3 = feet+Vector3.UP-p
		if to.length()<4.2 and geom.visible_between(feet+Vector3.UP,p):
			item.p += to.normalized()*dt*10.
		if to.length()<1.15:
			hp = minf(100.,hp+23.)
			shield = minf(max_shield,shield+15.)
			gain(9.)
			recovery = 1.
			sound.play_sfx("pickup")
			loot.remove_at(i)
			continue
		if item.t>19.:
			loot.remove_at(i)
			continue
		fx.ring(p,.34,MINT)
		fx.ring(p,.26,MINT,cam.basis.z)
		fx.glare(p,1.8,Color(MINT,.5))
		for axis in [cam.basis.x,cam.basis.y]:
			fx.line(p-axis*.164,p+axis*.164,.079,MINT)

func _exit_tree():
	swarm.g = null

func quit_cleanly():
	if state=="quitting": return
	state="quitting"
	set_process(false)
	set_process_input(false)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	await sound.shutdown()
	get_tree().quit()
