shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;
#include "res://fx/lichtraum.gdshaderinc"

uniform sampler2D druck : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D relief : hint_normal, filter_linear_mipmap, repeat_enable;
uniform sampler2D stone : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D meadow : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D grain : filter_linear_mipmap, repeat_enable;
uniform float daylight = 1.;
uniform float wet;
varying vec3 world_p;
varying vec3 world_n;
varying flat vec4 finish;

void vertex(){
    world_p=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
    world_n=MODEL_NORMAL_MATRIX*NORMAL;
    finish=CUSTOM0;
    if(finish.w>7.5){
        float phase=world_p.x*1.72+world_p.z*.87;
        float gust=sin(phase-TIME*2.7)+.39*sin(phase*1.71-TIME*4.9);
        VERTEX.xz+=vec2(.018,.012)*gust*(.35+.65*UV.y)*(1.+wet*.59);
    }
}

float joint(float x,float width){
    float px=max(fwidth(x),.0004);
    return (1.-smoothstep(width-.5*px,width+px,abs(fract(x+.5)-.5)))*(1.-smoothstep(.085,.29,px));
}

void fragment(){
    vec3 n=normalize(world_n)*(FRONT_FACING?1.:-1.);
    vec3 color=pow(COLOR.rgb,vec3(2.2));
    float layer=finish.w;
    float rough=finish.x;
    float occ=1.;
    float light=finish.z*(1.-daylight);
    float matte=finish.y;
    vec2 p=world_p.xz+world_p.y*vec2(.374,.689);
    vec3 patina=texture(grain,p*.57).rgb;
    float speck=patina.g-.5;
    float below=smoothstep(.22,.56,-world_p.y);
    float water=world_p.y+4.+.033*sin(2.1*world_p.x+TIME*2.21)+.026*sin(2.5*world_p.z-TIME*2.82);
    float damp=(1.-smoothstep(.013,.401,water+speck*.18));
    float film=max(wet,damp);
    color*=.967+.122*speck;
    if(layer>.5&&layer<1.5){
        vec2 st=(world_p.xz+world_p.y*vec2(.64,.77))*.491;
        vec3 deposit=texture(stone,st).rgb;
        vec2 bump=texture(relief,st).rg-.5;
        float weather=texture(grain,p*.271).b;
        float earth=clamp(dot(deposit,vec3(.69,1.52,1.06)),.13,1.2);
        color*=.615+earth*.627+.207*speck;
        float lichen=smoothstep(.43,.73,weather+speck*.503);
        color=mix(color,color*vec3(.71,.886,.512),lichen*.7);
        color*=.74+.28*smoothstep(-.78,.41,n.y);
        NORMAL=normalize(NORMAL+mat3(VIEW_MATRIX)*vec3(bump.x,bump.y,-bump.x)*.273);
        occ*=.77+.229*earth;
    }else if(layer>1.5&&layer<2.5){
        vec2 st=vec2(dot(world_p.xz,normalize(MODEL_MATRIX[0].xz)),dot(world_p.xz,normalize(MODEL_MATRIX[2].xz)));
        // Timber is sawn into courses on deck, vertical on the fenders.
        st=abs(n.y)>.655?st:vec2(world_p.y,dot(world_p.xz,vec2(n.z,-n.x)));
        float board=st.y*6.37;
        float groove=joint(board,.017);
        float end=joint(st.x*.25+floor(board)*.371,.00091);
        float fibers=texture(grain,st*vec2(.54,6.42)).g;
        float stripe=sin(floor(board)*157.44);
        color*=.876+.241*fibers+.109*stripe;
        color*=1.-.55*groove-.287*end;
        occ*=1.-.37*groove;
    }else if(layer>2.5&&layer<3.5){
        vec3 ray=reflect(normalize(world_p-CAMERA_POSITION_WORLD),n);
        vec2 st=vec2(atan(ray.x,ray.z)*2.822,ray.y*1.9);
        float foliage=texture(grain,vec2(st.x*.23,st.y*.522)).g;
        float slope=ray.y+.228*(foliage-.5);
        float sky=smoothstep(.035,.071,slope);
        vec3 image=mix(vec3(.051,.092,.093)*(.714+.651*foliage),vec3(.327,.428,.534),sky);
        color=mix(color,image,.477);
        color*=.841+.207*patina.r;
        light+=.43*(1.-daylight)*smoothstep(.36,.79,foliage);
    }else if(layer>3.5&&layer<4.5){
        float weave=texture(grain,p*8.).b;
        color*=.921+.129*weave;
        color*=.763+.261*abs(n.y);
    }else if(layer>4.5&&layer<5.5){
        color=texture(druck,UV).rgb*(.971+.064*speck);
        light+=.171*(1.-daylight);
    }else if(layer>5.5&&layer<6.5){
        vec2 st=(world_p.xz+world_p.y*vec2(.47,.342))*.316;
        vec3 grass=texture(meadow,st).rgb;
        float sod=texture(meadow,st*2.64).g;
        float tones=texture(grain,st*.353).g;
        color*=clamp(.17+vec3(sod*.42)+grass*1.78,vec3(.25),vec3(1.));
        color*=.784+.443*tones;
        occ*=.936+.13*speck;
    }else if(layer>6.5&&layer<7.5){
        float notch=joint(UV.x*4.113,.016);
        vec3 deposit=texture(stone,p*.481).rgb;
        color*=.699+deposit*.824+.251*patina.r;
        color*=1.-.366*notch;
    }else if(layer>7.5){
        color*=.771+.211*UV.y;
        BACKLIGHT=color*.23;
        occ*=.772+.174*UV.y;
    }
    float stain=(1.-smoothstep(.193,.747,water+speck*.262))*below;
    color=mix(color,color*vec3(.382,.491,.323),stain);
    color*=1.-film*.168;
    ALBEDO=color;
    EMISSION=color*light*mix(vec3(1.,.782,.565),vec3(1.),daylight);
    ROUGHNESS=clamp((rough+speck*.073)*(1.-film*.437),.08,.966);
    METALLIC=matte;
    SPECULAR=.43;
    AO=ffm_light(ffm_field(world_p+n*.457),n)*occ;
    IRRADIANCE=ffm_irradiance(world_p+n*.512,n);
    AO_LIGHT_AFFECT=.28;
}
