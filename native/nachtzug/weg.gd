extends RefCounted
## One continuous walking line. Distances are in horizontal metres. Both
## dancers and navigation use it, but the player is free to leave the line.
const Station=preload("res://hbf/lage.gd")
const MEET:=Vector3(-71.,Station.PLATFORM,-.82)
const CAFE:=Vector3(.0,.044,-48.5)
const BOOTH:=Vector3(2.48,.044,-48.5)
const FLOOR:=Vector3(.31,.038,-4.75)
var nodes:=PackedVector3Array()
var metres:=PackedFloat32Array()
var exit:=.0
var bell:=.0
var street:=.0
var arcade:=.0
var choice:=.0
var north:=.0
var pub:=.0
var end:=.0

func _add(p: Vector3) -> float:
    var d:=.0 if nodes.is_empty() else metres[-1]+gap(p,nodes[-1])
    nodes.append(p)
    metres.append(d)
    return d

func _street(p: Vector2) -> float:
    return _add(Vector3(p.x,.012,p.y))

func setup(game) -> void:
    var plan=game.nav
    var venue=game.city.sectors.kaiser
    var room=game.city.sectors.kneipe
    _add(Station.FRAME*MEET)
    for x: float in [-61.,-56.,-48.,-9.,2.]:
        exit=_add(Station.FRAME*Vector3(x,Station.floor_y(x),.0))
    # Go around the parked tram, then take the broad footway. There is a
    # pole on the straight chord to the arcade just before the fruit shop.
    for p: Vector2 in plan.CONCOURSE.slice(5):
        bell=_street(p)
    street=_street(plan.STROLL[1])
    for p: Vector2 in plan.STROLL.slice(2,4): _street(p)
    _street(Vector2(-655.3,49.12))
    _street(plan.STROLL[4])
    arcade=_add(venue.to_global(Vector3(.0,.044,.0)))
    _add(venue.to_global(Vector3(.0,.044,-10.)))
    choice=_add(venue.to_global(CAFE))
    _add(venue.to_global(Vector3(.0,.044,-80.)))
    _add(venue.to_global(Vector3(-.86,.044,-89.)))
    north=_add(venue.to_global(Vector3(-.86,.044,-98.)))
    _street(plan.STROLL[-2])
    _street(plan.STROLL[-1])
    pub=_add(room.to_global(Vector3.ZERO))
    _add(room.to_global(Vector3(.0,.038,-2.)))
    end=_add(room.to_global(FLOOR))

static func gap(a: Vector3,b: Vector3) -> float:
    return Vector2(a.x-b.x,a.z-b.z).length()

func project(p: Vector3) -> float:
    var at:=Vector2(p.x,p.z)
    var best:=INF
    var d:=.0
    var a:=Vector2(nodes[0].x,nodes[0].z)
    for i in range(1,nodes.size()):
        var b:=Vector2(nodes[i].x,nodes[i].z)
        var q:=Geometry2D.get_closest_point_to_segment(at,a,b)
        var sq:=q.distance_squared_to(at)
        if sq<best:
            best=sq
            d=metres[i-1]+q.distance_to(a)
        a=b
    return clampf(d,.0,end)

func point(d: float) -> Vector3:
    var i:=clampi(metres.bsearch(d),1,nodes.size()-1)
    return nodes[i-1].lerp(nodes[i],clampf(inverse_lerp(metres[i-1],metres[i],d),.0,1.))

func side(d: float) -> Vector3:
    return Vector3.UP.cross(point(d+.76)-point(d-.76)).normalized()

func door(d: float) -> float:
    return minf(minf(absf(exit-2.-d),absf(arcade-d)),minf(absf(north-d),absf(pub-d)))

func guide(progress: float,stop: float) -> Vector3:
    # Don't send the marker through a wall or past the tram crossing.
    var ahead:=minf(progress+15.,stop)
    for m in metres:
        if m>progress+1.06:
            ahead=minf(ahead,m)
            break
    return point(ahead)
