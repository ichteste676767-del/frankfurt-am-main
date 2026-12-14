extends "res://play/marktleute_hand.gd"
## A merchant reaches away from the torso. A diner reaches back towards
## their own face. Solve the latter from the knuckles first, so that the
## elbow rolls forwards under the glass and the wrist stays near neutral.
var bend_angle:=.0
var _bones: Array
var _roll:=.0

func hold(h: Human,target: Vector3,fingers: Vector3,inward: Vector3,w: float,curl: float) -> void:
    if w<.001:
        return
    var upper: int=chain[0]
    var elbow: int=chain[1]
    var wrist: int=chain[2]
    var a:=h.matrices[upper].origin
    var b:=h.matrices[elbow].origin
    var c:=h.matrices[wrist].origin
    var joint_rest:=h.matrices[elbow].basis.transposed()*h.matrices[wrist].basis
    var pole:=Vector3(-.42*direction,-1.,.51)
    var dist:=maxf(.001,a.distance_to(target))
    var axis:=a.direction_to(target)
    var u:=a.distance_to(b)
    var v:=b.distance_to(c)+knuckles.length()
    var along:=clampf((u*u-v*v+dist*dist)/(.00001+2.*dist),-u,u)
    var below:=pole.slide(axis).normalized()
    var joint:=a+axis*along+below*sqrt(maxf(.0,u*u-along*along))
    var straight:=joint.direction_to(target)
    var turn:=straight.angle_to(fingers)
    var natural:=straight.slerp(fingers.normalized(),minf(.6,.36/maxf(.001,turn)))
    var pad:=inward.slide(natural)
    if pad.length_squared()<.006:
        pad=Vector3(direction,.0,.0).slide(natural)
    reach(h,target,natural,pad,w,curl)
    var touch:=h.matrices[wrist]
    var start:=h.matrices[upper].origin
    var prior:=start.direction_to(h.matrices[elbow].origin)
    if _bones.is_empty():
        _bones=[upper,elbow,wrist,[]]
    # The hand and its curled fingers are already calibrated. Re-solve
    # only the upper and lower arm around the same wrist position.
    h._chain(_bones,touch.origin,prior.lerp(pole,smoothstep(.03,.76,w)))
    h.matrices[wrist]=touch
    var line:=h.matrices[elbow].origin.direction_to(touch.origin)
    # Share pronation with the forearm. Leaving all of the axial rotation
    # on the wrist collapses the scanned jacket right above the cuff.
    var swing:=h.matrices[elbow].basis
    var diff:=(touch.basis*joint_rest.transposed()*swing.transposed()).orthonormalized().get_rotation_quaternion()
    var spin:=2.*atan2(Vector3(diff.x,diff.y,diff.z).dot(line),diff.w)
    if w<.04:
        _roll=.0
    _roll+=angle_difference(_roll,spin)
    var angle:=clampf(_roll,-2.36,2.36)*.55*smoothstep(.03,.81,w)
    h.matrices[elbow].basis=Basis(line,angle)*swing
    bend_angle=line.angle_to(touch.origin.direction_to(palm))
