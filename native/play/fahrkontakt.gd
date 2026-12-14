extends RefCounted
## Contact between a player-controlled chassis and moving street actors.
## Evaluated only on the accepted arc of a driving physics substep.
const Person=preload("res://street/leben_person.gd")
const Wagen=preload("res://verkehr/wagen.gd")
const RADIUS:=.255
var game
var car: Wagen
var extent: Vector2
var _touching: Dictionary={}

func setup(app,vehicle: Wagen) -> void:
    game=app
    car=vehicle
    extent=Vector2(car.half_width,car.half_length)

# In the moving frame of the car the actor moves from a to b. Use the
# straight edges and circular ends of the expanded hull separately so that
# the square bounding box corners never cause phantom hits in a turn.
func _overlap(p: Vector2,r: float) -> bool:
    return (p.abs()-extent).max(Vector2.ZERO).length_squared()<=r*r

func crosses(a: Vector2,b: Vector2) -> bool:
    if _overlap(a,RADIUS) or _overlap(b,RADIUS):
        return true
    var delta:=b-a
    if delta.is_zero_approx():
        return false
    for axis in 2:
        if absf(delta[axis])<.00001:
            continue
        var edge:=extent[axis]+RADIUS
        var t: float=(-signf(delta[axis])*edge-a[axis])/delta[axis]
        if t>=.0 and t<=1. and absf(a[1-axis]+t*delta[1-axis])<=extent[1-axis]:
            return true
    for x: float in [-extent.x,extent.x]:
        for z: float in [-extent.y,extent.y]:
            var corner:=Vector2(x,z)
            if Geometry2D.get_closest_point_to_segment(corner,a,b).distance_squared_to(corner)<=RADIUS*RADIUS:
                return true
    return false

func sweep(next: Transform3D,speed: float,dt: float) -> float:
    var start:=car.pose.affine_inverse()
    var finish:=next.affine_inverse()
    var travel:=next.origin-car.position
    var near:=extent.y+extent.x+travel.length()+1.
    var loss:=.0
    var still_here: Dictionary={}
    for group in [game.leben.people,game.ordnung.remotes]:
        for p: Person in group:
            if p.eliminated or p.is_queued_for_deletion() or not p.visible:
                continue
            var point:=p.global_position
            if absf(point.y-car.position.y)>1.1 or point.distance_squared_to(car.position)>near*near:
                continue
            var first:=start*point
            var last:=finish*(point+p.velocity*dt)
            var a:=Vector2(first.x,first.z)
            var b:=Vector2(last.x,last.z)
            if _touching.has(p.uid):
                if _overlap(b,RADIUS+.37):
                    still_here[p.uid]=true
                continue
            if not crosses(a,b):
                continue
            # Reversing away from an already touching actor is not a strike.
            var normal:=a-a.clamp(-extent,extent)
            if not normal.is_zero_approx() and normal.dot(b-a)>=0.:
                continue
            var side:=signf(a.x) if absf(a.x)>.05 else (1. if p.uid%2==0 else -1.)
            var edge:=smoothstep(.17,extent.x+.1,absf(a.x))
            var strength:=absf(speed)*lerpf(1.,.72,edge)
            if strength<.53:
                continue
            still_here[p.uid]=true
            # Deflect toward the open shoulder. On centre contact also
            # clear the side of the bonnet before the actor settles.
            var lateral:=lerpf(.39,1.05,smoothstep(2.,9.,strength))+.45*edge
            var direction:=(travel.normalized()+car.left*side*lateral).normalized()
            game.streit.vehicle_contact(p,direction,strength)
            loss+=minf(1.45,strength*.122)
    _touching=still_here
    return move_toward(speed,.0,minf(loss,absf(speed)*.34))
