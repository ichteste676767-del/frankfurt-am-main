shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;
#include "res://world/baum_wind.gdshaderinc"
uniform sampler2D atlas : source_color,filter_linear_mipmap_anisotropic,repeat_disable;
uniform float flood;
varying vec4 style;
varying vec3 at;

void vertex(){
    style=CUSTOM0;
    at=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
    if(style.w>6.5){
        float swish=smoothstep(.15,.55,-VERTEX.y);
        VERTEX.xz+=swish*vec2(.013*sin(TIME*3.62+at.x),.012*(1.+cos(TIME*4.87+at.z)));
    }
    if(style.w>1.5 && style.w<2.5){
        // Banners share the gusts of the forest. The top and bottom hems
        // hang from fixed steel bars. Keep both seams on the attachment.
        float row=UV.y*2048.;
        float t=clamp(row>1024.?(row-1028.)/504.:(row-4.)/760.,0.,1.);
        float arc=sin(t*3.141593);
        float wind=crown_wave(at.xz);
        float phase=at.y*4.44+dot(at.xz,vec2(2.53,1.43))-TIME*3.71;
        float crease=sin(phase)+.44*sin(1.63*phase-1.11*TIME);
        float displacement=arc*(.145*wind+.047*crease);
        VERTEX+=displacement*NORMAL;
        NORMAL.y-=.24*arc*cos(phase)+.122*wind*cos(t*3.141593);
    }
}
float grain(vec2 p){
    vec3 n=fract(p.xyx*vec3(.103,.109,.137));
    n+=dot(n,n.yzx+36.83);
    return fract((n.x+n.y)*n.z);
}
void fragment(){
    vec3 pigment=pow(COLOR.rgb,vec3(2.2));
    vec3 n=normalize(mat3(INV_VIEW_MATRIX)*NORMAL);
    vec2 p=vec2(dot(at.xz,n.zx*vec2(-1.,1.)),at.y);
    if(abs(n.y)>.62)p=at.xz;
    float foot=smoothstep(.02,.32,at.y);
    float wear=grain(floor(p*95.));
    float speckle=(wear-.5)*(1.-smoothstep(.007,.062,length(fwidth(p))));
    if(style.w>6.5){
        pigment*=.948+.162*speckle;
    }else if(style.w>5.5){
        // Pale PTFE web retains its brightness under the deep roof.
        float seam=abs(fract(UV.x*4.+.5)-.5);
        pigment*=.93+.07*smoothstep(.0,.062,seam);
    }else if(style.w>4.5){
        // Reflected sky and distant tree line in narrow panes.
        vec2 panel=vec2(UV.x*10.,UV.y*4.);
        float a=grain(floor(panel));
        float wave=sin(at.x*2.+at.z*1.41)*.051+.048*sin(at.x*5.-at.z*1.79);
        vec3 direction=reflect(-VIEW,NORMAL);
        float rise=(INV_VIEW_MATRIX*vec4(direction,0.)).y;
        float sky=smoothstep(.082,.42,rise+.048*(a-.5)-wave);
        vec2 f=fract(panel);
        float strip=1.-smoothstep(.013,.052,abs(f.y-.113));
        float side=min(f.x,1.-f.x);
        pigment*=.37+.42*a;
        pigment=mix(pigment,vec3(.098,.177,.241),sky*(.36+.19*a));
        pigment+=vec3(.132,.082,.046)*strip*smoothstep(.15,.26,side)*step(.64,a);
        pigment*=.37+.63*smoothstep(.001,.036,side);
    }else if(style.w>3.5){
        float run=grain(floor(p*vec2(4.,.23)));
        pigment*=.88+.165*run+.23*speckle;
    }else if(style.w>2.5){
        float band=sin(dot(p,vec2(.085,242.))+1.68*sin(43.*p.y+4.*p.x));
        pigment*=.92+.137*band+.31*speckle;
    }else if(style.w>.5){
        pigment*=texture(atlas,UV).rgb*(.979+.146*speckle);
        if(style.w>1.5){
            BACKLIGHT=pigment*.35;
            pigment*=1.+.093*sin(145.*UV.y+3.*sin(4.1*at.x));
        }
    }else pigment*=.984+.174*speckle;
    float wet=rain*(.74+.26*abs(n.y));
    float occlusion=.61+.39*foot;
    ALBEDO=pigment*occlusion*(1.-wet*.17);
    ROUGHNESS=clamp(style.x*(1.-wet*.36)+.12*speckle,.1,.97);
    METALLIC=style.y;
    EMISSION=pigment*(style.z*(.33+1.04*flood)+flood*(.081+.052*abs(n.y)));
    if(style.w>5.5&&style.w<6.5)EMISSION+=pigment*vec3(.145,.141,.129)*(.77+.46*flood);
    if(style.w>4.5&&style.w<5.5)EMISSION+=pigment*vec3(.11,.23,.33);
    if(style.w>3.5&&style.w<4.5)EMISSION+=vec3(.244,.009,.006)*flood*exp(-abs(at.y-15.67)*.71);
    AO=occlusion;
    NORMAL=FRONT_FACING?normalize(NORMAL):-normalize(NORMAL);
}
