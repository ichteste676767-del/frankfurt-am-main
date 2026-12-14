extends RefCounted
## Same station, seen through the three low openings on the forecourt.
## Keep the original triangles, UVs and live materials. Only the index sets
## depend on the view, never the light, rain, passengers or train timetable.
const Data=preload("res://hbf/sichtdaten.gd")
const Pack=preload("res://packed.gd")
const Props=preload("res://world/props.gd")
const FORMAT={"uv":true,"rgba":true,"custom":["finish"]}
const FLAGS=Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT

var _parts: Array[GeometryInstance3D]=[]
var _view: MeshInstance3D
var _source:=PackedVector3Array()
var _normals:=PackedVector3Array()
var _uv:=PackedVector2Array()
var _colors:=PackedColorArray()
var _finish:=PackedFloat32Array()
var _indices:=PackedInt32Array()
var _valid:=true
var _shadow:=false
var _sheltered:=false

static func compatible() -> bool:
    # Each pack can also hide parts of the other one. Never apply a stale
    # index selection after a survey change or a new export of either hall.
    return FileAccess.get_sha256("res://content/hbf/empfang/empfang.pack")==Data.EMPFANG \
        and FileAccess.get_sha256("res://content/hbf/gleishalle/halle.pack")==Data.HALLE

# Read the common station layout directly, before uploading the artist's
# mesh. This avoids reading either the vertex buffer or MultiMesh back
# from the GPU. Everything outside the selection stays on its usual path.
func mesh(data: Pack,row: Dictionary) -> ArrayMesh:
    if not Data.FACES.has(row.name):
        return Props.mesh(data,FORMAT)
    var arrays:=[]
    arrays.resize(Mesh.ARRAY_MAX)
    for slot in [Mesh.ARRAY_VERTEX,Mesh.ARRAY_NORMAL,Mesh.ARRAY_TEX_UV,Mesh.ARRAY_COLOR,Mesh.ARRAY_INDEX,Mesh.ARRAY_CUSTOM0]:
        arrays[slot]=data.next()
    var full:=ArrayMesh.new()
    full.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays,[],{},FLAGS)
    var poses: Variant=row.get("instances")
    var count: int=poses.size() if poses!=null else 1
    var index: PackedInt32Array=arrays[Mesh.ARRAY_INDEX]
    var length:=ceili(index.size()*count/48.)
    var mask:=Marshalls.base64_to_raw(Data.FACES[row.name]).decompress(length,FileAccess.COMPRESSION_DEFLATE)
    if mask.size()!=length:
        _valid=false
        return full
    for i in count:
        var pose:=Transform3D.IDENTITY
        if poses!=null:
            var v: Array=poses[i]
            var point:=Vector3(v[0],v[3] if v.size()>3 else .0,v[1])
            pose=Transform3D(Basis(Vector3.UP,v[2] if v.size()>2 else .0),point)
        _append(arrays,pose,mask,index.size()*i)
    return full

func _append(a: Array,pose: Transform3D,mask: PackedByteArray,offset: int) -> void:
    var positions: PackedVector3Array=a[Mesh.ARRAY_VERTEX]
    var normals: PackedVector3Array=a[Mesh.ARRAY_NORMAL]
    var uv: PackedVector2Array=a[Mesh.ARRAY_TEX_UV]
    var colors: PackedColorArray=a[Mesh.ARRAY_COLOR]
    var finish: PackedFloat32Array=a[Mesh.ARRAY_CUSTOM0]
    var indices: PackedInt32Array=a[Mesh.ARRAY_INDEX]
    var dense:=PackedInt32Array()
    dense.resize(positions.size())
    dense.fill(-1)
    for t in range(0,indices.size(),3):
        @warning_ignore("integer_division")
        var bit: int=(offset+t)/6
        if not (mask[bit>>3] & (1<<(bit&7))):
            continue
        for j in 3:
            var src:=indices[t+j]
            var dst:=dense[src]
            if dst<0:
                dst=_source.size()
                dense[src]=dst
                _source.append(pose*positions[src])
                _normals.append(pose.basis*normals[src])
                _uv.append(uv[src])
                _colors.append(colors[src])
                var start:=src*4
                _finish.append(finish[start])
                _finish.append(finish[start+1])
                _finish.append(finish[start+2])
                _finish.append(finish[start+3])
            _indices.append(dst)

func seal(room: Node3D,material: Material,shadow: bool) -> void:
    if not _valid or _indices.is_empty():
        return
    _shadow=shadow
    for part in room.get_children():
        if part is GeometryInstance3D and Data.FACES.has(String(part.name)):
            _parts.append(part)
    var arrays:=[]
    arrays.resize(Mesh.ARRAY_MAX)
    arrays[Mesh.ARRAY_VERTEX]=_source
    arrays[Mesh.ARRAY_NORMAL]=_normals
    arrays[Mesh.ARRAY_TEX_UV]=_uv
    arrays[Mesh.ARRAY_COLOR]=_colors
    arrays[Mesh.ARRAY_INDEX]=_indices
    arrays[Mesh.ARRAY_CUSTOM0]=_finish
    var batched:=ArrayMesh.new()
    batched.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays,[],{},FLAGS)
    _view=MeshInstance3D.new()
    _view.name="Durchblick"
    _view.mesh=batched
    _view.material_override=material
    _view.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    _view.visible=false
    room.add_child(_view)
    _source.clear()
    _normals.clear()
    _uv.clear()
    _colors.clear()
    _indices.clear()
    _finish.clear()

func select(outside: bool,sheltered:=false) -> void:
    if not _view or (_view.visible==outside and _sheltered==sheltered):
        return
    _sheltered=sheltered
    _view.visible=outside
    for part in _parts:
        if _shadow:
            # Low light through a doorway needs the original geometry from
            # the light's point of view, including the sides of each column.
            part.visible=not sheltered
            part.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY if outside else GeometryInstance3D.SHADOW_CASTING_SETTING_DOUBLE_SIDED
        else:
            part.visible=not outside
