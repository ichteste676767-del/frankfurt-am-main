extends MeshInstance3D
## A case is one surface at each distance, regardless of hardware, paper,
## flowers or fabric. All instances use the same material and mesh buffers.
const SOURCE="res://content/hbf/reisende/gepaeck.bin"
static var models: Dictionary
var kind: String
var distant:=false

static func _load_set() -> void:
    var file:=preload("res://packed.gd").new(SOURCE)
    var mat:=ShaderMaterial.new()
    mat.shader=preload("res://hbf/pendler/gepaeck.gdshader")
    for key: String in file.header.models:
        var a:=[]
        a.resize(Mesh.ARRAY_MAX)
        for channel in [Mesh.ARRAY_VERTEX,Mesh.ARRAY_NORMAL,Mesh.ARRAY_TEX_UV,Mesh.ARRAY_COLOR,Mesh.ARRAY_INDEX]:
            a[channel]=file.next()
        var item:=ArrayMesh.new()
        item.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,a)
        item.surface_set_material(0,mat)
        models[key]=item

func fit(what: String,color: Color) -> void:
    if models.is_empty():
        _load_set()
    kind=what
    layers=1<<15
    set_instance_shader_parameter("dye",color)
    detail(true)

func detail(far: bool) -> void:
    if far==distant and mesh:
        return
    distant=far
    mesh=models[kind+("_far" if far else "")]
    cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF if far else GeometryInstance3D.SHADOW_CASTING_SETTING_ON
