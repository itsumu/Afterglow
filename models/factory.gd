extends RefCounted
## AFTERGLOW • Phase array, temple sentinels and their shared material library.
## Mesh prototypes are built once per factory and shared by every instance.
const Forge=preload("res://models/atelier.gd")
const Enamel=preload("res://models/enamel.gdshader")
const INK=Color("10161f")
const RUBBER=Color("202630")
const GUNMETAL=Color("394656")
const ALLOY=Color("697580")
const BRASS=Color("d99049")
const GOLD=Color("fab65d")
const CERAMIC=Color("eee3ce")
const ASH=Color("a49c91")
const ORANGE=Color("ef5822")
const AMBER=Color("ff8427")
const LENS=Color("4af8fe")
const ICE=Color("b6ffff")
const FIRE=Color("ff2812")
const CRIMSON=Color("9b0f1d")
const WHITEHOT=Color("ffdc93")
const UP=Vector3.UP
const X=Vector3.RIGHT
const Z=Vector3.BACK
var _library:Dictionary={}
var _view_material:=ShaderMaterial.new()
var _enemy_material:=ShaderMaterial.new()

func _init():
	_view_material.shader=Enamel
	_view_material.set_shader_parameter("near_field",true)
	_enemy_material.shader=Enamel

func _part(parent:Node3D, tag:String, name:String, first_person:bool=false)->MeshInstance3D:
	var part:=MeshInstance3D.new()
	part.name=name
	part.mesh=_library[tag]
	part.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF if first_person else GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	parent.add_child(part)
	return part

class ViewRig extends Node3D:
	var base:Node3D
	var body:MeshInstance3D
	var rotor:MeshInstance3D
	var hand:MeshInstance3D
	var shell:MeshInstance3D
	var tip:Marker3D
	var left_digit:MeshInstance3D
	var right_digit:MeshInstance3D
	var glyphs:Array=[]
	var time_elapsed:=0.0
	var spin:=0.0
	var last_ammo:=-1

	func pose(dt:float,kick:float,charge:float,reload_progress:float,ammo:int,walk:float):
		time_elapsed+=dt
		spin+=dt*(0.65+charge*8.0+kick*7.0)
		var rise:=0.0
		var swap:=0.0
		var lock:=0.0
		if reload_progress>=0:
			var t:=clampf(reload_progress,0.0,1.0)
			rise=smoothstep(0.0,0.26,t)*(1.0-smoothstep(.71,.99,t))
			swap=smoothstep(.17,.41,t)*(1.0-smoothstep(.51,.70,t))
			lock=sin(PI*clampf((t-.67)/.16,0.0,1.0))
		var compact := 0.0
		if is_inside_tree():
			var area := get_viewport().get_visible_rect().size
			compact = clampf((1.77778 - area.x / maxf(area.y,1.0))*.113, 0.0, .062)
		base.position=Vector3(.208-.11*rise-.016*charge-.009*kick-compact,-.184+.03*rise-.014*lock+.006*charge+.005*kick,-.302+.031*kick+.012*rise-.032*charge)
		base.rotation=Vector3(.028+.078*kick+.20*rise-.10*lock,.139-.11*rise,-.055-.56*rise+.012*sin(walk))
		rotor.rotation.z=spin
		rotor.position.y=.007
		rotor.position.z=-.465-.018*charge+.028*kick
		shell.position=Vector3(-.024*charge-.09*swap,.009*charge-.105*swap,.022*swap)
		hand.position=Vector3(-.09*swap-.011*charge,-.105*swap,.035*swap)
		hand.rotation.z=-.16*swap
		tip.position=base.transform * Vector3(0,.007,-.63)
		var energy:=charge*(.93+.07*sin(time_elapsed*30.0))+kick*.7
		body.set_instance_shader_parameter("energized",energy)
		rotor.set_instance_shader_parameter("energized",energy*1.2)
		shell.set_instance_shader_parameter("energized",energy)
		if ammo!=last_ammo:
			last_ammo=ammo
			var count:=clampi(ammo,0,99)
			var offset:=10 if count<=6 else 0
			left_digit.mesh=glyphs[offset+int(count/10.0)]
			right_digit.mesh=glyphs[offset+count%10]

func make_view()->Node3D:
	if not _library.has("projector"):
		_build_view()
	var rig:=ViewRig.new()
	rig.name="Aster"
	rig.base=Node3D.new()
	rig.base.name="Chassis"
	rig.add_child(rig.base)
	rig.body=_part(rig.base,"projector","Mantle",true)
	rig.rotor=_part(rig.base,"rotor","Induction",true)
	rig.hand=_part(rig.base,"hand","Glove",true)
	rig.shell=_part(rig.base,"shell","Cell",true)
	rig.tip=Marker3D.new()
	rig.tip.name="Muzzle"
	rig.add_child(rig.tip)
	for i in 20:
		rig.glyphs.append(_library["glyph"+str(i)])
	var screen:=Node3D.new()
	screen.name="PhaseCounter"
	rig.base.add_child(screen)
	screen.position=Vector3(-.018,.059,.071)
	screen.rotation=Vector3(-.34,-.42,0)
	rig.left_digit=_part(screen,"glyph3","L",true)
	rig.right_digit=_part(screen,"glyph0","R",true)
	rig.left_digit.position=Vector3(-.009,0,.006)
	rig.right_digit.position=Vector3(.009,0,.006)
	rig.pose(0.0,0.0,0.0,-1.0,30,0.0)
	return rig

func _bolts(f:Forge,points:Array,r:float):
	for p in points:
		f.paint(INK,0,.67)
		f.ring(p,r,0,r*.4,10)
		f.paint(ALLOY,0,.79)
		f.ring(p+Vector3(0,0,r*.22),r*.72,r*.30,r*.19,6)
		f.paint(INK)
		f.ring(p+Vector3(0,0,r*.22),r*.29,0,r*.12,6)

