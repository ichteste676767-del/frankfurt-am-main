extends RefCounted
## Street and upper-storey fittings for the Bahnhofsviertel and city centre.
## Static decoration. Reflections follow the existing FINE_DETAIL policy.
const Pack = preload("res://packed.gd")
const Props = preload("res://world/props.gd")
const FILE := "res://content/haus/hausrelief.pack"
const STONE := "res://content/baukosten/werkstein.pack"
const DETAIL := preload("res://fx/mirror.gd").FINE_DETAIL

static func install(host: Node3D, materials: Array[ShaderMaterial]) -> void:
    if not FileAccess.file_exists(FILE):
        return
    var finish := ShaderMaterial.new()
    finish.shader = preload("res://world/hausrelief.gdshader")
    finish.set_shader_parameter("weathering",materials[0].get_shader_parameter("weathering"))
    materials.append(finish)
    _place(host,finish,FILE,"Hausrelief")
    if FileAccess.file_exists(STONE):
        _place(host,finish,STONE,"Werkstein")

static func _place(host: Node3D, finish: ShaderMaterial, path: String, label: String) -> void:
    var data := Pack.new(path)
    var group := Node3D.new()
    group.name = label
    host.add_child(group)
    var meshes := {}
    for entry in data.header.sections:
        var mesh := Props.mesh(data,{"uv":true,"rgba":true})
        mesh.surface_set_material(0,finish)
        meshes[entry[0]] = mesh
    for row in data.header.rows:
        var batch := MultiMesh.new()
        batch.transform_format = MultiMesh.TRANSFORM_3D
        batch.use_custom_data = true
        batch.mesh = meshes[row[0]]
        batch.instance_count = int(row[3])
        batch.buffer = data.next()
        var item := MultiMeshInstance3D.new()
        item.name = "%s_%d_%d" % [row[0],row[1],row[2]]
        item.multimesh = batch
        item.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
        item.layers = DETAIL
        item.visibility_range_end = float(row[4])
        item.visibility_range_end_margin = 5.
        group.add_child(item)
    assert(data.done())
