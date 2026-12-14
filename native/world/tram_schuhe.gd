extends RefCounted
## Register the measured shoe soles to the raised floor over the bogie.
## The seat is fixed in rail coordinates. Two people on that same cushion
## can need quite different knee angles to reach the deck with both feet.
const Actor = preload("res://humans/human.gd")
const Support = preload("res://humans/standfuss.gd")
const Shoe = preload("res://humans/hold.gd")
const Contact = preload("res://fx/kontakt.gd")
const DECK := .628
const AISLE := .374

static func prepare(actor: Actor) -> void:
    if actor.hold or OS.has_environment("ASTRA_NO_HOLD"):
        return
    actor.hold = Shoe.new()
    actor.hold.setup(actor,hash(actor._phase))
    actor.hold.controlled = actor.body_motion!=null
    if not OS.has_environment("ASTRA_NO_FOOT_LOCK"):
        actor.stand = Support.new()

static func ground(actor: Actor,height: float,weight:=1.) -> void:
    if weight<=.0001 or not actor.hold:
        return
    var pose := actor.matrices
    for side in 2:
        var correction := height-actor.hold.sole_y(pose,side)
        if absf(correction)<.0002:
            continue
        var first: int = actor.slots.LeftUpLeg if side==0 else actor.slots.RightUpLeg
        Support._place(pose,first,Vector3.UP*(correction*weight))
        for j in range(first,first+4):
            RenderingServer.skeleton_bone_set_transform(actor.skeleton,j,pose[j]*actor.model.inverse[j])

# Reuse the street contact lobes in the carriage's local space. The
# contact follows the springs, even at a stop or on a curved section.
static func shadow(layer: Contact,actor: Actor,floor_y: float) -> void:
    if not actor.hold:
        return
    var local := layer.global_transform.affine_inverse()*actor.global_transform
    var seat := floor_y==DECK
    for i in 2:
        var heel := local*actor.hold.heel_at(actor.matrices,i)
        var toe := local*actor.hold.toe_at(actor.matrices,i)
        var at := heel.lerp(toe,.49)
        if absf(at.x)>1.105:
            continue
        var opacity := 1.-smoothstep(.013,.161,minf(heel.y,toe.y)-floor_y)
        at.y=floor_y+.003
        var diff := toe-heel
        var width := .294
        if seat:
            width=clampf((absf(at.x)-.537)*2.1,.105,width)
        layer._stamp(at,atan2(diff.x,diff.z),width,.491,opacity*.79,.0)
    if seat:
        var hip := local*actor.matrices[0].origin
        var load := 1.-smoothstep(1.206,1.34,hip.y)
        hip.y=1.071
        layer._stamp(hip,.0,.48,.384,load*.74,1.)
