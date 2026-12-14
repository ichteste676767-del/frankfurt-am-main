extends RefCounted
## Guest route from the cabin around the sofa to the southern window.
## Coordinates in metres on the finished floor. A blocked lift waits for
## the host instead of sliding an actor through them or a closed door.
const LANDING:=Vector3(.0,.0,1.56)
const WINDOW:=Vector3(2.42,.0,13.66)
const INTERVAL:=.17
const RECT:=Rect2i(-24,7,59,80)
const PERSONAL:=.625
var path: Array[Vector3]=[]
var walking:=false
var waiting:=.0
var goal:=Vector3.INF
var speed:=.0
var _again:=.0
var _grid:AStarGrid2D
var _open:Array[Vector2i]=[]
var _other:=Vector3.INF
var _marked:Array[Vector2i]=[]

# These are connected walking strips inside the physical furniture, with
# at least one adult shoulder width through the tight part of the cabin.
static func possible(p:Vector3) -> bool:
    var x:=p.x
    var z:=p.z
    if z<1.17: return false
    if z<2.96: return absf(x)<.485
    if z<3.86: return absf(x)<1.17
    if z<8.19: return x> -3.72 and x<5.68
    if z<8.78: return x>2.42 and x<5.59
    if z<11.63: return x>3.18 and x<4.96
    if z<12.97: return x>1.91 and x<4.56
    return x>1.38 and x<3.94 and p.length_squared()<14.68*14.68

static func _pos(id:Vector2i) -> Vector3:
    return Vector3(id.x*INTERVAL,.0,id.y*INTERVAL)

static func _cell(p:Vector3) -> Vector2i:
    return Vector2i(roundi(p.x/INTERVAL),roundi(p.z/INTERVAL))

func _bake() -> void:
    _grid=AStarGrid2D.new()
    _grid.region=RECT
    _grid.diagonal_mode=AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
    _grid.default_estimate_heuristic=AStarGrid2D.HEURISTIC_OCTILE
    _grid.update()
    for z in range(RECT.position.y,RECT.end.y):
        for x in range(RECT.position.x,RECT.end.x):
            var cell:=Vector2i(x,z)
            if possible(_pos(cell)):
                _open.append(cell)
            else:
                _grid.set_point_solid(cell,true)

func _nearest(p:Vector3) -> Vector2i:
    var cell:=_cell(p)
    if RECT.has_point(cell) and not _grid.is_point_solid(cell):
        return cell
    var best:=INF
    for id in _open:
        if _grid.is_point_solid(id): continue
        var distance:=p.distance_squared_to(_pos(id))
        if distance<best:
            best=distance
            cell=id
    return cell

static func _direct(a:Vector3,b:Vector3,other:Vector3) -> bool:
    var length:=a.distance_to(b)
    if length<.002: return true
    var closest:=Geometry3D.get_closest_point_to_segment(other,a,b)
    if closest.distance_squared_to(other)<PERSONAL*PERSONAL:
        # Let the actor step away if the host joined a little too close.
        if a.distance_to(closest)>.01 or b.distance_to(other)<a.distance_to(other):
            return false
    var n:=maxi(1,ceili(length/.073))
    for j in range(1,n+1):
        if not possible(a.lerp(b,float(j)/n)): return false
    return true

func begin(to:Vector3) -> void:
    goal=to
    walking=true
    waiting=.0
    path.clear()
    _again=.0

func cancel() -> void:
    path.clear()
    walking=false
    waiting=.0
    speed=.0
    goal=Vector3.INF

func _plan(at:Vector3,other:Vector3) -> void:
    path.clear()
    _other=other
    _again=.41
    if _direct(at,goal,other):
        path.append(goal)
        return
    if not _grid: _bake()
    for id in _marked: _grid.set_point_solid(id,false)
    _marked.clear()
    var mid:=_cell(other)
    for z in range(mid.y-4,mid.y+5):
        for x in range(mid.x-4,mid.x+5):
            var id:=Vector2i(x,z)
            if RECT.has_point(id) and not _grid.is_point_solid(id) and _pos(id).distance_to(other)<PERSONAL+.023:
                _grid.set_point_solid(id,true)
                _marked.append(id)
    var a:=_nearest(at)
    var b:=_nearest(goal)
    var ids:=_grid.get_id_path(a,b)
    var from:=at
    var i:=0
    while i<ids.size():
        var k:=ids.size()-1
        while k>=i and not _direct(from,_pos(ids[k]),other): k-=1
        if k<i:
            path.clear()
            return
        from=_pos(ids[k])
        if path.is_empty() or path[-1].distance_squared_to(from)>.0004:
            path.append(from)
        i=k+1
    if not path.is_empty() and _direct(path[-1],goal,other) and path[-1].distance_to(goal)<.25:
        path[-1]=goal

# Return the local displacement. Use it for actual stride and foot pressure.
func advance(h:Node3D,dt:float,host:Vector3,facing_host:=false) -> Vector3:
    var p:=h.position
    if not walking: return Vector3.ZERO
    host.y=.0
    _again-=dt
    if _again<=.0 and (path.is_empty() or _other.distance_squared_to(host)>.175):
        _plan(p,host)
    while not path.is_empty() and path[0].distance_to(p)<(.007 if path.size()==1 else .036):
        path.pop_front()
        if path.is_empty():
            walking=false
            speed=.0
            waiting=.0
            return Vector3.ZERO
    var blocked:=path.is_empty()
    if not blocked:
        var step:=p.move_toward(path[0],.25)
        if step.distance_to(host)<.572 and step.distance_to(host)<p.distance_to(host):
            blocked=true
            path.clear()
            _again=.13
    if blocked:
        speed=.0
        waiting+=dt
        return Vector3.ZERO
    waiting=.0
    var toward:=p.direction_to(path[0])
    # A short backwards step is still a face-to-face conversation.
    var gaze:=p.direction_to(host) if facing_host else toward
    var yaw:=atan2(gaze.x,gaze.z)
    var turn:=angle_difference(h.rotation.y,yaw)
    h.rotation.y+=clampf(turn*(1.-exp(-12.*dt)),-dt*4.64,dt*4.64)
    var wanted:=1.38*(1.-smoothstep(.36,1.79,absf(turn)))
    var distance:=p.distance_to(path[0])
    if path.size()==1: wanted=minf(wanted,sqrt(7.5*distance))
    speed=move_toward(speed,wanted,dt*4.19)
    h.position=p.move_toward(path[0],dt*speed)
    return h.position-p
