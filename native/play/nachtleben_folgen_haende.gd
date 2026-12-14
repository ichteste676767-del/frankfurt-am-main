extends RefCounted
## When a stationary player is being taken into custody, blend the arms
## towards their own hands-up take. Movement or another animation cancels
## the layer through Human.play(). No input lock or replacement body.
var weight:=.0
var _bones: Dictionary
var _take: Dictionary

func _init(avatar) -> void:
    _bones=avatar.slots
    _take=avatar.model.clips.hands_up

func apply(pose: Array[Transform3D],time: float) -> bool:
    if weight<=.0:
        return false
    var phase: float=fposmod(time,_take.duration)/_take.duration
    var at:=floori(phase*_take.count)*pose.size()
    for side in ["Left","Right"]:
        var last: int=_bones[side+"Finger42"]
        for joint in ["Arm","ForeArm","Hand"]:
            var index: int=_bones[side+joint]
            var raw: Vector4=_take.q[at+index]
            var target:=Quaternion(raw.x,raw.y,raw.z,raw.w).normalized()
            var start:=pose[index].basis.get_rotation_quaternion()
            var spin:=Basis(start.slerp(target,weight)*start.inverse())
            var pivot:=pose[index].origin
            for j in range(index,last+1):
                pose[j]=Transform3D(spin*pose[j].basis,pivot+spin*(pose[j].origin-pivot))
    return true
