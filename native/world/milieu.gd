extends Node3D
## Shopfronts and matchday flags are static cell meshes. They neither
## register physics bodies nor take part in the second, reflected pass.
const Pack=preload("res://packed.gd")
const Props=preload("res://world/props.gd")
const DIR="res://content/milieu/"
const SHADE="""
shader_type spatial;
render_mode unshaded,blend_mix,depth_draw_never,shadows_disabled;
void fragment() {
    vec2 p=UV*2.-1.;
    ALBEDO=vec3(.008,.006,.004);
    ALPHA=.76*exp(-4.3*dot(p,p))*(1.-smoothstep(27.,43.,length(VERTEX)));
}
"""
var solid:=ShaderMaterial.new()
var shade:=ShaderMaterial.new()
var weather:=Vector2.INF
var stats: Dictionary
var _planted:=false

func _material(row: Dictionary) -> ShaderMaterial:
    return shade if row.key.begins_with("Kontakt") else solid

func setup() -> void:
    solid.shader=preload("res://world/milieu.gdshader")
    solid.set_shader_parameter("atlas",Pack.texture(DIR+"anschlag.webp"))
    var shadow:=Shader.new()
    shadow.code=SHADE
    shade.shader=shadow
    var street:=Props.build(self,DIR+"viertel.area",_material,false)
    stats=street.get_meta("details")
    for item: MeshInstance3D in street.get_children():
        item.layers=preload("res://fx/mirror.gd").FINE_DETAIL

# Share existing leaf atlases and the exact wind, rain and light parameters
# of the forest. Cells hold transforms only, with no collision or scripts.
func _plant(forest: Node) -> void:
    var stream:=Pack.new(DIR+"saum.bin")
    for key: String in stream.header["keys"]:
        var buffer: PackedFloat32Array=stream.next()
        var bed:=MultiMesh.new()
        bed.transform_format=MultiMesh.TRANSFORM_3D
        bed.mesh=forest._meshes[key]
        bed.instance_count=floori(buffer.size()/12.)
        bed.buffer=buffer
        var left:=floorf(buffer[3]/64.)*64.
        var top:=floorf(buffer[11]/64.)*64.
        bed.custom_aabb=AABB(Vector3(left-3.,-.25,top-3.),Vector3(70.,3.8,70.))
        var item:=MultiMeshInstance3D.new()
        item.layers=preload("res://fx/mirror.gd").FINE_DETAIL
        item.multimesh=bed
        item.extra_cull_margin=.57
        item.visibility_range_end=132. if key.begins_with("bush") else 61.
        item.visibility_range_end_margin=7.
        item.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
        add_child(item)
    assert(stream.done())
    _planted=true

func tick(_dt: float,_cam: Vector3,_player: Vector3,rain: float,daylight: float) -> void:
    if not _planted and _cam.z>3400. and "sectors" in get_parent() and get_parent().sectors.has("baum"):
        _plant(get_parent().sectors.baum)
    var state:=Vector2(rain,daylight)
    if state.distance_squared_to(weather)>.000001:
        solid.set_shader_parameter("rain",rain)
        solid.set_shader_parameter("daylight",daylight)
        weather=state
