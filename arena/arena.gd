extends Node3D

# ArrayMesh batches share the same surface shader. Alpha stores the finish ID.
const PEARL := Color(0.855, 0.843, 0.762, 0.0)
const CONCRETE := Color(0.617, 0.636, 0.631, 0.0)
const IVORY := Color(0.901, 0.865, 0.766, 0.1)
const ORANGE := Color(1.0, 0.368, 0.041, 0.1)
const CARBON := Color(0.132, 0.178, 0.201, 0.2)
const IRON := Color(0.323, 0.402, 0.457, 0.2)
const ALLOY := Color(0.546, 0.593, 0.605, 0.2)
const GLASS := Color(0.139, 0.266, 0.356, 0.3)
const LUMEN := Color(0.064, 0.809, 1.000, 0.4)
const GOLD := Color(1.0, 0.659, 0.24, 0.5)
const CLAY := Color(0.66, 0.435, 0.318, 0.6)
const DECK := Color(1.0, 1.0, 1.0, 0.7)
const CHALK := Color(0.906, 0.881, 0.82, 0.8)
const RUST := Color(0.986, 0.49, 0.065, 0.8)
const TRACK := Color(0.228, 0.292, 0.336, 0.8)
const X := Vector3.RIGHT
const Y := Vector3.UP
const Z := Vector3.BACK
const O := Vector3.ZERO
const UP_FACE := Basis(Vector3.RIGHT, Vector3.FORWARD, Vector3.UP)
const SCORCH_LAYER := 1 << 12
const MAX_MARKS := 24
const MARK_LIFE := 4.6

var _cover: Array[AABB] = []
var _mat := ShaderMaterial.new()
var _banner_mat := ShaderMaterial.new()
var _rng := RandomNumberGenerator.new()
var _xyz := PackedVector3Array()
var _norm := PackedVector3Array()
var _colour := PackedColorArray()
var _idx := PackedInt32Array()
var _tracking_ring: Node3D
var _ribs: Node3D
var _marks: Array[Decal] = []
var _lifetime := PackedFloat32Array()
var _next_mark := 0
var _active_marks := 0

func build() -> void:
	if not _cover.is_empty():
		return
	_rng.seed = 0xDA7A09
	var field := FastNoiseLite.new()
	field.seed = 12575
	field.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	field.fractal_type = FastNoiseLite.FRACTAL_FBM
	field.fractal_octaves = 6
	field.frequency = 0.028
	var texels := field.get_seamless_image(512, 512, false, false, 0.10)
	texels.generate_mipmaps()
	var field_tex := ImageTexture.create_from_image(texels)
	_mat.shader = preload("res://arena/composite.gdshader")
	_mat.set_shader_parameter("wear", field_tex)
	_banner_mat.shader = preload("res://arena/banner.gdshader")
	_banner_mat.set_shader_parameter("wear", field_tex)
	_deck()
	_deflectors()
	_railings()
	_sun_towers()
	_observatory()
	_canyon()
	_vapour()
	_scorch_pool()

func get_cover() -> Array[AABB]:
	return _cover

func _process(delta: float) -> void:
	if _tracking_ring:
		_tracking_ring.rotate_object_local(Z, 0.057 * delta)
		_ribs.rotate_object_local(Z, -0.096 * delta)
	if _active_marks:
		for i in _marks.size():
			if _lifetime[i] <= 0.0:
				continue
			_lifetime[i] -= delta
			var mark := _marks[i]
			if _lifetime[i] <= 0.0:
				mark.visible = false
				_active_marks -= 1
				continue
			if _lifetime[i] < 1.2:
				mark.modulate = Color(1,1,1,smoothstep(0.0,1.2,_lifetime[i]))
			if mark.emission_energy > 0.0:
				mark.emission_energy = 3.2*pow(maxf(0.0,1.0-(MARK_LIFE-_lifetime[i])/1.2),3.0)

# A shared pair of textures, projected along each surface normal. The extra
# visibility layer prevents projection over enemies, pickups and the view model.
func _scorch_pool() -> void:
	if RenderingServer.get_current_rendering_method() == "gl_compatibility":
		return
	var field := FastNoiseLite.new()
	field.frequency = 0.102
	field.seed = 34
	var base := Image.create_empty(96,96,false,Image.FORMAT_RGBA8)
	var heat := Image.create_empty(96,96,false,Image.FORMAT_RGBA8)
	for y in 96:
		for x in 96:
			var p := (Vector2(x,y)-Vector2(47.5,47.5))/48.0
			var noise := field.get_noise_2d(x,y)
			var radial := field.get_noise_2d(p.angle()*21.0,0.0)
			var r := p.length() + 0.14*noise + p.length()*0.35*radial
			var opacity := (1.0-smoothstep(0.39,0.86,r))*(1.0-smoothstep(0.82,0.99,p.length()))
			var halo := (1.0-smoothstep(0.014,0.104,absf(r-0.344)))*clampf(0.73+noise,0.0,1.0)
			var embers := (1.0-smoothstep(0.03,0.36,r))*maxf(0.0,noise+0.3)
			var intensity := clampf(halo+embers,0.0,1.0)
			base.set_pixel(x,y,Color(0.088,0.064,0.054,opacity*0.93))
			heat.set_pixel(x,y,Color(intensity,intensity*0.61,intensity*0.226,opacity))
	base.generate_mipmaps()
	heat.generate_mipmaps()
	var scorch_tex := ImageTexture.create_from_image(base)
	var ember_tex := ImageTexture.create_from_image(heat)
	_lifetime.resize(MAX_MARKS)
	for i in MAX_MARKS:
		var mark := Decal.new()
		mark.name = "ThermalTrace"+str(i)
		mark.texture_albedo = scorch_tex
		mark.texture_emission = ember_tex
		mark.cull_mask = SCORCH_LAYER
		mark.normal_fade = 0.42
		mark.upper_fade = 0.24
		mark.lower_fade = 0.24
		mark.visible = false
		add_child(mark)
		_marks.append(mark)

