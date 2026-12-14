extends RefCounted
## When disembarkation was requested in advance, take the weight on
## the short aisle armrest before rising. Release as the hips move forward.
const Actor=preload("res://humans/swimmer.gd")
var _reach:=.0

func reset() -> void:
    _reach=.0

func brace(actor: Actor,coach: Transform3D,chair: Vector3,side: float,
        dt: float,waiting: bool,ready: bool,time_up: float) -> void:
    if waiting:
        _reach=move_toward(_reach,1. if ready else .0,dt*1.72)
    var w:=smoothstep(.0,1.,_reach)
    if not waiting:
        w*=1.-smoothstep(.288,.658,time_up)
    if w<.0001: return
    if actor._arms.is_empty():
        actor._indices()
    var ids: Array=actor._arms[1 if side>.0 else 0]
    var joints:=actor.matrices
    var upper: int=ids[0]
    var elbow: int=ids[1]
    var wrist: int=ids[2]
    var space:=actor.global_transform.affine_inverse()*coach
    # The pad ends .178 m ahead of the cushion centre. Drape the
    # fingers over that edge. Clear the leather on the way there and back.
    var support:=space*(chair+Vector3(.057,.104,.292*side))
    var draw:=joints[wrist].origin.lerp(support,w)+space.basis.y*(.079*sin(PI*w))
    var pole:=joints[elbow].origin-joints[upper].origin
    pole=pole.lerp(space.basis*Vector3(-.141,-.085,.16*side),w)
    actor._chain(ids,draw,pole)
    var hand:=joints[wrist]
    var fingers: Array=ids[3]
    var across:=side*(joints[fingers[3]].origin-joints[fingers[12]].origin).normalized()
    var forward:=((joints[fingers[6]].origin+joints[fingers[9]].origin)*.5-hand.origin).slide(across).normalized()
    var source:=Basis(across,forward.cross(across),forward)
    var palm:=Basis(-space.basis.z,space.basis.y,space.basis.x)*Basis(Vector3.RIGHT,.12)
    var rotation:=Basis.IDENTITY.slerp((palm*source.transposed()).orthonormalized(),w)
    var turn:=Transform3D(rotation,hand.origin-rotation*hand.origin)
    joints[wrist]=turn*hand
    for j in fingers:
        joints[j]=turn*joints[j]
    for j in range(upper,fingers[-1]+1):
        RenderingServer.skeleton_bone_set_transform(actor.skeleton,j,joints[j]*actor.model.inverse[j])
