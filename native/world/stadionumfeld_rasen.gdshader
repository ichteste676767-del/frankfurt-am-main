shader_type spatial;
render_mode cull_disabled;
uniform sampler2D grass : source_color,filter_linear_mipmap_anisotropic,repeat_enable;
uniform sampler2D blades : hint_normal,filter_linear_mipmap_anisotropic,repeat_enable;
uniform float wet;
uniform float flood;
varying vec3 field;
void vertex(){
    field=CUSTOM0.xyz;
}
float box_line(vec2 p,vec2 size){
    vec2 d=abs(p)-size;
    return abs(length(max(d,vec2(0.)))+min(max(d.x,d.y),0.));
}
void fragment(){
    vec2 p=abs(UV);
    vec2 end=vec2(p.x,field.y-p.y);
    float edge=max(p.x-field.x,p.y-field.y);
    float distance_mark=min(abs(edge),p.y);
    distance_mark=min(distance_mark,abs(length(p)-9.15));
    distance_mark=min(distance_mark,max(length(p)-.14,0.));
    distance_mark=min(distance_mark,box_line(end,vec2(20.16,16.5)));
    distance_mark=min(distance_mark,box_line(end,vec2(9.16,5.5)));
    float penalty=length(end-vec2(0.,11.));
    if(end.y>16.5)distance_mark=min(distance_mark,abs(penalty-9.15));
    distance_mark=min(distance_mark,max(penalty-.134,0.));
    distance_mark=min(distance_mark,abs(length(p-field.xy)-1.));
    float aa=.425*max(fwidth(UV.x),fwidth(UV.y))+.00001;
    float chalk=(1.-smoothstep(.056-aa,.056+aa,distance_mark))*min(1.,.112/aa)*step(edge,.068);
    vec3 grain=texture(grass,UV/3.47).rgb;
    vec3 n=texture(blades,UV/3.47).rgb;
    vec3 patches=texture(grass,UV/31.54+vec2(.73,.41)).rgb;
    float mow=smoothstep(-.116,.116,sin(UV.y*.531+.151*n.r));
    vec3 turf=grain*vec3(.439,.953,.6)*(.62+.16*mow+.82*patches.g)*field.z;
    float wear=1.-smoothstep(.5,4.7,length(end*vec2(.62,1.))+.55*grain.g);
    turf=mix(turf,vec3(.123,.091,.034),.67*wear);
    ALBEDO=mix(turf,vec3(.738,.744,.669)*(.68+.74*grain.g),chalk)*(1.-wet*.17);
    EMISSION=ALBEDO*flood*.241;
    ROUGHNESS=.816-.215*wet;
    NORMAL=normalize(NORMAL+.153*(n-.5));
}
