extends RefCounted
## The actual batched geometry in the Kaiserpassage. Each part was appended
## as a contiguous series of uncompressed Vector3 positions. Locate those
## runs by physical dimensions, never by fixed buffer offsets. The original
## material, normals, lightmap, reflection probe and draw call stay in use.
class Part:
    var mesh: ArrayMesh
    var first: int
    var original: PackedVector3Array
    var basis: Transform3D
    var inverse: Transform3D
    var current:=Transform3D.IDENTITY
    func set_pose(next: Transform3D) -> void:
        if current.is_equal_approx(next): return
        current=next
        var points:=original if next==Transform3D.IDENTITY else (basis*next*inverse)*original
        mesh.surface_update_vertex_region(0,first*12,points.to_byte_array())

var _parts: Dictionary={}
var _arm:=.0
var _lift:=.0
var _slide:=.0
var _vinyl:=false
var _site:=""
var parts: Array=[]
var cost:=0

func _locate(mesh: ArrayMesh,basis: Transform3D,source: PackedVector3Array,local: PackedVector3Array,zone: AABB,count: int) -> Part:
    # Testing every nth point cannot skip a contiguous run of n vertices.
    # A changed mesh layout deliberately leaves the static prop intact.
    var start:=0
    var end:=0
    for i in range(0,local.size(),count):
        if not zone.has_point(local[i]): continue
        start=i
        while start>0 and zone.has_point(local[start-1]):
            start-=1
        end=i+1
        while end<local.size() and zone.has_point(local[end]):
            end+=1
        if end-start!=count: continue
        var part:=Part.new()
        part.mesh=mesh
        part.first=start
        part.original=source.slice(start,end)
        part.basis=basis
        part.inverse=basis.affine_inverse()
        return part
    return null

func _find(venue,model: Transform3D) -> Array:
    var node: MeshInstance3D=venue.building.get_node_or_null("vinyl_Detail" if _vinyl else "salon_Detail")
    if not node or not node.mesh is ArrayMesh: return []
    var mesh: ArrayMesh=node.mesh
    if mesh.surface_get_format(0)&(Mesh.ARRAY_FLAG_COMPRESS_ATTRIBUTES|Mesh.ARRAY_FLAG_USE_2D_VERTICES):
        return []
    var basis:=node.global_transform.affine_inverse()*model
    var source: PackedVector3Array=mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
    var rest:=basis.affine_inverse()*source
    var found: Array=[]
    if _vinyl:
        found.append(_locate(mesh,basis,source,rest,AABB(Vector3(.042,1.2105,-.906),Vector3(.128,.041,.205)),193))
        found.append(_locate(mesh,basis,source,rest,AABB(Vector3(.172,1.183,-.739),Vector3(.022,.014,.028)),24))
    else:
        found.append(_locate(mesh,basis,source,rest,AABB(Vector3(-.229,1.0542,-.616),Vector3(.086,.169,.086)),188))
        for i in 2:
            var button:=Vector3(.077+.077*i,1.055,-.599-.014*i)
            var half:=Vector3(.025,.0084,.025)
            found.append(_locate(mesh,basis,source,rest,AABB(button-half,2.*half),76))
    return [] if null in found else found

func engage(venue,id: String,model: Transform3D) -> void:
    if _site==id: return
    release()
    if DisplayServer.get_name()=="headless": return
    var started:=Time.get_ticks_usec()
    _site=id
    _vinyl=id.begins_with("vinyl")
    if not _parts.has(id):
        _parts[id]=_find(venue,model)
    parts=_parts[id]
    cost=Time.get_ticks_usec()-started

func release() -> void:
    for part: Part in parts:
        part.set_pose(Transform3D.IDENTITY)
    parts=[]
    _site=""
    _arm=.0
    _lift=.0
    _slide=.0

func update(dt: float,active: bool,stick: Vector2,button: float,force: float,store) -> void:
    if parts.is_empty(): return
    if not _vinyl:
        var pivot:=Vector3(-.186,1.0545,-.573)
        var lean:=Basis(Vector3.RIGHT,stick.y*.17)*Basis(Vector3.BACK,-stick.x*.17)
        parts[0].set_pose(Transform3D(lean,pivot-lean*pivot))
        parts[1].set_pose(Transform3D(Basis.IDENTITY,Vector3.DOWN*.006*force*(1.-button)))
        parts[2].set_pose(Transform3D(Basis.IDENTITY,Vector3.DOWN*.006*force*button))
        return
    var target: float=-.304*store.progress() if active else .0
    _slide=store.booth.slider if active else move_toward(_slide,.0,dt*.41)
    # A cue change lifts the stylus before the headshell travels across
    # tracks. A continuous groove moves it slowly inwards at record speed.
    var cue:=absf(target-_arm)>.034
    _lift=move_toward(_lift,.012 if cue else .0,dt*.161)
    _arm=move_toward(_arm,target,dt*(1.71 if _lift>.009 or not active else .23))
    var pivot:=Vector3(.161,1.245,-.905)
    var rotation:=Basis(Vector3.UP,_arm)*Basis(Vector3.RIGHT,-_lift*4.68)
    parts[0].set_pose(Transform3D(rotation,pivot-rotation*pivot))
    parts[1].set_pose(Transform3D(Basis.IDENTITY,Vector3.BACK*_slide))
