extends RefCounted
## The round upper storeys of the surveyed Main Tower include internal
## fire walls and overlapping office panes. Only the inhabited floor has
## a view from inside. Its original exterior remains intact on all streets.
const CENTRE:=Vector3(-270.8,179.1,-435.7)
const RADIUS:=16.66
const LO:=178.63
const HI:=183.03
const BOUNDS:=AABB(Vector3(-270.8-RADIUS,LO,-435.7-RADIUS),Vector3(RADIUS*2.,HI-LO,RADIUS*2.))
const BLOCK:="Block_-231_-468"
var opened:=false
var changes:Array=[]
var totals:={}
var _city
var _ready:=false

func setup(game) -> void:
    _city=game.city

static func _through(a:Vector3,b:Vector3,c:Vector3) -> bool:
    if a.y<LO and b.y<LO and c.y<LO or a.y>HI and b.y>HI and c.y>HI: return false
    var u:=Vector2(a.x-CENTRE.x,a.z-CENTRE.z)
    var v:=Vector2(b.x-CENTRE.x,b.z-CENTRE.z)
    var w:=Vector2(c.x-CENTRE.x,c.z-CENTRE.z)
    var r2:=RADIUS*RADIUS
    if u.length_squared()<r2 or v.length_squared()<r2 or w.length_squared()<r2: return true
    if minf(u.x,minf(v.x,w.x))>RADIUS or maxf(u.x,maxf(v.x,w.x))< -RADIUS or minf(u.y,minf(v.y,w.y))>RADIUS or maxf(u.y,maxf(v.y,w.y))< -RADIUS: return false
    for edge in [[u,v],[v,w],[w,u]]:
        if edge[0]!=edge[1] and Geometry2D.get_closest_point_to_segment(Vector2.ZERO,edge[0],edge[1]).length_squared()<r2: return true
    var a1:=u.cross(v)
    var a2:=v.cross(w)
    var a3:=w.cross(u)
    return absf((v-u).cross(w-u))>.0001 and ((a1>=.0 and a2>=.0 and a3>=.0) or (a1<=.0 and a2<=.0 and a3<=.0))

func _trim(indices:PackedInt32Array,v:PackedVector3Array) -> PackedInt32Array:
    var kept:=PackedInt32Array()
    kept.resize(indices.size())
    var dest:=0
    for i in range(0,indices.size(),3):
        var a:=indices[i]
        var b:=indices[i+1]
        var c:=indices[i+2]
        if _through(v[a],v[b],v[c]): continue
        kept[dest]=a
        kept[dest+1]=b
        kept[dest+2]=c
        dest+=3
    kept.resize(dest)
    return kept

func _mesh(item:MeshInstance3D) -> void:
    var old:=item.mesh as ArrayMesh
    if not old or old.get_surface_count()!=1 or not (item.global_transform*old.get_aabb()).intersects(BOUNDS): return
    var arrays:=old.surface_get_arrays(0)
    var index:PackedInt32Array=arrays[Mesh.ARRAY_INDEX]
    var before:=index.size()
    var points:PackedVector3Array=item.global_transform*arrays[Mesh.ARRAY_VERTEX]
    var kept:=_trim(index,points)
    if kept.size()==before: return
    totals[item.get_parent().name+"/"+item.name]=(before-kept.size())/3
    if kept.is_empty():
        changes.append([item,&"visible",item.visible,false])
        return
    arrays[Mesh.ARRAY_INDEX]=kept
    var new:=ArrayMesh.new()
    new.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays,[],{},old.surface_get_format(0))
    new.surface_set_material(0,old.surface_get_material(0))
    changes.append([item,&"mesh",old,new])

func _body(item:CollisionShape3D) -> void:
    var old:=item.shape as ConcavePolygonShape3D
    if not old: return
    var points:=old.get_faces()
    var kept:=PackedVector3Array()
    var transform:=item.global_transform
    for i in range(0,points.size(),3):
        if not _through(transform*points[i],transform*points[i+1],transform*points[i+2]):
            kept.append(points[i])
            kept.append(points[i+1])
            kept.append(points[i+2])
    if points.size()==kept.size(): return
    totals.body=(points.size()-kept.size())/3
    var new:=ConcavePolygonShape3D.new()
    new.backface_collision=old.backface_collision
    new.set_faces(kept)
    changes.append([item,&"shape",old,new])

func _occlusion(item:OccluderInstance3D) -> void:
    var old:=item.occluder as ArrayOccluder3D
    if not old: return
    var v:=old.vertices
    var kept:=_trim(old.indices,item.global_transform*v)
    if kept.size()==old.indices.size(): return
    totals.occlusion=(old.indices.size()-kept.size())/3
    var new:=ArrayOccluder3D.new()
    new.set_arrays(v,kept)
    changes.append([item,&"occluder",old,new])

func _profiles(node:MultiMeshInstance3D) -> void:
    if not node: return
    var mm:=node.multimesh
    var bounds:=mm.mesh.get_aabb()
    var keep:=PackedFloat32Array()
    var data:=mm.buffer
    for i in mm.instance_count:
        var xf:=node.global_transform*mm.get_instance_transform(i)
        var box:=xf*bounds
        if box.intersects(BOUNDS) and _through(box.position,box.end,box.get_center()): continue
        keep.append_array(data.slice(i*16,i*16+16))
    if keep.size()==data.size(): return
    totals[node.name]=mm.instance_count-keep.size()/16
    var next:=MultiMesh.new()
    next.transform_format=MultiMesh.TRANSFORM_3D
    next.use_custom_data=true
    next.mesh=mm.mesh
    next.instance_count=keep.size()/16
    if not keep.is_empty(): next.buffer=keep
    changes.append([node,&"multimesh",mm,next])

func prepare() -> void:
    if _ready: return
    var block:MeshInstance3D=_city.sectors.hauser.get_node_or_null(BLOCK)
    if block:
        _mesh(block)
        # Each survey packet attaches its solid and shadow volume directly
        # after its mesh. No other blocks or street-level materials change.
        var parent:=block.get_parent()
        var at:=block.get_index()
        for i in range(at+1,mini(parent.get_child_count(),at+3)):
            var obj:=parent.get_child(i)
            if obj is StaticBody3D and obj.get_child_count():
                _body(obj.get_child(0))
            elif obj is OccluderInstance3D:
                _occlusion(obj)
            else:
                break
    for kind in ["pfosten","riegel"]:
        _profiles(_city.sectors.hauser.get_node_or_null(kind+"_-4_-6"))
    if _city.sectors.has("hochhaus"):
        for node in _city.sectors.hochhaus.find_children("*","MeshInstance3D",true,false):
            _mesh(node)
    _ready=true

func set_open(on:bool) -> void:
    if on==opened: return
    prepare()
    for c in changes:
        c[0].set(c[1],c[3] if on else c[2])
    opened=on