func clear_marks() -> void:
	for mark in _marks:
		mark.visible = false
	_lifetime.fill(0.0)
	_next_mark = 0
	_active_marks = 0

func scorch(impact: Vector3, blast: bool) -> void:
	if _marks.is_empty() or absf(impact.x)>19.0 or absf(impact.z)>16.0:
		return
	var normal := Y
	if impact.y > 0.015:
		var found := false
		for box in _cover:
			if box.grow(0.01).has_point(impact):
				var dp := impact-box.get_center()
				var axis := (dp.abs()-box.size*0.5).max_axis_index()
				normal = O
				normal[axis] = signf(dp[axis])
				found = true
				break
		if not found:
			return
	var slot := _next_mark
	for i in _marks.size():
		if _lifetime[i] > 0.0 and _marks[i].position.distance_squared_to(impact) < 0.012:
			slot = i
			break
	var trace := _marks[slot]
	if slot == _next_mark:
		_next_mark = (_next_mark+1)%MAX_MARKS
	if _lifetime[slot] <= 0.0:
		_active_marks += 1
	_lifetime[slot] = MARK_LIFE
	var diameter := _rng.randf_range(0.31,0.41) * (3.33 if blast else 1.0)
	trace.size = Vector3(diameter,0.43,diameter)
	trace.transform = Transform3D(Basis(Quaternion(Y,normal))*Basis(Y,_rng.randf_range(-PI,PI)),impact)
	trace.modulate = Color.WHITE
	trace.emission_energy = 3.2
	trace.visible = true

# Every primitive below uses clockwise faces and explicit flat normals.
func _quad(a: Vector3, b: Vector3, c: Vector3, d: Vector3, colour: Color) -> void:
	var n := (c - a).cross(b - a).normalized()
	var i := _xyz.size()
	_xyz.append(a)
	_xyz.append(b)
	_xyz.append(c)
	_xyz.append(d)
	for v in 4:
		_norm.append(n)
		_colour.append(colour)
	_idx.append(i)
	_idx.append(i + 1)
	_idx.append(i + 2)
	_idx.append(i)
	_idx.append(i + 2)
	_idx.append(i + 3)

func _face(p: Vector3, right: Vector3, up: Vector3, colour: Color) -> void:
	var r := right * 0.5
	var u := up * 0.5
	_quad(p + u - r, p + u + r, p - u + r, p - u - r, colour)

func _box(p: Vector3, size: Vector3, colour: Color, b := Basis.IDENTITY) -> void:
	var x := b.x * size.x
	var y := b.y * size.y
	var z := b.z * size.z
	_face(p + z * 0.5, x, y, colour)
	_face(p - z * 0.5, -x, y, colour)
	_face(p + y * 0.5, x, -z, colour)
	_face(p - y * 0.5, x, z, colour)
	_face(p + x * 0.5, -z, y, colour)
	_face(p - x * 0.5, z, y, colour)

func _block(p: Vector3, size: Vector3, colour: Color, cut: float) -> void:
	var w := size.x * 0.5
	var d := size.z * 0.5
	var u := Y * size.y * 0.5
	var path := [p-X*w-Z*(d-cut), p-X*(w-cut)-Z*d, p+X*(w-cut)-Z*d,
		p+X*w-Z*(d-cut), p+X*w+Z*(d-cut), p+X*(w-cut)+Z*d,
		p-X*(w-cut)+Z*d, p-X*w+Z*(d-cut)]
	for i in 8:
		var a: Vector3 = path[i]
		var b: Vector3 = path[(i+1)%8]
		_quad(b+u, a+u, a-u, b-u, colour)
	for i in range(1,7,2):
		_quad(path[0]+u,path[i]+u,path[i+1]+u,path[i+2]+u,colour)
		_quad(path[0]-u,path[i+2]-u,path[i+1]-u,path[i]-u,colour)

func _beam(a: Vector3, b: Vector3, width: float, colour: Color, thickness := -1.0) -> void:
	var u := (b - a).normalized()
	var r := u.cross(Y if absf(u.y) < 0.96 else Z).normalized()
	var depth := width if thickness <= 0.0 else thickness
	_box((a+b)*0.5, Vector3(width,a.distance_to(b),depth),colour,Basis(r,u,r.cross(u)))

func _arc(p: Vector3, b: Basis, radius: float, width: float, colour: Color, count: int, start := 0.0, span := TAU) -> void:
	var inner := radius - width
	for i in count:
		var a := start + span * i / count
		var t := start + span * (i+1) / count
		var r := b.x * cos(a) + b.y * sin(a)
		var s := b.x * cos(t) + b.y * sin(t)
		_quad(p+s*radius, p+r*radius, p+r*inner, p+s*inner, colour)

func _flush(label: String, shadows := true) -> MeshInstance3D:
	var data := []
	data.resize(Mesh.ARRAY_MAX)
	data[Mesh.ARRAY_VERTEX] = _xyz
	data[Mesh.ARRAY_NORMAL] = _norm
	data[Mesh.ARRAY_COLOR] = _colour
	data[Mesh.ARRAY_INDEX] = _idx
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, data)
	mesh.surface_set_material(0, _mat)
	var instance := MeshInstance3D.new()
	instance.name = label
	instance.mesh = mesh
	instance.layers = 1 | SCORCH_LAYER
	if not shadows:
		instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(instance)
	_xyz = PackedVector3Array()
	_norm = PackedVector3Array()
	_colour = PackedColorArray()
	_idx = PackedInt32Array()
	return instance

func _copy(source: MeshInstance3D, location: Vector3, angle := 0.0) -> void:
	var copy := MeshInstance3D.new()
	copy.name = str(source.name, "_", get_child_count())
	copy.mesh = source.mesh
	copy.layers = source.layers
	copy.cast_shadow = source.cast_shadow
	copy.transform = Transform3D(Basis(Y,angle),location)
	add_child(copy)