func _build_view():
	var f=Forge.new()
	# Chassis and the rear instrument hood.
	f.paint(INK,0,.42)
	f.plate(Vector3(0,0,-.205),Vector3(.131,.150,.51),.028,.004)
	f.plate(Vector3(0,-.044,-.009),Vector3(.122,.095,.155),.021,.005)
	f.paint(GUNMETAL,0,.7)
	f.plate(Vector3(0,0,-.124),Vector3(.146,.151,.273),.028,.005)
	f.paint(RUBBER,0,.37)
	f.plate(Vector3(0,-.02,.023),Vector3(.148,.113,.080),.027,.005)
	f.paint(INK,0,.7)
	f.plate(Vector3(0,-.027,.052),Vector3(.126,.079,.041),.021,.003)
	for i in 5:
		f.paint(GUNMETAL,0,.52)
		f.plate(Vector3(0,-.006-i*.011,.074),Vector3(.090,.006,.005),.001)
	f.paint(ORANGE,0,.22)
	f.plate(Vector3(0,.037,-.014),Vector3(.157,.088,.088),.024,.004)
	f.paint(INK,0,.68)
	f.plate(Vector3(0,.039,-.012),Vector3(.151,.077,.093),.020,.004)
	f.paint(CERAMIC)
	f.plate(Vector3(0,.040,-.012),Vector3(.146,.071,.094),.019,.004)
	f.paint(RUBBER,0,.4)
	f.plate(Vector3(-.006,.044,.032),Vector3(.124,.073,.018),.018,.002)
	# A stamped vent and contrasting ceramic inset on the rear jacket.
	f.frame(Vector3(-.079,.037,-.012),Basis(UP,-PI/2.0))
	f.paint(RUBBER,0,.44)
	f.plate(Vector3(0,0,.0004),Vector3(.068,.026,.003),.006,.0008)
	f.paint(ASH,0,.43)
	for j in 5:
		f.plate(Vector3(-.024+.012*j,0,.002),Vector3(.004,.017,.002),.001)
	f.frame()
	f.paint(INK,0,.38)
	f.plate(Vector3(-.026,.081,-.007),Vector3(.032,.002,.035),.0008)
	f.paint(BRASS,0,.54)
	for j in 4:
		f.plate(Vector3(-.026,.082,-.018+.007*j),Vector3(.026,.001,.0025),.0004)
	f.frame(Vector3(-.018,.059,.071),Basis.from_euler(Vector3(-.34,-.42,0)))
	f.paint(INK,0,.48)
	f.plate(Vector3(0,0,-.020),Vector3(.114,.065,.039),.014,.003)
	f.paint(RUBBER,0,.37)
	f.plate(Vector3(0,0,-.004),Vector3(.109,.060,.016),.012,.002)
	f.paint(GUNMETAL,0,.72)
	f.plate(Vector3(0,0,.001),Vector3(.096,.050,.007),.009,.001)
	f.paint(Color("06202b"),.14,.13)
	f.plate(Vector3(0,0,.004),Vector3(.092,.046,.003),.008,.0008)
	f.paint(LENS,1.05)
	for i in 9:
		f.plate(Vector3(-.035,i*.0035-.014,.006),Vector3(.005 if i%3==0 else .003,.0013,.0008))
	for i in 3:
		f.paint(LENS,1.2)
		f.plate(Vector3(.031,i*.006-.006,.006),Vector3(.008,.002,.0008))
	f.paint(AMBER,1.4)
	f.plate(Vector3(.031,.013,.006),Vector3(.008,.003,.0008))
	_bolts(f,[Vector3(-.049,0,.004),Vector3(.049,0,.004)],.00235)
	f.frame()
	# Optical backbone with split enamel plates, rails, etched metal and light pipes.
	f.paint(INK,0,.52)
	f.plate(Vector3(0,.064,-.255),Vector3(.115,.041,.38),.010,.002)
	for side in [-1,1]:
		f.paint(ALLOY,0,.76)
		f.plate(Vector3(side*.039,.079,-.268),Vector3(.017,.021,.376),.004,.001)
		f.paint(INK,0,.53)
		f.plate(Vector3(side*.039,.087,-.266),Vector3(.010,.009,.367),.003)
		f.paint(BRASS,0,.74)
		f.ring(Vector3(side*.032,.080,-.265),.005,0,.338,10)
		f.paint(GUNMETAL,0,.62)
		f.plate(Vector3(side*.062,.023,-.212),Vector3(.035,.075,.28),.011,.004)
		f.paint(CERAMIC,0,.11)
		f.plate(Vector3(side*.062,.031,-.166),Vector3(.038,.086,.18),.015,.004,.94,Vector2(side*.004,.004))
		f.plate(Vector3(side*.067,.031,-.307),Vector3(.037,.087,.089),.012,.003,.87,Vector2(-side*.007,-.007))
		f.paint(ORANGE)
		f.plate(Vector3(side*.066,.035,-.251),Vector3(.037,.083,.018),.013,.002)
		f.paint(INK,0,.36)
		f.plate(Vector3(side*.069,.012,-.165),Vector3(.032,.026,.128),.008,.002)
		f.paint(LENS,1.7)
		f.plate(Vector3(side*.075,.014,-.152),Vector3(.022,.004,.071),.001)
		f.paint(GUNMETAL,0,.59)
		f.plate(Vector3(side*.079,.032,-.209),Vector3(.008,.012,.075),.002)
		for j in 6:
			f.frame(Vector3(side*.077,.058,-.108-.017*j),Basis(X,-.45))
			f.paint(INK,0,.24)
			f.plate(Vector3.ZERO,Vector3(.009,.016,.007),.002)
		f.frame()
		f.paint(ORANGE,0,.23)
		f.plate(Vector3(side*.053,.066,-.123),Vector3(.028,.024,.098),.006,.002)
		f.paint(RUBBER)
		for j in 4:
			f.plate(Vector3(side*.053,.076,-.093-.018*j),Vector3(.019,.006,.004),.001)
		f.frame(Vector3(side*.080,0,0),Basis(UP,side*PI/2))
		_bolts(f,[Vector3(side*.094,.030,.001),Vector3(side*.229,.052,.001),Vector3(side*.315,.014,.005)],.004)
		f.frame()
	# Identification badge, engraved serial marks and a sun crest on the enamel.
	f.frame(Vector3(-.083,.036,-.139),Basis(UP,-PI/2))
	f.paint(INK,0,.43)
	f.plate(Vector3.ZERO,Vector3(.063,.0195,.003),.0032,.0005)
	f.paint(GOLD,.18,.4)
	f.ring(Vector3(-.020,.0005,.0018),.006,.004,.0005,16,1,PI)
	f.plate(Vector3(-.020,-.001,.002),Vector3(.014,.0013,.0006))
	f.plate(Vector3(-.020,-.004,.002),Vector3(.008,.0013,.0006))
	f.paint(ASH,0,.18)
	for tick in 13:
		f.plate(Vector3(-.009+tick*.00285,.001,.0019),Vector3(.0015,.008 if tick%3==0 else .011,.0006))
	f.frame(Vector3(-.076,-.033,-.044),Basis(UP,-PI/2))
	f.paint(GUNMETAL,0,.68)
	f.plate(Vector3.ZERO,Vector3(.106,.057,.008),.011,.002)
	f.paint(INK,0,.61)
	f.plate(Vector3.ZERO,Vector3(.078,.034,.011),.007,.002)
	f.paint(ORANGE)
	for tick in 4:
		var x:float=-.029+.016*tick
		f.prism([Vector2(x,-.011),Vector2(x+.009,-.011),Vector2(x+.018,.011),Vector2(x+.009,.011)],.006,.001,.1)
	_bolts(f,[Vector3(-.045,0,.004),Vector3(.045,0,.004)],.0034)
	f.frame()
	f.paint(GUNMETAL,0,.72)
	f.plate(Vector3(0,.079,-.236),Vector3(.053,.032,.32),.012,.003)
	f.paint(INK,0,.50)
	f.plate(Vector3(0,.090,-.235),Vector3(.043,.019,.307),.008,.002)
	f.paint(LENS,2.2)
	f.plate(Vector3(0,.095,-.245),Vector3(.029,.015,.279),.007,.002)
	f.paint(ICE,1.8)
	f.plate(Vector3(0,.100,-.244),Vector3(.007,.008,.256),.002)
	for j in 13:
		f.paint(BRASS if j in [0,12] else GUNMETAL,0,.71)
		f.plate(Vector3(0,.095,-.117-.021*j),Vector3(.039,.023,.006),.008,.001)
	f.paint(RUBBER,0,.32)
	f.plate(Vector3(0,.081,-.058),Vector3(.075,.036,.066),.008,.003)
	f.paint(ORANGE,0,.2)
	f.plate(Vector3(0,.084,-.063),Vector3(.068,.035,.047),.008,.002)
	f.paint(INK,0,.67)
	f.plate(Vector3(0,.100,-.063),Vector3(.045,.007,.034),.002)
	f.frame(Vector3(0,.104,-.063),Basis(X,-PI/2.0))
	f.paint(GOLD,.40,.36)
	f.ring(Vector3.ZERO,.012,.009,.001,24,1,PI)
	f.plate(Vector3(0,-.002,0),Vector3(.029,.002,.001))
	f.plate(Vector3(0,-.006,0),Vector3(.017,.002,.001))
	f.frame()
	# Floating emitter rings, bright separator bands and four longitudinal vanes.
	f.paint(GUNMETAL,0,.65)
	f.ring(Vector3(0,.007,-.472),.067,0,.244,36,.77)
	f.paint(INK,0,.61)
	f.ring(Vector3(0,.007,-.582),.070,.032,.058,32,.82)
	f.paint(CERAMIC)
	f.ring(Vector3(0,.007,-.582),.073,.057,.026,32,.87)
	f.paint(ORANGE)
	f.ring(Vector3(0,.007,-.604),.059,.040,.014,24)
	f.paint(LENS,1.55)
	f.ring(Vector3(0,.007,-.620),.047,.032,.016,32)
	f.ring(Vector3(0,.007,-.548),.074,.044,.021,32)
	f.ring(Vector3(0,.007,-.382),.076,.044,.024,32)
	for i in 4:
		f.frame(Vector3(0,.007,0),Basis(Z,i*PI*.5+PI*.25))
		f.paint(GUNMETAL,0,.68)
		f.plate(Vector3(.073,0,-.487),Vector3(.026,.038,.244),.008,.003,.72,Vector2(-.019,0))
		f.paint(CERAMIC)
		f.plate(Vector3(.077,0,-.502),Vector3(.027,.044,.188),.008,.002,.64,Vector2(-.017,0))
		f.paint(ORANGE)
		f.plate(Vector3(.077,0,-.425),Vector3(.028,.045,.014),.008,.002)
		f.paint(RUBBER,0,.41)
		f.plate(Vector3(.081,0,-.464),Vector3(.012,.018,.046),.005,.001)
	f.frame()
	_library["projector"]=f.mesh(_view_material)
	f=Forge.new()
	f.paint(RUBBER,0,.52)
	f.ring(Vector3.ZERO,.072,.058,.137,32)
	for i in 11:
		f.paint(LENS,1.55)
		f.ring(Vector3(0,0,-.063+i*.0125),.074,.069,.005,28)
	for i in 6:
		f.frame(Vector3.ZERO,Basis(Z,i*TAU/6.))
		f.paint(BRASS,0,.64)
		f.plate(Vector3(.073,0,0),Vector3(.012,.009,.14),.004)
	_library["rotor"]=f.mesh(_view_material)
	f=Forge.new()
	f.paint(INK,0,.44)
	f.plate(Vector3(-.069,-.026,-.222),Vector3(.060,.074,.232),.013,.003)
	f.paint(ORANGE,0,.32)
	f.plate(Vector3(-.071,-.027,-.222),Vector3(.061,.062,.219),.013,.003)
	f.paint(RUBBER,0,.42)
	f.plate(Vector3(-.075,-.028,-.216),Vector3(.059,.046,.180),.009,.003)
	f.paint(ALLOY,0,.76)
	for i in 6:
		f.plate(Vector3(-.101,-.029,-.150-i*.025),Vector3(.012,.042,.005),.003)
	f.paint(AMBER,1.8)
	f.plate(Vector3(-.095,-.022,-.117),Vector3(.008,.009,.012),.003)
	# Rear status window on the detachable power cell.
	f.frame(Vector3(-.069,-.026,-.105))
	f.paint(GUNMETAL,0,.62)
	f.plate(Vector3.ZERO,Vector3(.055,.069,.008),.013,.002)
	f.paint(INK,0,.45)
	f.plate(Vector3(0,0,.004),Vector3(.047,.056,.004),.009,.001)
	f.paint(BRASS,0,.52)
	f.ring(Vector3(0,0,.006),.017,.012,.003,12)
	f.paint(LENS,1.65)
	f.ring(Vector3(0,0,.008),.009,.005,.002,16)
	f.plate(Vector3(0,-.021,.006),Vector3(.021,.003,.001),.0008)
	_library["shell"]=f.mesh(_view_material)
	_build_hand()
	_build_digits()

