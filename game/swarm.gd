extends RefCounted

var g
var drones: Array = []
var shots: Array = []
var rings: Array = []
var pending: Array = []
var spawn_in := 0.
var clock_s := 0.
var wave_total := 0
var boss = null
var next_id := 0

const ENEMY = {
	"scout":[.81,108.,4.6,6.2,2.25,.68,10.],
	"lancer":[.99,163.,3.25,13.,3.8,1.14,23.],
	"brute":[1.38,388.,2.6,8.7,3.7,.93,13.],
	"boss":[2.95,4190.,3.8,10.6,1.42,.96,15.]
}
const GROUPS = [
	["scout","scout","scout","scout","lancer","scout","scout"],
	["lancer","scout","brute","scout","lancer","scout","scout","brute","lancer","scout"],
	["brute","scout","lancer","scout","lancer","brute","scout","brute","lancer","scout","scout","brute","lancer"],
	["boss"]
]
const GATES = [Vector3(0,0,-10), Vector3(-4,0,-6),Vector3(5,0,-8),Vector3(12,0,-12),Vector3(-15,0,-12),Vector3(16,0,7),Vector3(-15,0,11),Vector3(0,0,14),Vector3(-10,0,13),Vector3(12,0,13),Vector3(-3,0,-14),Vector3(9,0,-12)]
const HOT = Color(1.,.105,.025)
const SUN = Color(1.,.42,.04)

func clear():
	for d in drones:
		d.node.queue_free()
	drones.clear()
	shots.clear()
	rings.clear()
	pending.clear()
	boss = null
	clock_s = 0.
	wave_total = 0
	next_id = 0

func wave(n:int):
	pending = GROUPS[n-1].duplicate()
	wave_total = pending.size()
	spawn_in = .36
	clock_s = 0.

func spawn(kind:String,gate:int=-1):
	var stats = ENEMY[kind]
	var p:Vector3 = GATES[0]
	if gate >= 0:
		p = GATES[gate]
	elif kind == "boss":
		if p.distance_to(g.feet) < 12.:
			p = Vector3(0,0,13.)
	else:
		for i in 24:
			p = GATES.pick_random()
			if p.distance_to(g.feet) < 10: continue
			var free = true
			for other in drones:
				if other.pos.distance_to(p) < 5.: free = false
			if free: break
	p.y = {"scout":1.85,"lancer":3.6,"brute":2.05,"boss":4.65}[kind]
	var node:Node3D = g.factory.make_enemy(kind)
	g.add_child(node)
	var hp = stats[1]*[.82,1.,1.21][g.difficulty]
	next_id += 1
	var d = {"node":node,"kind":kind,"pos":p,"home":p,"vel":Vector3.ZERO,
		"hp":hp,"cap":hp,"flash":0.,"wind":0.,"cd":randf_range(.81,1.5)*[1.2,1.,.8][g.difficulty],"r":stats[0],
		"turn":1 if next_id%2 else -1,"stage":0,"t":0.,"n":next_id,"fired":0,
		"aim":g.cam.global_position,"drift":randf_range(0.,TAU),"stuck":0.,"seen":true}
	if kind == "boss":
		boss = d
		d.cd = 1.05
	drones.append(d)
	node.position = p
	node.scale = Vector3.ONE*.01
	g.fx.ripple(p,d.r*1.5,SUN)
	g.sound_at("spawn",p,.58)

func tick(dt:float):
	clock_s += dt
	spawn_in -= dt
	if pending and spawn_in <= 0. and drones.size() < [4,5,6,5][g.wave-1]:
		var i = wave_total-pending.size()
		spawn(pending.pop_front(),i if i < 3 and g.wave == 1 else -1)
		# Squadrons attack together. Time between groups is a chance to collect drops.
		var squad = [2,3,4,3][g.wave-1]
		spawn_in = [.42,.28,.24,.35][g.wave-1] if (i+1)%squad else [2.2,2.19,2.1,.8][g.wave-1]
	for d in drones:
		_move(d,dt)
		_attack(d,dt)
		_pose(d,dt)
	_projectiles(dt)
	_shockwaves(dt)

