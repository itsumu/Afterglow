extends Node3D

# Reuse a handful of dynamic batches, including the hot cores and the lens sprites.
const CAP = [1400,256,128,300]
var batches: Array[MultiMesh] = []
var cursor = [0,0,0,0]
var effects: Array = []
var lights: Array = []
var next_light = 0
const CY = Color(.08,.92,1)
const AM = Color(1.,.35,.055)

func _ready():
	for i in 4:
		var node = MultiMeshInstance3D.new()
		add_child(node)
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var b = MultiMesh.new()
		b.transform_format = MultiMesh.TRANSFORM_3D
		b.use_colors = true
		var mat = StandardMaterial3D.new()
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.vertex_color_use_as_albedo = true
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		mat.albedo_color = Color(2.5,2.5,2.5)
		mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		var shape
		match i:
			0:
				shape = BoxMesh.new()
			1:
				shape = SphereMesh.new()
				shape.radial_segments = 12
				shape.rings = 7
			2:
				shape = TorusMesh.new()
				shape.outer_radius = 1.
				shape.inner_radius = .975
				shape.rings = 64
				shape.ring_segments = 5
			3:
				shape = QuadMesh.new()
		shape.material = mat
		if i == 3:
			var halo = ShaderMaterial.new()
			halo.shader = preload("res://shaders/bloom.gdshader")
			shape.material = halo
		b.mesh = shape
		b.instance_count = CAP[i]
		b.visible_instance_count = 0
		b.custom_aabb = AABB(Vector3(-80,-40,-80),Vector3(160,120,160))
		node.multimesh = b
		batches.append(b)
	for i in 6:
		var light = OmniLight3D.new()
		light.shadow_enabled = false
		add_child(light)
		light.light_energy = 0.
		lights.append(light)

func clear():
	effects.clear()
	for l in lights:
		l.light_energy = 0.
	begin()
	finish()

func begin():
	cursor.fill(0)

func finish():
	for i in 4:
		batches[i].visible_instance_count = cursor[i]

func add(i:int,p:Vector3,basis_:Basis,c:Color):
	var j:int = cursor[i]
	if j >= CAP[i]: return
	batches[i].set_instance_transform(j, Transform3D(basis_,p))
	batches[i].set_instance_color(j,c)
	cursor[i] = j+1

func bead(p:Vector3,diameter:float,color:Color):
	add(1,p,Basis.IDENTITY.scaled(Vector3.ONE*diameter),color)

func glare(p:Vector3,diameter:float,color:Color):
	add(3,p,Basis.IDENTITY.scaled(Vector3.ONE*diameter),color)

func ring(p:Vector3,r:float,c:Color,normal:Vector3=Vector3.UP):
	add(2,p,Basis(Quaternion(Vector3.UP,normal.normalized())).scaled(Vector3.ONE*r),c)

func line(a:Vector3,b:Vector3,w:float,c:Color):
	var v = b-a
	if v.length_squared() < .000001: return
	var basis_ = Basis(Quaternion(Vector3.BACK,v.normalized()))*Basis.from_scale(Vector3(w,w,v.length()))
	add(0,(a+b)*.5,basis_,c)

func lamp(p:Vector3,col:Color,energy:float,r:float):
	var l = lights[next_light]
	l.position = p
	l.light_color = col
	l.light_energy = energy
	l.omni_range = r
	next_light = (next_light+1)%lights.size()

func beam(a:Vector3,b:Vector3,w:float,col:Color,t:float=.085):
	effects.append([0,t,t,a,b,w,col])

func ripple(pos:Vector3,r:float,c:Color,normal:Vector3=Vector3.UP,t:float=.38):
	effects.append([1,t,t,pos,normal,r,c])

func burst(p:Vector3,c:Color,count:int,impact:float=1.,normal:Vector3=Vector3.UP):
	for i in count:
		var t = randf_range(.12,.52)*sqrt(impact)
		var v = (Vector3(randf_range(-1,1),randf_range(-.6,1.),randf_range(-1,1)).normalized()+normal*.38)*randf_range(2.,10.)*impact
		var col = c.lerp(Color.WHITE,pow(randf(),3.))
		effects.append([2,t,t,p,v,randf_range(.009,.034)*impact,col])
	if count > 10:
		lamp(p,c,3.*impact,3.5*impact)
		var t = .27*impact
		effects.append([3,t,t,p,normal,3.7*impact,c])
		ripple(p,1.6*impact,c,normal)
		ripple(p,1.4*impact,c,Vector3.UP,.48)

func tick(dt:float):
	for l in lights:
		l.light_energy = move_toward(l.light_energy,0.,dt*23.)
	for j in range(effects.size()-1,-1,-1):
		var e = effects[j]
		e[1] -= dt
		if e[1] <= 0.:
			effects.remove_at(j)
			continue
		var u:float = e[1]/e[2]
		var p:Vector3 = e[3]
		var v:Vector3 = e[4]
		var w:float = e[5]
		var c:Color = e[6]
		c.a *= minf(1.,u*2.)
		match e[0]:
			0:
				line(p,v,w*u,c)
				line(p,v,w*.36*u,Color(1,1,1,u))
			1:
				ring(p,w*(1.-pow(u,3.)),Color(c,u),v)
			2:
				line(p,p+v*.037,w*u,c)
				v.y -= 13.*dt
				p += v*dt
				if p.y < .045:
					p.y = .045
					v.y = absf(v.y)*.42
				e[3] = p
				e[4] = v*(1.-dt*1.25)
			3:
				glare(p,w*(1.35-u*.55),Color(c,u))
				bead(p,w*.24*u,Color(c,u*.62))
