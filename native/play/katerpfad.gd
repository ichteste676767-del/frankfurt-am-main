extends RefCounted
## The existing street's local coordinate frame is flat over the square.
## Use its oriented stall footprints so a cat can actually get around them.
const TILE:=.21
const CORNER:=Vector2(4.,-7.5)
const LAST:=Vector2(46.,14.76)
var lattice:=AStarGrid2D.new()
var blockers: Array[Transform2D]=[]
var boxes: Array[Vector2]=[]
var path:=PackedVector2Array()
var aim:=Vector2.INF
var radius:=.284
var pending:=.0
var valid:=false

func _post(centre: Vector2,angle: float,span: Vector2) -> void:
    if centre.x>LAST.x+span.length()+.9 or centre.x<CORNER.x-span.length()-.9: return
    blockers.append(Transform2D(-angle,centre).affine_inverse())
    boxes.append(span+Vector2.ONE*radius)

func setup(street,owner: Vector2) -> void:
    lattice.region=Rect2i(Vector2i.ZERO,Vector2i(((LAST-CORNER)/TILE).floor())+Vector2i.ONE)
    lattice.offset=CORNER
    lattice.cell_size=Vector2.ONE*TILE
    lattice.diagonal_mode=AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
    lattice.default_compute_heuristic=AStarGrid2D.HEURISTIC_OCTILE
    lattice.default_estimate_heuristic=AStarGrid2D.HEURISTIC_OCTILE
    lattice.update()
    _post(owner,.0,Vector2(.16,.14))
    for row in street.statistics.bodies:
        if row[1]-row[4]*.5>.47: continue
        _post(Vector2(row[0],row[2]),row[6],Vector2(row[3],row[5])*.5)
    for i in blockers.size():
        var c:=blockers[i].affine_inverse().origin
        var half:=Vector2.ONE*(boxes[i].length()+TILE)
        var limits:=Rect2i(_cell(c-half),_cell(c+half)-_cell(c-half)+Vector2i.ONE)
        for z in range(limits.position.y,limits.end.y):
            for x in range(limits.position.x,limits.end.x):
                var p:=Vector2i(x,z)
                var local: Vector2=blockers[i]*lattice.get_point_position(p)
                if absf(local.x)<boxes[i].x and absf(local.y)<boxes[i].y:
                    lattice.set_point_solid(p)
    valid=true

func _cell(at: Vector2) -> Vector2i:
    return Vector2i(((at-CORNER)/TILE).round()).clamp(Vector2i.ZERO,lattice.region.end-Vector2i.ONE)

func _nearest(at: Vector2) -> Vector2i:
    var p:=_cell(at)
    if not lattice.is_point_solid(p): return p
    var best:=p
    var dist:=INF
    for ring in range(1,14):
        for i in range(-ring,ring+1):
            for v: Vector2i in [Vector2i(-ring,i),Vector2i(ring,i),Vector2i(i,-ring),Vector2i(i,ring)]:
                var q:=p+v
                if not lattice.is_in_boundsv(q) or lattice.is_point_solid(q): continue
                var d:=at.distance_squared_to(lattice.get_point_position(q))
                if d<dist:
                    dist=d
                    best=q
        if dist<ring*ring*TILE*TILE: break
    return best

func room_for(a: Vector2,margin:=.0) -> bool:
    if a.x<CORNER.x or a.x>LAST.x or a.y<CORNER.y or a.y>LAST.y: return false
    for i in blockers.size():
        var v: Vector2=blockers[i]*a
        if absf(v.x)<boxes[i].x+margin and absf(v.y)<boxes[i].y+margin: return false
    return true

func clear(a: Vector2,b: Vector2) -> bool:
    for i in blockers.size():
        var bb:=boxes[i]
        var u:=blockers[i]*a
        var v:=blockers[i]*b
        if minf(u.x,v.x)>bb.x or maxf(u.x,v.x)<-bb.x: continue
        if minf(u.y,v.y)>bb.y or maxf(u.y,v.y)<-bb.y: continue
        var delta:=v-u
        if absf(u.cross(delta))<=bb.x*absf(delta.y)+bb.y*absf(delta.x): return false
    return true

func reset() -> void:
    path.clear()
    aim=Vector2.INF
    pending=.0

func next(at: Vector2,goal: Vector2,dt: float) -> Vector2:
    pending=maxf(.0,pending-dt)
    if not goal.is_finite(): return at
    var end:=goal.clamp(CORNER,LAST)
    if room_for(end) and clear(at,end):
        reset()
        return end
    if pending<=.0 and (path.is_empty() or aim.distance_squared_to(end)>.204):
        aim=end
        pending=.28
        path=lattice.get_point_path(_nearest(at),_nearest(end))
    while path.size()>1 and (at.distance_to(path[0])<.135 or clear(at,path[1])):
        path.remove_at(0)
    if path.is_empty(): return at
    return path[0]