func _move(d,dt:float):
	var st:Array = ENEMY[d.kind]
	d.t += dt
	var p:Vector3 = d.pos
	var to:Vector3 = g.feet-p
	to.y = 0.
	var distance = to.length()
	var n = to.normalized() if distance>.05 else Vector3.FORWARD
	var perp = Vector3(-n.z,0,n.x)*d.turn
	d.seen = g.geom.visible_between(p,g.cam.position)
	var lateral = (.72 if sin(d.t*1.2+d.drift) > -.45 else -.45)
	var dir = n*clampf((distance-st[3])*.46,-.95,1.)+perp*lateral
	var altitude = d.home.y+sin(d.t*1.86+d.drift)*.32
	# When the line is blocked, climb above the actual cover and drift around its side.
	if not d.seen:
		d.stuck += dt
		dir = n+perp*.54
		altitude = 4.6+d.r
	else: d.stuck = 0.
	if d.kind == "boss":
		dir = n*clampf((distance-11.)*.24,-1.,1.)+perp*sin(d.t*.87)
		altitude = 5.1+sin(d.t*1.3)*.66
	if d.wind > 0.: dir *= .23
	for other in drones:
		if other == d: continue
		var diff:Vector3 = p-other.pos
		var gap:float = d.r+other.r+.85
		if diff.length() < gap:
			dir += diff.normalized()*(gap-diff.length())*1.9
	if distance < d.r+1.4: dir += n*2.9
	d.vel = d.vel.lerp(dir.limit_length(1.3)*st[2],1.-exp(-dt*4.2))
	var next:Vector3 = p+d.vel*dt*clampf((d.t-.26)*2.,0.,1.)
	next.y = move_toward(p.y,altitude,dt*3.)
	for b:AABB in g.geom.cover:
		if g.geom._inside(p,d.r*.84,b) and p.y >= b.end.y+d.r*.63:
			next.y = maxf(next.y,b.end.y+d.r*.69)
	d.pos = g.geom.resolve(next,d.r*.83,true)

func _pose(d,dt:float):
	d.flash = maxf(0.,d.flash-dt*5.5)
	d.node.position = d.pos
	d.node.look_at(g.cam.position,Vector3.UP if absf((g.cam.position-d.pos).normalized().y)<.999 else Vector3.FORWARD)
	d.node.rotate_object_local(Vector3.BACK,clampf(d.vel.dot(d.node.basis.x.normalized())*.062,-.35,.35))
	d.node.scale = Vector3.ONE*maxf(.01,d.r*smoothstep(0.,.44,d.t))
	d.node.pose(dt,d.wind,d.flash,d.hp/d.cap)
	if d.t < .51:
		g.fx.ring(d.pos+Vector3.UP*d.r*(d.t*4.-1.),d.r*1.16,Color(SUN,1.-d.t*1.8))
	if d.wind > 0.:
		var at:Vector3 = d.pos+(g.cam.position-d.pos).normalized()*d.r*.71
		g.fx.glare(at,1.3+d.wind*2.,Color(HOT,.47+d.wind*.45))
		g.fx.ring(at,(.23+.62*(1.-d.wind))*d.r,SUN,(g.cam.position-d.pos).normalized())
		if _laser(d):
			var v:Vector3 = (d.aim-d.pos).normalized()
			g.fx.line(at,d.pos+v*g.geom.ray(d.pos,v,43.),.015+.014*d.wind,Color(HOT,.55+.45*d.wind))

func _laser(d) -> bool:
	return d.kind=="lancer" or (d.kind=="boss" and d.fired%3==1)

