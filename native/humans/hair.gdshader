shader_type spatial;
#include "res://fx/innenlicht.gdshaderinc"
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;

varying vec4 strand;
varying vec3 axis;
varying float strength;
varying float breadth;
uniform float loft = .0;
uniform bool crowd = false;
uniform sampler2D fibre_detail : filter_linear_mipmap_anisotropic, repeat_enable;
instance uniform float wet = 0.0;
instance uniform vec3 lag = vec3(.0);
instance uniform vec3 character = vec3(.0);
instance uniform vec3 lock2 = vec3(.0);
instance uniform vec3 lock3 = vec3(.0);
instance uniform vec3 lock4 = vec3(.0);
instance uniform vec3 lock5 = vec3(.0);
instance uniform vec3 lock6 = vec3(.0);
instance uniform vec3 lock7 = vec3(.0);

// Interpolate the six contacts smoothly across the individual guides.
// The whole elastic shares one time coordinate, even around its far side.
vec3 contact(float t){
    float k=clamp(7.*t-1.,.0,6.);
    int i=int(floor(k));
    float u=fract(k);
    vec3 knots[10]={vec3(.0),vec3(.0),lock2,lock3,lock4,lock5,lock6,lock7,lock7,lock7};
    vec3 a=knots[i], b=knots[i+1], c=knots[i+2], d=knots[i+3];
    return b+.5*u*((c-a)+u*((2.*a-5.*b+4.*c-d)+u*(3.*(b-c)+d-a)));
}

void vertex() {
    strand=CUSTOM0;
    breadth=CUSTOM1.w;
    // Ease the short secondary layer back into the photographed hair
    // before pedestrians leave detail zero at 7.72 to 8.90 metres.
    if(crowd){
        float falloff=smoothstep(4.16,7.64,distance(CAMERA_POSITION_WORLD,NODE_POSITION_WORLD));
        VERTEX-=NORMAL*(.016*falloff);
    }
    // Negative compliance identifies the long tied sections. The entire
    // plait shares an arc and resists stretching, down to its loose ends.
    float length_hint=abs(strand.z);
    float t=strand.y;
    float tip=t*t*length_hint*(1.-.71*wet);
    float phase=.93*strand.w+.51*character.x;
    float wind=sin(TIME*2.08+phase)+.33*sin(TIME*5.7-phase*2.3);
    if(strand.z<.0){
        float swing=sin(TIME*2.77-1.6*t+.29*wind);
        vec3 sway=vec3(.0036*swing+.0011*wind,.0006*wind,.0018*swing);
        VERTEX+=contact(t)+(lag*vec3(.45,.17,.34)+sway)*tip;
    }else{
        float arch=sin(2.84*t)*smoothstep(.049,.139,length_hint);
        float volume=.00087+.00059*character.z+loft;
        VERTEX+=NORMAL*(volume*arch*(.71+.55*strand.w)*(1.-.48*wet));
        VERTEX+=(lag+vec3(.00176*wind,.0,-.00075*wind))*tip;
    }
}

