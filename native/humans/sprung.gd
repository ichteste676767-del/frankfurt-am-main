extends RefCounted

## Bridge a captured standing jump to a moving take-off. Keep the last
## stride until the arms are rising, look along the trajectory, and let
## the knees absorb the landing without lowering the physics capsule.
const Stand=preload("res://humans/standfuss.gd")
const Vault=preload("res://humans/parkour.gd")
var pending:=false
var vault: Vault
var _take: Array[Transform3D]
var _take_time:=.0
var _air:=.0
var _landing:=.0
var _impact:=.0

func launch(pose: Array[Transform3D],at:=.0) -> void:
    _take.assign(pose)
    _take_time=at
    _impact=.0

func land(speed: float) -> void:
    _impact=clampf(speed*.021,.035,.126)

func prepare(allowed: bool,flying: bool,time: float,remaining: float) -> void:
    _air=time
    _landing=remaining
    pending=allowed and (flying or time>.128 or remaining>.0)
    if not pending or time-_take_time>.19 or remaining>.0:
        _take.clear()

static func _pivot(rotation: Basis,point: Vector3) -> Transform3D:
    return Transform3D(rotation,point-rotation*point)

func apply(actor) -> void:
    pending=false
    if vault:
        vault.apply(actor)
        return
    var pose:Array[Transform3D]=actor.matrices
    var slots:Dictionary=actor.slots
    var fall:=1.-clampf(_landing/.206,.0,1.)
    var load:=sin(PI*fall) if _landing>.0 else .0
    var alignment:=smoothstep(.0,.118,_air) if _landing<=.0 else 1.-smoothstep(.0,.77,fall)
    var line:=pose[slots.LeftArm].origin-pose[slots.RightArm].origin
    var heading:=clampf(atan2(line.z,line.x)*.54,-.265,.265)*alignment
    var yaw:=_pivot(Basis(Vector3.UP,heading),pose[0].origin)
    for j in pose.size():
        pose[j]=yaw*pose[j]
    if load>.0:
        var bend:=_pivot(Basis(Vector3.RIGHT,load*_impact*1.35),pose[slots.Spine02].origin)
        for j in range(slots.Spine02,slots.LeftUpLeg):
            pose[j]=bend*pose[j]
    var axis:Vector3=pose[5].basis*actor.model.inverse[5].basis.z
    var gaze:=clampf(atan2(axis.x,axis.z),-.62,.62)
    var rotation:=Basis.from_euler(Vector3(-load*_impact*.7,-gaze*.74*alignment,.0))
    var neck:=_pivot(Basis(Quaternion.IDENTITY.slerp(rotation.get_rotation_quaternion(),.39)),pose[4].origin)
    pose[4]=neck*pose[4]
    pose[5].origin=neck*pose[5].origin
    pose[5].basis=rotation*pose[5].basis
    var h=actor.hold
    if not h:
        return
    if not _take.is_empty():
        h._fade_base(pose,_take,1.-smoothstep(.0,.175,_air-_take_time))
    if _air>.0 and _air<.257:
        # A buffered jump responds on the same physics tick. Let the
        # hips follow the initial impulse over the next few frames.
        var lag:=4.14*_air*exp(-17.*_air)*(1.-smoothstep(.115,.257,_air))
        for j in pose.size():
            pose[j].origin.y-=lag
    if load>.0:
        var lowest:=Vector2(h.sole_y(pose,0),h.sole_y(pose,1))
        var ground:=1.-smoothstep(.39,1.,fall)
        var compression:=_impact*load*load+clampf(minf(lowest.x,lowest.y)-.002,-.038,.079)*ground
        for j in pose.size():
            pose[j].origin.y-=compression
        for i in 2:
            var delta:=maxf(.0,compression-lowest[i]+.002)
            if delta>.0001:
                Stand._place(pose,h._ids[14+i*4],Vector3.UP*delta)
