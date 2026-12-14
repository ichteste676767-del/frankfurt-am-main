extends RefCounted
## Guide the reaching hand towards the other actor's near arm. The native
## solver preserves upper and lower arm lengths and carries all fingers.
var _helper
var _patient
var _arm: Array
var _joint: String
var _rising: bool

func _init(person,victim) -> void:
    _helper=person
    _patient=victim
    _rising=person._event=="help_up"
    var a=person.avatar
    var fingers: Array[int]=[]
    for i in a.model.bones.size():
        if a.model.bones[i].begins_with("RightFinger"):
            fingers.append(i)
    _arm=[a.slots.RightArm,a.slots.RightForeArm,a.slots.RightHand,fingers]
    var hand: Vector3=a.joint("RightHand")
    var nearest:=INF
    for joint in ["RightArm","LeftArm","RightForeArm","LeftForeArm"]:
        var gap:=hand.distance_squared_to(victim.avatar.joint(joint))
        if gap<nearest:
            nearest=gap
            _joint=joint

func apply(pose: Array[Transform3D],time: float) -> bool:
    if not is_instance_valid(_patient) or not _patient.down or _patient.is_queued_for_deletion() or \
        _helper._event not in ["crouch_talk","help_up"]:
        return false
    var a=_helper.avatar
    var target: Vector3=a.to_local(_patient.avatar.joint(_joint)+Vector3.UP*.075)
    var reach_weight:=smoothstep(.06,.57,time) if not _rising else 1.-smoothstep(.0,1.3,time)
    # A crouching shoulder alone is too high for the length of the arm.
    # Hinge from the torso with the feet planted before solving the elbow.
    var distance:=pose[_arm[0]].origin.distance_to(target)
    var bend:=Basis(Vector3.RIGHT,.32*reach_weight*smoothstep(.55,.78,distance))
    var pivot:=pose[a.slots.Spine02].origin
    for i in range(a.slots.Spine02,a.slots.LeftUpLeg):
        pose[i]=Transform3D(bend*pose[i].basis,pivot+bend*(pose[i].origin-pivot))
    var shoulder:=pose[_arm[0]].origin
    var elbow:=pose[_arm[1]].origin
    var hand:=pose[_arm[2]].origin
    var reach:=shoulder.distance_to(elbow)+elbow.distance_to(hand)
    var weight:=1.-smoothstep(reach+.18,reach+.54,shoulder.distance_to(target))
    weight*=1.-smoothstep(1.05,2.1,time) if _rising else smoothstep(.08,.51,time)
    if weight>.001:
        a._chain(_arm,hand.lerp(target,weight),Vector3(-.72,-.44,-.33))
    return true
