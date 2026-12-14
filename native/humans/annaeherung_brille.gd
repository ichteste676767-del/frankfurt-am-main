extends RefCounted

# A single small sidecar holds only the missing rigid frames. Appending
# before the distance index buffers are built keeps one skinned draw per
# walker and preserves hats and bags on the four combined designs.
const Packed=preload("res://packed.gd")
const PATH="res://content/annaeherung/brille.bin"
static var _frames: Dictionary

static func include_frames(book: Dictionary,channels: Array) -> void:
    if not FileAccess.file_exists(PATH):
        return
    var source:=Packed.new(PATH)
    if source.header.get("version")!=1:
        return
    var frames: Dictionary
    for entry: Dictionary in source.header.frames:
        var patch: Array=[]
        patch.resize(Mesh.ARRAY_MAX)
        for channel in channels:
            patch[channel]=source.next()
        var id: String=entry.id
        var slot:=int(entry.slot)
        if not book.has(id) or slot<0 or slot>=book[id].size() or book[id][slot]!=entry.look:
            continue
        if patch[Mesh.ARRAY_VERTEX].size()!=entry.points or patch[Mesh.ARRAY_INDEX].size()!=entry.tri*3:
            continue
        frames[id+"_"+str(slot)+"f.schnitt"]={"entry":entry,"patch":patch}
    if not source.done():
        return
    _frames=frames
    for frame in frames.values():
        var entry: Dictionary=frame.entry
        var look: Array=book[entry.id][int(entry.slot)]
        look[3]+=entry.points
        look[4]+=entry.tri

static func frame_for(path: String,info: Dictionary) -> Dictionary:
    var frame: Dictionary=_frames.get(path.get_file(),{})
    if not frame.is_empty():
        var entry: Dictionary=frame.entry
        if entry.id!=info.n or entry.body!=info.surfaces.body.length or entry.far!=info.surfaces.far.length:
            return {}
    return frame

static func append_frame(frame: Dictionary,a: Array,channels: Array) -> void:
    if frame.entry.base!=a[Mesh.ARRAY_VERTEX].size():
        return
    for channel in channels:
        a[channel].append_array(frame.patch[channel])
