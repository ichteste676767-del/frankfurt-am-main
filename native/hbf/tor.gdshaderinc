// All three bays share four draws. One position in metres drives both
// the two layers of fittings and the glass, in lockstep with the bodies.
uniform vec3 travel = vec3(0.);
uniform vec2 climate = vec2(1.,0.); // daylight, rain
uniform sampler2D patina : filter_linear_mipmap,repeat_enable;
uniform sampler2D print_mask : source_color,filter_linear_mipmap_anisotropic,repeat_disable;
varying vec3 stock;
varying vec3 world_p;
varying flat vec3 world_n;
varying flat vec4 finish;
varying flat float slide;
varying float bay_z;

void vertex() {
    float z=round(VERTEX.z/9.07);
    bay_z=VERTEX.z-z*9.07;
    stock=VERTEX;
    slide=travel[int(z)+1];
    finish=CUSTOM0;
    VERTEX.z+=CUSTOM0.w*slide;
    world_p=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
    world_n=normalize(MODEL_NORMAL_MATRIX*NORMAL);
}
