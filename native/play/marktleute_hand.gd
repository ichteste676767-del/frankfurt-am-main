extends RefCounted
## Calibrate the palm from THIS scan, not a nominal wrist axis. The axes of
## the exported joints differ on the two sides. +Z points along the fingers.
const Human=preload("res://humans/human.gd")
var chain: Array
var base: Basis
var knuckles: Vector3
var relaxed: Array[Transform3D]=[]
var direction: float
var palm:=Vector3.ZERO
var error:=.0
var _shoulder: int
var _reach: float

func _init(h: Human,right: bool) -> void:
    var side:="Right" if right else "Left"
    direction=1. if right else -1.
    var fingers: Array[int]=[]
    var hand: int=h.slots[side+"Hand"]
    _shoulder=h.slots[side+"Shoulder"]
    var first: int=h.slots[side+"Finger0"]
    for i in range(first,first+15):
        fingers.append(i)
    chain=[h.slots[side+"Arm"],h.slots[side+"ForeArm"],hand,fingers]
    _reach=h.matrices[chain[0]].origin.distance_to(h.matrices[chain[1]].origin)+h.matrices[chain[1]].origin.distance_to(h.matrices[hand].origin)
    var wrist:=h.matrices[hand]
    var index:=h.matrices[first+3].origin
    var small:=h.matrices[first+12].origin
    var center:=h.matrices[first+6].origin.lerp(h.matrices[first+9].origin,.5)
    var z:=wrist.origin.direction_to(center)
    var x:=(index-small).slide(z).normalized()
    var frame:=Basis(x,z.cross(x),z).transposed()
    base=frame*wrist.basis
    knuckles=frame*(center-wrist.origin)
    for i in fingers:
        relaxed.append(wrist.affine_inverse()*h.matrices[i])

# A reach does not end at a locked elbow. Roll the shoulder forward on
# its clavicle, using the remaining angle of the shoulder / wrist triangle.
func _protract(pose: Array[Transform3D],goal: Vector3,amount: float) -> void:
    var upper: int=chain[0]
    var a:=pose[_shoulder].origin
    var b:=pose[upper].origin
    var collar:=b-a
    var to:=goal-a
    var size:=collar.length()
    var distance:=to.length()
    var radius:=_reach-.029
    if b.distance_squared_to(goal)<radius*radius or size<.01 or distance<.1:
        return
    var limit:=acos(clampf((size*size+distance*distance-radius*radius)/(2.*size*distance),-1.,1.))
    var angle:=clampf(collar.angle_to(to)-limit,.0,.68)*amount
    var turn:=Basis(collar.cross(to).normalized(),angle)
    var shift:=turn*collar-collar
    pose[_shoulder].basis=turn*pose[_shoulder].basis
    for j in range(upper,upper+3):
        pose[j].origin+=shift

func reach(h: Human,target: Vector3,fingers: Vector3,inward: Vector3,amount: float,curl:=.0) -> void:
    if amount<.001:
        return
    var pose:=h.matrices
    var arm: int=chain[0]
    var elbow: int=chain[1]
    var hand: int=chain[2]
    var z:=fingers.normalized()
    var x:=z.cross(inward).normalized()*direction
    var frame:=Basis(x,z.cross(x),z)
    var wrist:=pose[hand]
    var aim:=target-frame*knuckles
    # Roll the pole into position with the reach. Replacing it in a single
    # frame produces a visible elbow snap even with a stationary wrist.
    var pole:=Vector3(-.57*direction,-1.,-.43)
    var source:=pose[elbow].origin-pose[arm].origin
    var axis:=pose[arm].origin.direction_to(wrist.origin)
    var before:=source.slide(axis).normalized()
    var goal:=wrist.origin.lerp(aim,amount)+Vector3.UP*(amount*(1.-amount)*.53)
    _protract(pose,goal,amount)
    h._chain(chain,goal,before.lerp(pole,amount))
    # First inherit elbow flexion from the chain solve. Blending straight
    # from a dangling wrist to an ear / overhead grip can cross 180° and
    # switch interpolation arcs in the middle of the same gesture.
    pose[hand].basis=pose[hand].basis.slerp(frame*base,amount)
    var corrected:=pose[hand]
    palm=corrected*(base.transposed()*knuckles)
    error=palm.distance_to(target)
    var bend:=Basis(x,curl*direction)
    var pivot:=Vector3.ZERO
    for i in 15:
        var j: int=chain[3][i]
        var next:=corrected*relaxed[i]
        if i>=3 and absf(curl)>.001:
            if i%3==0:
                pivot=next.origin
            next=Transform3D(bend*next.basis,pivot+bend*(next.origin-pivot))
        if amount<.999:
            var n:=pose[j].interpolate_with(next,amount)
            # Do not shorten fingers in the middle of a large wrist roll.
            var parent:=corrected.origin if i%3==0 else pose[j-1].origin
            var radius:=relaxed[i].origin.length() if i%3==0 else relaxed[i].origin.distance_to(relaxed[i-1].origin)
            n.origin=parent+parent.direction_to(n.origin)*radius
            pose[j]=n
        else:
            pose[j]=next
