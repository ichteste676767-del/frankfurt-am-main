extends MultiMeshInstance3D
## Match the people shader's room irradiance on cloth and small objects.
## The moving contact patches share one draw, including across shop bays.
const FINISH:="""
shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;
#include "res://fx/innenlicht.gdshaderinc"
uniform float nap;
uniform float metal;
uniform float rough;
varying vec4 light_field;

void vertex() {
    vec3 n=normalize(MODEL_NORMAL_MATRIX*NORMAL);
    light_field=ffm_people((MODEL_MATRIX*vec4(VERTEX,1.)).xyz,n);
}
void fragment() {
    vec3 color=COLOR.rgb;
    if(nap>.0){
        vec2 st=UV*vec2(1567.,1249.);
        float fade=1.-smoothstep(.75,3.8,max(fwidth(st.x),fwidth(st.y)));
        float fibre=sin(st.x+sin(st.y))*sin(st.y*.74)*fade;
        float pleat=sin(UV.x*91.+sin(UV.y*26.))*sin(UV.x*52.-UV.y*12.);
        float rim=1.-abs(dot(NORMAL,VIEW));
        color*=1.+nap*(fibre*.12+pleat*.086-.09);
        color+=vec3(.039,.032,.024)*rim*rim*nap;
    }
    IRRADIANCE=light_field;
    ALBEDO=color;
    ROUGHNESS=rough;
    METALLIC=metal;
    SPECULAR=.33;
    AO=.8;
    AO_LIGHT_AFFECT=.19;
}
"""
const CONTACT:="""
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;
void fragment() {
    vec2 p=abs(UV*2.-1.);
    float edge=pow(p.x,4.)+pow(p.y,4.);
    ALBEDO=vec3(.014,.007,.004);
    ALPHA=COLOR.a*(1.-smoothstep(.02,1.,edge));
}
"""
const RADIUS:={
    "grill":Vector2(.248,.183),"obst":Vector2(.119,.112),
    "cafe":Vector2(.154,.121),
    "friseur":Vector2(.246,.102),"mode":Vector2(.267,.184),
    "salon":Vector2(.085,.079),"vinyl":Vector2(.352,.353),
    "nacht":Vector2(.203,.167),"kiosk":Vector2(.256,.19),
    "local":Vector2(.087,.132)
}
var _shader:=Shader.new()
var _index:=0
var _materials: Dictionary={}

func finish(rough: float,metal: float,nap: float) -> ShaderMaterial:
    var key:=Vector3(rough,metal,nap)
    if not _materials.has(key):
        if _shader.code.is_empty():
            _shader.code=FINISH
        var mat:=ShaderMaterial.new()
        mat.shader=_shader
        mat.set_shader_parameter("rough",rough)
        mat.set_shader_parameter("metal",metal)
        mat.set_shader_parameter("nap",nap)
        _materials[key]=mat
    return _materials[key]

func setup() -> void:
    var shade:=ShaderMaterial.new()
    shade.shader=Shader.new()
    shade.shader.code=CONTACT
    var plane:=PlaneMesh.new()
    plane.size=Vector2.ONE
    plane.material=shade
    multimesh=MultiMesh.new()
    multimesh.transform_format=MultiMesh.TRANSFORM_3D
    multimesh.use_colors=true
    multimesh.mesh=plane
    multimesh.instance_count=RADIUS.size()
    multimesh.visible_instance_count=0
    cast_shadow=SHADOW_CASTING_SETTING_OFF
    layers=1<<15
    name="Auflage"

func apply_to(h) -> void:
    var accessory: bool=h.role in ["flirt","local","salon","friseur","nacht"]
    var heavy: bool=h.role in ["grill","obst","mode","kiosk","cafe"]
    h.parts.workwear.material_override=finish(.27,.54,.0) if accessory else (finish(.81,.0,.93) if heavy else finish(.39,.21,.0))
    if h.item:
        var mat:=finish(.63,.0,.0)
        if h.role in ["vinyl","local"]: mat=finish(.31,.03,.0)
        if h.role=="salon": mat=finish(.33,.51,.0)
        if h.role=="cafe": mat=finish(.22,.04,.0)
        if h.role in ["mode","grill"]: mat=finish(.79,.0,.78)
        if h.role=="kiosk": mat=h.item.newsprint()
        h.item.material_override=mat

func contact(h) -> void:
    if not h.item or h._quality>=2:
        return
    var where: Vector3=h.item.position
    var lift:=absf(where.y-h.bench.y)+absf(where.z-h.bench.z)*.18
    if lift>.093:
        return
    var scale2: Vector2=RADIUS[h.role]
    var fade: float=1.-smoothstep(.004,.093,lift)
    where.y=h.bench.y+.0018
    var base:=Basis(Vector3.UP,h.item.rotation.y).scaled_local(Vector3(scale2.x,1.,scale2.y))
    multimesh.set_instance_transform(_index,h.global_transform*Transform3D(base,where))
    multimesh.set_instance_color(_index,Color(1.,1.,1.,.51*fade))
    _index+=1

func show_contacts() -> void:
    multimesh.visible_instance_count=_index
    _index=0
