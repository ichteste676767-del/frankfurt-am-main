shader_type spatial;
render_mode cull_disabled, depth_draw_never, diffuse_burley, specular_schlick_ggx;

uniform vec3 weather = vec3(.0,1.,.0);
uniform sampler2D grain : repeat_enable, filter_linear_mipmap;
varying vec3 local;

void vertex(){
    local=VERTEX;
}

void fragment(){
    vec3 n=normalize(FRONT_FACING?NORMAL:-NORMAL);
    float dist=length(VERTEX);
    float far=smoothstep(56.,142.,dist);
    float rim=pow(1.-clamp(dot(n,VIEW),.0,1.),3.);
    float day=weather.y;
    float night=1.-smoothstep(.08,.72,day);
    vec2 st=vec2(local.z+local.x,local.y);
    float mottling=texture(grain,st*vec2(.217,.116)).g;
    float drops=.0;
    if(weather.x>.01 && dist<24.){
        vec2 q=st*vec2(3.43,1.97);
        q.y+=.084*weather.z;
        drops=weather.x*smoothstep(.683,.845,texture(grain,q).b)*(1.-smoothstep(11.,24.,dist));
    }
    // Beyond the last resolvable seats, the windows read as tinted glass.
    // Warm cabin light passes through both the side windows and the helm.
    float cove=smoothstep(1.29,1.97,local.y);
    float gap=abs(fract((local.z+.966)/1.2386)-.5);
    float lamp=1.-smoothstep(.0,.44,gap);
    float lit=night*(.68+.21*mottling)*(.73+.32*cove+.52*cove*lamp);
    vec3 inside=vec3(.624,.285,.081)*lit;
    NORMAL=n;
    ALBEDO=mix(vec3(.019,.065,.082),vec3(.069,.128,.156),rim);
    ROUGHNESS=.067+.043*weather.x+.117*drops;
    METALLIC=.235;
    SPECULAR=.83;
    vec3 ray=reflect(-(mat3(INV_VIEW_MATRIX)*VIEW),mat3(INV_VIEW_MATRIX)*n);
    float shore=1.-smoothstep(.018,.21,ray.y);
    RADIANCE=vec4(vec3(.042,.083,.086)*(.14+.86*day),.74*shore);
    ALPHA=mix(.326+.494*rim+.143*drops,.91,far);
    EMISSION=inside*(.563+.31*far)*(1.-.56*rim);
}
