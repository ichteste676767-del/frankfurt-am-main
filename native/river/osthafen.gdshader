shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

// Steelwork, asphalt, stone, enamel, lamps. The existing linear foam atlas
// is also the fine grain and the streaking on the flanges. No new samplers
// on the river shader, no screen texture in the reflected viewport.
uniform sampler2D grain : repeat_enable, filter_linear_mipmap;
uniform vec2 climate = vec2(0.,1.);
varying vec3 world_p;
varying vec3 world_n;

void vertex() {
    world_p=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
    world_n=(MODEL_MATRIX*vec4(NORMAL,0.)).xyz;
}
void fragment() {
    float wet=climate.x;
    float night=1.-smoothstep(.17,.91,climate.y);
    float kind=COLOR.a;
    vec3 n=normalize(world_n);
    vec2 p=world_p.xz+world_p.y*vec2(.237,-.71);
    vec3 low=texture(grain,p*.043).rgb;
    vec3 grit=texture(grain,p*1.79).rgb;
    vec3 base=COLOR.rgb;
    float rough=.64;
    float metal=0.;
    float ao=.97;
    float light=0.;
    if(kind>.78){
        light=kind>.9?mix(1.46,6.1,night):mix(.05,5.4,night);
        rough=.265;
    }else if(kind<.3){
        float stain=smoothstep(.57,.84,low.b*.72+grit.r*.49);
        float rust=stain*(1.-smoothstep(-2.,3.,world_p.y));
        base=mix(base,vec3(.143,.056,.024),rust*.68);
        base*=.86+grit.g*.21+low.b*.092;
        metal=mix(.56,.14,rust);
        rough=.39+.23*stain;
        ao-=.28*max(0.,-n.y);
    }else if(kind>.39&&kind<.46){
        // Deck coordinates are metres. Tyre paths darken when wet.
        float lane=abs(fract((UV.y+.05)/3.12)-.5);
        float track=1.-smoothstep(.04,.16,abs(lane-.26));
        base*=(.73+.43*grit.b+.14*low.g)*(1.-.146*track);
        rough=.87-.14*track;
        wet*=.82+.18*grit.g;
    }else{
        base*=.76+.39*grit.r;
        rough=kind<.39?.83:.59;
    }
    wet=max(wet,1.-smoothstep(-4.05,-3.22,world_p.y+.19*low.r));
    ALBEDO=base*(1.-.29*wet);
    EMISSION=base*light;
    AO=ao;
    ROUGHNESS=mix(rough,.183,.81*wet);
    METALLIC=metal;
    CLEARCOAT=.53*wet;
    CLEARCOAT_ROUGHNESS=.23;
}
