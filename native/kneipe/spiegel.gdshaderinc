// Box projection keeps a grazing reflection fixed to the relevant wall
// as the player moves. The build-time probe is in room, not city, axes.
uniform sampler2D reflections : filter_linear_mipmap,repeat_enable;
varying vec3 room_point;
varying vec3 room_eye;
varying vec3 room_normal;
uniform float daylight=.0;
uniform float rain=.0;
uniform float spin=.0;

void vertex(){
    if(abs(CUSTOM0.w-13.)<.1){
        vec3 shaft=vec3(-2.46,3.019,-4.89);
        float c=cos(spin),s=sin(spin);
        mat2 turn=mat2(vec2(c,s),vec2(-s,c));
        VERTEX.xz=turn*(VERTEX.xz-shaft.xz)+shaft.xz;
        NORMAL.xz=turn*NORMAL.xz;
    }
    room_point=VERTEX;
    room_normal=NORMAL;
    room_eye=transpose(mat3(MODEL_MATRIX))*(CAMERA_POSITION_WORLD-MODEL_MATRIX[3].xyz);
    coating=CUSTOM0;
    light_chart=CUSTOM1;
}

vec3 gleis_gloss(vec3 p,vec3 n,float rough) {
    vec3 r=reflect(normalize(p-room_eye),n);
    vec3 far_corner=mix(vec3(-5.36,.038,-11.44),vec3(5.36,3.722,.007),step(vec3(.0),r));
    vec3 lengths=(far_corner-p)/(sign(r+.000003)*max(abs(r),vec3(.00001)));
    float dist=clamp(min(lengths.x,min(lengths.y,lengths.z)),.0,28.);
    vec3 d=normalize(p+r*dist-vec3(.0,1.677,-5.58));
    vec2 uv=vec2(.5+atan(d.x,d.z)*.15915494,.5-asin(clamp(d.y,-1.,1.))*.31830989);
    float blur=clamp(.61+rough*10.4,.51,6.7);
    vec3 energy=textureLod(reflections,uv,blur).rgb;
    float window=smoothstep(.5,.91,d.z);
    return energy*energy*2.85714*mix(1.,.112+daylight*.965,window);
}
