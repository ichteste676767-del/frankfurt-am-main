shader_type spatial;
render_mode cull_disabled, depth_draw_never, skip_vertex_transform, diffuse_lambert, specular_disabled;

uniform sampler2D flecks : repeat_enable, filter_linear_mipmap;
uniform vec2 flight_time; // local pool clock, daylight
varying flat vec4 drop;
varying flat vec2 foam_uv;

void vertex() {
    float radius=length(MODEL_MATRIX[0].xyz);
    vec3 speed=INSTANCE_CUSTOM.xyz;
    float elapsed=flight_time.x-INSTANCE_CUSTOM.w;
    float t=max(0.,elapsed);
    float cloud=smoothstep(.026,.12,radius);
    float drag=1.+(.16+.96*cloud)*t;
    vec3 flight=speed*vec3(t/drag,t,t/drag)-vec3(.0,4.905*t*t,.0);
    vec3 world=MODEL_MATRIX[3].xyz+flight;
    vec3 center=(VIEW_MATRIX*vec4(world,1.)).xyz;
    vec3 motion=speed*vec3(1./(drag*drag),1.,1./(drag*drag))-vec3(.0,9.81*t,.0);
    vec2 axis=(mat3(VIEW_MATRIX)*motion).xy;
    float rate=length(axis);
    axis=rate>.001 ? axis/rate : vec2(.0,1.);
    vec2 flank=vec2(axis.y,-axis.x);
    float spread=radius*(1.+cloud*t*1.53);
    float stretch=spread*(1.38+.35*cloud)+min(.041,.003*rate);
    vec2 jitter=fract(MODEL_MATRIX[3].xz*vec2(17.119,43.53));
    center.xy+=2.*(flank*VERTEX.x*spread+axis*VERTEX.y*stretch);
    VERTEX=center;
    NORMAL=normalize(mat3(VIEW_MATRIX)*vec3(.0,1.,.0)+vec3(0.,0.,.49));
    float remaining=2.*speed.y/9.81-t+.026;
    float fade=smoothstep(.0,.026,elapsed)*smoothstep(.0,.105,remaining);
    fade*=smoothstep(.24,1.22,-center.z);
    drop=vec4(cloud,fade,jitter.x,radius);
    foam_uv=jitter+vec2(.115,-.23)*t;
}

void fragment() {
    vec2 q=2.*UV-1.;
    float d=1.-dot(q,q);
    if (d<=.0 || drop.y<.001) discard;
    float cloud=drop.x;
    float coverage=smoothstep(.0,.68,d);
    if (drop.w>.022) {
        vec3 noise=texture(flecks,foam_uv+UV*(.17+.28*cloud)).rgb;
        float film=.38*noise.g+.25*noise.b+.37*noise.r;
        float broken=smoothstep(.31,.67,film+.19*d-.064);
        coverage=mix(coverage,d*broken,clamp(.8+cloud,.0,1.));
    }
    float light=flight_time.y;
    ALBEDO=COLOR.rgb*(.54+.26*drop.z+.2*d);
    ROUGHNESS=.84;
    EMISSION=COLOR.rgb*(.056+.19*light)*(.73+.37*coverage);
    ALPHA=COLOR.a*coverage*drop.y;
}
