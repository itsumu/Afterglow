extends Control
# HUD, typography, pictograms and controls are drawn on the viewport's logical canvas.
const INK = Color("08141e")
const DARK = Color("0b1b27")
const SNOW = Color("f1f6f5")
const FADE = Color("aec2ca")
const CYAN = Color("68e9f6")
const SUN = Color("ffae54")
const RED = Color("ff5941")
const MINT = Color("64ffbb")
const DIFF = ["漫游","标准","极限"]
const TYPES = {"scout":"游隼","lancer":"刺针","brute":"重装","boss":"日蚀"}
var g
var body:Font
var bold:Font
var mono:Font
var display:Font
var bounds = {}
var hover = ""
var dragging = ""
var center:Vector2
var pointer = Vector2.ZERO
var hand = false

func make_font(names:PackedStringArray,weight:int) -> Font:
	var f = SystemFont.new()
	f.font_names = names
	f.font_weight = weight
	f.allow_system_fallback = true
	f.subpixel_positioning = TextServer.SUBPIXEL_POSITIONING_AUTO
	return f

func _ready():
	mouse_filter = MOUSE_FILTER_IGNORE
	if OS.has_feature("web") or not OS.has_feature("macos"):
		body = load("res://fonts/NotoSansSC-Subset.ttf")
		bold = FontVariation.new()
		bold.base_font = body
		bold.variation_opentype = {TextServerManager.get_primary_interface().name_to_tag("wght"):700}
		mono = ThemeDB.fallback_font
		display = bold
		return
	body = make_font(["Hiragino Sans GB","Microsoft YaHei","Noto Sans CJK SC","Helvetica Neue"],500)
	bold = make_font(["Hiragino Sans GB","Microsoft YaHei","Noto Sans CJK SC","Helvetica Neue"],700)
	mono = make_font(["Menlo","Consolas","DejaVu Sans Mono"],600)
	display = make_font(["Avenir Next","Arial","DejaVu Sans"],800)

func reset_hover():
	hover = ""
	dragging = ""
	bounds.clear()

func under(p:Vector2) -> String:
	for key in bounds:
		if bounds[key].has_point(p): return key
	return ""

func slide(p:Vector2):
	if not bounds.has(dragging): return
	var r:Rect2 = bounds[dragging]
	var value = clampf((p.x-r.position.x)/r.size.x,0.,1.)
	match dragging:
		"sensitivity": g.sensitivity = snappedf(.2+2.3*value,.01)
		"volume":
			g.volume = value
			g.sound.set_volume(value)
		"shake": g.shake_scale=value

func handle(e):
	if e is InputEventMouseMotion:
		pointer=e.position
		if dragging!="": slide(pointer)
		var id = under(pointer)
		if hover!=id and id!="" and dragging=="": g.sound.play_sfx("hover",0.,.7)
		hover = id
	if e is InputEventMouseButton and e.button_index==MOUSE_BUTTON_LEFT:
		pointer=e.position
		if e.pressed:
			var id = under(pointer)
			if id in ["volume","sensitivity","shake"]:
				dragging=id
				slide(pointer)
			elif not (g.state=="upgrade" and g.age<.22): g.act(id)
		else:
			if dragging!="": g.sound.play_sfx("select")
			dragging=""

func _draw():
	bounds.clear()
	center = size*.5
	match g.state:
		"menu": menu()
		"play": battle()
		"settings": settings()
		"pause": pause()
		"upgrade": upgrades()
		"win","lose": results()
	if (hover!="")!=hand:
		hand = hover!=""
		Input.set_default_cursor_shape(Input.CURSOR_POINTING_HAND if hand else Input.CURSOR_ARROW)

