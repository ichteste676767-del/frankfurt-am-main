extends "res://humans/human.gd"
## Follow the brass corner of the actual hinge, including on an interrupted
## opening. Preserve the wrist pose, finger offsets and upper arm lengths.
var grip:=Vector3.INF
var reach:=.0
var _arm: Array=[]

func lid(at: Vector3,weight: float) -> void:
    grip=at
    reach=weight

func adjust_pose(_pose: Array[Transform3D]) -> void:
    if reach<.001 or not grip.is_finite(): return
    if _arm.is_empty():
        var fingers: Array[int]=[]
        for j in model.bones.size():
            if model.bones[j].begins_with("LeftFinger"):
                fingers.append(j)
        _arm=[slots.LeftArm,slots.LeftForeArm,slots.LeftHand,fingers]
    var wrist:=matrices[slots.LeftHand].origin
    var palm:=wrist.lerp(matrices[slots.LeftFinger2].origin,.65)
    var target:=palm.lerp(to_local(grip),reach)
    # Rotating the forearm moves the palm relative to the wrist. Recompute
    # the offset on the posed chain to keep the palm against the brass.
    for i in 4:
        var hand:=matrices[slots.LeftHand].origin
        var span:=matrices[slots.LeftFinger2].origin-hand
        var goal:=target-.65*span
        if goal.distance_squared_to(hand)<.000004: break
        _chain(_arm,goal,Vector3(.51,-1.,-.68))
