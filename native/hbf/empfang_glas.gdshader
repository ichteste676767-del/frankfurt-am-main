shader_type spatial;
render_mode cull_disabled, unshaded, blend_mix, depth_draw_never;
uniform sampler2D patina : repeat_enable, filter_linear_mipmap;
uniform float daylight = .6;
varying vec3 hall;
varying vec3 camera_ray;
varying vec3 surface;
varying flat float kind;

void vertex() {
    hall=VERTEX;
    camera_ray=hall-(CAMERA_POSITION_WORLD-MODEL_MATRIX[3].xyz)*mat3(MODEL_MATRIX);
    surface=NORMAL;
    kind=CUSTOM0.x;
}

void fragment() {
    vec3 n=normalize(surface);
    vec3 eye=normalize(camera_ray);
    vec3 ray=reflect(eye,n);
    float grazing=pow(1.-abs(dot(eye,n)),3.);
    vec4 chip=texture(patina,hall.xy*.83);
    float stain=smoothstep(.6,.95,chip.a+.154*(chip.b-.5));
    float ledge=1.-smoothstep(.0,.049,min(UV.y,1.-UV.y));
    float stripe=1.-smoothstep(.0,.101,abs(ray.y-.36));
    vec3 sky=mix(vec3(.156,.237,.316),vec3(.581,.73,.886),daylight);
    ALBEDO=mix(vec3(.16,.19,.207),sky,smoothstep(.12,.77,ray.y));
    ALBEDO+=stripe*vec3(.529,.415,.292);
    ALPHA=.074+.211*grazing+.067*stripe+.071*stain+.164*ledge;
    if(kind>12.5) {
        float rise=1.-UV.y;
        float drift=sin(10.*rise-2.6*TIME)*(.036+.096*rise);
        float wisp=texture(patina,vec2(UV.x*.38,UV.y*.42+TIME*.113)).a;
        float plume=(1.-smoothstep(.015,.116+.214*rise,abs(UV.x-.5-drift)));
        ALBEDO=vec3(1.,.876,.664);
        ALPHA=.179*plume*wisp*smoothstep(.0,.13,rise)*(1.-smoothstep(.257,.974,rise));
    }
}
