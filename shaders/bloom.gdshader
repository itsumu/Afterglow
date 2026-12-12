shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, fog_disabled;
void vertex() {
    vec3 size = vec3(length(MODEL_MATRIX[0].xyz),length(MODEL_MATRIX[1].xyz),1.);
    mat4 billboard = mat4(INV_VIEW_MATRIX[0],INV_VIEW_MATRIX[1],INV_VIEW_MATRIX[2],MODEL_MATRIX[3]);
    MODELVIEW_MATRIX = VIEW_MATRIX * billboard;
    VERTEX *= size;
}
void fragment() {
    vec2 p = UV*2.-1.;
    float r=length(p);
    float spike=exp(-abs(p.y)*55.-abs(p.x)*3.);
    ALBEDO=COLOR.rgb*5.;
    ALPHA=COLOR.a*(pow(max(0.,1.-r),4.)+.28*spike);
}