func _build_hand():
	var f=Forge.new()
	f.frame(Vector3(-.128,-.106,-.285),Basis.from_euler(Vector3(.50,-.61,-.1)))
	f.paint(RUBBER)
	f.plate(Vector3(0,0,.236),Vector3(.154,.144,.45),.039,.008, .81)
	f.paint(INK,0,.43)
	f.ring(Vector3(0,0,.072),.071,0,.105,16,.79)
	f.paint(ORANGE)
	f.ring(Vector3(0,0,.045),.065,.056,.016,16,.95)
	f.paint(GUNMETAL,0,.24)
	f.ring(Vector3(0,0,.026),.061,0,.024,16)
	f.paint(CERAMIC)
	f.plate(Vector3(-.044,.031,.124),Vector3(.041,.048,.111),.015,.004,.88)
	f.paint(GUNMETAL,0,.51)
	f.ring(Vector3(0,0,.172),.076,.044,.042,16,.97)
	f.paint(INK,0,.35)
	for j in 3:
		f.ring(Vector3(0,0,.167+j*.011),.0775,.060,.004,16)
	f.paint(ASH,0,.31)
	f.ring(Vector3(0,0,.203),.074,.045,.011,16,.98)
	f.paint(INK,0,.28)
	f.plate(Vector3(0,.056,.099),Vector3(.083,.034,.090),.012,.004)
	f.paint(GUNMETAL,0,.64)
	f.plate(Vector3(0,.073,.098),Vector3(.067,.009,.068),.003)
	for j in 4:
		f.paint(LENS if j<3 else AMBER,.78)
		f.plate(Vector3(0,.078,.076+j*.014),Vector3(.041,.003,.005),.001)
	f.paint(GUNMETAL,0,.48)
	f.plate(Vector3(-.05,.01,.279),Vector3(.065,.107,.148),.026,.01)
	f.paint(RUBBER,0,.36)
	f.plate(Vector3(-.076,.015,.277),Vector3(.023,.074,.117),.011,.004)
	for j in 7:
		f.paint(ORANGE if j==1 else INK,0,.28)
		f.plate(Vector3(-.086,.015,.231+j*.015),Vector3(.009,.056,.007),.003)
	f.frame()
	f.paint(RUBBER)
	f.orb(Vector3(-.092,-.078,-.297),Vector3(.058,.047,.085),18)
	f.orb(Vector3(-.119,-.080,-.278),Vector3(.051,.058,.069),16)
	for j in 4:
		var z:float=-.376+.030*j
		var y:float=-.042+absf(j-1.4)*.003
		f.paint(INK)
		f.orb(Vector3(-.115,y,z),Vector3(.022,.032,.0175),12)
		f.paint(GUNMETAL,0,.27)
		f.plate(Vector3(-.129,y-.004,z),Vector3(.021,.031,.024),.008,.003)
		f.paint(RUBBER)
		f.orb(Vector3(-.102,y+.025,z),Vector3(.027,.016,.015),12)
		f.paint(ALLOY,0,.24)
		f.plate(Vector3(-.126,y+.011,z),Vector3(.017,.015,.020),.005,.003)
	f.frame(Vector3(-.134,-.035,-.214),Basis.from_euler(Vector3(.62,-.04,-.39)))
	f.paint(RUBBER)
	f.orb(Vector3(0,0,.011),Vector3(.022,.023,.051),16)
	f.paint(INK)
	f.orb(Vector3(0,0,-.023),Vector3(.0205,.023,.029),16)
	f.paint(GUNMETAL,0,.2)
	f.plate(Vector3(-.015,.008,-.009),Vector3(.021,.022,.031),.009,.003)
	f.paint(INK,0,.22)
	f.ring(Vector3(0,0,.009),.024,.018,.009,12)
	f.paint(ALLOY,0,.32)
	f.plate(Vector3(-.016,.009,.026),Vector3(.014,.016,.022),.005,.002)
	_library["hand"]=f.mesh(_view_material)

