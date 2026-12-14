shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;
#include "res://fx/innenlicht.gdshaderinc"

instance uniform vec4 expression = vec4(0.,0.,0.,.39);
instance uniform vec3 up_axis = vec3(0.,1.,0.);
instance uniform vec3 front_axis = vec3(0.,0.,1.);
varying vec3 world_p;
varying vec3 eye_n;

void vertex() {
    // Lids advance on a curved path over the static reflective cornea.
    if (COLOR.g>.04) {
        float blink = expression.x;
        float dy = .030*(COLOR.b-.5);
        float dz = .022*(COLOR.a-.5);
        float clearance = 80.*abs(dy)*(.012-abs(dy))*blink*(1.-blink);
        float arch = 72.*dy*dy*blink*(1.-blink)+clearance;
        VERTEX += up_axis*(dy*blink)+front_axis*(dz*blink+arch);
        NORMAL = normalize(NORMAL+up_axis*dy*blink*69.);
    }
    world_p = (MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
    eye_n = MODELVIEW_NORMAL_MATRIX*NORMAL;
}

void fragment() {
    vec3 n = normalize(eye_n);
    vec3 world_n = mat3(INV_VIEW_MATRIX)*n;
    vec2 p = UV*vec2(1.197,1.08)-expression.yz;
    p.x += sign(UV.x*(COLOR.r-.5))*.051;
    float r = length(p);
    float a = atan(p.y,p.x);
    float aa = min(.24,max(.016,fwidth(r)));
    float radial = sin(a*57.+3.*sin(4.*a+r*2.7))*.107
        +sin(a*39.-.6*sin(8.*a)+r*7.)*.132+sin(a*124.+r*5.)*.095;
    float ring = .53+.17*sin(11.*r+radial)+radial/(1.+aa*7.);
    vec3 amber = mix(vec3(.279,.117,.033),vec3(.973,.769,.224),ring);
    amber *= (1.-.56*smoothstep(.15,.83,p.y))*(.86+.25*(1.-smoothstep(-.68,.2,p.y)));
    amber = mix(amber,vec3(.049,.031,.013),smoothstep(.82-aa,1.02+aa,r));
    float daylight = smoothstep(.035,.48,ffm_direct.r);
    float pupil = length(p/vec2(clamp(expression.w+.161-.321*daylight,.147,.788),.94));
    vec3 iris = mix(vec3(.004,.003,.003),amber,smoothstep(.93-aa,1.04+aa,pupil));
    float x = COLOR.r*2.-1.;
    float lid = max(.0,(COLOR.g-.1)/.9);
    float lash = 1.-smoothstep(.118,.265,lid);
    float hair = .78+.11*sin(x*151.+7.*lid)+.08*sin(x*89.+10.*lid);
    float fibre = fract(sin(dot(floor(vec2(x*92.+lid*4.,lid*18.)),vec2(12.9898,78.233)))*43758.5);
    vec3 skin = mix(vec3(.082,.036,.018),vec3(.62,.44,.247),smoothstep(.13,.73,lid));
    skin *= (hair+.28*fibre)*(.94+.23*smoothstep(-.4,.51,p.y));
    float open = 1.-step(.045,COLOR.g);
    // Extinguish the final exposed sliver at the tear ducts.
    iris *= 1.-smoothstep(.76,.994,expression.x);
    float border = abs(p.y-.197*x);
    float shadow = smoothstep(.36,.8,border+.32*x*x);
    iris *= 1.-.73*shadow;
    vec3 pigment = mix(mix(skin,vec3(.012,.006,.003),lash),iris,open);
    // Warm shopfront and broad sky glancing off the convex cornea.
    vec3 reflected = reflect(-VIEW,n);
    float sky = smoothstep(.14,.72,reflected.y);
    float bright = smoothstep(.987,.999,dot(reflected,normalize(vec3(-.34,.46,.88))));
    bright += .53*smoothstep(.995,.999,dot(reflected,normalize(vec3(-.18,.49,.89))));
    vec3 sheen = sky*vec3(.026,.034,.053)+bright*vec3(.82,.76,.69);
    ALBEDO = pigment;
    IRRADIANCE = ffm_people(world_p,world_n);
    EMISSION = (sheen*(1.-smoothstep(.74,.97,expression.x))+iris*.154)*open;
    SPECULAR = .19+.19*open;
    ROUGHNESS = mix(.77,.173,open);
    NORMAL = n;
}

