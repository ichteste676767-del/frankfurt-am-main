shader_type spatial;
render_mode diffuse_burley,specular_schlick_ggx;
uniform sampler2D innen : source_color,filter_linear_mipmap,repeat_disable;
uniform sampler2D granit : source_color,filter_linear_mipmap_anisotropic,repeat_enable;
uniform sampler2D holz : source_color,filter_linear_mipmap_anisotropic,repeat_enable;
uniform sampler2DArray facades : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2DArray shops : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
#include "res://fx/spiegelstadt.gdshaderinc"
#include "res://fx/lichtraum.gdshaderinc"

varying vec3 world_p;
varying flat vec3 wall;
varying flat vec4 panel;

void vertex(){
    world_p=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
    wall=MODEL_NORMAL_MATRIX*NORMAL;
    panel=CUSTOM0;
}

vec3 vestibule(vec2 uv,vec2 size,float kind,vec3 ray,float lod){
    vec2 slope=ray.xy/max(.035,ray.z);
    vec2 point=uv*size;
    vec2 hit=mix(point,size-point,step(vec2(.0),slope))/max(abs(slope),vec2(.0001));
    float depth=kind<1.5?7.2:5.6;
    float t=min(min(hit.x,hit.y),depth);
    vec2 at=clamp((point+t*slope)/size,vec2(.012),vec2(.988));
    float tile=mod(kind,2.);
    vec3 surface=vec3(.0);
    vec3 warm=vec3(1.,.762,.493);
    if(hit.y<min(depth,hit.x)){
        float u=point.x+t*slope.x;
        if(ray.y>.0){
            vec2 grid=vec2(u/size.x*4.,t*.526);
            vec2 q=abs(fract(grid)-.5);
            float light=1.-smoothstep(.029,.05+lod*.015,length(q));
            float pool=1.-smoothstep(.0,.56,length(q));
            float rim=min(min(u,size.x-u),abs(depth-t));
            float line=1.-smoothstep(.034,.079+lod*.014,abs(rim-.234));
            float fin=1.-smoothstep(.017,.041+lod*.015,abs(fract(u*4.)-.5));
            surface=warm*(.148+.21*pool+2.16*light+.58*line-.086*fin);
        }else{
            vec2 grid=abs(fract(vec2(u/.94,t/.94))-.5);
            float seams=1.-smoothstep(.473,.50,max(grid.x,grid.y));
            float desk=1.-smoothstep(.278,.315,abs(at.x-.5));
            float base=desk*exp(-abs(t-3.47)*3.1);
            float pot=1.-smoothstep(.014,.081,abs(abs(at.x-.5)-.413));
            float contact=max(base,pot*exp(-abs(t-3.47)*4.7));
            surface=vec3(.163,.138,.108)*(.65+.25*seams+.19*at.x);
            surface*=1.-.77*contact;
            surface+=warm*.091*exp(-abs(t-3.28)*5.)*desk;
            surface+=vec3(.139,.099,.063)*exp(-abs(t-2.03)*2.)*desk;
        }
    }else if(hit.x<depth){
        float rib=abs(fract(t*.714)-.5);
        float pool=1.-smoothstep(.0,.61,length(vec2(rib,(1.-at.y)*.86)));
        float height=smoothstep(.018,.28,at.y)*(1.-.46*smoothstep(.81,.985,at.y));
        surface=warm*(.121+.28*pool)*(.42+.58*height)*(1.-.84*smoothstep(.436,.494,rib));
        if(kind>1.5)surface*=vec3(.6,.68,.78);
    }else{
        surface=textureLod(innen,vec2((tile+at.x)*.5,.5-at.y*.25),lod).rgb;
        if(kind>1.5)surface*=.68;
    }
    // Alternate furnished reception areas, lounges and quieter lift banks.
    float furniture=kind<1.5?3.47:2.35;
    if(t>furniture){
        vec2 fg=clamp((point+furniture*slope)/size,vec2(.009),vec2(.991));
        vec4 object;
        if(kind<1.5){
            object=textureLod(innen,vec2((tile+fg.x)*.5,.75-fg.y*.25),lod);
        }else{
            object=textureLod(innen,vec2((kind-1.+fg.x)*.25,.25-fg.y*.125),lod);
        }
        surface=mix(surface,object.rgb,object.a*smoothstep(furniture,furniture+.18,t));
    }
    float jamb=min(point.x,size.x-point.x);
    float surround=min(jamb,min(point.y,size.y-point.y));
    return surface*(.63+.37*smoothstep(.02,.29,surround))*(.67+.33*smoothstep(.07,.82,t));
}