func _build_digits():
	var segments:=[0x3f,0x06,0x5b,0x4f,0x66,0x6d,0x7d,0x07,0x7f,0x6f]
	var pos:=[Vector3(0,.012,0),Vector3(.006,.006,0),Vector3(.006,-.006,0),Vector3(0,-.012,0),Vector3(-.006,-.006,0),Vector3(-.006,.006,0),Vector3.ZERO]
	for n in 20:
		var f=Forge.new()
		for j in 7:
			if (segments[n%10] & (1<<j))!=0:
				f.paint(ICE if n<10 else AMBER,1.23)
			else:
				f.paint(Color("0f2f33"),.23)
			var horizontal:=j in [0,3,6]
			f.plate(pos[j],Vector3(.011,.0023,.00055) if horizontal else Vector3(.0023,.010,.00055),.00085,0)
		_library["glyph"+str(n)]=f.mesh(_view_material)

class Sentinel extends Node3D:
	var core: MeshInstance3D
	var crown: MeshInstance3D
	var armor: MeshInstance3D
	var kind: String
	var age := 0.0
	var spin := 0.0
	var cadence := 1.0

	func pose(dt:float, windup:float, flash:float, health_fraction:float):
		age += dt
		var wound := clampf(1.0-health_fraction, 0.0, 1.0)
		var hum := sin(age*4.2)*.017
		var burn := windup*windup
		spin += dt*cadence*(1.0 + windup*3.5 + wound*.75)
		for part in [core,crown,armor]:
			part.set_instance_shader_parameter("energized",burn+hum+wound*.07)
			part.set_instance_shader_parameter("impact",flash)
			part.set_instance_shader_parameter("erosion",wound)
		core.position.z = flash*.062 - windup*.07
		crown.rotation.z = spin
		crown.scale = Vector3.ONE*(1.0+hum*.35+windup*.045)
		armor.position.z = -.11*windup
		armor.rotation.z = sin(age*1.7)*.033
		if kind=="boss":
			armor.rotation.z = -.47 * spin
			armor.rotation.y = sin(age*1.3)*.14
		elif kind=="brute":
			armor.scale.x = 1.0 + .08*windup
		elif kind=="lancer":
			armor.rotation.z = .21*spin + .67*burn
		else:
			armor.rotation.x = sin(age*8.0)*.094 - windup*.23

