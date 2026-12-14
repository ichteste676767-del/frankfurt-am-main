shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;
#include "res://fx/innenlicht.gdshaderinc"

// UV is the actual cut in metres, not a projection of the moving actor.
// Each island carries its own thread direction and finish. One surface
// also contains all the buckles, presser studs, frames and leather.
uniform sampler2D fibres : filter_linear_mipmap_anisotropic, repeat_enable;
instance uniform vec3 thread_tint=vec3(1.);
varying vec3 pigment;
varying float finish;
varying float fabric;

void vertex(){
    pigment=pow(max((COLOR.rgb+.055)/1.055,vec3(.0)),vec3(2.4))*thread_tint;
    finish=COLOR.a;
    fabric=UV2.x;
}

float band(float x,float width,float footprint){
    float d=abs(fract(x+.5)-.5);
    float edge=clamp(footprint*.57,.003,.48);
    return (1.-smoothstep(width-edge,width+edge,d))*(1.-smoothstep(.29,.83,footprint));
}

#include "res://humans/nahgrenze.gdshaderinc"
void fragment(){
    vec3 n=normalize(NORMAL);
    if(dot(n,VIEW)<.0)n=-n;
    vec3 col=pigment;
    float rough=finish;
    float metal=1.-smoothstep(.28,.39,finish);
    vec2 span=fwidth(UV);
    float near=1.-smoothstep(5.,16.,length(VERTEX));
    vec4 fibre=texture(fibres,UV*8.7)-.5;
    float grain=fibre.r;
    float relief=.0;
    int type=int(fabric+.5);
    if(type==1){
        // Rib knit and the doubled edge of the hat.
        float rib=cos(UV.x*1034.)*(1.-smoothstep(.0012,.0048,span.x));
        grain=fibre.g;
        relief=.00072*rib;
        col*=1.+.117*rib;
    }else if(type==2){
        vec2 plaid=UV/.092;
        vec2 p=span/.092;
        float dark=band(plaid.x,.165,p.x)+band(plaid.y,.165,p.y);
        float piping=band(plaid.x+.31,.024,p.x)+band(plaid.y+.31,.024,p.y);
        col*=1.-.255*dark;
        col+=vec3(.194,.154,.098)*piping;
        grain=fibre.g;
    }else if(type==3){
        float teeth=band(UV.x/.0042,.34,span.x/.0042);
        col+=vec3(.13)*teeth;
        rough-=.18*teeth;
    }else if(type==4){
        // Quilt line, twin needles and the trough beside a raised panel.
        float phase=UV.y/.078;
        float f=span.y/.078;
        float seam=band(phase,.035,f);
        float stitch=band(phase-.036,.018,f)*band(UV.x/.005,.3,span.x/.005);
        col*=1.-.37*seam+.29*stitch;
        relief=.00087*(.35*stitch-seam);
        rough-=.049;
    }else if(type==5){
        grain=fibre.b;
        rough-=.112*grain;
    }else if(type==6){
        float ribbon=cos(1790.*UV.y)*(1.-smoothstep(.0008,.0032,span.y));
        grain=fibre.a;
        relief=.00039*ribbon;
        col*=1.+.072*ribbon;
    }else if(type==7){
        grain=fibre.a;
    }
    float wool=smoothstep(.48,.79,finish);
    float depth=(relief+.00056*grain)*near;
    vec3 dx=dFdx(VERTEX),dy=dFdy(VERTEX);
    vec3 tx=cross(dy,n),ty=cross(n,dx);
    float area=dot(dx,tx);
    vec3 slope=(tx*dFdx(depth)+ty*dFdy(depth))*(sign(area)/max(abs(area),1.e-10));
    n=normalize(n-slope*inversesqrt(1.+6.*dot(slope,slope))*(1.-metal));
    vec3 sceneP=(INV_VIEW_MATRIX*vec4(VERTEX,1.)).xyz;
    vec3 worldN=mat3(INV_VIEW_MATRIX)*n;
    vec4 light=ffm_people(sceneP,worldN);
    float grazing=1.-clamp(dot(n,VIEW),.0,1.);
    float nap=grazing*grazing*wool;
    col=col*(1.+.26*grain*near)+nap*vec3(.019,.02,.021);
    ALBEDO=col*vec3(.94,.93,.92);
    ROUGHNESS=clamp(rough-.058*grain,.105,.93);
    SPECULAR=mix(.47,.31,wool);
    METALLIC=.52*metal*smoothstep(.17,.24,finish);
    light.rgb*=1.+.23*worldN.y;
    IRRADIANCE=light;
    NORMAL=n;
    if (passer_mask>0.0 && hide_passer_pixel(FRAGCOORD.xy)) discard;
}