# The station number is cut as geometry, independent of system typefaces.
func _number(p: Vector3, b: Basis, height: float, paint: Color) -> void:
	var r := b.x * height
	var u := b.y * height
	for i in 2:
		var c := p + (i-0.5) * 0.74 * r
		var corner := 0.115
		var path := [Vector2(-0.29,0.5-corner), Vector2(-0.29+corner,0.5),
			Vector2(0.29-corner,0.5), Vector2(0.29,0.5-corner), Vector2(0.29,-0.5+corner),
			Vector2(0.29-corner,-0.5), Vector2(-0.29+corner,-0.5), Vector2(-0.29,-0.5+corner)]
		for j in 8:
			if i == 1 and j >= 6:
				continue
			var a: Vector2 = path[j]
			var t: Vector2 = path[(j+1)%8]
			var h := Vector2(0.50,0.714)
			_quad(c+r*a.x+u*a.y,c+r*t.x+u*t.y,c+r*t.x*h.x+u*t.y*h.y,c+r*a.x*h.x+u*a.y*h.y,paint)
		if i == 1:
			_face(c-r*0.2175+u*0.197, r*0.145, u*0.388, paint)
			_face(c-u*0.035, r*0.58, u*0.148, paint)

func _mark(p: Vector3, b: Basis, radius: float, paint: Color) -> void:
	# Heliostat logo repeated on the operator-facing sides of the machinery.
	for i in 2:
		_arc(p,b,radius,0.224*radius,paint,15,i*PI+0.176,PI-0.352)
	_face(p,b.x*radius*2.66,b.y*radius*0.11,paint)

func _hazard(p: Vector3, b: Basis, n: int, h: float, paint: Color) -> void:
	for i in n:
		var top := p+b.x*h*((i-(n-1)*0.5)*0.91+0.32)+b.y*h*0.5
		var bot := top-b.x*h*0.64-b.y*h
		_quad(top,top+b.x*h*0.44,bot+b.x*h*0.44,bot,paint)

func _deck() -> void:
	_face(O, X*39.6, -Z*33.6, DECK)
	# Radial landing markings and interleaved instrument dials.
	_arc(Y*0.004, UP_FACE, 4.63, 0.48, TRACK, 128)
	_arc(Y*0.006, UP_FACE, 4.61, 0.045, CHALK, 128)
	_arc(Y*0.006, UP_FACE, 4.19, 0.04, CHALK, 128)
	for i in 12:
		var a := TAU*i/12
		_arc(Y*0.007, UP_FACE, 4.50, 0.22, RUST if i%3 == 0 else CHALK, 7, a+0.054, TAU/12-0.108)
		_arc(Y*0.008, UP_FACE, 3.72, 0.035, CHALK, 10, a+0.012, TAU/12-0.024)
		var r := X*cos(a)-Z*sin(a)
		_face(Y*0.009+r*3.45,r*0.19,Y.cross(r)*0.055,CHALK)
	_number(Y*0.009,UP_FACE,2.2,CHALK)
	_face(Y*0.006-Z*1.59,X*2.92,-Z*0.15,RUST)
	for side in [-1.0, 1.0]:
		var s: float = side
		for lane in [2.12,10.75,16.62]:
			var x: float = lane * s
			var length := 5.25 if lane < 3.0 else 1.46
			for sign_z in [-1.0,1.0]:
				var ctr: Vector3 = X*x + Z*sign_z*((14.61+length)*0.5)
				_face(ctr+Y*0.003,X*0.081,-Z*(14.61-length),CHALK)
				_face(ctr+Y*0.004+X*s*0.153,X*0.032,-Z*(14.61-length),RUST)
		for t in 59:
			var pos := Z*((t-29)*0.48) + X*s*16.90 + Y*0.006
			_face(pos,X*(0.37 if t%5 == 4 else 0.14),-Z*0.049,CHALK)
		for i in 5:
			_face(Z*(5.86+i*1.91)*s+Y*0.004,X*0.105,-Z*0.75,CHALK)
		for i in 2:
			var stripe := Z * (13.1+i*0.49) * s + Y*0.004
			_face(stripe, X*1.33, -Z*0.132, RUST)
	_flush("LandingPad",false)
	# Machine service trenches and edge beacons.
	for side in [-1.0, 1.0]:
		var s: float = side
		for i in 4:
			var c := X*(11.69*s) + Z*(3.61+i*3.0)
			for j in [-1.0, 1.0]:
				c.z = (3.61+i*3.0)*j
				_face(c+Y*0.005,X*0.64,-Z*2.87,TRACK)
				for n in 18:
					_face(c+Y*0.007+Z*(n-8.5)*0.149,X*0.48,-Z*0.064,CARBON)
				_face(c+Y*0.009-X*s*0.392,X*0.036,-Z*2.52,LUMEN)
		for i in 9:
			var ctr: Vector3 = Z*s*14.92+X*(i-4)*3.7
			_face(ctr+Y*0.005,X*3.5,-Z*0.32,TRACK)
			_face(ctr+Y*0.007,X*1.21,-Z*0.064,GOLD if i%2==0 else LUMEN)
	_flush("LandingLights",false)

