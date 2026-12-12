shader_type sky;
render_mode disable_fog;
uniform vec3 solar_axis = vec3(0., 0.309086, -0.951034);
uniform float radius = 0.148;
float hash(vec2 v) {
    vec3 k = fract(vec3(v.xyx)*vec3(.1031,.1030,.0973));
    k += dot(k, k.yzx + 33.33);
    return fract((k.x+k.y)*k.z);
}
float noise(vec2 v) {
    vec2 i = floor(v);
    vec2 f = fract(v);
    f = f*f*(3.-2.*f);
    return mix(mix(hash(i), hash(i+vec2(1.,0.)), f.x), mix(hash(i+vec2(0.,1.)),hash(i+1.),f.x),f.y);
}
float fbm(vec2 p) {
    float f = .0, a=.5;
    for(int i=0;i<6;i++){
        f += noise(p)*a;
        p=mat2(vec2(1.78,1.02),vec2(-1.02,1.78))*p+vec2(18.42,2.15);
        a*=.51;
    }
    return f;
}
void sky(){
    vec3 d = normalize(EYEDIR);
    float l = length(d-solar_axis);
    float r = l/radius;
    float height = max(d.y,0.);
    vec3 horizon = vec3(.97,.45,.25);
    vec3 color = mix(horizon, vec3(.068,.19,.34), smoothstep(-.06,.44,height));
    color = mix(color,vec3(.016,.044,.11),smoothstep(.2,.83,height));
    color *= .68 + .32*pow(max(0.,dot(d,solar_axis)),3.);
    vec2 p = d.xz/(height+.085);
    float cloud = fbm(p*vec2(1.,3.)+5.6);
    float streaks = fbm(p*vec2(.63,4.) + .42*cloud);
    float c = smoothstep(.41,.72,.32*cloud+.68*streaks)*smoothstep(.023,.14,height);
    vec3 wisp = mix(vec3(.25,.265,.36),vec3(1.52,.83,.49),clamp(1.2-streaks+max(0.,1.-l)*.4,0.,1.));
    color = mix(color,wisp,c*.8);
    color += vec3(.93,.39,.12)*exp(-l*3.8);
    color += vec3(1.7,.78,.33)*exp(-abs(d.y)*16.)*.27;
    vec2 uv=vec2(d.x,d.y-solar_axis.y);
    vec2 a=uv/max(.0001,length(uv));
    float rays=noise(a*42.)*.35+noise(a*90.)*.16+noise(a*8.)*.6;
    float rim = abs(r-1.);
    float flare = max(0.,dot(a,normalize(vec2(.78,-.61))));
    color+=vec3(1.6,.64,.19)*exp(-rim*3.5)*(.4+1.4*rays);
    color+=vec3(1.4,.61,.22)*exp(-rim*1.4)*pow(rays,3.);
    vec3 moon = mix(vec3(.009,.018,.036),vec3(.055,.065,.085),(1.-smoothstep(-.2,.45,d.y)));
    moon+=vec3(.17,.065,.038)*pow(clamp(r,0.,1.),4.)*(.2+.8*flare);
    color=mix(moon,color,smoothstep(.984,1.005,r));
    color += vec3(8.,4.8,2.1)*exp(-rim*68.)*(.58+flare);
    color += vec3(3.,1.4,.39)*exp(-rim*14.)*(.23+pow(flare,8.));
    color += vec3(8.,4.,1.)*exp(-rim*10.)*pow(flare,70.);
    COLOR=max(color,vec3(.0));
}
