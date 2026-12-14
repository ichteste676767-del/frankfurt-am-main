shader_type spatial;
render_mode unshaded, fog_disabled;

uniform sampler2D portrait : source_color, filter_linear, repeat_disable;
uniform vec2 pane;
uniform vec2 focal;
uniform bool on=false;
uniform mat4 to_eye;
varying vec3 local_position;

void vertex() {
    local_position=VERTEX;
}

void fragment() {
    vec2 p=abs(local_position.xy)-pane*.5+vec2(.020);
    float edge=length(max(p,vec2(.0)))+min(.0,max(p.x,p.y))-.0135;
    if(edge>.0) discard;
    vec3 c=vec3(.013,.023,.032);
    if(on) {
        vec3 ray=(to_eye*vec4(local_position,1.)).xyz;
        vec2 uv=vec2(.5)+ray.xy*focal/(-ray.z);
        vec3 head=texture(portrait,uv).rgb;
        c=head*vec3(.75,.85,.86)+vec3(.004,.008,.012);
    }
    float bevel=smoothstep(-.0038,.0,edge);
    float cut=smoothstep(-.0014,.0,edge);
    c=mix(c,vec3(.012,.016,.02),.64*bevel);
    c+=cut*vec3(.106,.152,.175);
    ALBEDO=c;
}
