shader_type spatial;
render_mode cull_disabled;
uniform sampler2D wear : repeat_enable, filter_linear_mipmap;
void vertex() {
	float weight = UV.x;
	float t = TIME * 3.6 + MODEL_MATRIX[3].x + MODEL_MATRIX[3].z;
	float wave = sin(UV.x * 10.0 - t + UV.y * 0.85);
	float ripple = sin(UV.x * 21.0 - t * 1.8 + UV.y * 1.6);
	VERTEX.z += weight * (0.43 * wave + 0.12 * ripple);
	VERTEX.y -= weight * (0.50 - 0.2 * wave);
	NORMAL = normalize(vec3(-weight * (cos(UV.x*10.0-t)*0.5 + 0.35*ripple), 0.0, 1.0));
}
void fragment() {
	float exposure = texture(wear,UV*vec2(2.5,1.0)).r;
	float stripe = step(0.87,UV.x) - step(0.9,UV.x) + step(0.93,UV.x) - step(0.96,UV.x);
	vec2 sun = (UV - vec2(0.28,0.5)) * vec2(3.25,1.0);
	stripe += (step(0.18,length(sun))-step(0.28,length(sun))) * step(0.038,abs(sun.y));
	ALBEDO = mix(vec3(0.93,0.10,0.012),vec3(0.93,0.78,0.54),stripe) * (0.62+exposure*0.74);
	ROUGHNESS = 0.94;
	EMISSION = ALBEDO * 0.23;
}
