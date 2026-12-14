extends "res://play/marktleute_hand.gd"
## Calibrate to the actual knuckles of each scanned hand. A pad target
## means the last phalanx plus the fingertip, not the wrist or the palm.
var _twist:=.0
var _turn:=Quaternion.IDENTITY
var _bend:=.0
var tip:=Vector3.ZERO
var contact:=.0

func _pad(i: int) -> Vector3:
    var distal:=relaxed[i+2].origin
    return distal+relaxed[i+1].origin.direction_to(distal)*.017

func _digit(frame: Basis,i: int,curl: float) -> Vector3:
    var pivot:=frame*base*relaxed[i].origin
    return pivot+Basis(frame.x,curl*direction)*(frame*base*_pad(i)-pivot)

func grasp(h: Human,target: Vector3,fingers: Vector3,inward: Vector3,w: float,curl: float,pad:=-1) -> void:
    if w<.001:
        _twist=.0
        _turn=Quaternion.IDENTITY
        return
    var upper: int=chain[0]
    var elbow: int=chain[1]
    var wrist: int=chain[2]
    var pose:=h.matrices
    var rest:=pose[elbow].basis.inverse()*pose[wrist].basis
    var z:=fingers.normalized()
    var x:=z.cross(inward).normalized()*direction
    var frame:=Basis(x,z.cross(x),z)
    var aim:=target-(_digit(frame,pad,curl) if pad>0 else frame*knuckles)
    var source:=pose[elbow].origin-pose[upper].origin
    var axis:=pose[upper].origin.direction_to(pose[wrist].origin)
    var before:=source.slide(axis).normalized()
    var goal:=pose[wrist].origin.lerp(aim,w)+Vector3(-.105*direction,.63,.0)*(w*(1.-w))
    _protract(pose,goal,w)
    # Carry the elbow plane around the shoulder rather than choosing an
    # arbitrary new pole when the hand starts to lift.
    var ray:=pose[upper].origin.direction_to(goal)
    var old:=(Basis(Quaternion(axis,ray))*before).slide(ray).normalized()
    var pole:=Vector3(-.57*direction,-1.,-.43).slide(ray).normalized()
    if old.length_squared()<.1: old=pole
    if pole.length_squared()<.1: pole=old
    var delta:=old.signed_angle_to(pole,ray)
    if w<.064: _bend=delta
    _bend+=angle_difference(_bend,delta)
    h._chain(chain,goal,old.rotated(ray,_bend*smoothstep(.0,.8,w)))
    # Shortest-path slerp can change sides at 180 degrees in the middle
    # of a partial exit. Keep the same quaternion hemisphere throughout.
    var natural:=pose[wrist].basis
    var q:=(frame*base*natural.inverse()).orthonormalized().get_rotation_quaternion()
    if q.dot(_turn)<.0: q=-q
    _turn=q
    pose[wrist].basis=frame*base if w>.999 else Basis(Quaternion.IDENTITY.slerpni(q,w))*natural
    var hand:=pose[wrist]
    palm=hand*(base.transposed()*knuckles)
    error=hand.origin.distance_to(aim)
    var line:=pose[elbow].origin.direction_to(hand.origin)
    var diff:=(hand.basis*(pose[elbow].basis*rest).inverse()).orthonormalized().get_rotation_quaternion()
    var spin:=2.*atan2(line.dot(Vector3(diff.x,diff.y,diff.z)),diff.w)
    _twist+=angle_difference(_twist,spin)
    pose[elbow].basis=Basis(line,.59*clampf(_twist,-2.36,2.36)*smoothstep(.0,.63,w))*pose[elbow].basis
    var pivot:=Vector3.ZERO
    var bend:=Basis.IDENTITY
    for i in 15:
        var j: int=chain[3][i]
        var next:=hand*relaxed[i]
        if i>=3:
            if i%3==0:
                pivot=next.origin
                var flex:=curl if pad<0 or i==pad else curl-.093
                bend=Basis(x,flex*direction*w)
            next=Transform3D(bend*next.basis,pivot+bend*(next.origin-pivot))
        pose[j]=next
    if pad>0:
        var digit: int=chain[3][pad]
        var distal:=pose[digit+2].origin
        tip=distal+pose[digit+1].origin.direction_to(distal)*.017
        contact=tip.distance_to(target)

func pinch(h: Human,hold: Vector3,amount: float) -> void:
    if amount<.001: return
    var first: int=chain[3][0]
    var pose:=h.matrices
    var origin:=pose[first].origin
    var point:=pose[first+2].origin
    var axis:=origin.direction_to(point)
    var before:=(pose[first+1].origin-origin).slide(axis).normalized()
    var goal:=hold-origin.direction_to(hold)*.013
    var pole:=before.lerp(Vector3(.0,.46,-1.),amount)
    h._chain([first,first+1,first+2,[]],point.lerp(goal,amount),pole)


func wrap(h: Human,sleeve: Transform3D,amount: float) -> void:
    if amount<.001: return
    var pose:=h.matrices
    var local:=sleeve.affine_inverse()
    # Four fingertips on the back of the cardboard. Thumb in front.
    for n in range(1,5):
        var j: int=chain[3][n*3]
        var base_point:=pose[j].origin
        var last:=pose[j+2].origin
        var end:=last+pose[j+1].origin.direction_to(last)*.017
        var pad:=local*end
        pad.z=-.021
        var turn:=Quaternion(base_point.direction_to(end),base_point.direction_to(sleeve*pad))
        var bend:=Basis(Quaternion.IDENTITY.slerp(turn,amount))
        for k in range(j,j+3):
            pose[k]=Transform3D(bend*pose[k].basis,base_point+bend*(pose[k].origin-base_point))
