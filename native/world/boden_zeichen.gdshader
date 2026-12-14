shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

uniform sampler2D grain_map : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D stain_map : filter_linear_mipmap, repeat_enable;
uniform float wetness : hint_range(0.0,1.0);
varying vec2 world;
varying vec4 style;

void vertex() {
    world=(MODEL_MATRIX*vec4(VERTEX,1.0)).xz;
    style=INSTANCE_CUSTOM;
}

float turn(vec2 p) {
    float shaft=max(abs(p.x-0.06)-0.113,abs(p.y-0.24)-0.26);
    float tip=max(abs(p.x-0.06)-0.57*(1.03-p.y),abs(p.y-0.745)-0.285);
    return min(shaft,tip);
}
float arrow(vec2 p, float code) {
    float shaft=max(abs(p.y)-0.118,abs(p.x+0.86)-0.963);
    if(mod(code,2.0)>0.5) {
        shaft=min(shaft,max(abs(p.y)-0.118,abs(p.x-0.48)-0.59));
        float tip=max(abs(p.y)-0.355*(1.95-p.x),abs(p.x-1.42)-0.53);
        shaft=min(shaft,tip);
    }
    if(mod(floor(code*0.5),2.0)>0.5) shaft=min(shaft,turn(vec2(p.x,-p.y)));
    if(code>3.5) shaft=min(shaft,turn(p));
    return shaft;
}
void fragment() {
    vec2 q=(UV-0.5)*style.zw;
    vec3 n=texture(grain_map,world/3.46).rgb;
    float dirt=texture(stain_map,world/3.82).b;
    float wear=texture(stain_map,world.yx/1.26).b;
    float field=style.y>0.5?arrow(q,style.y):max(abs(q.x)-style.z*0.5,abs(q.y)-style.w*0.5);
    float damage=dirt*0.43+wear*0.48+abs(n.r-0.49)*0.69;
    if(style.y<-.5){
        // Abgefahrene, ausgebrochene Randstriche der Parkbuchten.
        float margin=1.-smoothstep(.0,.034,-field);
        damage=damage*(1.28+margin*.74)+.077+style.x*.092;
    }
    if(field> -0.009*damage || damage>0.55) discard;
    vec3 paint=vec3(0.63,0.61,0.56)*(0.78+0.25*style.x);
    if(style.y<-.5)paint*=.71;
    ALBEDO=paint*(1.0-0.27*wetness)*(1.0-0.83*damage);
    vec2 tilt=(n.rg-0.5)*vec2(1.72,-1.72)*(1.0-0.55*wetness);
    NORMAL=normalize((VIEW_MATRIX*vec4(tilt.x,1.0,tilt.y,0.0)).xyz);
    ROUGHNESS=clamp(0.52+damage*0.36-0.29*wetness,0.22,0.87);
    SPECULAR=0.42;
}