func make_enemy(kind:String)->Node3D:
	if not _library.has(kind):
		_build_enemy(kind)
	var bot:=Sentinel.new()
	bot.kind=kind
	bot.name=kind.capitalize()
	bot.cadence={"scout":1.28,"lancer":-1.73,"brute":.59,"boss":.29}.get(kind,1.0)
	bot.core=_part(bot,kind,"Eye")
	bot.crown=_part(bot,kind+"_crown","Corona")
	bot.armor=_part(bot,kind+"_armor","Mantle")
	return bot

func _build_enemy(kind:String):
	var f=Forge.new()
	var royal:=kind=="boss"
	var trim:=GOLD if royal else ORANGE
	var shell:=BRASS if royal else GUNMETAL
	# The aperture remains centered regardless of the surrounding silhouette.
	f.paint(INK,0,.51)
	f.orb(Vector3(0,0,.045),Vector3(.445,.445,.43),20)
	f.paint(shell,0,.64)
	f.ring(Vector3(0,0,.215),.395,.25,.17,12,1.04)
	f.paint(FIRE,2.0)
	f.ring(Vector3(0,0,.30),.359,.269,.043,24)
	f.paint(RUBBER,0,.69)
	f.ring(Vector3(0,0,.361),.331,.13,.079,16,1.04)
	f.paint(AMBER,1.86)
	f.ring(Vector3(0,0,.398),.212,.17,.039,24)
	f.paint(INK,0,.41)
	f.ring(Vector3(0,0,-.137),.446,.282,.21,12,.94)
	f.paint(trim,0,.48)
	f.ring(Vector3(0,0,-.242),.415,.369,.048,12,.97)
	if royal:
		_eclipse_mask(f)
	else:
		f.paint(CRIMSON,.46,.47)
		f.ring(Vector3(0,0,-.264),.351,.258,.130,24,.865)
		f.paint(FIRE,1.85)
		f.ring(Vector3(0,0,-.317),.309,.276,.043,32)
		f.paint(INK,0,.46)
		f.ring(Vector3(0,0,-.332),.269,.188,.046,24)
		f.paint(FIRE,1.38)
		f.orb(Vector3(0,0,-.302),Vector3(.216,.216,.110),20)
		f.paint(WHITEHOT,2.9)
		f.orb(Vector3(0,0,-.389),Vector3(.101,.101,.056),16)
		# Recessed segmented iris, light streak and dark center slit.
		for i in 6:
			f.frame(Vector3.ZERO,Basis(Z,TAU*i/6.0))
			f.paint(shell,0,.57)
			f.ring(Vector3(0,0,-.334),.270,.215,.052,5,1.0,.89,.07)
			f.paint(AMBER,1.6)
			f.plate(Vector3(.242,0,-.358),Vector3(.032,.015,.015),.004)
		f.frame()
		f.paint(INK,.03,.42)
		f.plate(Vector3(0,0,-.445),Vector3(.042,.179,.025),.019)
		f.paint(WHITEHOT,2.0)
		f.plate(Vector3(0,0,-.459),Vector3(.010,.116,.005),.001)
	_library[kind]=f.mesh(_enemy_material)
	var crown:=Forge.new()
	var armor:=Forge.new()
	if royal:
		_build_regalia(crown,armor)
	else:
		# Active energy gyroscope around the shared eye.
		crown.paint(INK,0,.7)
		crown.ring(Vector3(0,0,-.089),.496,.419,.105,32)
		for i in 8:
			crown.frame(Vector3.ZERO,Basis(Z,i*TAU/8.0))
			crown.paint(FIRE,1.96)
			crown.ring(Vector3(0,0,-.150),.483,.448,.031,4,1.0,.48,.076)
			crown.paint(ALLOY,0,.63)
			crown.plate(Vector3(.471,0,-.141),Vector3(.109,.044,.065),.012)
		match kind:
			"brute":
				_build_brute(armor)
			"lancer":
				_build_lancer(armor)
			_:
				_build_scout(armor)
	_library[kind+"_crown"]=crown.mesh(_enemy_material)
	_library[kind+"_armor"]=armor.mesh(_enemy_material)

