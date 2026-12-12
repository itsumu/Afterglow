extends RefCounted
## Small hard-surface mesh builder. Each articulated assembly compiles to one draw.
## Pigment, luminosity and alloy are packed into COLOR and UV per vertex.
var vertices := PackedVector3Array()
var normals := PackedVector3Array()
var pigments := PackedColorArray()
var finishes := PackedVector2Array()
var indices := PackedInt32Array()
var origin := Vector3.ZERO
var basis := Basis.IDENTITY
var _color := Color.WHITE
var _finish := Vector2.ZERO

func frame(p:Vector3=Vector3.ZERO, b:Basis=Basis.IDENTITY):
	origin = p
	basis = b

func paint(c:Color, emission:float=0.0, alloy:float=0.12):
	_color = c
	_finish = Vector2(emission, alloy)

func _vertex(p:Vector3, n:Vector3):
	vertices.append(origin+basis*p)
	normals.append(basis*n)
	pigments.append(_color)
	finishes.append(_finish)

func quad(a:Vector3, b:Vector3, c:Vector3, d:Vector3):
	var n := (b-a).cross(c-a).normalized()
	var i := vertices.size()
	_vertex(a,n)
	_vertex(b,n)
	_vertex(c,n)
	_vertex(d,n)
	indices.append_array(PackedInt32Array([i,i+2,i+1, i,i+3,i+2]))

func _outline(w:float,h:float,cut:float,z:float,offset:Vector3)->PackedVector3Array:
	var x := w*0.5
	var y := h*0.5
	var r := minf(cut, minf(x,y)*0.95)
	return PackedVector3Array([
		offset+Vector3(-x+r,-y,z), offset+Vector3(x-r,-y,z),
		offset+Vector3(x,-y+r,z), offset+Vector3(x,y-r,z),
		offset+Vector3(x-r,y,z), offset+Vector3(-x+r,y,z),
		offset+Vector3(-x,y-r,z), offset+Vector3(-x,-y+r,z)])

func _bridge(a:PackedVector3Array,b:PackedVector3Array):
	for i in a.size():
		var j := (i+1)%a.size()
		quad(a[i],a[j],b[j],b[i])

func _cap(r:PackedVector3Array, facing:float):
	var start := vertices.size()
	for v in r:
		_vertex(v,Vector3(0,0,facing))
	for i in range(2,r.size()):
		indices.append(start)
		indices.append(start+i if facing>0 else start+i-1)
		indices.append(start+i-1 if facing>0 else start+i)

func plate(p:Vector3, size:Vector3, cut:float=0.0, bevel:float=-1.0, taper:float=1.0, drift:Vector2=Vector2.ZERO):
	var w:=size.x
	var h:=size.y
	var d:=size.z
	var r:=minf(w,h)
	cut=maxf(cut,r*0.03)
	var q:=minf(0.4*minf(r*taper,d),minf(r*0.08,cut*0.5) if bevel<0.0 else bevel)
	var f:=_outline(w*taper,h*taper,cut*taper,-d*0.5+q,p+Vector3(drift.x,drift.y,0))
	var b:=_outline(w,h,cut,d*0.5-q,p)
	_bridge(f,b)
	if q>0.00001:
		var ff:=_outline(w*taper-2*q,h*taper-2*q,cut*taper-q*0.5,-d*0.5,p+Vector3(drift.x,drift.y,0))
		var bb:=_outline(w-2*q,h-2*q,cut-q*0.5,d*0.5,p)
		_bridge(ff,f)
		_bridge(b,bb)
		_cap(ff,-1)
		_cap(bb,1)
	else:
		_cap(f,-1)
		_cap(b,1)

## Convex silhouette in XY, along local Z. Points must describe a CCW loop.
func prism(points:Array, z:float, depth:float, bevel:float=0.0):
	var f:=PackedVector3Array()
	var b:=PackedVector3Array()
	var ff:=PackedVector3Array()
	var bb:=PackedVector3Array()
	var mid:=Vector2.ZERO
	for xy in points:
		mid+=xy
	mid/=points.size()
	for xy in points:
		var inner:Vector2 = xy.lerp(mid,bevel)
		f.append(Vector3(xy.x,xy.y,z-depth*0.38))
		b.append(Vector3(xy.x,xy.y,z+depth*0.38))
		ff.append(Vector3(inner.x,inner.y,z-depth*0.5))
		bb.append(Vector3(inner.x,inner.y,z+depth*0.5))
	_bridge(f,b)
	_bridge(ff,f)
	_bridge(b,bb)
	_cap(ff,-1)
	_cap(bb,1)

func ring(p:Vector3, outer:float, inner:float, depth:float, steps:int=32, front:float=1.0, arc:float=TAU, start:float=0.0):
	var f:=PackedVector3Array()
	var b:=PackedVector3Array()
	var fi:=PackedVector3Array()
	var bi:=PackedVector3Array()
	for i in steps+1:
		var a:=start + arc*float(i)/steps
		var v:=Vector3(cos(a),sin(a),0)
		f.append(p+v*(outer*front)-Vector3(0,0,depth*0.5))
		b.append(p+v*outer+Vector3(0,0,depth*0.5))
		if inner>0:
			fi.append(p+v*inner-Vector3(0,0,depth*0.5))
			bi.append(p+v*inner+Vector3(0,0,depth*0.5))
	for i in steps:
		quad(f[i],f[i+1],b[i+1],b[i])
		if inner>0:
			quad(fi[i+1],fi[i],bi[i],bi[i+1])
			quad(f[i+1],f[i],fi[i],fi[i+1])
			quad(b[i],b[i+1],bi[i+1],bi[i])
	if inner==0:
		f.resize(steps)
		b.resize(steps)
		_cap(f,-1)
		_cap(b,1)
	elif arc<TAU-0.001:
		quad(f[0],b[0],bi[0],fi[0])
		quad(b[-1],f[-1],fi[-1],bi[-1])

func orb(p:Vector3, scale:Vector3, steps:int=16):
	var first:=vertices.size()
	var rows:=int(steps/2.0)
	for j in rows+1:
		var el:=PI*(float(j)/rows-0.5)
		for i in steps:
			var az:=TAU*float(i)/steps
			var v:=Vector3(cos(az)*cos(el),sin(el),sin(az)*cos(el))
			_vertex(p+v*scale,(v/scale).normalized())
	for j in rows:
		for i in steps:
			var a:=first+j*steps+i
			var b:=first+j*steps+(i+1)%steps
			indices.append_array(PackedInt32Array([a,b,b+steps,a,b+steps,a+steps]))

func mesh(material:Material)->ArrayMesh:
	var arrays:=[]
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX]=vertices
	arrays[Mesh.ARRAY_NORMAL]=normals
	arrays[Mesh.ARRAY_COLOR]=pigments
	arrays[Mesh.ARRAY_TEX_UV]=finishes
	arrays[Mesh.ARRAY_INDEX]=indices
	var result:=ArrayMesh.new()
	result.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	result.surface_set_material(0,material)
	return result
