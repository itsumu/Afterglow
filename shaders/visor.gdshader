shader_type canvas_item;
uniform float strain=0.;
uniform float damage=0.;
uniform float speed=0.;
uniform float pulse=0.;
uniform float recovery=0.;
uniform float shade=0.;
uniform float menu=0.;
uniform float charge=0.;
float hash(vec2 v) {
    return fract(52.982*fract(dot(v,vec2(.06711056,.00583715))));
}
void fragment() {
    vec2 uv = UV-.5;
    float r=length(uv);
    float edge = smoothstep(.23,.74,r);
    float grain = hash(floor(FRAGCOORD.xy)+mod(floor(TIME*36.),114.));
    float az = atan(uv.y,uv.x);
    float rays=hash(vec2(floor(az*185.),floor(TIME*21.)));
    float dash=speed*edge*(.34+pow(rays,15.)*.83);
    vec4 c=vec4(.012,.046,.072,.025+edge*.52);
    c=mix(c,vec4(.0,.38,.48,.5),pulse*(.17+edge*.73));
    c=mix(c,vec4(.22,.85,1.,.58),dash);
    c=mix(c,vec4(.18,1.,.73,.52),edge*recovery*.65);
    c=mix(c,vec4(.0,.7,.9,.4),edge*charge*.44);
    c=mix(c,vec4(.94,.055,.012,.75),clamp((strain*(.45+.15*sin(TIME*6.))+damage)*edge+damage*.14,0.,1.));
    c=mix(c,vec4(.013,.041,.067,.95),menu*(1.-smoothstep(-.40,.139,uv.x+.05*uv.y))*.97);
    c=mix(c,vec4(.012,.041,.067,.87),shade);
    c.a+=.033*(grain-.5);
    COLOR=c;
}