func _build_scout(f:Forge):
	# Forked swept fins, ventral talons and two outboard lift nacelles.
	for side in [-1,1]:
		f.frame(Vector3.ZERO,Basis(Z,.53 if side==1 else PI-.53))
		f.paint(INK,0,.46)
		f.plate(Vector3(.56,0,.098),Vector3(.49,.218,.244),.06,.021)
		f.paint(ALLOY,0,.58)
		f.prism([Vector2(.414,-.128),Vector2(.714,-.132),Vector2(.984,0),Vector2(.790,.138),Vector2(.42,.113)],.055,.204,.14)
		f.paint(ORANGE,0,.28)
		f.prism([Vector2(.488,-.102),Vector2(.72,-.107),Vector2(.956,0),Vector2(.736,.111),Vector2(.486,.094)],-.062,.049,.16)
		f.paint(INK,0,.57)
		f.ring(Vector3(.663,0,-.08),.151,0,.18,12,.86)
		f.paint(FIRE,2.2)
		f.ring(Vector3(.663,0,-.17),.098,.055,.024,16)
		f.paint(GUNMETAL,0,.61)
		f.ring(Vector3(.663,0,-.162),.053,0,.062,8)
		f.frame(Vector3.ZERO,Basis(Z,-.85 if side==1 else PI+.85))
		f.paint(INK,0,.55)
		f.plate(Vector3(.535,0,.005),Vector3(.358,.164,.211),.039,.019)
		f.paint(ORANGE,0,.29)
		f.prism([Vector2(.417,-.085),Vector2(.702,-.08),Vector2(.841,0),Vector2(.623,.092),Vector2(.395,.081)],-.095,.119,.16)
		f.paint(FIRE,1.8)
		f.plate(Vector3(.521,0,-.159),Vector3(.145,.03,.018),.009)
	f.frame()
	f.paint(GUNMETAL,0,.63)
	f.plate(Vector3(0,.349,-.051),Vector3(.47,.165,.258),.04,.026,.82)
	f.paint(ORANGE,0,.22)
	f.plate(Vector3(0,.424,-.11),Vector3(.18,.109,.2),.024,.013,.72)

func _build_lancer(f:Forge):
	# Four angular dark blades pierced by heated red channels.
	for i in 4:
		f.frame(Vector3.ZERO,Basis(Z,i*PI/2+.52))
		f.paint(GUNMETAL,0,.60)
		f.plate(Vector3(.537,0,.006),Vector3(.332,.142,.27),.037,.021)
		f.paint(INK,0,.44)
		f.prism([Vector2(.46,-.115),Vector2(.65,-.126),Vector2(.96,.169),Vector2(.618,.125),Vector2(.445,.059)],-.071,.222,.12)
		f.paint(CRIMSON,.14,.46)
		f.prism([Vector2(.518,-.09),Vector2(.636,-.093),Vector2(.907,.144),Vector2(.62,.103),Vector2(.494,.052)],-.185,.047,.12)
		f.paint(FIRE,2.5)
		f.prism([Vector2(.54,-.04),Vector2(.64,-.04),Vector2(.867,.115),Vector2(.631,.047),Vector2(.54,.03)],-.21,.018,.05)
		f.paint(ALLOY,0,.71)
		f.ring(Vector3(.528,0,-.222),.078,.042,.070,8)
		f.paint(INK,0,.33)
		f.ring(Vector3(.528,0,-.232),.043,0,.064,12)
		f.paint(CRIMSON,.2,.53)
		f.plate(Vector3(.54,-.165,.055),Vector3(.246,.068,.166),.024,.011)
		f.paint(AMBER,1.34)
		f.plate(Vector3(.583,-.165,-.031),Vector3(.093,.021,.024),.008)

func _build_brute(f:Forge):
	# Heavy segmented paired shoulders with exposed cooling slots.
	for side in [-1,1]:
		var x:float=side*.63
		f.paint(INK,0,.65)
		f.plate(Vector3(x,0,0),Vector3(.398,.887,.516),.113,.029,.92)
		f.paint(GUNMETAL,0,.54)
		f.plate(Vector3(x,.06,-.147),Vector3(.376,.777,.256),.075,.023)
		f.paint(BRASS,0,.5)
		f.plate(Vector3(x,.19,-.194),Vector3(.394,.423,.286),.089,.032,.88)
		f.paint(ORANGE,0,.3)
		f.plate(Vector3(x,.205,-.311),Vector3(.342,.367,.118),.060,.028)
		f.paint(RUBBER,0,.51)
		f.plate(Vector3(x,.201,-.360),Vector3(.221,.227,.061),.038,.013)
		for j in 3:
			f.paint(FIRE,2.0)
			f.plate(Vector3(x,.138+j*.061,-.393),Vector3(.157,.023,.018),.009)
		f.paint(INK,0,.62)
		f.ring(Vector3(x,-.18,-.299),.18,0,.19,12,.84)
		f.paint(BRASS,0,.52)
		f.ring(Vector3(x,-.18,-.393),.156,.091,.066,12,.89)
		f.paint(FIRE,2.0)
		f.ring(Vector3(x,-.18,-.41),.094,.059,.036,16)
		f.paint(ALLOY,0,.66)
		f.plate(Vector3(side*.376,-.389,.0),Vector3(.18,.363,.249),.053,.021)
		f.paint(INK,0,.54)
		f.plate(Vector3(side*.376,-.363,-.131),Vector3(.116,.296,.076),.041)
		f.paint(ORANGE,0,.22)
		f.plate(Vector3(side*.369,-.449,-.149),Vector3(.119,.118,.069),.034)
	f.paint(GUNMETAL,0,.5)
	f.plate(Vector3(0,.361,-.033),Vector3(1.119,.345,.449),.089,.043,.77)
	f.paint(RUBBER,0,.52)
	f.plate(Vector3(0,.408,-.225),Vector3(.707,.183,.138),.045,.018)
	f.paint(BRASS,0,.41)
	f.plate(Vector3(0,.445,-.269),Vector3(.493,.128,.107),.038)