func _deflectors() -> void:
	# Ribbed ceramic heat exchangers with a lighting rail on the safe edge.
	_block(Y*1.80,Vector3(3.06,3.48,2.64),IRON,0.30)
	_block(Y*0.19,Vector3(3.2,0.38,2.8),CARBON,0.24)
	_block(Y*0.405,Vector3(3.15,0.069,2.75),ALLOY,0.245)
	_block(Y*1.95,Vector3(3.11,2.91,2.70),PEARL,0.30)
	_block(Y*3.465,Vector3(3.18,0.098,2.76),CARBON,0.28)
	_block(Y*3.558,Vector3(3.12,0.084,2.70),IVORY,0.285)
	for i in 2:
		var b := Basis(Y, i*PI)
		var r := b.x
		var z := b.z
		var front := z*1.354
		_face(front+Y*2.025-r*0.853,r*0.663,Y*2.75,ORANGE)
		_face(front+Y*2.025-r*0.444,r*0.063,Y*2.75,ORANGE)
		if i == 0:
			_number(front+Y*2.18+r*0.41,b,0.89,CARBON)
		else:
			_mark(front+Y*2.19+r*0.41,b,0.46,CARBON)
		_face(front+Y*1.51+r*0.41,r*1.19,Y*0.09,CARBON)
		_face(front+Y*1.31+r*0.09,r*0.56,Y*0.074,CARBON)
		for j in 3:
			_face(front+Y*1.31+r*(0.673+j*0.13),r*0.066,Y*0.074,IRON)
		for j in [-1.0,1.0]:
			_box(front+Y*1.913+r*(j*1.227),Vector3(0.112,3.013,0.087),IRON)
			_box(front+Y*2.509+r*(j*1.227)+z*0.044,Vector3(0.05,1.16,0.012),LUMEN)
		_box(front+Y*0.825,Vector3(2.38,0.36,0.057),IRON)
		for j in 8:
			var centre := front+Y*0.82+r*(j-3.5)*0.28+z*0.031
			_face(centre,r*0.23,Y*0.208,CARBON)
			_face(centre+z*0.001,r*0.15,Y*0.029,ALLOY)
		var flank := r*1.565+Y*1.906
		_box(flank,Vector3(0.05,2.91,1.79),CARBON)
		for j in 15:
			_box(flank+r*0.007+Y*(j-7)*0.169,Vector3(0.059,0.086,1.48),IRON,Basis(Z,-0.13))
		_face(flank+r*0.052+Y*1.323,-z*1.38,Y*0.047,GOLD)
		for j in [-1.0,1.0]:
			_box(flank+z*j*0.93,Vector3(0.061,2.91,0.123),ORANGE)
		var side := Basis(-z,Y,r)
		# Diagonal bracing protects the fin bank and breaks up the silhouette.
		var hub := flank+r*0.052
		_quad(hub+Y*1.27-z*0.55,hub+Y*1.27-z*0.83,hub-Y*1.24+z*0.54,hub-Y*1.24+z*0.82,IRON)
		var fillet := hub + r*0.003
		_quad(fillet+Y*1.27-z*0.645,fillet+Y*1.27-z*0.688,fillet-Y*1.24+z*0.682,fillet-Y*1.24+z*0.725,ALLOY)
		_face(hub+r*0.008-Y*0.26, -z*0.74, Y*0.42, CARBON)
		_face(hub+r*0.012-Y*0.26, -z*0.7, Y*0.35, ORANGE)
		_hazard(hub+r*0.016-Y*0.26,side,4,0.146,CARBON)
		for j in [-1.0,1.0]:
			_face(front+Y*3.19+r*j*0.815,r*0.46,Y*0.131,CARBON)
			_face(front+Y*3.19+r*j*0.815+z*0.006,r*0.265,Y*0.043,ALLOY)
			for k in [1.196,2.938]:
				_face(front+Y*k+r*j*1.093,r*0.063,Y*0.063,IRON)
		# Inset lid and access locks for players jumping over the unit.
		_face(Y*3.603+z*0.72,r*2.41,-z*0.75,IRON)
		for j in 9:
			_face(Y*3.606+z*0.72+r*(j-4)*0.25,r*0.17,-z*0.60,CARBON)
	var tower := _flush("ThermalColumn")
	tower.position = Vector3(8,0,6.6)
	for x in [-8.0,8.0]:
		for z in [-6.6,6.6]:
			var p := Vector3(x,0,z)
			if p != tower.position:
				_copy(tower,p)
			_register(p,Vector3(3.2,3.6,2.8))
	_chest(Vector3(3.4,1.38,1.6))
	var chest := _flush("Accumulator")
	chest.position = Vector3(4.3,0,10.6)
	for x in [-4.3,4.3]:
		for z in [-10.6,10.6]:
			var p := Vector3(x,0,z)
			if p != chest.position:
				_copy(chest,p)
			_register(p,Vector3(3.4,1.38,1.6))
	for size in [Vector3(4.2,2.25,2.30),Vector3(3.2,1.32,1.8)]:
		var x := 13.5 if size.y>2.0 else 6.0
		_chest(size)
		var rack := _flush("PowerManifold" if x>7 else "CoolantManifold")
		rack.position.x = x
		rack.rotation.y = PI*0.5
		_copy(rack,-X*x,PI*0.5)
		for s in [1.0,-1.0]:
			_register(X*(x*s),Vector3(size.z,size.y,size.x))

func _register(floor_center: Vector3, size: Vector3) -> void:
	_cover.append(AABB(floor_center-Vector3(size.x*0.5,0,size.z*0.5),size))

