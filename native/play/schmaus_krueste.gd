extends RefCounted
## Detail smaller than the triangles. Coordinates stay attached to the
## sandwich as the arms lift it. Only the edible part uses this material.
const CODE:="""
shader_type spatial;
render_mode cull_back, diffuse_burley, specular_schlick_ggx;
varying vec3 local;
varying vec3 object_normal;
uniform float height = 0.1;
uniform float crust = 1.0;

float hash(vec2 p) {
    vec3 n=fract(vec3(p.x,p.y,p.x)*vec3(.1031,.1030,.0973));
    n+=dot(n,n.yzx+33.33);
    return fract((n.x+n.y)*n.z);
}
float grain(vec2 p) {
    vec2 i=floor(p);
    vec2 f=fract(p);
    f=f*f*(3.0-2.0*f);
    return mix(mix(hash(i),hash(i+vec2(1.,0.)),f.x),
               mix(hash(i+vec2(0.,1.)),hash(i+vec2(1.)),f.x),f.y);
}
void vertex() {
    local=VERTEX;
    object_normal=NORMAL;
}
void fragment() {
    vec2 p=(local.xz+local.y*vec2(.55,.78))*1000.;
    vec3 pigment=COLOR.rgb;
    float scale=clamp(height,.023,.20);
    float y=clamp(local.y/scale,0.,1.);
    float clarity=1.-smoothstep(.42,1.48,length(fwidth(p)));
    float fleck=grain(p*1.14);
    float spot=grain(p*.32);
    float toast=grain(p*.084);
    float soft=grain(p*.031);
    float tan=smoothstep(.35,.76,pigment.r)*(1.-smoothstep(.39,.72,pigment.b));
    float warm=tan*crust;
    float noise=(.25+warm*.39)*(spot-.49)+.23*(toast-.52)+clarity*(fleck-.5)*.49;
    vec3 dye=pigment*(.985+noise);
    float burn=smoothstep(.47,.95,toast*.77+soft*.34+.21*(spot-.54));
    dye=mix(dye,dye*vec3(.73,.38,.19),burn*warm);
    float cavities=smoothstep(.68,.92,fleck)*clarity;
    dye*=1.-.41*cavities;
    float shadow=mix(.63,1.,smoothstep(.0,.42,y));
    float face=mix(.61,1.,smoothstep(-.7,.62,object_normal.y));
    ALBEDO=max(dye,vec3(.001))*shadow*face;
    AO=mix(.59,1.,smoothstep(.01,.4,y));
    ROUGHNESS=clamp(.38+.28*warm+.15*(spot-.5)+.22*crust,.26,.88);
    SPECULAR=.41;
}
"""
static var _shader: Shader

static func finish(level: float,h: float) -> ShaderMaterial:
    if not _shader:
        _shader=Shader.new()
        _shader.code=CODE
    var m:=ShaderMaterial.new()
    m.shader=_shader
    m.set_shader_parameter("crust",level)
    m.set_shader_parameter("height",h)
    return m