func _build_regalia(c:Forge,f:Forge):
	# Counter-rotating orrery, black vanes and an incandescent solar crown.
	c.paint(INK,0,.67)
	c.ring(Vector3(0,0,.173),.814,.689,.103,64)
	c.paint(BRASS,0,.73)
	c.ring(Vector3(0,0,.112),.818,.786,.077,64)
	c.ring(Vector3(0,0,.093),.705,.67,.052,64)
	c.paint(AMBER,1.86)
	c.ring(Vector3(0,0,.099),.771,.727,.047,72)
	for i in 24:
		c.frame(Vector3.ZERO,Basis(Z,i*TAU/24.))
		var radius:=.98 if i%3==0 else .881
		c.paint(GOLD,0,.69)
		c.prism([Vector2(.77,-.042),Vector2(.858,-.035),Vector2(radius,0),Vector2(.858,.035),Vector2(.77,.042)],.135,.073,.22)
		c.paint(INK,0,.58)
		c.plate(Vector3(.763,0,.038),Vector3(.09,.028,.037),.009)
		c.paint(AMBER,1.62)
		c.plate(Vector3(.757,0,.017),Vector3(.052,.012,.017),.005)
		if i%3==0:
			c.paint(INK,0,.33)
			c.prism([Vector2(.81,-.027),Vector2(.84,-.039),Vector2(.966,0),Vector2(.84,.039),Vector2(.81,.027)],.084,.044,.17)
			c.paint(AMBER,1.52)
			c.plate(Vector3(.86,0,.059),Vector3(.096,.013,.016),.006)
		else:
			c.paint(GUNMETAL,0,.31)
			c.plate(Vector3(.766,0,.036),Vector3(.134,.043,.071),.008)
			c.paint(BRASS,0,.64)
			c.plate(Vector3(.762,0,-.003),Vector3(.085,.021,.017),.006)
		c.paint(INK,0,.39)
		c.ring(Vector3(0,0,.055),.811,.797,.028,3,1,.20,.032)
		c.ring(Vector3(0,0,.041),.700,.685,.028,3,1,.20,.032)
	f.paint(INK,0,.44)
	f.ring(Vector3.ZERO,.546,.398,.167,48)
	f.paint(FIRE,2.4)
	f.ring(Vector3(0,0,-.079),.528,.477,.052,48)
	for i in 8:
		f.frame(Vector3.ZERO,Basis(Z,i*PI*.25))
		f.paint(BRASS,0,.6)
		f.prism([Vector2(.397,-.119),Vector2(.585,-.156),Vector2(.723,.052),Vector2(.509,.153),Vector2(.389,.123)],-.095,.154,.15)
		f.paint(INK,0,.56)
		f.prism([Vector2(.397,-.11),Vector2(.566,-.124),Vector2(.696,.048),Vector2(.51,.136),Vector2(.39,.11)],-.173,.116,.13)
		f.paint(GOLD,0,.65)
		f.prism([Vector2(.461,-.037),Vector2(.532,-.059),Vector2(.647,.032),Vector2(.51,.061)],-.229,.048,.07)
		f.paint(FIRE,1.5)
		f.ring(Vector3(.512,0,-.247),.043,0,.047,12)
		f.paint(AMBER,2.1)
		f.ring(Vector3(.512,0,-.27),.021,0,.016,12)
		# Individual bolts, articulated vents and machined inlay on the eight petals.
		f.paint(INK,0,.53)
		f.ring(Vector3(.512,0,-.272),.053,.036,.016,12)
		f.paint(BRASS,0,.38)
		f.ring(Vector3(.512,0,-.284),.048,.041,.011,12)
		for sign_y in [-1.,1.]:
			f.paint(GUNMETAL,0,.38)
			f.ring(Vector3(.527,.091*sign_y,-.227),.017,0,.031,8)
			f.paint(GOLD,0,.53)
			f.ring(Vector3(.527,.091*sign_y,-.245),.012,.006,.016,6)
		for j in 3:
			f.paint(GUNMETAL,0,.44)
			f.plate(Vector3(.424+.019*j,-.058,-.226),Vector3(.011,.049,.028),.004)
		f.paint(CRIMSON,.55)
		f.prism([Vector2(.567,-.073),Vector2(.583,-.054),Vector2(.660,.027),Vector2(.57,-.025)],-.236,.017,.1)

func _mirrored_plate(f:Forge, side:int, outline:Array, depth:float, width:float, edge:float):
	if side<0:
		outline.reverse()
		for i in outline.size():
			outline[i]=Vector2(-outline[i].x,outline[i].y)
	f.prism(outline,depth,width,edge)

