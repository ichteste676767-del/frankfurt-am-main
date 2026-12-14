extends RefCounted
## Add secondary movement in skeleton space. The street still owns the
## trajectory, clip and ground contact. Never stretch a limb across a blend.
var _base: RefCounted
var _bones: Dictionary
var _direction: Vector3
var _side: float
var _fall: bool
var _air: float
var _rate: float

func _init(person,origin: Vector3) -> void:
    _bones=person.avatar.slots
    _base=person.avatar.impact_pose
    _fall=person.down
    _rate=person.avatar.rate
    _air=person._air_time
    var impulse: Vector2=person._slide
    var away: Vector3=person.global_position-origin
    if not impulse.is_zero_approx():
        away=Vector3(impulse.x,.0,impulse.y)
    away.y=.0
    _direction=(person.global_basis.inverse()*away).normalized()
    if _direction.is_zero_approx():
        _direction=Vector3.FORWARD
    _side=clampf(_direction.x+.25*sin(person.phase),-1.,1.)

func _pivot(pose: Array[Transform3D],first: int,last: int,rotation: Basis) -> void:
    var origin:=pose[first].origin
    for j in range(first,last+1):
        pose[j]=Transform3D(rotation*pose[j].basis,origin+rotation*(pose[j].origin-origin))

func apply(pose: Array[Transform3D],time: float) -> bool:
    if _base and not _base.apply(pose,time):
        _base=null
    var end:=maxf(.31/_rate,_air)
    if time>end+.32:
        return _base!=null
    var floor_y:=.0
    for m in pose:
        floor_y=minf(floor_y,m.origin.y)
    var rush:=smoothstep(.0,.067,time)*(1.-smoothstep(.079,.241,time))
    var lag:=smoothstep(.025,.121,time)*(1.-smoothstep(.134,.28,time))
    var bounce:=smoothstep(end-.034,end+.048,time)*(1.-smoothstep(end+.058,end+.32,time)) if _fall else .0
    var axis:=Vector3.UP.cross(_direction).normalized()
    # Existing car falls already have a first impulse. Retain the recorded
    # launch, then let one shoulder land before the other, followed by wrists.
    var push:=.0 if _air>.0 else (.21 if _fall else .155)
    var torso:=Basis(axis,push*rush)*Basis(Vector3.UP,_side*(.21*rush+.17*bounce))
    _pivot(pose,_bones.Spine02,_bones.LeftUpLeg-1,Basis(Vector3.RIGHT,.095*bounce)*torso)
    _pivot(pose,_bones.neck,_bones.Head,Basis(axis,-.14*lag+.046*bounce))
    for label in ["Left","Right"]:
        var side:=1. if label=="Left" else -1.
        var last: int=_bones[label+"Finger42"]
        var amount:=1.+.41*side*_side
        var swing:=Basis(Vector3.BACK,side*(.19*lag+.17*bounce)*amount)
        _pivot(pose,_bones[label+"Arm"],last,swing)
        _pivot(pose,_bones[label+"ForeArm"],last,Basis(Vector3.RIGHT,-(.18*lag+.23*bounce)*amount))
    var bottom:=floor_y
    for m in pose:
        bottom=minf(bottom,m.origin.y)
    if bottom<floor_y:
        for j in pose.size():
            pose[j].origin.y+=floor_y-bottom
    return true
