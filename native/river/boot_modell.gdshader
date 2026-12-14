shader_type spatial;
render_mode cull_disabled,diffuse_burley,specular_schlick_ggx;
uniform sampler2D markings : source_color,repeat_disable,filter_linear_mipmap_anisotropic;
uniform vec3 conditions;
varying vec4 surface;
varying vec3 local;
varying vec3 worldN;
varying vec2 chart;
float hash(vec2 p){
    vec3 u=fract(vec3(p.xyx)*vec3(.1089,.0931,.0982));
    u+=dot(u,u.zxy+31.7);
    return fract((u.x+u.y)*u.z);
}
float noise2(vec2 p){
    vec2 i=floor(p),f=fract(p);
    f=f*f*(3.-2.*f);
    return mix(mix(hash(i),hash(i+vec2(1.,.0)),f.x),mix(hash(i+vec2(.0,1.)),hash(i+vec2(1.)),f.x),f.y);
}
void vertex(){
    surface=CUSTOM0;
    local=VERTEX;
    worldN=MODEL_NORMAL_MATRIX*NORMAL;
    chart=UV;
}
void fragment(){
    vec3 n=normalize(FRONT_FACING?worldN:-worldN);
    vec3 c=pow(COLOR.rgb,vec3(2.2));
    float wet=conditions.x*(.46+.54*max(n.y,.0));
    float day=conditions.y;
    float dusk=1.-smoothstep(.06,.68,day);
    float r=surface.x;
    float m=surface.y;
    int type=int(surface.w+.5);
    float glow=surface.z;
    vec3 light=vec3(.0);
    if(type==1||type==2){
        // Sawn teak, longitudinal fibre, white caulking between the deck strips.
        vec2 st=(type==1?local.xz:local.xy)/vec2(.100,1.);
        float board=floor(st.x);
        float fibre=st.x+noise2(st*vec2(.73,.92))*.094;
        float g=noise2(vec2(fibre*22.,st.y*3.1))*.41+noise2(vec2(fibre*8.,st.y*.88))*.33;
        c*=.48+g+.27*hash(vec2(board,.67));
        float aa=fwidth(st.x)*.5+.003;
        float d=.5-abs(fract(st.x)-.5);
        float seam=(1.-smoothstep(.014-aa,.014+aa,d))*(1.-smoothstep(.05,.4,aa));
        c=mix(c,vec3(.79,.65,.43),seam*.82);
        r+=.083*(g-.23)+.045*seam;
    }else if(type==3){
        float fibre=noise2(local.xy*298.+local.z*56.);
        c*=.85+.22*fibre;
        r+=.054*fibre;
    }else if(type==4){
        vec4 coat=texture(markings,chart);
        if(coat.a<.42)discard;
        c=coat.rgb;
        light+=c*.18;
    }else if(type==5){
        c=texture(markings,chart).rgb;
        vec2 radial=(chart-vec2(.5,.8755))*vec2(4.,-4.0486);
        float a=-2.24+4.48*clamp(conditions.z*.0385,.0,1.);
        vec2 needle=vec2(sin(a),cos(a));
        float dx=abs(dot(vec2(needle.y,-needle.x),radial));
        float py=dot(needle,radial);
        float line=step(.0,py)*step(py,.35)*(1.-smoothstep(.009,.021,dx));
        c=mix(c,vec3(.93,.048,.009),line);
    }else if(type==6){
        float wash=exp(-abs(local.y-.025)*6.);
        c*=1.-.26*wash;
        r+=.057*wash;
    }
    if(m>.42||type==6){
        vec3 ray=reflect(-(INV_VIEW_MATRIX*vec4(VIEW,.0)).xyz,n);
        vec3 bank=mix(vec3(.015,.028,.034),vec3(.36,.43,.50),smoothstep(.012,.13,ray.y));
        bank+=vec3(.19,.132,.093)*(1.-smoothstep(.0,.028,abs(ray.y-.106)));
        light+=bank*(.21+.79*day)*(type==6?.11:.43)*m;
    }
    float shade=1.-smoothstep(.734,.93,abs(local.x));
    float cockpit=shade*step(-1.61,local.z)*step(local.z,.83);
    float low=1.-smoothstep(.17,.78,local.y);
    float ao=1.-.56*cockpit*low;
    light+=vec3(.098,.046,.017)*dusk*cockpit*low*c;
    NORMAL=FRONT_FACING?NORMAL:-NORMAL;
    ALBEDO=c*(1.-.134*wet);
    ROUGHNESS=clamp(r-.094*wet,.079,.97);
    METALLIC=m;
    AO=ao;
    AO_LIGHT_AFFECT=.19;
    CLEARCOAT=type==1||type==2||type==6?.83:.13;
    CLEARCOAT_ROUGHNESS=.15;
    EMISSION=light+c*glow*(.17+.83*dusk);
}
