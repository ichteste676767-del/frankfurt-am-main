extends RefCounted
## A solid-hull contact in the common world frame, before the car rebounds.
## No collision node or vehicle owns this object. It lives for one drive step.
const Wagen=preload("res://verkehr/wagen.gd")
const Blech=preload("res://verkehr/blech.gd")
const MASS:={"hatch":.84,"roadster":.81,"coupe":.94,"suv":1.21,"wagon":1.05,"van":1.42,"taxi":1.03}
var source: Wagen
var other: Wagen
var point: Vector3
var normal: Vector3
var tangent: Vector3
var local: Vector3
var outward: Vector2
var speed: float
var rub: float
var span:=.0
var slide:=false
var first:=false
var weight: float
var torque: float
var glass:=false

static func _face(pose: Transform3D,n: Vector3) -> Vector2:
    var axis:=pose.basis.transposed()*n
    if absf(axis.x)>absf(axis.z):
        return Vector2(signf(axis.x),0.)
    return Vector2(0.,signf(axis.z))

# Jolt returns one witness, often the very corner even against a flat wall.
# Sample the struck face at bumper height *only* for accepted impacts. Stop
# at a different body, a post's edge or where the two panels diverge.
func _patch(space: PhysicsDirectSpaceState3D,pose: Transform3D,rid: RID) -> void:
    var sideways:=outward.x!=.0
    var along:=pose.basis.z if sideways else pose.basis.x
    var half:=source.half_length-.15 if sideways else source.half_width-.09
    var mid:=along.dot(point-pose.origin)
    var probe:=PhysicsRayQueryParameters3D.new()
    probe.collision_mask=1
    var start:=mid
    var end:=mid
    var reach:=minf(half*2.,.24+speed*.056+rub*.067) if sideways else 2.*half+.18
    var step:=.24 if sideways else .15
    for direction: float in [-1.,1.]:
        var sample:=mid
        while absf(sample-mid)<reach:
            sample+=direction*step
            if absf(sample)>half+.06:
                break
            var test:=point+along*(sample-mid)
            probe.from=test+normal*.36
            probe.to=test-normal*(.065+minf(.13,speed*.008))
            var hit:=space.intersect_ray(probe)
            if hit.is_empty() or hit.rid!=rid or normal.dot(hit.normal)<.89:
                break
            if absf(normal.dot(hit.position-test))>.085+minf(.16,speed*.011):
                break
            start=minf(sample,start)
            end=maxf(sample,end)
    start=clampf(start,-half,half)
    end=clampf(end,-half,half)
    point+=along*((start+end)*.5-mid)
    span=(end-start)*.5*(1. if slide else lerpf(.32,1.,smoothstep(.3,9.,speed)))

func _skin(w: Wagen,pose: Transform3D,axis: Vector2) -> Vector3:
    var p:=pose.affine_inverse()*point
    # The query hull includes a safety margin and mirrors. Pull the imprint
    # back to the painted skin and keep the wheel wells and roof independent.
    var x:=w.half_width-.056
    var z:=w.half_length-.13
    p.x=x*axis.x if axis.x!=.0 else clampf(p.x,-x,x)
    p.z=z*axis.y if axis.y!=.0 else clampf(p.z,-z,z)
    p.y=clampf(p.y,.32,minf(.94,w.height*.64))
    return p

func resolve(space: PhysicsDirectSpaceState3D,w: Wagen,pose: Transform3D,hit: Dictionary,
        n: Vector3,target: Wagen,velocity: Vector3,closing: float,sliding: bool,fresh: bool,travel: float) -> void:
    source=w
    other=target
    speed=closing
    normal=n
    slide=sliding
    first=fresh
    tangent=velocity.slide(normal)
    rub=tangent.length() if slide else .0
    outward=_face(pose,-n)
    point=hit.point
    # Shape-query Y alternates between sill and roof on consecutive ticks.
    # Limit the band by the witness for a low obstacle and by both bumpers.
    var y:=minf(.83,float(w.meta.head[1])*.94)
    if other:
        y=(y+float(other.meta.head[1]))*.5
    y*=lerpf(.81,1.,smoothstep(1.7,7.,maxf(speed,rub*.6)))
    point.y=pose.origin.y+clampf(point.y-pose.origin.y,.37,y)
    _patch(space,pose,hit.rid)
    local=_skin(w,pose,outward)
    point=pose*local
    var arm:=point-pose.origin
    torque=clampf(arm.cross(normal).y,-1.15,1.15)
    var mass: float=MASS.get(w.type,1.)
    var opposite: float=MASS.get(other.type,1.) if other else 1.
    weight=(2.*opposite/(mass+opposite) if other else 1./sqrt(mass))
    var grind:=minf(4.5,rub*.17) if slide else .0
    var force:=maxf(speed,grind)
    var value:=Blech.severity(force*weight)
    var colour:=Blech.tint(other.paint) if other else -1.
    if not w.blech:
        w.blech=Blech.new()
    var lamps:=w.blech.lamps
    w.blech.press(w.meta,local,outward,value,span,slide,colour,first,travel)
    glass=(w.blech.lamps-lamps).length_squared()>.1
    if other:
        var back:=_face(other.pose,n)
        var at:=_skin(other,other.pose,back)
        if not other.blech:
            other.blech=Blech.new()
        var before:=other.blech.lamps
        # The same patch in the struck car's frame, not the same named panel.
        var axis:=other.forward if back.x!=.0 else other.left
        var across:=pose.basis.z if outward.x!=.0 else pose.basis.x
        other.blech.press(other.meta,at,back,Blech.severity(force*(2.-weight)),
            span*absf(axis.dot(across)),slide,Blech.tint(w.paint),first,travel)
        glass=glass or (other.blech.lamps-before).length_squared()>.1