func _chest(size: Vector3) -> void:
	var h := size.y
	var w := size.x
	var d := size.z
	var tall := h > 1.5
	_block(Y*h*0.5,size-Vector3(0.066,0.09,0.12),CARBON,0.18)
	_block(Y*0.097,Vector3(w,0.194,d),IRON,0.132)
	_block(Y*(h-0.094),Vector3(w,0.188,d),ALLOY,0.121)
	_block(Y*(h-0.206),Vector3(w-0.046,0.071,d-0.042),CARBON,0.147)
	_face(Y*(h+0.002),X*(w-1.22),-Z*(d-0.27),IRON)
	for i in 2:
		var b := Basis(Y,i*PI)
		var r := b.x
		var z := b.z
		var p := z*(d*0.5-0.041)+Y*(h*0.5-0.02)
		_box(p,Vector3(w-0.32,h-0.52,0.057),IVORY if tall else ORANGE)
		_box(p+z*0.011,Vector3(w-1.22,h-0.672,0.058),IRON)
		for j in 2:
			var t := p+z*0.042+r*((w-1.28)*(j-0.5)*0.5)
			_face(t,r*((w-1.39)*0.5),Y*(h-0.819),CARBON)
			var n := 7 if tall else 3
			for k in n:
				_face(t+z*0.004+Y*((k-(n-1)*0.5)*0.168),r*((w-1.7)*0.5),Y*0.077,IRON)
		for j in [-1.0,1.0]:
			var rail: Vector3 = r*((w*0.5-0.451)*j)+z*(d*0.5-0.028)+Y*h*0.5
			_box(rail,Vector3(0.20,h-0.116,0.066),CARBON)
			_box(rail+z*0.03,Vector3(0.151,h-0.278,0.017),ALLOY if not tall else ORANGE)
			_face(rail+z*0.041+Y*(h*0.5-0.40),r*0.094,Y*0.16,LUMEN)
		var cap := r*(w*0.5-0.024)+Y*h*0.5
		_box(cap,Vector3(0.052,h-0.50,d-0.31),ORANGE if tall else IRON)
		_face(cap+r*0.03,-z*(d-0.54),Y*0.269,CARBON)
		_face(cap+r*0.032,-z*(d-0.72),Y*0.061,LUMEN)
		_face(p+z*0.047+Y*(h-0.558)*0.5,r*(w-1.05),Y*0.052,LUMEN)
		_face(Y*(h+0.004)+r*(w*0.5-0.451),r*0.205,-z*(d-0.05),CARBON)
		var side := Basis(-z,Y,r)
		_hazard(cap+r*0.039-Y*(h*0.5-0.39),side,5,0.118,IVORY)
		for j in [-1.0,1.0]:
			var lug: Vector3 = cap+r*0.032-z*j*(d*0.5-0.285)
			_face(lug, -z*0.093,Y*(h-0.59),CARBON)
			_face(lug+r*0.004, -z*0.032,Y*(h-0.72),ALLOY)
		if tall:
			_mark(cap+r*0.033+Y*0.53,side,0.224,CARBON)
		_face(Y*(h+0.005)+r*(w*0.5-0.451),r*0.126,-z*(d-0.36),ALLOY)
		_face(Y*(h+0.005)+r*0.23+z*(d*0.5-0.185),r*0.79,-z*0.078,ORANGE)
	for j in 10:
		_face(Y*(h+0.006)+X*(j-4.5)*0.155,X*0.092,-Z*(d-0.68),CARBON)

func _railings() -> void:
	for side in 2:
		var length := 39.2 if side==0 else 33.4
		var spans := 14 if side==0 else 12
		var step_size := length/spans
		_box(-Y*1.51,Vector3(length,3.18,0.64),IRON)
		_box(Y*0.229,Vector3(length,0.299,0.403),CONCRETE)
		_box(Y*0.918,Vector3(length,0.119,0.157),ORANGE)
		_box(Y*0.634,Vector3(length,0.057,0.071),ALLOY)
		for i in spans:
			var p := X*((i+0.5)*step_size-length*0.5)
			_box(p+Y*0.565,Vector3(0.168,0.918,0.229),IRON)
			_face(p+Y*0.712-Z*0.117,-X*0.077,Y*0.278,LUMEN if i%2==0 else GOLD)
			if i%3 == 1:
				_box(p+Y*0.562,Vector3(1.81,0.55,0.209),PEARL)
				_face(p+Y*0.536-Z*0.107,-X*1.59,Y*0.08,ORANGE)
		var rim := _flush("GuardRail" + str(side))
		var edge := Z*16.33 if side==0 else X*19.33
		rim.position = edge
		rim.rotation.y = side*PI*0.5
		_copy(rim,-edge,PI+side*PI*0.5)

