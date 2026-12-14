shader_type spatial;
render_mode unshaded, cull_back, depth_draw_opaque;
uniform sampler2D druck : source_color, repeat_disable, filter_linear_mipmap_anisotropic;
uniform sampler2D stone : source_color, repeat_enable, filter_linear_mipmap;
uniform sampler2D grain : source_color, repeat_enable, filter_linear_mipmap;
uniform sampler2D scratches : repeat_enable, filter_linear_mipmap;
uniform vec4 indicator = vec4(0.,0.,0.,0.);
uniform vec3 passenger = vec3(9.);
uniform float daylight = 1.;
uniform bool outdoor = false;
varying vec3 local_p;
varying vec3 local_n;
varying vec3 local_eye;
varying flat vec4 finish;
void vertex() {
    local_p=VERTEX;
    local_n=NORMAL;
    local_eye=(CAMERA_POSITION_WORLD-MODEL_MATRIX[3].xyz)*mat3(MODEL_MATRIX);
    finish=CUSTOM0;
}
float bar(vec2 p,vec2 size,float width){
    vec2 delta=abs(p)-size;
    return 1.-smoothstep(-width,width,length(max(delta,vec2(.0)))+min(max(delta.x,delta.y),.0)-.039);
}
float segments(vec2 p, int index, float width) {
    // Decimal digits and E. Coordinates run top-to-bottom on the panel.
    int digits[11]=int[11](63,6,91,79,102,109,125,7,127,111,121);
    int flags=digits[clamp(index,0,10)];
    float coverage=.0;
    for(int k=0;k<7;k++){
        if((flags & (1<<k))==0)continue;
        if(k==0||k==3||k==6){
            float y=k==0?-.41:(k==3?.41:.0);
            coverage=max(coverage,bar(p-vec2(.0,y),vec2(.143,.009),width));
        }else{
            float y=k==1||k==5?-.204:.204;
            float x=k==1||k==2?.188:-.188;
            coverage=max(coverage,bar(p-vec2(x,y),vec2(.006,.124),width));
        }
    }
    return coverage;
}
vec3 display_value(vec2 texcoord){
    vec2 p=(texcoord-.5)*vec2(1.43,1.);
    int number=int(floor(.5+indicator.x));
    float edge=max(.014,min(.11,length(fwidth(p))*.37));
    float coverage=segments(p-vec2(number>9?.125:-.14,.0),number==0?10:number%10,edge);
    if(number>9)coverage=max(coverage,segments(p+vec2(.418,.0),number/10,edge));
    if(abs(indicator.y)>.001){
        p.x-=.535;
        p.y*=sign(indicator.y);
        float arrow=1.-smoothstep(.01,.042+edge,abs(abs(p.x)*1.31-p.y-.103));
        coverage=max(coverage,arrow*(1.-smoothstep(.092,.119,abs(p.x))));
    }
    return mix(vec3(.006,.012,.014),vec3(2.07,1.12,.345),coverage);
}
void fragment() {
    vec3 n=normalize(local_n);
    vec3 p=local_p;
    vec3 v=normalize(local_eye-p);
    float nDot=clamp(dot(n,v),.0,1.);
    vec3 r=reflect(-v,n);
    int kind=int(floor(finish.w+.5));
    vec3 base=pow(max(COLOR.rgb,vec3(.001)),vec3(2.2));
    vec3 a=abs(n);
    vec2 st=a.y>.65?p.xz:(a.x>.65?p.zy:p.xy);
    float rough=finish.x;
    float metal=finish.y;
    float glow=finish.z;
    if(kind==1){
        vec3 brush=texture(scratches,st*vec2(1.54,.148)).rgb;
        base*=.884+brush.g*.221;
        rough+=.115*(brush.r-.5);
    }
    if(kind==2){
        vec3 wood=texture(grain,st.yx*vec2(.518,1.84)).rgb;
        base*=.46+wood*vec3(2.05,3.54,4.19);
        rough+=wood.r*.26;
    }
    if(kind==3){
        vec3 veins=texture(stone,st*.565).rgb;
        base*=.72+veins*.81;
        rough+=.08*veins.g;
    }
    if(kind==4){
        base=texture(druck,UV).rgb;
    }
    float up=smoothstep(.0,.63,p.y);
    float trim=1.-smoothstep(.0,.21,min(1.291-abs(p.x),p.z+2.52));
    float edge=1.-smoothstep(.02,.24,2.31-p.y);
    float reach=smoothstep(.1,2.28,p.y);
    vec3 sky=vec3(.39,.46,.54)*daylight;
    float face=outdoor?.67+.41*daylight:.97;
    vec3 light=mix(vec3(.77,.55,.363),vec3(1.12,.871,.62),reach);
    light+=vec3(.59,.515,.398)*max(.0,n.y);
    light+=sky*max(.0,n.z)*.46;
    float gap=min(abs(p.z+.56),abs(p.z+2.08));
    float fixture=exp(-6.5*gap*gap)*smoothstep(.57,2.04,p.y);
    light+=vec3(.327,.166,.024)*fixture;
    float ao=(1.-.31*trim)*(1.-.21*edge);
    if(a.y<.5)ao*=.47+.53*smoothstep(.0,.148,p.y);
    if(a.y>.48&&p.y<.016){
        vec2 dis=p.xz-passenger.xz;
        ao*=1.-.55*exp(-dot(dis,dis)*8.34);
        ao*=.52+.48*smoothstep(.01,.331,1.28-abs(p.x));
    }
    float edgeLight=pow(1.-nDot,4.);
    vec3 reflected=vec3(.094,.082,.068)+.056*r.y;
    float panel=exp(-pow(abs(r.x),2.)*4.11);
    reflected+=vec3(.318,.18,.09)*panel*(1.-smoothstep(.43,.88,abs(r.y)));
    float strip=exp(-abs(r.y-.279)*mix(159.,11.,rough));
    float bottom=exp(-abs(r.y+.22)*mix(93.,9.,rough));
    reflected+=vec3(1.48,1.09,.73)*(.64*strip+.26*bottom);
    float ceiling=pow(max(.0,r.y),4.);
    reflected+=vec3(1.91,1.41,.907)*ceiling;
    reflected+=sky*(.16+.42*(r.z*.5+.5));
    vec3 shiny=mix(vec3(.048),base,metal);
    vec3 c=base*light*(1.-.409*metal)*face+reflected*(shiny+edgeLight*.246)*(1.-rough*.43);
    c*=ao;
    if(kind==6)c=display_value(UV);
    else if(kind==5)c=base*(.28+indicator.z*3.1);
    else if(kind>6)c=abs(float(kind-7)-indicator.w)<.45?vec3(2.82,1.961,.826):vec3(.276,.164,.081);
    else c+=base*glow;
    ALBEDO=max(vec3(.0),c);
}
