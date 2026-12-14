shader_type spatial;
render_mode cull_disabled, depth_draw_never, shadows_disabled;
varying vec3 seed;

float hash(vec2 p) {
    vec3 q=fract(vec3(p.xyx)*vec3(.1031,.103,.0973));
    q+=dot(q,q.yzx+33.33);
    return fract((q.x+q.y)*q.z);
}
float noise2(vec2 p){
    vec2 i=floor(p),u=fract(p);
    u=u*u*(3.-2.*u);
    return mix(mix(hash(i),hash(i+vec2(1.,0.)),u.x),
               mix(hash(i+vec2(0.,1.)),hash(i+vec2(1.)),u.x),u.y);
}
void vertex(){
    seed=INSTANCE_CUSTOM.xyz;
}
void fragment(){
    vec2 p=2.*UV-1.;
    vec2 q=p*4.8+seed.y*54.;
    float edge=.63+.42*(noise2(q)-.5)+.22*(noise2(q*3.1)-.5);
    float r=length(p);
    float crust=1.-smoothstep(edge-.025,edge+.012,r);
    vec2 splat=q*2.7;
    vec2 tile=floor(splat);
    float chance=hash(tile);
    vec2 centre=vec2(.25+.5*hash(tile+2.),.25+.5*hash(tile+6.));
    float speck=1.-smoothstep(.064,.12,length(fract(splat)-centre));
    float alpha=max(crust,speck*step(.74,chance)*(1.-smoothstep(.8,1.,r)));
    ALBEDO=mix(vec3(.045,.0009,.0017),vec3(.205,.002,.004),.2+.67*noise2(q*1.1));
    ROUGHNESS=.23+.37*seed.x+.16*r;
    SPECULAR=.27;
    ALPHA=alpha*(1.-smoothstep(.82,1.,seed.x))*.95;
}
