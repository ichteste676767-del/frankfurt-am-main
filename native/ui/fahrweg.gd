extends RefCounted
## Routing in world metres. Keep both travel directions as distinct links,
## share intersections and present the last walk to a door separately.
const Packed=preload("res://packed.gd")
const CELL:=48.
var graph:=AStar2D.new()
var points: PackedVector2Array
var links: PackedInt32Array
var names: Array
var bins:={}
var path:=PackedVector2Array()
var metres_left:=.0
var street:=""
var destination:=Vector2.INF
var _previous:=Vector2.INF
var _delay:=.0
var _target:=-1
var _route:=PackedInt64Array()
var _hint:=""

func setup() -> void:
    var data:=Packed.new("res://content/ui/strassen.netz")
    points=data.next()
    links=data.next()
    names=data.header.names
    graph.reserve_space(points.size())
    for i in points.size():
        graph.add_point(i,points[i])
    for i in range(0,links.size(),3):
        var a:=links[i]
        var b:=links[i+1]
        graph.connect_points(a,b,false)
        var key:=Vector2i((points[a]/CELL).floor())
        if not bins.has(key):
            bins[key]=[]
        bins[key].append(i)

func reset() -> void:
    path.clear()
    metres_left=.0
    _route.clear()
    _hint=""
    street=""
    _previous=Vector2.INF
    destination=Vector2.INF
    _target=-1
    _delay=.0

# Read-only overview when the player has not entered a car yet. Unlike
# update(), this does not change driving hints, active route or rerouting.
func preview(from: Vector2,to: Vector2) -> PackedVector2Array:
    if not from.is_finite() or not to.is_finite() or from.distance_squared_to(to)<400.*400.:
        return PackedVector2Array()
    var first:=graph.get_closest_point(from)
    var last:=graph.get_closest_point(to)
    if first<0 or last<0 or points[first].distance_to(from)>130. or points[last].distance_to(to)>130.:
        return PackedVector2Array()
    return graph.get_point_path(first,last)

func update(dt: float,car,mark: Vector3) -> void:
    if not car:
        if _previous.is_finite() or destination.is_finite():
            reset()
        return
    var p:=Vector2(car.position.x,car.position.z)
    var goal:=Vector2(mark.x,mark.z)
    var changed:=goal!=destination
    _delay-=dt
    if not changed and (_delay>.0 or p.distance_squared_to(_previous)<1.):
        return
    _previous=p
    _delay=.14
    if changed:
        destination=goal
        _target=graph.get_closest_point(goal) if goal.is_finite() else -1
    var forward:=Vector2(car.forward.x,car.forward.z)
    var key:=Vector2i((p/CELL).floor())
    var best:=26.*26.
    var start:=-1
    var snap:=p
    street=""
    for j in range(-1,2):
        for k in range(-1,2):
            for i: int in bins.get(key+Vector2i(k,j),[]):
                var a:=points[links[i]]
                var b:=points[links[i+1]]
                var q:=Geometry2D.get_closest_point_to_segment(p,a,b)
                var score:=q.distance_squared_to(p)+6.*(1.-forward.dot(a.direction_to(b)))
                if score<best:
                    best=score
                    start=links[i+1]
                    snap=q
                    street=names[links[i+2]]
    path.clear()
    metres_left=.0
    _hint=""
    if _target<0 or start<0:
        _route.clear()
        return
    if p.distance_to(points[_target])<10.:
        _hint="Ab hier zu Fuß" if p.distance_to(goal)>13. else "Ziel erreicht"
        _route.clear()
        return
    # Stay on the cached suffix when driving normally. A turn off route
    # triggers a fresh search on the next sample, with no waypoint reset.
    var idx:=_route.find(start) if not changed else -1
    if idx<0:
        _route=graph.get_id_path(start,_target)
        idx=0
    if _route.is_empty():
        return
    path.append(snap)
    for i in range(idx,_route.size()):
        var q:=points[_route[i]]
        if path[-1].distance_squared_to(q)>.04:
            metres_left+=path[-1].distance_to(q)
            path.append(q)
    if path.size()<2:
        path.clear()
        return
    var metres:=.0
    var before:=path[0].direction_to(path[1])
    for i in range(1,path.size()-1):
        metres+=path[i-1].distance_to(path[i])
        if metres>105.:
            break
        var after:=path[i].direction_to(path[i+1])
        var turn:=before.angle_to(after)
        if absf(turn)>.78:
            _hint=("Wenden" if absf(turn)>2.57 else ("Rechts" if turn>.0 else "Links"))+" in %d m"%maxi(1,roundi(metres))
            break
        if absf(turn)<.19:
            before=after

func hint() -> String:
    if _hint!="":
        return _hint
    if not path.is_empty() and path[0].distance_to(path[-1])<24. and path[-1].distance_to(destination)>14.:
        return "Ab hier zu Fuß"
    return street

func curb(at: Vector3) -> Transform3D:
    var p:=Vector2(at.x,at.z)
    var key:=Vector2i((p/CELL).floor())
    var best:=9.*9.
    var pose:=Transform3D(Basis.IDENTITY,Vector3.INF)
    for j in range(-1,2):
        for k in range(-1,2):
            for i: int in bins.get(key+Vector2i(k,j),[]):
                var a:=points[links[i]]
                var b:=points[links[i+1]]
                var q:=Geometry2D.get_closest_point_to_segment(p,a,b)
                var d:=a.direction_to(b)
                var right:=Vector2(-d.y,d.x)
                var score:=p.distance_squared_to(q)+(.0 if (p-q).dot(right)>.0 else .2)
                if score<best:
                    best=score
                    pose=Transform3D(Basis(Vector3.UP,atan2(d.x,d.y)),Vector3(q.x,.0,q.y))
    return pose
