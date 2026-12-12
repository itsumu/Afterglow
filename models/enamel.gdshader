shader_type spatial;
render_mode specular_schlick_ggx;
uniform bool near_field = false;
instance uniform float energized = 0.0;
instance uniform float impact = 0.0;
instance uniform float erosion = 0.0;
varying vec3 coord;
varying vec3 local_normal;

void vertex(){
	coord = VERTEX;
	local_normal = NORMAL;
	POSITION=PROJECTION_MATRIX*MODELVIEW_MATRIX*vec4(VERTEX,1.);
	// Keep first-person geometry in the foreground without flattening self-occlusion.
	if(near_field) POSITION.z = mix(POSITION.z,POSITION.w,.31);
}
float grain(vec3 q) {
	vec3 p = fract(q * vec3(0.1031,0.11369,0.13787));
	p += dot(p, p.zyx + 19.19);
	return fract((p.x + p.y) * p.z);
}
void fragment(){
	vec3 color=COLOR.rgb;
	// Convert the specified sRGB pigments to scene linear.
	if (!OUTPUT_IS_SRGB) color = mix(pow((color+0.055)/1.055,vec3(2.4)),color/12.92,lessThan(color,vec3(0.04045)));
	float metal=UV.y;
	float wear=0.0;
	if(near_field) {
		// Brushed metal, stippled paint and polishing on chamfer faces.
		vec3 n=abs(local_normal);
		float bevel=1.0-smoothstep(.79,1.0,max(n.x,max(n.y,n.z)));
		float metalgrain=grain(floor(coord*vec3(1800.,1800.,130.)));
		float grit=grain(floor(coord*1300.0));
		wear=0.05*(grit-.5)+0.072*metal*(metalgrain-.5);
		color*=1.0+wear;
		color+=vec3(.024)*bevel*(.3+.7*metalgrain);
	}
	ALBEDO=color*(1.0-.38*erosion);
	METALLIC=metal;
	ROUGHNESS=clamp(.51-.31*metal+wear*.48,.17,.68);
	float fresnel=pow(1.0-max(0.0,dot(NORMAL,VIEW)),3.0);
	float light = UV.x;
	vec3 shine = color*light*(1.0+energized*2.0);
	shine += vec3(1.,.75,.38)*max(light,0.0)*energized*(near_field?0.0:.36);
	vec3 rim = near_field ? vec3(.18,.28,.31) : vec3(.61,.21,.07);
	EMISSION = shine + rim*fresnel*(.23+metal*.69) + vec3(1.7,1.0,.58)*impact + color*(near_field?.17:.045);
	if(near_field){
		EMISSION+=vec3(.1,.8,1.0)*energized*(.03+.27*smoothstep(.0,.1,coord.y))*max(.0,-local_normal.x);
	}
}
