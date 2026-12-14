extends RefCounted

# Alternative index buffers alone still skin every original vertex with
# all twelve expressions. Build one dense, shared stream per scan from
# the *finished* portrait, including skin calibration and sewn attributes.
const Packed=preload("res://packed.gd")
const ROOT="res://content/silhouette/"
# Pad the live joint hull by the longest weighted rest offset on the
# 16 scans (0.384 m), including all 190 accessory meshes (0.469 m).
# Fixed inner bounds keep ordinary stride cycles stable at frustum edges.
const JOINTS:=AABB(Vector3(-.415,-.07,-.59),Vector3(.83,2.05,1.18))
const PAD:=.51
static var enabled:=not OS.has_environment("ASTRA_NO_SILHOUETTE")
var scan: ArrayMesh
var mid: Dictionary
var _mask: PackedFloat32Array
var _shade: PackedFloat32Array
var _source: Dictionary
var _far: Dictionary
var _base:=0
var _points:=0

func _init(info: Dictionary) -> void:
    var file: String=ROOT+info.n+".bin"
    if not enabled or not FileAccess.file_exists(file):
        return
    var data:=Packed.new(file)
    var h:=data.header
    var s: Dictionary=info.surfaces
    if h.get("v")!=2 or h.get("id")!=info.n or h.get("sizes")!=[s.body.length,s.face.length,s.far.length]:
        return
    var patch:=FileAccess.open("res://content/people/portraet/"+info.n+".form",FileAccess.READ)
    if not patch or patch.get_length()!=h.get("patch"):
        return
    var cuts: Dictionary
    for part in ["body","face"]:
        var ids: PackedInt32Array=data.next()
        var tri: PackedInt32Array=data.next()
        var section: Dictionary=h[part]
        if ids.size()!=section.used or tri.size()!=3*section.tri or ids.is_empty() or tri.is_empty():
            return
        cuts[part]=[section,ids,tri]
    _base=int(s.far.faces)*3
    _points=int(s.far.points)
    var levels: Dictionary
    var previous:=_base
    for layer in h.levels:
        var tri: PackedInt32Array=data.next()
        if tri.size()!=3*layer.faces or tri.is_empty() or tri.size()>=previous:
            return
        levels[float(layer.key)]=tri
        previous=tri.size()
    _shade=data.next()
    if data.done() and _shade.size()==_points:
        _source=cuts
        _far=levels

func available() -> bool:
    return not _far.is_empty()

# Combined outfits append their own triangles after the unchanged scan.
# Retain the entire accessory section in every index buffer.
func distant(arrays: Array) -> Dictionary:
    if _far.is_empty():
        return {}
    var tri: PackedInt32Array=arrays[Mesh.ARRAY_INDEX]
    var count: int=arrays[Mesh.ARRAY_VERTEX].size()
    var zones: PackedFloat32Array=arrays[Mesh.ARRAY_CUSTOM0]
    if zones.size()!=count*4:
        return {}
    if tri.size()==_base and count==_points:
        if _mask.is_empty():
            _mask=zones.duplicate()
            for i in _points:
                _mask[4*i+2]=_shade[i]
            _shade.clear()
        arrays[Mesh.ARRAY_CUSTOM0]=_mask
        return _far
    if tri.size()<=_base or count<=_points or _mask.is_empty():
        return {}
    var merged:=_mask.duplicate()
    merged.append_array(zones.slice(_points*4))
    arrays[Mesh.ARRAY_CUSTOM0]=merged
    var extra:=tri.slice(_base)
    var result: Dictionary
    for key in _far:
        var layer: PackedInt32Array=_far[key].duplicate()
        layer.append_array(extra)
        result[key]=layer
    return result

static func _vectors(source: PackedVector3Array,ids: PackedInt32Array) -> PackedVector3Array:
    var out:=PackedVector3Array()
    out.resize(ids.size())
    for i in ids.size():
        out[i]=source[ids[i]]
    return out

static func _select(a: Array,ids: PackedInt32Array) -> Array:
    var out:=[]
    out.resize(Mesh.ARRAY_MAX)
    out[Mesh.ARRAY_VERTEX]=_vectors(a[Mesh.ARRAY_VERTEX],ids)
    out[Mesh.ARRAY_NORMAL]=_vectors(a[Mesh.ARRAY_NORMAL],ids)
    if a[Mesh.ARRAY_TEX_UV]==null:
        return out
    var uv: PackedVector2Array=a[Mesh.ARRAY_TEX_UV]
    var dst:=PackedVector2Array()
    dst.resize(ids.size())
    for i in ids.size():
        dst[i]=uv[ids[i]]
    out[Mesh.ARRAY_TEX_UV]=dst
    if a[Mesh.ARRAY_COLOR]!=null:
        var colors: PackedColorArray=a[Mesh.ARRAY_COLOR]
        var pigment:=PackedColorArray()
        pigment.resize(ids.size())
        for i in ids.size():
            pigment[i]=colors[ids[i]]
        out[Mesh.ARRAY_COLOR]=pigment
    for slot in [Mesh.ARRAY_BONES,Mesh.ARRAY_WEIGHTS,Mesh.ARRAY_CUSTOM0,Mesh.ARRAY_CUSTOM1,Mesh.ARRAY_CUSTOM2,Mesh.ARRAY_CUSTOM3]:
        if a[slot]==null:
            continue
        if slot==Mesh.ARRAY_BONES:
            var joints: PackedInt32Array=a[slot]
            var bones:=PackedInt32Array()
            bones.resize(ids.size()*4)
            for i in ids.size():
                var j:=ids[i]*4
                bones[4*i]=joints[j]
                bones[4*i+1]=joints[j+1]
                bones[4*i+2]=joints[j+2]
                bones[4*i+3]=joints[j+3]
            out[slot]=bones
        elif a[slot] is PackedByteArray:
            var raw: PackedByteArray=a[slot]
            var mask:=raw.to_int32_array()
            var cut:=PackedInt32Array()
            cut.resize(ids.size())
            for i in ids.size():
                cut[i]=mask[ids[i]]
            out[slot]=cut.to_byte_array()
        else:
            var source: PackedVector4Array=a[slot].to_byte_array().to_vector4_array()
            var values:=PackedVector4Array()
            values.resize(ids.size())
            for i in ids.size():
                values[i]=source[ids[i]]
            out[slot]=values.to_byte_array().to_float32_array()
    return out

func prepare(part: String,base: ArrayMesh,a: Array,shapes: Array[Array],flags: int) -> void:
    # Keep non-street uses of the same model (e.g. the stadium) on
    # their original surface, including its original LOD policy.
    if part=="far" and available():
        scan=ArrayMesh.new()
        var far:=a.duplicate()
        var lods:=distant(far)
        scan.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,far,[],lods,flags)
        scan.surface_set_material(0,base.surface_get_material(0))
    if not _source.has(part):
        return
    var cut: Array=_source[part]
    _source.erase(part)
    if cut[0].points!=a[Mesh.ARRAY_VERTEX].size() or 3*cut[0].faces!=a[Mesh.ARRAY_INDEX].size():
        return
    var data:=_select(a,cut[1])
    data[Mesh.ARRAY_INDEX]=cut[2]
    var mesh:=ArrayMesh.new()
    mesh.blend_shape_mode=base.blend_shape_mode
    var expressions: Array[Array]=[]
    for i in shapes.size():
        mesh.add_blend_shape(base.get_blend_shape_name(i))
        expressions.append(_select(shapes[i],cut[1]))
    mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,data,expressions,{},flags)
    mesh.surface_set_material(0,base.surface_get_material(0))
    mid[part]=mesh
