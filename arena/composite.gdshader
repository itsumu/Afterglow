shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

// A single batched mesh can contain all ten surface finishes.
// Linear, tileable erosion field with mipmaps supplied by the station.
uniform sampler2D wear : repeat_enable, filter_linear_mipmap_anisotropic;
varying vec3 position;
varying vec3 surface_normal;

void vertex() {
	position = VERTEX;
	surface_normal = NORMAL;
}

float grit(vec2 uv) {
	return texture(wear, uv).r;
}

float box_dist(vec2 p, vec2 centre, vec2 extents) {
	return length(max(abs(p - centre) - extents, vec2(0.0)));
}

float hardware_shadow(vec2 p) {
	p = abs(p);
	float d = min(
		box_dist(p, vec2(8.0, 6.6), vec2(1.57, 1.37)),
		box_dist(p, vec2(4.3, 10.6), vec2(1.68, 0.78))
	);
	d = min(d, min(box_dist(p, vec2(13.5, 0), vec2(1.13, 2.08)),
		box_dist(p, vec2(6.0, 0), vec2(0.88, 1.58))));
	d = min(d, min(19.0 - p.x, 16.0 - p.y));
	return 1.0 - 0.50 * exp(-7.0 * d) - 0.26 * exp(-1.3 * d);
}

void fragment() {
	vec3 p = position;
	vec3 axis = abs(surface_normal);
	vec2 uv = axis.y > max(axis.x, axis.z) ? p.xz : (axis.x > axis.z ? p.zy : p.xy);
	vec3 paint = pow(COLOR.rgb, vec3(OUTPUT_IS_SRGB ? 1.42 : 2.2));
	int id = int(COLOR.a * 10.0 + 0.5);
	float grain = grit(uv * 0.94);
	float cloud = grit(uv * 0.117);
	float dirt = grit(uv * vec2(1.1, 0.019) + cloud * 0.013);
	float age = 0.5 * cloud + 0.25 * grain + 0.25 * dirt;
	ALBEDO = paint;
	ROUGHNESS = 0.67;
	METALLIC = 0.05;
	if (id == 0) {
		// Large prefabricated cement panels. Separate aggregate and rain tracks.
		vec2 seam = abs(fract((uv + 0.2) / vec2(2.4,1.2)) - 0.5);
		float casting = max(seam.x, seam.y);
		float joint = smoothstep(0.49, 0.50, casting);
		ALBEDO *= (0.47 + age + (grain - 0.5) * 0.4) * (1.0 - 0.22 * joint);
		ROUGHNESS = 0.84;
	} else if (id == 1) {
		// Vitreous protective paint. Flecks of bare alloy emerge under abrasion.
		float chips = 1.0 - smoothstep(0.27, 0.36, 0.3 * dirt + 0.7 * grain);
		ALBEDO = mix(paint * (0.66 + age * 0.7), vec3(0.104,0.125,0.137), chips);
		ROUGHNESS = 0.42 + (dirt - 0.50) * 0.5;
		METALLIC = 0.21 + chips * 0.45;
	} else if (id == 2) {
		ALBEDO *= 0.48 + age;
		ROUGHNESS = 0.24 + grain * 0.40;
		METALLIC = 0.70;
	} else if (id == 3) {
		// Photovoltaic glass.
		vec2 grid = abs(fract(uv * vec2(1.3,3.5)) - 0.5);
		ALBEDO += vec3(0.082) * smoothstep(0.46, 0.5, max(grid.x, grid.y));
		ROUGHNESS = 0.15;
		METALLIC = 0.5;
	} else if (id == 4 || id == 5) {
		EMISSION = paint * (id == 4 ? 2.55 : 4.15);
		ALBEDO *= 0.2;
	} else if (id == 6) {
		// Sandstone beds, wind cuts and vertical iron deposits.
		vec2 stone = vec2(p.x + p.z * 0.72, p.y + cloud * 0.8 + p.x * 0.025);
		float strata = grit(stone * vec2(0.003, 0.068));
		float split = grit(stone * vec2(0.075, 0.004));
		float depth = smoothstep(-38.0, 11.0, p.y);
		float iron = smoothstep(0.41, 0.49, strata + (split-0.5)*0.12);
		ALBEDO *= (0.13 + 0.45 * split + 0.26 * cloud + 0.56 * strata) * mix(0.38, 1.0, depth);
		ALBEDO *= mix(vec3(0.73,0.56,0.52), vec3(1.21,1.12,1.01), iron);
		ALBEDO = mix(ALBEDO, ALBEDO * vec3(1.42, 1.32, 1.18), smoothstep(0.44,0.94,surface_normal.y));
		EMISSION = vec3(0.43,0.25,0.14) * (1.0-smoothstep(-24.0,-5.0,p.y));
		ROUGHNESS = 0.92;
		METALLIC = 0.0;
	} else if (id == 7 || id == 8) {
		// Service deck. Resolve joints in metres so they survive camera movement.
		vec2 size = vec2(2.0, 2.75);
		vec2 cell = p.xz / size;
		vec2 edge = abs(fract(cell)-0.5);
		vec2 rim = (0.5 - edge) * size;
		float sdf = min(min(rim.x, rim.y), (rim.x + rim.y - 0.072) * 0.707);
		float aa = clamp(fwidth(sdf)*0.7, 0.0002, 0.036);
		float seam = smoothstep(0.006 - aa, 0.009 + aa, sdf);
		float bevel = 1.0 - smoothstep(0.011-aa, 0.016+aa, sdf);
		float oxide = grit(uv * 0.06 + grain * 0.01);
		float dust = smoothstep(0.48, 0.76, 0.68 * oxide + 0.32 * dirt);
		float tile = grit((floor(cell) + 2.5) * 0.031);
		vec3 base = vec3(0.145, 0.181, 0.215) * (0.67 + 0.63 * tile);
		if (id == 8) {
			float faded = smoothstep(0.21,0.46,0.55*grain + 0.45*dirt);
			paint = mix(base, paint, faded);
		} else {
			paint = base;
		}
		float socket = 1.0 - smoothstep(0.018-aa,0.022+aa,length(rim-vec2(0.094)));
		vec3 metal = paint * (0.76 + age * 0.48 + (grain - 0.5) * 0.37) + bevel * 0.048;
		metal = mix(metal, vec3(0.33,0.225,0.134), dust * 0.26);
		ALBEDO = mix(vec3(0.024,0.032,0.038), metal, seam * (1.0 - socket * 0.73));
		ALBEDO *= hardware_shadow(uv);
		ROUGHNESS = clamp(0.57 + (cloud - 0.5)*0.38 + (grain - 0.5)*0.29 + dust * 0.23 + socket,0.35,0.90);
		METALLIC = mix(0.24,0.04,dust);
		SPECULAR = 0.38;
		// Embossed seams and aggregate only contribute at near to medium distance.
		vec2 ngrad = vec2(grit(uv*0.94+vec2(0.002,0))-grain,grit(uv*0.94+vec2(0,0.002))-grain);
		vec2 offset = ngrad * 0.48 + sign(fract(cell)-0.5) * (1.0-smoothstep(vec2(0.0),vec2(0.018),rim))*0.22;
		NORMAL = normalize(NORMAL + mat3(VIEW_MATRIX) * vec3(offset.x,0.0,offset.y) * (1.0-smoothstep(0.01,0.036,aa)));
	} else {
		ALBEDO *= 0.56 + age * 0.42;
		EMISSION = vec3(0.43,0.27,0.16);
		ROUGHNESS = 0.98;
	}
}