func _sun_towers() -> void:
	# Twin heliostat outriggers frame the sky over the central runway.
	_block(-Y*16,Vector3(10.6,43,12),CONCRETE,1.6)
	_block(-Y*3,Vector3(13.6,6.4,12.9),IRON,1.4)
	_block(Y*0.2,Vector3(13.8,0.8,13.1),PEARL,1.4)
	_block(Y*0.78,Vector3(12.8,0.4,12.2),CARBON,1.3)
	_block(Y*9.6,Vector3(7.4,19.2,6.8),CARBON,0.94)
	_block(Y*3.9,Vector3(8.4,6.9,8.0),CONCRETE,0.8)
	for i in [-1.0,1.0]:
		var s := float(i)
		_box(X*s*3.48+Y*12.7,Vector3(1.04,23.2,5.13),PEARL)
		_box(X*s*3.48+Y*17.8+Z*2.64,Vector3(1.04,6.8,0.21),ORANGE)
		_box(X*s*2.34+Y*15.1,Vector3(1.14,20.2,6.68),ALLOY)
		_box(X*s*2.34+Y*15.1+Z*3.45,Vector3(0.69,19.8,0.26),IVORY)
		_box(X*s*1.74+Y*14.12+Z*3.44,Vector3(0.082,13.1,0.11),LUMEN)
		_box(X*s*3.42+Y*11.4+Z*3.18,Vector3(0.28,19.6,0.28),IRON)
		_box(X*s*3.42+Y*21.3+Z*3.18,Vector3(0.24,0.24,0.24),GOLD)
		_box(X*s*2.21+Y*26.21,Vector3(0.07,4.5,0.07),CARBON)
		_box(X*s*2.21+Y*28.5,Vector3(0.094,0.16,0.094),GOLD)
		for j in 5:
			_box(X*s*3.72 + Y*(6.2+j*3.2),Vector3(0.76,0.14,5.78),IRON)
	_box(Y*19.9,Vector3(5.21,4.7,6.54),IRON)
	for i in 21:
		_box(Y*(7.77+i*0.49) + Z*3.55,Vector3(3.08,0.22,0.63),IRON,Basis(X,0.33))
	_face(Y*19.88+Z*3.29,X*3.82,Y*4.54,ORANGE)
	_number(Y*19.92+Z*3.32,Basis.IDENTITY,2.24,IVORY)
	_face(Y*18.43+Z*3.33,X*2.88,Y*0.15,IVORY)
	_box(Y*6.42+Z*4.26,Vector3(10.1,1.11,2.69),CARBON)
	_box(Y*6.83+Z*4.58,Vector3(10.3,0.24,2.64),PEARL)
	_box(Y*5.82+Z*4.85,Vector3(9.9,0.095,1.73),LUMEN)
	for i in 8:
		_box(Y*5.42+Z*4.02+X*(i-3.5)*1.14,Vector3(1.06,0.76,0.21),GLASS)
		_box(Y*3.3+Z*4.02+X*(i-3.5)*1.14,Vector3(0.59,2.88,0.23),PEARL)
	var mast := _flush("NorthRelay")
	mast.position = Vector3(-22.5,0,-34.8)
	mast.rotation.y = 0.35
	_copy(mast,Vector3(25.4,-3.76,-39.2),-0.46)
	_solar_wing(mast.position,mast.rotation.y,-1.0)
	_solar_wing(Vector3(25.4,-3.76,-39.2),-0.46,1.0)
	# The narrow band of infrastructure below the eclipse provides contrast
	# behind moving targets without interrupting the open disc.
	var west := Vector3(-22.5,2.22,-35.0)
	var east := Vector3(25.4,2.22,-39.2)
	_truss(west,east,15,1.0)
	for i in 2:
		var p := west.lerp(east,0.24+i*0.52)
		_block(p-Y*16.37,Vector3(2.79,32.5,3.25),IRON,0.48)
		_block(p-Y*1.68,Vector3(3.42,1.62,4.15),CONCRETE,0.52)
		_box(p+Y*1.92,Vector3(0.32,3.09,0.32),CARBON)
		_box(p+Y*3.53,Vector3(0.153,0.122,0.153),GOLD)
		_beam(p-Y*5.1,p+X*4-Y*1.62,0.62,IRON)
		_beam(p-Y*5.1,p-X*4-Y*1.62,0.62,IRON)
		_cable(p+Y*3.16,west+Y*8.3 if i==0 else east+Y*8.3,2.42,0.089)
	_flush("ControlGantry",false)
	# Perimeter pylons and strung power lines. Keep the central sightline clear.
	for sign_x in [-1.0,1.0]:
		var s := float(sign_x)
		var tower := Vector3(-22.5,20.6,-34.8) if s<0 else Vector3(25.4,16.84,-39.2)
		var prior := tower
		for q in 3:
			var anchor := Vector3((24.8+q)*s, 8.9+3.56*q, -13+q*15.4)
			_block(Vector3(anchor.x,-13.1,anchor.z),Vector3(4.83,28.7,4.8),IRON,0.45)
			_block(Vector3(anchor.x,-3.73,anchor.z),Vector3(5.01,10.86,4.99),PEARL,0.55)
			_block(Vector3(anchor.x,1.54,anchor.z),Vector3(5.2,0.64,5.2),CARBON,0.62)
			_box(Vector3(anchor.x,anchor.y*0.5,anchor.z), Vector3(0.39,anchor.y+0.2,0.32),IRON)
			_box(anchor+Y*0.31,Vector3(0.24,0.43,0.23),GOLD)
			_box(anchor-Y*0.39,Vector3(1.81,0.21,0.39),IRON)
			_box(anchor-Y*1.09,Vector3(1.44,0.18,0.32),ORANGE)
			_cable(prior,anchor-Y*0.41,2.6+q*0.41,0.082)
			_cable(prior-Y*0.61-X*0.51,anchor-Y*1.11-X*0.51,2.11+q*0.21,0.054)
			_banner(anchor-Y*2.2+Z*0.19)
			prior = anchor
		_flush("PowerLines" + str(int(s)), false)

func _solar_wing(p: Vector3, angle: float, side: float) -> void:
	# Swept, articulated banks of mirrors. Each arm exposes a trussed spine,
	# staggered photovoltaic leaves, edge rails and a thin amber service cap.
	var bank := Basis(Z,-0.61*side)
	var root := Vector3(side*3.5,14.12,0.8)
	var tip := root + bank.y * 19.3
	_box(root,Vector3(2.8,2.94,4.06),IRON)
	_box(root+Z*2.16,Vector3(2.53,2.64,0.19),IVORY)
	_mark(root+Z*2.29,Basis.IDENTITY,0.74,ORANGE)
	_beam(root,tip,0.84,IRON)
	_beam(root+Z*0.51,tip+Z*0.51,0.12,ALLOY)
	_beam(root+X*side*0.38-Y*6.45,root+bank.y*10.1,0.46,CARBON)
	_beam(root-X*side*0.72-Y*3.61,root+bank.y*6.33,0.31,IRON)
	for j in 6:
		var h := 2.73 + j*2.84
		var breadth := 4.57 - j*0.39
		var joint := root + bank.y*h
		var leaf := joint + bank.x * side * (breadth*0.5 + 0.48)
		_box(leaf,Vector3(breadth,2.66,0.43),ALLOY,bank)
		_box(leaf+Z*0.24,Vector3(breadth-0.24,2.41,0.094),GLASS,bank)
		_box(joint+bank.x*side*(breadth+0.52),Vector3(0.196,2.72,0.59),ORANGE if j%3==2 else IVORY,bank)
		_box(joint-bank.x*side*0.48,Vector3(0.18,2.73,0.64),IVORY,bank)
		_beam(joint-Y*2.85-Z*0.4,leaf+bank.x*side*breadth*0.38-Z*0.39,0.17,IRON)
		for n in 3:
			var bar := leaf+bank.x*(n-1)*breadth*0.24+Z*0.29
			_box(bar,Vector3(0.063,2.44,0.09),CARBON,bank)
		_box(joint+Z*0.49,Vector3(0.289,1.68,0.103),ORANGE if j%2==1 else IRON,bank)
	_box(tip,Vector3(0.91,1.12,1.02),ORANGE,bank)
	_box(tip+bank.y*0.62,Vector3(0.24,0.21,0.32),GOLD,bank)
	# Narrow inner aerials and independent tension cables.
	var aerial := X*(-side*3.09)+Y*17.92
	_beam(aerial,aerial-X*side*3.54-Y*1.26,0.39,IRON)
	var pulley := aerial-X*side*3.54-Y*1.26
	_box(pulley+Y*2.12,Vector3(0.136,6.67,0.136),IRON)
	_box(pulley+Y*5.52,Vector3(0.17,0.2,0.17),GOLD)
	_cable(pulley+Y*3.86,aerial+Y*6.39,0.82,0.063)
	_cable(pulley-Y*0.72,aerial-Y*9.74,1.24,0.074)
	var wing := _flush("PhotovoltaicArray"+str(int(side)),false)
	wing.transform = Transform3D(Basis(Y,angle),p)

