extends RefCounted

var cover: Array = []
const PAD_X = 18.5
const PAD_Z = 15.5

func floor_at(p:Vector3,rad:float) -> float:
	var top := 0.
	for box:AABB in cover:
		if p.y >= box.end.y-.03 and _inside(p,rad,box):
			top = maxf(top,box.end.y)
	return top

func _inside(p:Vector3,r:float,b:AABB) -> bool:
	var x = clampf(p.x,b.position.x,b.end.x)-p.x
	var z = clampf(p.z,b.position.z,b.end.z)-p.z
	return x*x+z*z < r*r

func resolve(p:Vector3,r:float,fly:bool=false) -> Vector3:
	var xlim = PAD_X - (r-.4)
	var zlim = PAD_Z - (r-.4)
	p.x = clampf(p.x,-xlim,xlim)
	p.z = clampf(p.z,-zlim,zlim)
	for b:AABB in cover:
		if p.y >= b.end.y + (r*.8 if fly else -.026): continue
		var diff = Vector2(p.x-clampf(p.x,b.position.x,b.end.x),p.z-clampf(p.z,b.position.z,b.end.z))
		var dist = diff.length()
		if dist >= r: continue
		if dist > .00001:
			p += Vector3(diff.x,0,diff.y) * ((r-dist)/dist)
		else:
			var diff2 = p-b.get_center()
			if absf(diff2.x)-b.size.x*.5 > absf(diff2.z)-b.size.z*.5:
				p.x = b.get_center().x + (b.size.x*.5+r)*(-1 if diff2.x<0 else 1)
			else:
				p.z = b.get_center().z + (b.size.z*.5+r)*(-1 if diff2.z<0 else 1)
	return p

func ray(p:Vector3,dir:Vector3,limit:float=100.) -> float:
	var length_ = limit
	if dir.y < -.0001:
		length_ = minf(length_, -p.y/dir.y)
	for b:AABB in cover:
		var hit = b.intersects_ray(p,dir)
		if hit != null:
			length_ = minf(length_,p.distance_to(hit))
	return length_

func visible_between(a:Vector3,b:Vector3) -> bool:
	for box:AABB in cover:
		if box.intersects_segment(a,b) != null: return false
	return true

# Collision along the whole frame segment, including dash and time dilation.
func sphere_distance(origin:Vector3,dir:Vector3,center:Vector3,r:float) -> float:
	var to = center-origin
	var along = dir.dot(to)
	var perp2 = to.length_squared()-along*along
	if perp2 > r*r or along < -r: return INF
	var chord = sqrt(maxf(0.,r*r-perp2))
	if along+chord < 0.: return INF
	return maxf(.001,along-chord)