func paint(text:String,x:float,y:float,px:int,col:Color=SNOW,f:Font=null,align:float=0.,shadow:float=0.):
	if not f: f=body
	var start = Vector2(x-f.get_string_size(text,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x*align,y).round()
	if f==bold:
		draw_string_outline(f,start,text,HORIZONTAL_ALIGNMENT_LEFT,-1,px,1,col)
	if shadow>0.:
		draw_string_outline(f,start,text,HORIZONTAL_ALIGNMENT_LEFT,-1,px,4,Color(INK,.63*shadow))
	draw_string(f,start,text,HORIZONTAL_ALIGNMENT_LEFT,-1,px,col)

func line(a:Vector2,b:Vector2,c:Color,w:float=1.):
	draw_line(a,b,c,w,true)

func box(x:float,y:float,w:float,h:float,col:Color):
	if w>0. and h>0.: draw_rect(Rect2(x,y,w,h),col)

func plate(r:Rect2,c:Color,cut:float=11.):
	var a = r.position
	var b = r.end
	draw_colored_polygon(PackedVector2Array([a,Vector2(b.x,a.y),Vector2(b.x,b.y-cut),Vector2(b.x-cut,b.y),Vector2(a.x,b.y)]),c)

func arc(p:Vector2,r:float,a:float,b:float,c:Color,w:float=2.):
	draw_arc(p,r,a,b,64,c,w,true)

func arrow(p:Vector2,c:Color,s:float=1.):
	draw_polyline(PackedVector2Array([p+Vector2(-5,-8)*s,p+Vector2(3,0)*s,p+Vector2(-5,8)*s]),c,2.5*s,true)

func sunmark(p:Vector2,r:float,c:Color):
	arc(p,r*.73,PI*.13,PI*.87,c,r*.14)
	arc(p,r*.73,PI*1.13,PI*1.87,c,r*.14)
	line(p-Vector2(r*1.19,0),p+Vector2(r*1.19,0),c,r*.12)
	draw_circle(p,r*.28,c,true,-1,true)
	for i in [0.,PI]:
		line(p+Vector2.UP.rotated(i)*r*.87,p+Vector2.UP.rotated(i)*r*1.18,c,r*.1)

func keycap(key:String,p:Vector2,w:float=36.,hot:bool=false):
	var rect = Rect2(p-Vector2(w*.5,12.),Vector2(w,24.))
	draw_rect(rect,Color(INK,.74))
	draw_rect(rect,CYAN if hot else Color(FADE,.64),false,1.)
	paint(key,p.x,p.y+5,14,CYAN if hot else SNOW,mono,.5)

func action(id:String,label:String,x:float,y:float,w:float,primary:bool=false):
	var r=Rect2(x,y,w,56)
	bounds[id] = r
	var over=hover==id
	if primary or over:
		plate(r,SNOW if over else SUN,13)
		paint(label,x+24,y+36,21,INK,bold)
		arrow(Vector2(r.end.x-(24 if over else 30),y+28),INK,.86)
	else:
		plate(r,Color(INK,.67),10)
		box(x,y,3,56,Color(SNOW,.44))
		paint(label,x+24,y+35,19,SNOW,bold)
		arrow(Vector2(r.end.x-30,y+28),Color(SNOW,.71),.69)

# Nine hand-drawn extended letterforms. Two broken sweeps in the O echo the eclipse.
func wordmark(pos:Vector2,scale_factor:float):
	var glyph = {
		"A":[[[0,48],[20,0],[36,0],[55,48],[42,48],[28,11],[13,48]],[[15,30],[40,30],[43,39],[11,39]]],
		"F":[[[0,48],[0,0],[46,0],[46,10],[12,10],[12,19],[39,19],[39,29],[12,29],[12,48]]],
		"T":[[[0,0],[50,0],[50,10],[31,10],[31,48],[19,48],[19,10],[0,10]]],
		"E":[[[0,0],[46,0],[46,10],[12,10],[12,19],[39,19],[39,28],[12,28],[12,38],[46,38],[46,48],[0,48]]],
		"R":[[[0,48],[0,0],[41,0],[50,8],[50,24],[41,31],[31,31],[31,22],[38,20],[38,10],[12,10],[12,48]],[[9,21],[35,21],[53,48],[38,48],[26,31],[9,31]]],
		"G":[[[51,10],[15,10],[12,13],[12,35],[15,38],[39,38],[39,29],[25,29],[25,20],[51,20],[51,48],[9,48],[0,39],[0,9],[9,0],[51,0]]],
		"L":[[[0,0],[12,0],[12,38],[44,38],[44,48],[0,48]]],
		"W":[[[0,0],[13,0],[22,33],[31,0],[43,0],[52,33],[61,0],[74,0],[59,48],[45,48],[37,19],[29,48],[15,48]]]
	}
	var at=0.
	for letter in "AFTERGLOW":
		var width=0.
		if letter=="O":
			var p = pos+Vector2(at+30,24)*scale_factor
			arc(p,20.*scale_factor,.04,PI-.12,SNOW,10.*scale_factor)
			arc(p,20.*scale_factor,PI+.07,TAU-.11,SUN,10.*scale_factor)
			width=54.
		else:
			for poly in glyph[letter]:
				var points=PackedVector2Array()
				for v in poly:
					width = maxf(width,v[0])
					points.append(pos+Vector2(at+v[0]+(48.-v[1])*.142,v[1])*scale_factor)
				draw_colored_polygon(points,SNOW)
				points.append(points[0])
				draw_polyline(points,SNOW,.94,true)
		at+=width+6.

func menu():
	var x = maxf(78.,size.x*.066)
	var y = center.y-208.
	sunmark(Vector2(x+16,64),17,SUN)
	paint("09    /    太阳观测站",x+52,70,16,SNOW,bold)
	line(Vector2(x+221,64),Vector2(x+300,64),Color(SNOW,.44))
	wordmark(Vector2(x,y),1.16)
	for i in 4:
		paint("余晖协议"[i],x+1+i*51,y+112,34,SNOW,bold)
	box(x+214,y+96,75,2,Color(SUN,.88))
	action("start","开始行动",x,y+186,305,true)
	var r = Rect2(x,y+251,305,47)
	bounds.difficulty=r
	plate(r,Color(INK,.76))
	paint("难度",x+24,y+282,17,FADE,body)
	for i in 3:
		box(x+165+i*8,y+283-i*4,5,6+i*4,SUN if i<=g.difficulty else Color(FADE,.48))
	paint(DIFF[g.difficulty],x+201,y+282,18,SNOW,bold)
	arrow(Vector2(x+276,y+275),SUN if hover=="difficulty" else FADE,.62)
	for i in 2:
		var id = ["settings","fullscreen" if g.web else "quit"][i]
		var sx = x+i*158.
		bounds[id]=Rect2(sx,y+307,147,45)
		plate(bounds[id],Color(INK,.7))
		paint(["操作与设置","全屏切换" if g.web else "退出游戏"][i],sx+73,y+337,17,SUN if hover==id else SNOW,bold,.5)
	if g.best[g.difficulty]>0:
		paint("最高得分    %06d"%g.best[g.difficulty],x+1,y+393,16,SUN,bold)
	var by = size.y-51
	paint("W A S D",x,by,15,SUN,mono)
	paint("移动",x+81,by,15,SNOW)
	paint("左键",x+149,by,15,SUN,bold)
	paint("连射",x+192,by,15,SNOW)
	paint("右键",x+259,by,15,SUN,bold)
	paint("蓄力后松开",x+302,by,15,SNOW)
	paint("SHIFT",x+417,by,15,SUN,mono)
	paint("冲刺",x+477,by,15,SNOW)

func instructions(x:float,y:float):
	paint("控制",x,y,23,SNOW,bold)
	var orders = [["W A S D","移动"],["SPACE","跳跃"],["SHIFT","冲刺 · 短暂免伤"],["左键","连续射击"],["右键 / E","蓄力后松开 · 消耗 5 格"],["R","更换能量匣"],["Q","时隙 · 减缓敌人与弹幕"],["ESC","暂停 / 返回"]]
	for i in orders.size():
		var v = y+56.+45.*i
		line(Vector2(x,v-29),Vector2(x+380,v-29),Color(FADE,.25))
		paint(orders[i][0],x,v,17,SUN,bold if i==3 or i==4 else mono)
		paint(orders[i][1],x+380,v,17,SNOW,body,1.)

func heading(title:String,sub:String,y:float):
	sunmark(Vector2(center.x,y-60),20,SUN)
	paint(title,center.x,y+13,41,SNOW,bold,.5)
	paint(sub,center.x,y+50,17,FADE,body,.5)

func settings():
	var x = center.x-454.
	var y = center.y-162.
	heading("操作与设置","",y-96)
	instructions(x,y)
	x+=480
	paint("偏好设置",x,y,23,SNOW,bold)
	for i in 3:
		var py=y+58+i*67.
		var id=["sensitivity","volume","shake"][i]
		var f=[(g.sensitivity-.2)/2.3,g.volume,g.shake_scale][i]
		var r = Rect2(x+129,py-19,214,27)
		bounds[id]=r
		paint(["视角灵敏度","总音量","镜头震动"][i],x,py,17,SNOW)
		box(x+129,py-8,214,4,Color(FADE,.3))
		box(x+129,py-8,214*f,4,SUN)
		box(x+125+214*f,py-15,8,18,SUN if hover==id else SNOW)
		paint("%.2f"%g.sensitivity if i==0 else "%d%%"%roundi(f*100),x+420,py,17,SNOW,mono,1.)
	for i in 2:
		var py=y+256+i*63.
		var id = ["quality","fullscreen"][i]
		bounds[id] = Rect2(x,py-31.,420,45)
		plate(bounds[id],Color(DARK,.83))
		paint(["画面质量","全屏显示"][i],x+14,py,18,SNOW)
		var val = ["流畅","均衡","精细"][g.quality] if i==0 else ("开启" if get_window().mode==Window.MODE_FULLSCREEN else "关闭")
		paint(val,x+366,py,18,SUN if id==hover else SNOW,bold,1.)
		arrow(Vector2(x+392,py-8),SUN,.65)
	action("back","返回",x,y+363,420,true)

func pause():
	var x=center.x-426.
	var y=center.y-141.
	sunmark(Vector2(x+21,y-67),23,SUN)
	paint("行动暂停",x,y+13,44,SNOW,bold)
	paint("第 %02d 波    /    %s"%( [g.wave,g.WAVE_NAMES[g.wave-1]] ),x,y+60,19,SUN,bold)
	action("resume","继续行动",x,y+114,322,true)
	action("settings","操作与设置",x,y+181,322)
	action("menu","返回主界面",x,y+248,322)
	instructions(center.x+40,y-28)

func sigil(p:Vector2,id:int,c:Color):
	var outline = PackedVector2Array()
	match id:
		0:
			outline=PackedVector2Array([p+Vector2(0,-32),p+Vector2(27,-7),p+Vector2(0,32),p+Vector2(-27,-7),p+Vector2(0,-32)])
			line(p+Vector2(-27,-7),p+Vector2(27,-7),c,2.)
			for s in [-1,1]:
				line(p+Vector2(0,-32),p+Vector2(s*11,-7),c,2.)
				line(p+Vector2(s*11,-7),p+Vector2(0,32),c,2.)
		1:
			arc(p,29,.26,PI-.26,c,3.)
			arc(p,29,PI+.26,TAU-.26,c,3.)
			box(p.x-16,p.y-5,32,10,c)
			box(p.x-5,p.y-16,10,32,c)
		2:
			for r in [13,22,32]:
				arc(p,r,-.89,.89,c,3.)
				arc(p,r,PI-.89,PI+.89,c,3.)
			draw_circle(p,6,c,true,-1,true)
		3:
			for j in 3: arrow(p+Vector2(-18+j*18,0),c,2.)
		4:
			outline=PackedVector2Array([p+Vector2(10,-31),p+Vector2(-21,5),p+Vector2(-4,5),p+Vector2(-11,31),p+Vector2(22,-5),p+Vector2(5,-5),p+Vector2(10,-31)])
		5:
			outline=PackedVector2Array([p+Vector2(0,-30),p+Vector2(23,-20),p+Vector2(19,9),p+Vector2(0,29),p+Vector2(-19,9),p+Vector2(-23,-20),p+Vector2(0,-30)])
			line(p+Vector2(0,-16),p+Vector2(0,16),c,3.)
			line(p+Vector2(-11,-6),p+Vector2(11,-6),c,3.)
		6:
			arc(p,28,-1.22,PI*1.48,c,3.)
			line(p,p+Vector2.UP*19.,c,3.)
			line(p,p+Vector2(14,7),c,3.)
			draw_circle(p,4,c,true,-1,true)
	if outline.size(): draw_polyline(outline,c,3.,true)

func upgrades():
	var y = center.y-119
	heading("选择一项强化","第 %02d 波已完成    /    生命 +28    ·    护盾恢复"%g.wave, y-96)
	for i in 3:
		var data=g.PERKS[g.choices[i]]
		var x=center.x-537.+i*366.
		var r=Rect2(x,y,342,308)
		bounds[str(i)]=r
		var over=hover==str(i)
		var c=[SUN,MINT,CYAN,CYAN,SUN,MINT,CYAN][g.choices[i]]
		plate(r,Color("183748") if over else Color(DARK,.91),24)
		box(x,y,342,4 if over else 2,c)
		paint("0%d"%(i+1),x+24,y+39,16,c,mono)
		paint(data[2],x+316,y+39,14,FADE,mono,1.)
		var p=Vector2(x+171,y+112)
		arc(p,49,0.,TAU,Color(c,.21),1.4)
		arc(p,43,g.time*.5,g.time*.5+PI*.74,c,2.)
		sigil(p,g.choices[i],c)
		paint(data[0],x+171,y+206,26,SNOW,bold,.5)
		paint(data[1],x+171,y+242,17,FADE,body,.5)
		paint("装载" if over else "[ %d ]"%(i+1),x+171,y+284,16,c,bold,.5)
	paint("下一波   /   "+g.WAVE_NAMES[g.wave],center.x,y+373,18,SNOW,bold,.5)

func results():
	var won=g.state=="win"
	var y = center.y-161.
	heading("观测站已夺回" if won else "信号中断","日蚀核心已摧毁" if won else "生命耗尽    /    第 %02d 波 · %s"%[g.wave,g.WAVE_NAMES[g.wave-1]],y)
	paint("%06d"%g.score,center.x,y+151,88,SUN,display,.5)
	paint("个人新纪录" if g.new_record else "%s难度 · 得分"%DIFF[g.difficulty],center.x,y+187,16,SUN,bold,.5)
	var stats=[str(g.kills),"%d%%"%roundi(100.*g.hits/maxi(g.rounds,1)),str(g.combo_best),"%02d:%02d"%[int(g.elapsed)/60,int(g.elapsed)%60]]
	for i in 4:
		var x=center.x+(i-1.5)*179
		paint(stats[i],x,y+266,32,SNOW,display,.5)
		paint(["击毁","命中率","最高连击","用时"][i],x,y+300,16,FADE,body,.5)
		if i>0: box(x-90,y+237,1,62,Color(FADE,.34))
	action("start","再来一次",center.x-287,y+361,277,true)
	action("menu","返回主界面",center.x+10,y+361,277)

func battle():
	world_labels()
	var x=44.
	var y=size.y-52.
	plate(Rect2(x-9,33,240,66),Color(INK,.74),14.)
	box(x-9,33,4,66,SUN)
	paint("第 %02d 波"%g.wave,x+11,64,21,SNOW,bold)
	paint("/ 04",x+104,63,16,FADE,mono)
	for i in 4:
		box(x+12+52*i,80,46,4,SUN if i<g.wave else Color(FADE,.43))
	var left = g.swarm.pending.size()+g.swarm.drones.size()
	paint("× %02d"%left,x+210,63,17,SUN,mono,1.)
	plate(Rect2(size.x-209,33,174,46),Color(INK,.66))
	paint("%06d"%g.score,size.x-53,64,26,SNOW,mono,1.)
	if g.streak>=2:
		paint("%d 连击"%g.streak,size.x-48,111,22,SUN,bold,1.,1.)
		box(size.x-48-134*g.combo_time/3.9,120,134*g.combo_time/3.9,3,SUN)
	for i in g.feed.size():
		var f=g.feed[i]
		var opacity=clampf(f.life*2.2,0.,1.)
		paint(("核心击破  " if f.crit else "")+TYPES[f.kind]+"   +%d"%f.points,size.x-48,156+i*26,16,Color(SUN if f.crit else SNOW,opacity),bold,1.,opacity)
	if g.swarm.boss!=null:
		var d=g.swarm.boss
		plate(Rect2(center.x-240,28,480,60),Color(INK,.68))
		paint("日 蚀   /   HELIOS",center.x,55,18,SNOW,bold,.5)
		box(center.x-212,67,424,6,Color(FADE,.35))
		box(center.x-212,67,424*clampf(d.hp/d.cap,0.,1.),6,RED)
		for t in [.33,.68]: box(center.x-212+424*t,65,2,10,INK)
	if g.banner_time > 0.:
		var v = minf(1.,minf(g.banner_time*2.8,(g.banner_dur-g.banner_time)*6.))
		var py = 153.-12.*(1.-v)
		box(center.x-29,py-37,58,2,Color(SUN,v))
		paint(g.banner_text,center.x,py,26,Color(SNOW,v),bold,.5,v)
		paint(g.banner_sub,center.x,py+28,17,Color(SNOW,v),body,.5,v)
	# Stacked shield and vitality. The energy readout lives on the 3D projector.
	plate(Rect2(x-10,y-59,316,74),Color(INK,.78),16)
	var vital=RED if g.hp<36 else SNOW
	box(x+12,y-24,21,7,vital)
	box(x+19,y-31,7,21,vital)
	paint("%03d"%ceili(g.hp),x+48,y-8,33,vital,display)
	paint("%02d"%ceili(g.shield),x+283,y-33,15,CYAN,mono,1.)
	box(x+124,y-44,129,7,Color(CYAN,.2))
	box(x+124,y-44,129*g.shield/g.max_shield,7,CYAN)
	box(x+124,y-26,159,15,Color(SNOW,.21))
	box(x+124,y-26,159*g.hp/100.,15,vital)
	for i in range(1,10): box(x+124+i*15.9,y-26,1.6,15,INK)
	plate(Rect2(x+317,y-59,107,74),Color(INK,.78))
	for i in 2:
		var c=CYAN if g.dash>i+.999 else FADE
		arrow(Vector2(x+358+i*21,y-39),c,.94)
		box(x+333+i*40,y-25,36*clampf(g.dash-i,0.,1.),2,c)
	paint("SHIFT",x+370,y-1,14,SNOW,mono,.5)
	var p=Vector2(x+473,y-22)
	var on=g.energy>=100. or g.pulse>0.
	draw_circle(p,39,Color(INK,.8),true,-1,true)
	arc(p,32,0,TAU,Color(FADE,.28),3)
	var part=g.pulse/(8. if 6 in g.perks else 5.) if g.pulse>0. else g.energy*.01
	arc(p,32,-PI*.5,-PI*.5+TAU*part,CYAN if on else SUN,4.)
	sunmark(p-Vector2(0,6),13,CYAN if on else SUN)
	paint("Q",p.x,p.y+21,15,SNOW,mono,.5)
	if on:
		paint("%.1f s"%g.pulse if g.pulse>0. else "时隙",x+523,y-15,17,CYAN,bold,0.,1.)
	if g.note_time>0.:
		paint(g.note,center.x,size.y-136,17,Color(CYAN,minf(1.,g.note_time*3)),bold,.5,.95)
	elif g.elapsed<9. and g.elapsed>3. and g.wave==1:
		plate(Rect2(center.x-213,size.y-147,426,34),Color(INK,.71))
		paint("空格  跳跃       R  换能       Q  时隙       ESC  暂停",center.x,size.y-124,16,SNOW,bold,.5)
	reticle()

func world_labels():
	for d in g.swarm.drones:
		var p:Vector3=d.pos
		var screen:Vector2=g.cam.unproject_position(p)
		var aimed = d.wind>.02
		var c = RED if aimed else SUN
		if g.cam.is_position_behind(p) or not Rect2(Vector2(16,16),size-Vector2(32,32)).has_point(screen):
			var local:Vector3 = g.cam.global_basis.inverse()*(p-g.cam.position)
			var n=Vector2(local.x,local.z).normalized()
			var at=center+n*Vector2(245,169)
			var offset=n.orthogonal()*6
			draw_colored_polygon(PackedVector2Array([at+n*9,at-n*5+offset,at-n*5-offset]),Color(c,.95 if aimed else .72))
			continue
		if not d.seen or d.t<.23 or d.kind=="boss": continue
		var above:Vector2=g.cam.unproject_position(p+g.cam.basis.y*d.r*1.15)
		if d.hp<d.cap or aimed:
			var fraction=clampf(d.hp/d.cap,0.,1.)
			box(above.x-27,above.y-10,54,6,Color(INK,.78))
			box(above.x-26,above.y-9,52*fraction,4,c)
			if aimed:
				box(above.x-26,above.y-1,52*d.wind,2,RED)
		else:
			for s in [-1.,1.]:
				line(above+Vector2(s*5,-9),above+Vector2(0,-5),INK,4.)
				line(above+Vector2(s*5,-9),above+Vector2(0,-5),SUN,2.)
	for m in g.markers:
		if g.cam.is_position_behind(m.p): continue
		var p = g.cam.unproject_position(m.p)
		var fade=minf(m.life*5.,1.)
		paint(str(m.val),p.x+18,p.y-23-(.46-m.life)*75,20 if m.crit else 16,Color(SUN if m.crit else SNOW,fade),display,.5,fade)

func reticle():
	var gap=7.+g.walk*3.+g.kick*7.+g.charge*4.
	if g.reload_time>0. or g.charging:
		var value = 1.-g.reload_time/g.reload_dur if g.reload_time>0. else g.charge
		arc(center,27,0.,TAU,Color(INK,.66),5.)
		arc(center,27,-PI/2.,-PI/2.+TAU*value,CYAN if g.charging else SNOW,3.)
		if not g.charging: paint("更换能量匣",center.x,center.y+57,15,SNOW,bold,.5,1.)
	elif g.ammo<6:
		paint("[ R ] 换能",center.x,center.y+57,15,SUN,bold,.5,1.)
	if g.hurt_fx>0.:
		var n = g.cam.global_basis.inverse()*g.hurt_dir
		var angle = atan2(n.z,n.x)
		arc(center,114,angle-.43,angle+.43,Color(RED,g.hurt_fx),6.)
	for i in 4:
		var v=Vector2.UP.rotated(PI*.5*i)
		line(center+v*gap,center+v*(gap+7.),Color(INK,.82),4.)
		line(center+v*gap,center+v*(gap+7.),SNOW,1.85)
		if g.hit_fx>0.:
			v=v.rotated(PI/4.)
			var c=[SNOW,SUN,RED][g.hit_type]
			line(center+v*(9.+g.hit_fx*3.),center+v*(14.+g.hit_fx*6.),Color(c,g.hit_fx),3.)
	draw_circle(center,2.7,Color(INK,.92),true,-1,true)
	draw_circle(center,1.55,SNOW,true,-1,true)
