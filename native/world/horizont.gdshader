shader_type spatial;
render_mode unshaded,cull_disabled;
uniform sampler2D map : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform float daylight=1.;
varying vec3 world_p;
varying vec3 n;
varying flat vec4 style;
void vertex(){
    world_p=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
    n=MODEL_NORMAL_MATRIX*NORMAL;
    style=CUSTOM0;
}
float key(vec2 p){
    vec3 n3=fract(p.xyx*vec3(.1131,.1462,.1225));
    n3+=dot(n3,n3.yzx+33.33);
    return fract((n3.x+n3.y)*n3.z);
}
void fragment(){
    vec3 c=pow(COLOR.rgb,vec3(2.2));
    float day=daylight;
    float night=1.-smoothstep(.023,.66,day);
    if(style.w<.5){
        vec2 st=(world_p.xz-vec2(-5531.,-4168.))/vec2(11455.,8392.);
        vec3 field=texture(map,st).rgb;
        float border=min(min(st.x,1.-st.x),min(st.y,1.-st.y));
        float outside=1.-smoothstep(.0,.109,border);
        float terrain=clamp(.827+.206*n.y+.31*n.z,.43,1.);
        float green=clamp((field.g-field.r)*7.,0.,1.);
        float habitation=smoothstep(.067,.27,field.r)*(1.-green)*(1.-outside);
        vec3 rural=vec3(.054,.075,.058)*terrain;
        c=mix(field*.465,rural,outside)*(.068+.94*day);
        vec2 cell=floor(world_p.xz/12.);
        float window=key(cell);
        float cluster=smoothstep(.49,.97,key(floor(cell/6.)));
        c+=vec3(.64,.36,.15)*night*habitation*(.012+cluster*step(.74,window));
    }else if(style.w<1.5){
        float h=world_p.y;
        vec2 row=vec2(dot(world_p.xz,n.zx*vec2(1.,-1.))*.413,h*.312);
        float face=1.-smoothstep(.1,.8,abs(n.y));
        c*=mix(.051,.682,day)*(.54+.32*abs(n.y)+.253*n.z);
        vec2 ledge=abs(fract(row)-.5);
        float windows=step(.73,key(floor(row)))*(1.-smoothstep(.22,.411,max(ledge.x,ledge.y)));
        c+=vec3(.38,.237,.129)*night*windows*face;
    }else{
        float d=distance(UV,vec2(.5));
        if(d>.5||night<.015)discard;
        c*=night*style.z*(2.34*exp(-27.*d*d)+.41*exp(-11.*d*d));
    }
    ALBEDO=c;
}
