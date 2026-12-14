extends RefCounted

# Add the short, directional impulse to the recorded fall, then let the
# performance take over. Rigid subtrees preserve every sampled bone length.
var power: float
var side: float
var forward: float
var landing: float
var bones: Dictionary

func _init(slots: Dictionary, local: Vector3, intensity: float, air: float) -> void:
    power=.37+.63*intensity
    side=local.x
    forward=local.z
    landing=air
    bones=slots

func _hinge(pose: Array[Transform3D],start: int,end: int,axis: Vector3,angle: float) -> void:
    var pivot:=pose[start].origin
    var spin:=Basis(axis,angle)
    for j in range(start,end+1):
        pose[j]=Transform3D(spin*pose[j].basis,pivot+spin*(pose[j].origin-pivot))

func apply(pose: Array[Transform3D],s: float) -> bool:
    if s>=landing+.32:
        return false
    var floor_y:=.0
    for tr in pose:
        floor_y=minf(floor_y,tr.origin.y)
    var first:=power*smoothstep(.0,.072,s)*(1.-smoothstep(.082,landing+.07,s))
    var lag:=power*smoothstep(.037,.184,s)*(1.-smoothstep(.17,landing+.13,s))
    var settle:=power*smoothstep(landing-.04,landing+.042,s)*(1.-smoothstep(landing+.052,landing+.32,s))
    var lean:=Vector3(-forward,0.,side).normalized()
    _hinge(pose,1,bones.LeftUpLeg-1,lean,.39*first-.22*lag+.108*settle)
    _hinge(pose,1,bones.LeftUpLeg-1,Vector3.UP,.27*side*(first-lag))
    for key in ["Left","Right"]:
        var sign_side:=1. if key=="Left" else -1.
        var lead:=sign_side*(side+.23*forward)
        var toe: int=bones[key+"ToeBase"]
        var hand_end: int=bones[key+"Finger4"]+2
        _hinge(pose,bones[key+"UpLeg"],toe,Vector3.RIGHT,(-.29*forward+.25*lead)*first-.17*lag)
        _hinge(pose,bones[key+"Leg"],toe,Vector3.RIGHT,(.48+.27*lead)*lag+.19*settle)
        _hinge(pose,bones[key+"Arm"],hand_end,Vector3.FORWARD,-sign_side*((.46-.23*lead)*lag-.09*settle))
        _hinge(pose,bones[key+"ForeArm"],hand_end,Vector3.RIGHT,-.31*first+.16*lag)
    var lowest:=floor_y
    for tr in pose:
        lowest=minf(lowest,tr.origin.y)
    if lowest<floor_y:
        for i in pose.size():
            pose[i].origin.y+=floor_y-lowest
    return true
