extends "res://play/schmaus_hand.gd"
## Calibrate to the scan's own palm. At contact the proximal knuckles
## follow the arm solver, the two distal phalanges wrap around the vessel.
var tip:=Vector3.ZERO
var contact_error:=.0

func _joint(h:Human,first:int,wish:Vector3,w:float) -> void:
    var pose:=h.matrices
    var ray:=pose[first+1].origin-pose[first].origin
    if ray.length_squared()<.000001: return
    var q:=Quaternion(ray.normalized(),wish.normalized())
    var turn:=Basis(Quaternion.IDENTITY.slerp(q,w))
    pose[first].basis=turn*pose[first].basis
    pose[first+1].origin=pose[first].origin+turn*ray
    pose[first+1].basis=turn*pose[first+1].basis

func _align(line:Vector3,current:Basis,target:Basis) -> Vector2:
    var projection:=Vector2.ZERO
    for j in 3:
        projection.x+=current[j].slide(line).dot(target[j])
        projection.y+=line.cross(current[j]).dot(target[j])
    return projection

func _sleeve(h:Human,w:float) -> void:
    if w<.001: return
    # The source sit and the idle take have opposite forearm pronation.
    # Distribute axial twist in bind space. Optimising only the bend angle
    # can still leave a near-180 degree spin which collapses a narrow cuff.
    var upper:int=chain[0]
    var elbow:int=chain[1]
    var hand:int=chain[2]
    var pose:=h.matrices
    var u:=pose[upper].origin.direction_to(pose[elbow].origin)
    var v:=pose[elbow].origin.direction_to(pose[hand].origin)
    var shoulder:=(pose[upper-1].basis*h.model.inverse[upper-1].basis).orthonormalized()
    var cloth:=(pose[upper].basis*h.model.inverse[upper].basis).orthonormalized()
    var fore:=(pose[elbow].basis*h.model.inverse[elbow].basis).orthonormalized()
    var cuff:=(pose[hand].basis*h.model.inverse[hand].basis).orthonormalized()
    var rest_u:=cloth
    var rest_v:=fore
    for i in 3:
        var lower:=_align(v,fore,cuff)+_align(v,fore,cloth)*.41
        fore=Basis(v,lower.angle())*fore
        var root:=_align(u,cloth,shoulder)+_align(u,cloth,fore)*.81
        cloth=Basis(u,root.angle())*cloth
    var blend:=smoothstep(.0,.79,w)
    pose[upper].basis=rest_u.slerp(cloth,blend)*rest_u.transposed()*pose[upper].basis
    pose[elbow].basis=rest_v.slerp(fore,blend)*rest_v.transposed()*pose[elbow].basis

func _thumb(h:Human,item:Transform3D,radius:float,w:float) -> void:
    var a:int=chain[3][0]
    var pose:=h.matrices
    var goal:=Vector3(-.011,.086,-.0435)
    if radius>.04:
        goal=Vector3(-.062,.056,-.014)
    elif radius<.02:
        goal=Vector3(.003,.023,-.021)
    var at:=pose[a+2].origin
    var line:=pose[a+1].origin.direction_to(at)
    var pole:=item.basis*Vector3(-.4*direction,.61,-.58)
    var toward:=pose[a].origin.direction_to(item*goal)
    var distal:=item*goal-toward*.013
    var end:=at.lerp(distal,w)
    var previous:=pose[a+1].origin-pose[a].origin
    h._chain([a,a+1,a+2,[]],end,previous.normalized().lerp(pole,w))
    var final:=pose[a+1].origin.direction_to(pose[a+2].origin)
    pose[a+2].basis=Basis(Quaternion(final,line.slerp(toward,w).normalized()))*pose[a+2].basis