func _truss(a: Vector3, b: Vector3, segments: int, scale_factor: float) -> void:
	var u := Y*scale_factor
	var v := (b-a).normalized().cross(Y)*scale_factor
	_beam(a,b,0.49*scale_factor,IRON,0.72*scale_factor)
	_beam(a-u*1.58,b-u*1.58,0.53*scale_factor,CARBON,0.36*scale_factor)
	_beam(a+u*0.73,b+u*0.73,0.083*scale_factor,ALLOY)
	for j in segments:
		var left := a.lerp(b,float(j)/segments)
		var right := a.lerp(b,float(j+1)/segments)
		var centre := left.lerp(right,0.5)
		_beam(left+u*0.74,left-u*1.59,0.106*scale_factor,IRON)
		_beam(left,centre-u*1.57,0.137*scale_factor,ALLOY)
		_beam(centre-u*1.57,right,0.137*scale_factor,ALLOY)
		if j%3==1:
			_beam(left+v*0.42,right+v*0.42,0.087*scale_factor,LUMEN)

func _cable(a: Vector3, b: Vector3, sag: float, width: float) -> void:
	var prev := a
	for i in range(1,17):
		var t := i/16.0
		var p := a.lerp(b,t) - Y*(4.0*t*(1.0-t)*sag)
		_beam(prev,p,width,CARBON)
		prev = p

func _banner(anchor: Vector3) -> void:
	var plane := PlaneMesh.new()
	plane.orientation = PlaneMesh.FACE_Z
	plane.size = Vector2(4.9,1.5)
	plane.subdivide_width = 24
	plane.subdivide_depth = 5
	plane.material = _banner_mat
	var flag := MeshInstance3D.new()
	flag.mesh = plane
	flag.position = anchor+X*2.45
	flag.extra_cull_margin = 2.0
	flag.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(flag)

func _observatory() -> void:
	# Opposite the sun, two counter-rotating arrays around a black receiver.
	var centre := Vector3(1.4,14.7,37.8)
	var tilt := Basis(Y,PI)*Basis(X,-0.17)
	for i in 60:
		var t := TAU*i/60.0
		var b := Basis(Z,t)
		_box(b.y*11.11, Vector3(1.21,1.11,1.8), IVORY if i%5!=0 else ORANGE, b)
		_box(b.y*10.36, Vector3(1.09,0.31,1.49), IRON, b)
		_box(b.y*10.91 + Z*0.944, Vector3(0.88,0.13,0.09), GOLD if i%5==0 else CARBON, b)
		if i%5==0:
			_box(b.y*12.48,Vector3(0.771,1.94,1.57),IRON,b)
			_box(b.y*13.89,Vector3(0.301,0.87,0.79),LUMEN,b)
	_tracking_ring = _flush("Heliostat",false)
	_tracking_ring.transform = Transform3D(tilt,centre)
	for i in 36:
		var b := Basis(Z,TAU*i/36.0)
		_box(b.y*8.52,Vector3(1.41,1.52,0.68),GLASS,b)
		_box(b.y*9.43,Vector3(1.68,0.26,0.63),ALLOY,b)
		if i%3 == 0:
			_box(b.y*7.09,Vector3(0.17,1.36,0.15), LUMEN,b)
	_ribs = _flush("Receiver",false)
	_ribs.transform = Transform3D(tilt,centre)
	for i in [-1.0,1.0]:
		var s := float(i)
		var p := X*(1.4+s*16.75)+Z*37.8
		_block(p-Y*12.1,Vector3(7.7,46.9,9.8),CONCRETE,1.3)
		_block(p+Y*12.7,Vector3(5.5,7.3,6.9),IVORY,1.1)
		_box(p+Y*14.7-X*s*2.38, Vector3(4.93,1.38,3.28),IRON)
		_box(p+Y*14.7-Z*3.51, Vector3(3.22,1.21,0.17),ORANGE)
		_box(p+Y*7.6-Z*4.94,Vector3(4.1,1.03,0.28),CARBON)
		_box(p+Y*7.6-Z*5.1,Vector3(3.31,0.14,0.12),LUMEN)
		_beam(p+Y*14.7+Z*2.12,centre+Z*2.12,0.68,IRON)
	_block(centre-X*0.01+Z*2.1,Vector3(3.8,4.9,2.41),CARBON,0.7)
	_box(centre+Z*0.67,Vector3(3.91,0.31,1.02),GOLD)
	_flush("SouthBridge",false)
	# Distant service buildings leave space for the canyon walls between them.
	for i in 22:
		var a := 0.42 + i * (TAU-0.84)/21
		var p := Vector3(sin(a),0,-cos(a))*_rng.randf_range(49.0,83.0)
		var h := _rng.randf_range(1.7,24.0)
		var w := _rng.randf_range(3.0,8.4)
		_block(p+Y*(h-50)*0.5,Vector3(w,h+50,w*1.25),CONCRETE if i%3 else IRON,0.79)
		_block(p+Y*(h-1.42),Vector3(w+0.63,2.01,w*1.25+0.63),CARBON,0.8)
		_block(p+Y*(h-1.33),Vector3(w+0.71,0.15,w*1.25+0.71),GOLD if i%3 else LUMEN,0.8)
		_box(p+Y*(h+0.44), Vector3(w*0.78,1.12,w*0.7),IRON)
		_box(p+Y*(h+1.23)+X*w*0.1,Vector3(w*0.55,1.56,w*0.32),CONCRETE)
		for j in 4:
			_box(p+Y*(h-5.4)-Z*w*0.63+X*((j-1.5)*w*0.19),Vector3(0.42,5.7,0.52),IRON)
		if i%3 == 1:
			var crane := p+Y*(h+2.6)
			_box(crane+Y*3.1, Vector3(0.82,9.11,0.64),ORANGE)
			_truss(crane+Y*5.84-X*4.2,crane+Y*5.84+X*11.4,9,0.63)
			_beam(crane+Y*7.62,crane+Y*5.88+X*10.44,0.108,IRON)
			_beam(crane+Y*7.62,crane+Y*5.88-X*4.1,0.108,IRON)
			_box(crane+Y*5.2-X*3.52,Vector3(1.82,1.81,1.78),CARBON)
			_box(crane+Y*2.71+X*8.71,Vector3(0.078,5.3,0.078),IRON)
			_box(crane+X*8.71,Vector3(0.56,0.72,0.42),ORANGE)
		if i%2:
			_box(p+Y*(h+3.0), Vector3(0.13,5.64,0.13),CARBON)
			_box(p+Y*(h+5.93), Vector3(0.18,0.26,0.18),GOLD)
		if i%5 == 4 or i == 21:
			_flush("ServiceDistrict"+str(i),false)

