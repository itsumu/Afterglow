shader_type spatial;
render_mode unshaded, cull_disabled, blend_mix, depth_draw_never;
uniform sampler2D wear : repeat_enable, filter_linear_mipmap;
varying vec3 seeds;
void vertex() {
	seeds = INSTANCE_CUSTOM.rgb;
}
void fragment() {
	vec2 flow = UV * vec2(0.44,0.27) + seeds.xy;
	float speed = 0.009 + seeds.z*0.013;
	float wind = texture(wear, flow + vec2(-TIME*speed, 0.0)).r;
	float whorl = texture(wear, flow*2.8 + vec2(-TIME*speed*1.75, 0.0)).r;
	float falloff = 1.0 - smoothstep(0.03,0.51,length(UV-0.5));
	ALBEDO = mix(vec3(0.58,0.39,0.27), vec3(0.94,0.66,0.45),whorl);
	ALPHA = 0.37 * smoothstep(0.35,0.69,wind*0.68+whorl*0.32) * falloff;
}
