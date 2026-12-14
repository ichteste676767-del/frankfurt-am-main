extends RefCounted

const Packed=preload("res://packed.gd")

# Keep old content caches playable. Do not mix the index buffers from a
# previous cut of the clothing with the current rig or face patch.
static func levels(part: String,info: Dictionary) -> Dictionary:
    if part!="body":
        return {}
    var file: String="res://content/people/stoff/"+info.n+".bin"
    if not FileAccess.file_exists(file):
        return {}
    var data:=Packed.new(file)
    var h:=data.header
    var body: Dictionary=info.surfaces.body
    if h.get("version")!=1 or h.get("id")!=info.n or h.get("size")!=body.length or h.get("points")!=body.points or h.get("faces")!=body.faces:
        return {}
    var result:={}
    var previous: int=int(body.faces)*3
    for level in h.levels:
        var indices: PackedInt32Array=data.next()
        if indices.size()!=int(level.faces)*3 or indices.is_empty() or indices.size()>=previous:
            return {}
        previous=indices.size()
        result[float(level.key)]=indices
    return result if data.done() else {}