func _eclipse_mask(f:Forge):
	# A cobalt black ceremonial mask, split brass horns and a vertical ruby iris.
	var obsidian:=Color("121422")
	var garnet:=Color("690e20")
	var ruby:=Color("fe0719")
	var bronze:=Color("9f5936")
	f.paint(obsidian,0,.32)
	f.ring(Vector3(0,0,-.297),.390,.183,.154,24,.974)
	f.paint(garnet,.22,.52)
	f.ring(Vector3(0,0,-.360),.332,.206,.051,32)
	f.paint(ruby,1.75)
	f.ring(Vector3(0,0,-.389),.298,.271,.016,48)
	f.paint(obsidian,0,.28)
	f.ring(Vector3(0,0,-.387),.267,.186,.038,36)
	f.paint(BRASS,0,.63)
	f.ring(Vector3(0,0,-.409),.246,.232,.018,36)
	for i in 12:
		f.frame(Vector3.ZERO,Basis(Z,i*TAU/12.))
		f.paint(bronze,0,.61)
		f.ring(Vector3(0,0,-.384),.349,.302,.032,4,1,.46,.026)
		f.paint(obsidian,0,.32)
		f.ring(Vector3(0,0,-.400),.340,.307,.019,4,1,.35,.076)
		f.paint(AMBER,.74,.26)
		f.ring(Vector3(0,0,-.414),.332,.311,.011,1,1,.065,.22)
		f.paint(garnet,.4,.39)
		f.ring(Vector3(0,0,-.417),.230,.202,.018,3,1,.33,.12)
		f.paint(ruby,1.66)
		f.plate(Vector3(.219,0,-.426),Vector3(.028,.009,.013),.003)
	f.frame()
	f.paint(garnet,.28,.29)
	f.orb(Vector3(0,0,-.348),Vector3(.209,.209,.122),32)
	f.paint(ruby,1.48)
	f.orb(Vector3(0,0,-.380),Vector3(.175,.175,.119),32)
	f.paint(Color("ff6126"),2.06)
	f.orb(Vector3(0,0,-.451),Vector3(.127,.128,.065),28)
	f.paint(WHITEHOT,1.75)
	f.orb(Vector3(0,0,-.484),Vector3(.081,.111,.039),24)
	f.paint(obsidian,0,.26)
	f.prism([Vector2(0,-.142),Vector2(.046,-.03),Vector2(.046,.03),Vector2(0,.142),Vector2(-.046,.03),Vector2(-.046,-.03)],-.522,.026,.12)
	f.paint(ruby,1.21)
	f.plate(Vector3(0,0,-.539),Vector3(.011,.133,.008),.004)
	# The eyebrows follow the horns. Thin scarlet seams outline the leading edges.
	for side in [-1,1]:
		f.paint(bronze,.02,.64)
		_mirrored_plate(f,side,[Vector2(.065,.164),Vector2(.272,.123),Vector2(.471,.29),Vector2(.51,.57),Vector2(.384,.504),Vector2(.178,.330)],-.377,.118,.11)
		f.paint(obsidian,0,.32)
		_mirrored_plate(f,side,[Vector2(.102,.167),Vector2(.265,.145),Vector2(.449,.306),Vector2(.499,.584),Vector2(.368,.467),Vector2(.177,.321)],-.434,.066,.13)
		f.paint(GOLD,0,.56)
		_mirrored_plate(f,side,[Vector2(.16,.263),Vector2(.276,.231),Vector2(.401,.359),Vector2(.436,.504),Vector2(.239,.342)],-.465,.027,.13)
		f.paint(CRIMSON,.16,.41)
		_mirrored_plate(f,side,[Vector2(.158,.206),Vector2(.270,.195),Vector2(.382,.29),Vector2(.392,.338),Vector2(.283,.253)],-.471,.024,.09)
		f.paint(ruby,2.0)
		_mirrored_plate(f,side,[Vector2(.125,.165),Vector2(.272,.142),Vector2(.449,.301),Vector2(.267,.182)],-.471,.022,.04)
		f.paint(obsidian,.0,.44)
		_mirrored_plate(f,side,[Vector2(.291,-.295),Vector2(.39,-.128),Vector2(.509,.083),Vector2(.305,.015)],-.319,.138,.12)
		f.paint(BRASS,0,.67)
		_mirrored_plate(f,side,[Vector2(.321,-.191),Vector2(.465,.05),Vector2(.333,-.013)],-.394,.031,.16)
		f.paint(obsidian,0,.37)
		_mirrored_plate(f,side,[Vector2(.297,-.489),Vector2(.338,-.217),Vector2(.288,-.153),Vector2(.170,-.246)],-.318,.142,.13)
		f.paint(GOLD,0,.53)
		_mirrored_plate(f,side,[Vector2(.293,-.477),Vector2(.307,-.252),Vector2(.248,-.237)],-.397,.043,.16)
		f.paint(ruby,1.87)
		f.ring(Vector3(side*.299,-.197,-.408),.023,0,.036,8)
		f.paint(obsidian,0,.28)
		f.ring(Vector3(side*.286,.293,-.485),.035,0,.035,8)
		f.paint(GOLD,0,.62)
		f.ring(Vector3(side*.286,.293,-.509),.026,.012,.026,8)
	f.paint(GOLD,0,.62)
	f.prism([Vector2(0,.148),Vector2(.099,.312),Vector2(.091,.397),Vector2(0,.566),Vector2(-.091,.397),Vector2(-.099,.312)],-.408,.112,.16)
	f.paint(obsidian,0,.33)
	f.prism([Vector2(0,.174),Vector2(.074,.328),Vector2(0,.534),Vector2(-.074,.328)],-.461,.061,.14)
	f.paint(ruby,1.73)
	f.prism([Vector2(0,.262),Vector2(.031,.338),Vector2(0,.417),Vector2(-.031,.338)],-.492,.028,.14)
	f.paint(bronze,0,.60)
	f.prism([Vector2(0,-.588),Vector2(.163,-.31),Vector2(.109,-.28),Vector2(-.109,-.28),Vector2(-.163,-.31)],-.353,.132,.14)
	f.paint(obsidian,0,.33)
	f.prism([Vector2(0,-.561),Vector2(.133,-.306),Vector2(-.133,-.306)],-.421,.072,.12)
	for j in 4:
		f.paint(GOLD if j==0 else bronze,0,.48)
		f.plate(Vector3(0,-.341-.039*j,-.46),Vector3(.163-.036*j,.015,.016),.006)