func _attack(d,dt:float):
	var st:Array = ENEMY[d.kind]
	if d.kind == "boss":
		var phase = 2 if d.hp < d.cap*.33 else (1 if d.hp < d.cap*.68 else 0)
		if phase > d.stage:
			d.stage = phase
			pending.append_array(["scout","lancer"] if phase == 1 else ["scout","scout","brute"])
			spawn_in = .2
			_shock(d)
			g.banner("日冕风暴", "跃起或冲刺穿越冲击波", 2.1)
	d.cd -= dt
	if d.cd > 0.: return
	if d.wind == 0.:
		if not d.seen: return
		d.aim = g.feet+Vector3.UP*1.13
		if _laser(d): g.sound_at("alarm",d.pos,.85)
	d.wind += dt/st[5] * (1.+.12*d.stage)
	if d.wind < (.56 if _laser(d) else .73):
		d.aim = g.feet+Vector3.UP*1.15
	if d.wind < 1.: return
	var v:Vector3 = (d.aim-d.pos).normalized()
	g.sound_at("hostile",d.pos,1. if d.kind=="boss" else .75)
	if _laser(d):
		var length_ = g.geom.ray(d.pos,v,53.)
		var end:Vector3 = d.pos+v*length_
		g.fx.beam(d.pos,end,.17,HOT,.21)
		g.fx.burst(end,SUN,9,.78,-v)
		if _player_distance(d.pos,v,.19) < length_: g.hurt(24.,d.pos)
	elif d.kind == "boss":
		for i in range(-4,5):
			_orb(d,v.rotated(Vector3.UP,i*.138),10.5+d.stage,st[6])
		if d.fired%3==2: _shock(d)
	elif d.kind == "brute":
		for i in range(-2,3):
			_orb(d,v.rotated(Vector3.UP,i*.19),10.7,st[6])
	else: _orb(d,v,12.6,st[6])
	d.wind = 0.
	d.fired += 1
	d.cd = st[4]*randf_range(.76,1.13)*[1.18,1.,.84][g.difficulty]/(1.+d.stage*.16)

func _shock(d):
	rings.append({"center":Vector3(d.pos.x,.22,d.pos.z),"r":.4,"hit":false})
	g.sound_at("alarm",d.pos,1.)

func _shockwaves(dt:float):
	for i in range(rings.size()-1,-1,-1):
		var w = rings[i]
		w.r += dt*8.6
		g.fx.ring(w.center,w.r,SUN)
		g.fx.ring(w.center+Vector3.UP*.07,w.r+.19,HOT)
		var delta:Vector3 = g.feet-w.center
		delta.y = 0.
		if absf(delta.length()-w.r)<.66 and not w.hit:
			w.hit = true
			if g.feet.y < .49: g.hurt(19.,w.center)
		if w.r > 49.: rings.remove_at(i)

func _orb(d,dir:Vector3,speed:float,power:float):
	shots.append({"p":d.pos,"origin":d.pos,"dir":dir,"speed":speed,"power":power,"age":0.})

func _player_distance(p:Vector3,v:Vector3,r:float) -> float:
	var hit := INF
	for y in [.41,1.,1.56]:
		hit=minf(hit,g.geom.sphere_distance(p,v,g.feet+Vector3.UP*y,r+.405))
	return hit

func _projectiles(dt:float):
	for i in range(shots.size()-1,-1,-1):
		var s = shots[i]
		var dist:float = s.speed*dt
		var to:Vector3 = s.p+s.dir*dist
		var wall = g.geom.ray(s.p,s.dir,dist+.001)
		var hit = _player_distance(s.p,s.dir,.148)
		s.age += dt
		if hit <= dist and hit <= wall:
			g.hurt(s.power,s.origin)
			shots.remove_at(i)
		elif wall<=dist or s.age > 4.8:
			if wall<=dist: g.fx.burst(to,HOT,6,.6,-s.dir)
			shots.remove_at(i)
		else:
			s.p = to
			g.fx.bead(to,.32,Color(1.,.62,.18))
			g.fx.glare(to,1.9,HOT)
			g.fx.line(to,to-s.dir*.82,.108,HOT)
