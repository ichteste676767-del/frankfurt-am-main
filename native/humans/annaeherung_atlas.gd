extends RefCounted

# A four-byte vertex channel on the street scan carries the portrait
# projection through skinning. The near mesh and its twelve expression
# targets are never modified. The 128px texture is shared across outfits.
const Packed=preload("res://packed.gd")
const ROOT="res://content/annaeherung/"
static var _ready:=false
static var _regions: Dictionary

static func _load() -> void:
    _ready=true
    if not FileAccess.file_exists(ROOT+"atlas.bin"):
        return
    var source:=Packed.new(ROOT+"atlas.bin")
    if source.header.get("version")!=1:
        return
    for entry in source.header.entries:
        var projection: PackedColorArray=source.next()
        if projection.size()==entry.points and FileAccess.file_exists(ROOT+entry.id+".webp"):
            _regions[entry.id]=[entry.far,projection]
    if not source.done():
        _regions.clear()

static func project(info: Dictionary,arrays: Array) -> void:
    if not _ready:
        _load()
    if not _regions.has(info.n) or arrays[Mesh.ARRAY_COLOR]!=null:
        return
    var cut: Array=_regions[info.n]
    var count: int=arrays[Mesh.ARRAY_VERTEX].size()
    if cut[0]!=info.surfaces.far.length or count<cut[1].size():
        return
    var projection: PackedColorArray=cut[1]
    # Appended accessory vertices get zero coverage. The original scan
    # and every other instance retain the untouched projection.
    if count>projection.size():
        projection=projection.duplicate()
        projection.resize(count)
    arrays[Mesh.ARRAY_COLOR]=projection

static func bind(mat: ShaderMaterial,info: Dictionary) -> void:
    if _regions.has(info.n) and _regions[info.n][0]==info.surfaces.far.length:
        mat.set_shader_parameter("far_portrait",Packed.texture(ROOT+info.n+".webp"))