#include "res://humans/nahgrenze.gdshaderinc"
void fragment(){
    vec3 n=normalize(NORMAL);
    if(dot(n,VIEW)<0.)n=-n;
    float root=smoothstep(.03,.85,strand.y);
    // The true comb direction passes through the skeleton's tangent
    // stream. Interpolate through the knots instead of re-deriving a
    // different direction for each flat triangle of a turning curl.
    vec3 along=normalize(TANGENT);
    vec3 across=cross(along,n);
    float width=length(vec2(dFdx(strand.x),dFdy(strand.x)));
    float resolved=1.-smoothstep(.33,1.52,width);
    float wave=.085*sin(4.7*strand.y+9.77*strand.w);
    vec2 uv=vec2((strand.x+wave)*(.018+.009*strand.w)+17.23*strand.w,
                 .541*strand.y+.731*strand.w);
    // The finer longitudinal ridges are already band-limited in the mip
    // chain. The outer fibres part again near each tapered end.
    vec4 fibres=texture(fibre_detail,uv,-.37)-.5;
    float relief=.81*fibres.y+.27*fibres.x;
    float ridge=.95*fibres.z+.64*fibres.x;
    float edge=abs(strand.x+wave*(strand.y-.15));
    float tip=smoothstep(.62,1.,strand.y);
    float wisps=1.-smoothstep(.65,.94,COLOR.a);
    float loss=(edge+.126*tip-.27*fibres.x)*resolved;
    float density=clamp(.17+1.17*breadth,.0,1.);
    n=normalize(n+across*(.225*strand.x*resolved+.56*relief));
    float axial=dot(along,VIEW);
    float band=exp2(-5.3*axial*axial);
    float glint=(.62+.38*band)*(.81+.19*root+.08*ridge);
    vec3 pigment=COLOR.rgb*COLOR.rgb;
    vec3 fibre=pigment*(.91-.17*smoothstep(.165,.615,pigment.r));
    fibre+=COLOR.rgb*vec3(.039,.032,.029);
    // Stable warm/cool pigment and lightness variation for repeated scans.
    float bias=character.y*.296;
    fibre*=vec3(1.+bias+.179*character.x,1.+bias,1.+bias-.146*character.x);
    axis=along;
    float depth=.62+.38*root+.15*(strand.w-.5);
    strength=(.72+.43*strand.w)*(1.+.33*wet)*(.78+.29*fibres.a+.12*wisps)*(.59+.41*root);
    ALBEDO=max(vec3(.001),fibre*(depth+.56*ridge+.084*(1.-edge))*mix(1.,.72,wet));
    ROUGHNESS=clamp(.646+.069*strand.w-.117*glint-.108*wet-.118*ridge,.37,.74);
    SPECULAR=.118+.146*glint+.052*wet;
    AO=.58+root*.34+.055*wisps;
    vec3 sceneP=(INV_VIEW_MATRIX*vec4(VERTEX,1.)).xyz;
    vec3 worldN=mat3(INV_VIEW_MATRIX)*n;
    vec4 bounce=ffm_people(sceneP,worldN);
    bounce.rgb*=.93+.26*glint+.15*worldN.y;
    IRRADIANCE=bounce;
    NORMAL=n;
    if(loss>.802+.069*density-.037*wisps)discard;
    if (passer_mask>0.0 && hide_passer_pixel(FRAGCOORD.xy)) discard;
}

void light(){
    // Soft off-axis sheen and a broader pigmented lobe follow the lock.
    // Cap the first lobe on near-black fibres to avoid silver pinpoints.
    vec3 half_dir=normalize(VIEW+LIGHT+vec3(.00001));
    float segment=dot(axis,half_dir);
    float shift=.092+.095*(strand.w-.5);
    float high=segment+shift;
    float low=segment-1.53*shift;
    float radial=dot(axis,LIGHT);
    float across=sqrt(max(0.,1.-radial*radial));
    float facing=max(.0,dot(NORMAL,LIGHT));
    float open=clamp(.24+.76*dot(NORMAL,LIGHT),.0,1.);
    vec3 tint=sqrt(max(ALBEDO,vec3(.0)));
    vec3 highlight=(vec3(.0078)+.013*tint)*exp2(-high*high*(57.+53.*wet));
    highlight+=.032*tint*exp2(-low*low*16.);
    // The end of a lock transmits the actual backlight, including neon.
    float back=max(.0,-dot(VIEW,LIGHT));
    float through=back*back*across*(.032+.187*strand.y)*(1.-.32*wet);
    DIFFUSE_LIGHT+=LIGHT_COLOR*ATTENUATION*((mix(facing,open,.31)+through)/PI);
    SPECULAR_LIGHT+=LIGHT_COLOR*ATTENUATION*open*across*strength*highlight;
}
