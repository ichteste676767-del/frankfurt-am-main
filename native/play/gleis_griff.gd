extends RefCounted
## A short additive reach for the bartender, pub game and seated guests.
## The source pose, locomotion cache and any impact layer remain untouched.
const Human=preload("res://humans/human.gd")
var _arm: Array=[]
var _body:=""

func reach(h: Human,goal: Vector3,amount: float,palm:=true,pole:=Vector3(-.84,-1.,-.28)) -> Vector3:
    if h.person_id!=_body:
        _body=h.person_id
        var fingers: Array[int]=[]
        for j in h.model.bones.size():
            if h.model.bones[j].begins_with("RightFinger"):
                fingers.append(j)
        _arm=[h.slots.RightArm,h.slots.RightForeArm,h.slots.RightHand,fingers]
    var hand: int=_arm[2]
    var wrist:=h.matrices[hand].origin
    var dest:=goal
    if palm:
        dest-=(_grip(h)-wrist)
    var original: Array[Transform3D]=h.matrices.duplicate()
    h._chain(_arm,wrist.lerp(dest,amount),pole)
    if palm and amount>.35:
        # A large change of forearm angle rotates the fingers away from
        # the previous grip axis. One correction keeps the fingers on it.
        var adjust:=h.matrices[hand].origin+(goal-_grip(h))*amount
        h._chain(_arm,adjust,pole)
    for j in range(_arm[0],hand+1):
        RenderingServer.skeleton_bone_set_transform(h.skeleton,j,h.matrices[j]*h.model.inverse[j])
    for j in _arm[3]:
        RenderingServer.skeleton_bone_set_transform(h.skeleton,j,h.matrices[j]*h.model.inverse[j])
    var grip:=_grip(h)
    h.matrices=original
    return grip

func _grip(h: Human) -> Vector3:
    return h.matrices[h.slots.RightFinger2].origin.lerp(h.matrices[h.slots.RightFinger21].origin,.72)
