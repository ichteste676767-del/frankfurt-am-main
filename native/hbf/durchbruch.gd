extends RefCounted
## Cut at load time, before creating the visible, collision and occlusion
## resources. Changes refer to the index order after Hausleben.eaves.
const Pack = preload("res://packed.gd")
const Props = preload("res://world/props.gd")
const SLOTS := [Mesh.ARRAY_VERTEX, Mesh.ARRAY_NORMAL, Mesh.ARRAY_TEX_UV, Mesh.ARRAY_TEX_UV2, Mesh.ARRAY_COLOR]
var _patch := Pack.new("res://content/hbf/schnitt/haus.pack")
var _tile := 0

static func _matches(fields: Array, signature: String) -> bool:
    var digest := HashingContext.new()
    digest.start(HashingContext.HASH_SHA256)
    for data in fields:
        digest.update(data.to_byte_array())
    if digest.finish().hex_encode() == signature:
        return true
    push_error("Hausdaten am Hauptbahnhof geändert. Bitte node tools/native/hbf-durchbruch.mjs ausführen.")
    return false

static func _without(data: Variant, removed: PackedInt32Array) -> Variant:
    # Offsets are sorted descending. Moving the last triangle into a gap
    # never clobbers a pending cut or renumbers a shared survey vertex.
    var n: int = data.size()
    for i: int in removed:
        n -= 3
        for k in 3:
            data[i+k] = data[n+k]
    data.resize(n)
    return data

func facade(source: Pack) -> ArrayMesh:
    # Work on raw arrays, avoiding a GPU readback or a second quantization.
    var a := []
    a.resize(Mesh.ARRAY_MAX)
    for slot in [Mesh.ARRAY_VERTEX, Mesh.ARRAY_NORMAL, Mesh.ARRAY_TEX_UV, Mesh.ARRAY_COLOR, Mesh.ARRAY_INDEX, Mesh.ARRAY_CUSTOM0]:
        a[slot] = source.next()
    var spec: Dictionary = _patch.header.facade
    var vertices: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
    var indices: PackedInt32Array = a[Mesh.ARRAY_INDEX]
    if _matches([vertices,indices],spec.hash):
        for i: int in _patch.next():
            vertices[i].y = spec.lintel
        for i: int in _patch.next():
            vertices[i].x = spec.end
        a[Mesh.ARRAY_VERTEX] = vertices
        a[Mesh.ARRAY_INDEX] = _without(indices,_patch.next())
    else:
        _patch.skip(3)
    var mesh := ArrayMesh.new()
    var flags := Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT
    mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,a,[],{},flags)
    return mesh

func distant(station: Node3D, material: ShaderMaterial) -> void:
    # Hide the empty interior when the local station is switched off.
    # Only the six triangles behind the doors, never a camera collider.
    var item := MeshInstance3D.new()
    item.name = "Fernglas"
    item.mesh = Props.mesh(_patch,{"uv":true,"rgba":true,"custom":["finish"]})
    item.material_override = material
    item.visibility_range_begin = 86.
    item.visibility_range_begin_margin = 5.
    item.visibility_range_end = 980.
    item.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    station.add_child(item)

func _replace(data: Variant) -> Variant:
    var result: Variant = _without(data,_patch.next())
    result.append_array(_patch.next())
    return result

func cut(row: Array, arrays: Array, faces: PackedVector3Array, opaque: PackedInt32Array) -> Array:
    if _tile == _patch.header.tiles.size():
        return [faces,opaque]
    var spec: Dictionary = _patch.header.tiles[_tile]
    if row[0] != spec.x or row[1] != spec.z:
        return [faces,opaque]
    _tile += 1
    if not _matches([arrays[Mesh.ARRAY_VERTEX],arrays[Mesh.ARRAY_INDEX],faces,opaque],spec.hash):
        _patch.skip(11)
        return [faces,opaque]
    for slot in SLOTS:
        arrays[slot].append_array(_patch.next())
    arrays[Mesh.ARRAY_INDEX] = _replace(arrays[Mesh.ARRAY_INDEX])
    return [_replace(faces),_replace(opaque)]

func ready() -> bool:
    return _patch.done() and _tile == _patch.header.tiles.size()