func _canyon() -> void:
	# Radial terraces of sandstone. The northern cut stays below the sun.
	for band in 3:
		var count := 26 + band*10
		for i in count:
			var a := (i+_rng.randf_range(-0.32,0.32))*TAU/count
			var v := Vector3(sin(a),0,-cos(a))
			var distance := (44.0 + 51.0*band)*_rng.randf_range(0.84,1.18)
			var base := v * distance
			var clearance := smoothstep(0.13,0.48,absf(sin(a)))
			var top := distance*lerpf(_rng.randf_range(-0.112,0.008),_rng.randf_range(-0.068,0.314),clearance)
			var radius := (8.3+band*8.2)*_rng.randf_range(0.72,1.32)
			_mesa(base, radius, top)
			if i%2 == 0 and band < 2:
				_mesa(base+v.cross(Y)*radius*0.68, radius*0.43, top+radius*0.36*clearance)
			if i%7 == 6 or i==count-1:
				_flush("Sediment%d_%d" % [band,i],false)
	_face(-Y*26.0,X*550.0,-Z*550.0,Color(0.91,0.63,0.42,0.9))
	_flush("ValleyMist",false)

func _mesa(p: Vector3, radius: float, top: float) -> void:
	var n := 14
	var profile := PackedVector3Array()
	var axis := _rng.randf_range(0.52,0.87)
	for i in n:
		var a := TAU*i/n
		profile.append(Vector3(cos(a),0.0,sin(a)*axis)*radius*_rng.randf_range(0.69,1.16))
	var prior := PackedVector3Array()
	var shade := _rng.randf_range(0.72,1.16)
	var stone := Color(CLAY.r*shade,CLAY.g*shade,CLAY.b*shade,0.6)
	var heights := [-74.0,top-radius*1.32,top-radius*0.78,top-radius*0.49,top-radius*0.45,top-radius*0.21,top-radius*0.08,top]
	var scales := [1.63,1.23,1.02,1.01,0.88,0.84,0.87,0.74]
	for k in heights.size():
		var level := PackedVector3Array()
		for v in profile:
			var h: float = heights[k]+_rng.randf_range(-0.03,0.03)*radius
			level.append(p+v*scales[k]*_rng.randf_range(0.965,1.035)+Y*h)
		if k>0:
			for i in n:
				var j := (i+1)%n
				_quad(level[j],level[i],prior[i],prior[j],stone)
		prior = level
	var centre := p+Y*top
	for i in range(0,n,2):
		_quad(centre,prior[i],prior[i+1],prior[(i+2)%n],stone)

func _vapour() -> void:
	var material := ShaderMaterial.new()
	material.shader = preload("res://arena/vapour.gdshader")
	material.set_shader_parameter("wear", _mat.get_shader_parameter("wear"))
	var speck := QuadMesh.new()
	speck.size = Vector2(27.0,7.2)
	speck.material = material
	var batch := MultiMesh.new()
	batch.transform_format = MultiMesh.TRANSFORM_3D
	batch.use_custom_data = true
	batch.mesh = speck
	batch.instance_count = 22
	for i in batch.instance_count:
		var b := Basis(Y,TAU*i/batch.instance_count)
		var p := -b.z*_rng.randf_range(32,43)+Y*_rng.randf_range(-8.3,0.4)
		batch.set_instance_transform(i,Transform3D(b,p))
		batch.set_instance_custom_data(i,Color(_rng.randf(),_rng.randf(),_rng.randf(),1.0))
	var particles := MultiMeshInstance3D.new()
	particles.name = "CanyonHaze"
	particles.multimesh = batch
	particles.extra_cull_margin = 4.0
	particles.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(particles)
