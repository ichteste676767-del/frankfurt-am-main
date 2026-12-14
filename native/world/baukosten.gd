extends RefCounted
## Occlusion and frustum tests operate on a whole MultiMesh. Divide only
## the densest survey tiles, following the streets instead of the tile grid.
## The optional index refers to 16-float instance records after shop, arcade
## and station cut-outs. No vertices, materials or LODs are substituted.
const Pack = preload("res://packed.gd")
const PATH := "res://content/baukosten/fassaden.pack"
var _sections := {}

func _init() -> void:
    if not FileAccess.file_exists(PATH):
        return
    var file := Pack.new(PATH)
    for row in file.header.rows:
        _sections[row[0]] = [int(row[1])*16,row[2],file.next()]
    assert(file.done())

func split(key: String, data: PackedFloat32Array) -> Array:
    var info: Array = _sections.get(key,[])
    if info.is_empty() or data.size()!=info[0]:
        return []
    var hash_ := HashingContext.new()
    hash_.start(HashingContext.HASH_SHA256)
    hash_.update(data.to_byte_array())
    if hash_.finish().hex_encode()!=info[1]:
        return []
    var runs: PackedInt32Array = info[2]
    var parts := []
    var i := 0
    var total := 0
    while i<runs.size():
        var extra := runs[i]*.01
        var end := i+2+runs[i+1]
        var b := PackedFloat32Array()
        for j in range(i+2,end,2):
            b.append_array(data.slice(16*runs[j],16*(runs[j]+runs[j+1])))
        total += b.size()
        parts.append([b,extra])
        i = end
    assert(total==data.size())
    return parts

static func assign(item: MultiMeshInstance3D, mesh: Mesh, buffer: PackedFloat32Array) -> void:
    var mm := MultiMesh.new()
    mm.transform_format = MultiMesh.TRANSFORM_3D
    mm.use_custom_data = true
    mm.mesh = mesh
    mm.instance_count = buffer.size()/16
    mm.buffer = buffer
    item.multimesh = mm

static func add_part(parent: MultiMeshInstance3D, mesh: Mesh, part: Array, reach: float) -> void:
    var item := MultiMeshInstance3D.new()
    assign(item,mesh,part[0])
    item.layers = parent.layers
    item.cast_shadow = parent.cast_shadow
    # Godot measures range from the new centre. The extra radius encloses
    # the complete original sphere, including visibility hysteresis.
    item.visibility_range_end = reach+part[1]
    item.visibility_range_end_margin = parent.visibility_range_end_margin
    parent.add_child(item)

func fit(item: MultiMeshInstance3D, mesh: Mesh, key: String, data: PackedFloat32Array) -> void:
    var parts := split(key,data) if item.visible else []
    if parts.is_empty():
        assign(item,mesh,data)
        return
    var reach := item.visibility_range_end
    assign(item,mesh,parts[0][0])
    item.visibility_range_end = reach+parts[0][1]
    for i in range(1,parts.size()):
        add_part(item,mesh,parts[i],reach)