func _wrap(h:Human,center:Transform3D,radius:float,grab:float) -> void:
    if grab<=.001: return
    var pose:=h.matrices
    var inverse:=center.affine_inverse()
    _thumb(h,center,radius,grab)
    for i in range(1,5):
        var first:int=chain[3][i*3]
        var prior:=pose[first+2].origin-pose[first+1].origin
        var pad:=radius
        if radius>.04: pad=.046 if i==1 else (.032 if i==4 else .037)
        for j in 2:
            var id:=first+j
            var at:=inverse*pose[id].origin
            var step:=prior.length() if j else pose[id+1].origin.distance_to(pose[id].origin)
            var aim:=Vector2(at.x,at.z)
            var radial:=aim.normalized()
            var tangent:=Vector2(radial.y,-radial.x)*direction
            var target:=(aim+tangent*step).normalized()*(pad+.010-.001*j)
            var ray:=Vector3(target.x-at.x,-.07*step,target.y-at.z)
            if j: pose[id+1].origin=pose[id].origin+prior
            _joint(h,id,center.basis*ray,grab)
    tip=pose[chain[3][5]].origin

func _table(h:Human,rest:Vector3,item:Transform3D,offset:Vector3,w:float,grab:float,blend:float) -> void:
    if blend<.001: return
    var dest:=rest.lerp(item*offset,w)+Vector3.UP*(.057*sin(PI*w))
    var initial:=Vector3(.24*direction,-.184,1.).normalized()
    var final:=item.basis*Vector3(.17*direction,.0,1.).normalized()
    var palm:=Vector3.DOWN.slerp(item.basis.x*direction,w)
    hold(h,dest,initial.slerp(final,w),palm,blend,.08+.17*grab)
    contact_error=error
    _sleeve(h,blend)

func glass(h:Human,item:Transform3D,small:bool,w:float,grab:float,rest:=Vector3.ZERO,blend:=1.) -> void:
    if small:
        if w<.001: return
        hold(h,item*Vector3(-.059,.037,.011),item.basis*Vector3(.17,-.015,1.),item.basis.x,w,.08*grab)
        contact_error=error
        _sleeve(h,w)
    else:
        _table(h,rest,item,Vector3(-.047,.07,.009),w,grab,blend)
    _wrap(h,item,.05 if small else .036,grab)

func pitcher(h:Human,item:Transform3D,w:float,grab:float,rest:Vector3,blend:float) -> void:
    var center:=item.translated_local(preload("res://genuss/gedeck.gd").GRIP)
    _table(h,rest,center,Vector3(.019,.004,.014),w,grab,blend)
    _wrap(h,center,.012,grab)

func button(h:Human,target:Vector3,w:float) -> void:
    if w<.001: return
    var up:=Vector3.UP
    var ahead:=Vector3(.075,.08,1.).normalized()
    var i:int=chain[3][3]
    var length:=relaxed[3].origin.distance_to(relaxed[4].origin)+relaxed[4].origin.distance_to(relaxed[5].origin)
    # Aim the soft tip at the lit start stud, with the other three fingers
    # already curled. The final segment extends 15 mm beyond the joint.
    var hand_goal:=target-up*(base*relaxed[3].origin).x-ahead*(length+.015)
    hold(h,hand_goal,ahead,Vector3.RIGHT,w,.78*w)
    var a:=h.matrices[i].origin
    var line:=a.direction_to(target)
    var second:=h.matrices[i+2].origin-h.matrices[i+1].origin
    _joint(h,i,line,w)
    h.matrices[i+2].origin=h.matrices[i+1].origin+second
    _joint(h,i+1,line,w)
    tip=h.matrices[i+2].origin+line*.015
    var shift:=(target-tip)*w
    var before:=h.matrices[chain[2]]
    h._chain(chain,before.origin+shift,h.matrices[chain[1]].origin-h.matrices[chain[0]].origin)
    var correct:=h.matrices[chain[2]]*before.affine_inverse()
    tip=correct*tip
    contact_error=tip.distance_to(target)
    _sleeve(h,w)