void fragment(){
    vec3 n=normalize(wall);
    vec3 right=vec3(n.z,0.,-n.x);
    vec3 V=CAMERA_POSITION_WORLD-world_p;
    float dist=length(V);
    vec3 eye=V/max(.001,dist);
    float incidence=clamp(dot(eye,n),.01,1.);
    float edge=pow(1.-incidence,4.);
    float night=street_light.y;
    float day=street_light.x;
    vec2 p=vec2(dot(world_p,right),world_p.y);
    vec2 fp=fwidth(UV*panel.xy);
    vec3 col=pow(COLOR.rgb,vec3(2.2));
    vec3 glow=col*panel.z*(.5+.72*night);
    float rough=panel.x;
    float metal=panel.y;
    int style=int(panel.w+.5);
    float glass=.0;
    vec3 N=n;
    if(style==1){
        vec3 fleck=texture(granit,p*vec2(.59,.51)).rgb;
        float seam=1.-smoothstep(.006,.013+.00093*dist,abs(fract(p.y*.997)-.5));
        col*=clamp(.65+fleck*1.72,.71,1.34)*(1.-seam*.31);
        float flare=max(.0,dot(n,eye))*.24+.09;
        glow=col*vec3(.92,.635,.37)*(.18+.64*night)*(.57+flare+smoothstep(2.32,3.8,p.y));
    }else if(style==2){
        float lod=clamp(log2(1.+46.*max(fp.x,fp.y)/max(.4,incidence)),.0,4.7);
        vec3 ray=vec3(-dot(eye,right),-eye.y,incidence);
        vec3 room=vestibule(UV,panel.xy,panel.z,ray,lod);
        vec2 bow=vec2(fract(UV.x*floor(panel.x/1.26)),UV.y)-.5;
        N=normalize(n+right*bow.x*.016+vec3(.0,bow.y*.014,.0));
        float warmth=panel.z<1.5?1.03:(panel.z<3.5?.61:.399);
        float pane=fract(floor(UV.x*floor(panel.x/1.26))*.43+panel.z*.81);
        glow=room*(1.-edge*.93)*(.49+1.04*night+.24*day)*warmth*(.907+.112*pane);
        col=vec3(.013,.029,.037);
        rough=.089;
        metal=.24;
        glass=1.;
    }else if(style==3){
        vec3 sign=texture(innen,vec2(.5+UV.x*.5,.75+(panel.x+1.-UV.y)*.0625)).rgb;
        float lettering=smoothstep(.021,.159,sign.r);
        col=mix(vec3(.019,.028,.034),sign*.63,lettering);
        glow=sign*vec3(1.,.881,.706)*(.87+1.78*night)*lettering;
        metal=.35;
        rough=.32;
    }else if(style==4){
        col=texture(holz,world_p.xz*.52).rgb;
        glow=col*vec3(1.,.67,.43)*(.53+.81*night);
    }
    float contact=.532+.468*smoothstep(.0,.53,world_p.y);
    ALBEDO=max(col*contact,vec3(.002));
    METALLIC=metal;
    SPECULAR=.42+.23*glass;
    ROUGHNESS=rough;
    EMISSION=glow*contact;
    NORMAL=normalize(mat3(VIEW_MATRIX)*N);
    AO=ffm_light(ffm_field(world_p+n*.931),n)*contact;
    IRRADIANCE=ffm_irradiance(world_p+n*1.17,n);
    RADIANCE=vec4(0.);
    if(glass>.5&&dist<44.){
        vec4 street=street_reflection(world_p+n*.26,reflect(-eye,N),dist,rough);
        street.a*=.89;
        RADIANCE=street;
    }
}
