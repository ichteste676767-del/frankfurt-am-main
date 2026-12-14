extends RefCounted
## Each connected pane gets its own metre-space coordinates, including the
## fanlights above the arches. Keep all panes in the original single draw.
static func prepare(landmarks,blocks,street) -> void:
    if DisplayServer.get_name()=="headless" or not landmarks.materials.has("glass"):
        return
    var glass: ShaderMaterial=landmarks.materials.glass
    glass.set_shader_parameter("rooms",blocks.texture_atlas("rooms"))
    const PUB:="res://content/haus/wirtschaft.jpg"
    if FileAccess.file_exists(PUB):
        glass.set_shader_parameter("tavern",preload("res://packed.gd").texture(PUB))
        glass.set_shader_parameter("has_tavern",true)
    street.bind_surface(glass)
    for name_ in ["ostzeile","roemer","hauptwache","oper"]:
        if not landmarks.places.has(name_):
            continue
        for item in landmarks.places[name_].get_children():
            if item is MeshInstance3D and item.material_override==glass:
                _panes(item,street,name_=="ostzeile")

static func _root(links: PackedInt32Array,id: int) -> int:
    while links[id]!=id:
        links[id]=links[links[id]]
        id=links[id]
    return id

static func _panes(item: MeshInstance3D,street,taverns: bool) -> void:
    var geo:=item.mesh.surface_get_arrays(0)
    var pos: PackedVector3Array=geo[Mesh.ARRAY_VERTEX]
    var normal: PackedVector3Array=geo[Mesh.ARRAY_NORMAL]
    var tris: PackedInt32Array=geo[Mesh.ARRAY_INDEX]
    var links:=PackedInt32Array()
    # The survey can repeat the same corner once per triangle. Join those
    # copies before computing bounds, or an arch gets a room per triangle.
    # Never join panes on opposite sides of a wall.
    var corners: Dictionary={}
    for i in pos.size():
        var old: int=corners.get(pos[i],-1)
        if old>=0 and normal[i].dot(normal[old])>.9999:
            links.append(old)
        else:
            links.append(i)
            corners[pos[i]]=i
    for k in range(0,tris.size(),3):
        var first:=_root(links,tris[k])
        links[_root(links,tris[k+1])]=first
        links[_root(links,tris[k+2])]=first
    var boxes: Dictionary={}
    var coords:=PackedVector2Array()
    for i in pos.size():
        var group:=_root(links,i)
        links[i]=group
        var side:=Vector3.UP.cross(normal[group]).normalized()
        var p:=Vector2(pos[i].dot(side),pos[i].y)
        coords.append(p)
        var bounds: Rect2=boxes.get(group,Rect2(p,Vector2.ZERO))
        boxes[group]=bounds.expand(p)
    # Adjacent arches in each pub look into the same dining room. Distinct
    # facades have different normals and pane widths in the original survey.
    var dining_rooms: Dictionary={}
    if taverns:
        for id: int in boxes:
            var bay: Rect2=boxes[id]
            if normal[id].x<-.93 and bay.end.y<3.65 and bay.size.y>1.8:
                var room:=bay
                for other: int in boxes:
                    var q: Rect2=boxes[other]
                    if normal[id].dot(normal[other])>.99999 and absf(q.size.x-bay.size.x)<.035 and absf(q.end.y-bay.end.y)<.035:
                        room=room.merge(q)
                dining_rooms[id]=room
    var extra:=PackedFloat32Array()
    extra.resize(pos.size()*4)
    for i in pos.size():
        var group:=links[i]
        var b: Rect2=boxes[group]
        if b.size.x<.32 or b.size.y<.56 or absf(normal[group].y)>.29:
            continue
        var q:=coords[i]-b.position
        var dining:=dining_rooms.has(group)
        if dining and i==group and street.field:
            var n:=normal[group]
            var at:=item.to_global(pos[group]+Vector3.UP.cross(n).normalized()*(b.size.x*.5-q.x))
            at.y=1.94
            street.add_source(at+n*.54,Vector3(n.x,-.42,n.z).normalized(),Color("ffb473"),1.26)
        if dining:
            b=dining_rooms[group]
            q=coords[i]-b.position
        extra[i*4]=q.x
        extra[i*4+1]=q.y
        extra[i*4+2]=b.size.x
        extra[i*4+3]=-b.size.y if dining else b.size.y
    geo[Mesh.ARRAY_CUSTOM0]=extra
    var mesh:=ArrayMesh.new()
    mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,geo,[],{},Mesh.ARRAY_CUSTOM_RGBA_FLOAT<<Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT)
    item.mesh=mesh
