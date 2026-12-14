shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;
varying vec3 particle;
void vertex() {
    particle=INSTANCE_CUSTOM.xyz;
}
void fragment() {
    vec2 delta=UV*2.0-1.0;
    float falloff=max(0.0,1.0-dot(delta,delta));
    float t=particle.x;
    float fade=(1.0-t)*(1.0-t);
    if(particle.y>1.5) {
        bool mist=particle.y>2.5;
        ALBEDO=mix(vec3(.118,.001,.005),vec3(.49,.009,.012),particle.z);
        ALPHA=mist?.47*falloff*falloff*fade:smoothstep(.0,.44,falloff)*(1.-t*t);
    } else if(particle.y>0.5) {
        ALBEDO=mix(vec3(.104,.09,.076),vec3(.39,.335,.283),particle.z);
        ALPHA=.19*falloff*falloff*fade;
    } else {
        ALBEDO=mix(vec3(.145,.044,.032),vec3(3.2,1.71,.76),particle.z*fade);
        ALPHA=falloff*fade;
    }
}
