extends Node3D

var env: Environment
var sun: DirectionalLight3D
var dust: GPUParticles3D

func build():
	var world = WorldEnvironment.new()
	add_child(world)
	env = Environment.new()
	world.environment = env
	env.background_mode = Environment.BG_SKY
	env.sky = Sky.new()
	env.sky.radiance_size = Sky.RADIANCE_SIZE_256
	var skymat = ShaderMaterial.new()
	skymat.shader = preload("res://shaders/corona.gdshader")
	env.sky.sky_material = skymat
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("93c7ff")
	env.ambient_light_energy = .79 if OS.has_feature("web") else .61
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = .88
	env.tonemap_white = 6.0
	env.glow_enabled = true
	env.glow_intensity = .275
	env.glow_strength = .88
	env.glow_bloom = .0
	env.glow_hdr_threshold = 1.65
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_ADDITIVE
	env.fog_enabled = true
	env.fog_light_color = Color("f6be95")
	env.fog_density = .0052
	env.fog_light_energy = .72
	env.fog_sun_scatter = .2
	env.fog_sky_affect = 0.
	env.ssao_enabled = not OS.has_feature("web")
	env.ssao_radius = 1.65
	env.ssao_intensity = 2.5
	env.ssao_power = 1.6
	env.ssao_detail = .8
	env.adjustment_enabled = true
	env.adjustment_saturation = 1.09
	env.adjustment_contrast = 1.08
	sun = DirectionalLight3D.new()
	add_child(sun)
	sun.light_color = Color("ffbc78")
	sun.light_energy = 1.95 if OS.has_feature("web") else 2.35
	sun.light_angular_distance = .6
	sun.shadow_enabled = true
	sun.shadow_bias = .035
	sun.shadow_normal_bias = 1.2
	sun.directional_shadow_max_distance = 95
	sun.look_at(Vector3(-.36,-.58,1.0))
	# Small luminous particles carried by the canyon wind.
	dust = GPUParticles3D.new()
	add_child(dust)
	dust.amount = 220 if OS.has_feature("web") else 540
	dust.lifetime = 7.
	dust.preprocess = 6.
	dust.visibility_aabb = AABB(Vector3(-30,-1,-30),Vector3(60,20,60))
	var pm = ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = Vector3(24,5,22)
	pm.direction = Vector3(.95,.04,.12)
	pm.gravity = Vector3(.05,.03,0)
	pm.initial_velocity_min = .25
	pm.initial_velocity_max = 1.85
	pm.scale_min = .2
	pm.scale_max = 1.25
	dust.position = Vector3(-5,4,0)
	dust.process_material = pm
	var quad = QuadMesh.new()
	quad.size = Vector2(.015,.013)
	var mat = StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	mat.albedo_color = Color(2.,1.55,.8)
	quad.material = mat
	dust.draw_pass_1 = quad
	dust.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

func quality(level:int):
	get_viewport().msaa_3d = Viewport.MSAA_2X if level == 2 else Viewport.MSAA_DISABLED
	get_viewport().scaling_3d_scale = [.75, .9, 1.][level]
	env.ssao_enabled = level > 0 and not OS.has_feature("web")
	dust.emitting = level > 0
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS if level else DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
