extends "res://play/marktleute_hand.gd"
## Calibrate the five fingers in the same frame as the scanned palm. +X
## points towards the bass. The left scan has a reversed knuckle basis.
const Board = preload("res://klavier/instrument.gd")
const SPREAD := [.058,.034,.011,-.013,-.037]
var notes: Array[int]=[]
var tips:=PackedVector3Array()
var desired:=PackedVector3Array()
var contact:=.0
var wrist:=Vector3.ZERO
var shift:=.0
var _lift:=.0
var _weight:=PackedFloat32Array()
var _offset:=PackedVector3Array()
var _turn:=.0
var _rest:=Vector3.ZERO
var _idle:=.0
var _last: Array=[]
var _masks: Array=[[],[],[],[],[],[]]
var _twist:=.0
var _span:=PackedFloat32Array()

func prepare() -> void:
    wrist=Vector3(-.097*direction,.849,-.165)
    _rest=wrist
    _weight.resize(5)
    _offset.resize(5)
    for i in 5:
        var a:=relaxed[i*3].origin
        var b:=relaxed[i*3+1].origin
        var c:=relaxed[i*3+2].origin
        _span.append(a.distance_to(b)+b.distance_to(c)+(.015 if i in [1,2,3] else .013)-.001)
    tips.resize(5)
    desired.resize(5)
    notes.resize(5)
    notes.fill(-1)
    for mask in range(1,32):
        var digits: Array[int]=[]
        for j in 5:
            if mask & (1<<j): digits.append(j if direction>0 else 4-j)
        _masks[digits.size()].append(digits)

func _fingering(group: Array) -> void:
    if group==_last: return
    _last=group.duplicate()
    if group.is_empty():
        notes.fill(-1)
        return
    var best:=INF
    var fingers: Array=[]
    var centre:=.0
    var pitches:=PackedFloat32Array()
    for note in group: pitches.append(Board.at(note))
    for mask in _masks[group.size()]:
        var x:=.0
        for i in mask.size(): x+=pitches[i]-direction*float(SPREAD[mask[i]])
        x/=mask.size()
        # Prefer the nearest viable fingering, keep sustained notes under
        # their own fingers, avoid a short thumb underneath a black key.
        var score:=.09*pow(x-wrist.x,2.)
        for i in mask.size():
            var j: int=mask[i]
            var delta:=pitches[i]-x-direction*float(SPREAD[j])
            score+=delta*delta
            if j==0: score+=.00039 if Board.black(group[i]) else .000077
            if j==4: score+=.000067
            if notes[j]==group[i]: score-=.00034
        if score<best:
            best=score
            fingers=mask
            centre=x
    notes.fill(-1)
    for i in fingers.size():
        notes[fingers[i]]=group[i]
    shift=centre

func _strike(j: int,n: int,depth: float) -> Vector3:
    var sharp:=Board.black(n)
    var z:=.003 if sharp else (-.065 if j==0 else -.053 if j==4 else -.039)
    var y:=(.784 if sharp else .77)-(.166-z)*.042*depth+.0057
    return Vector3(Board.at(n),y,z)

func _project(v: Vector3) -> Vector3:
    # Each active fingertip constrains the wrist to a ball whose radius is
    # the measured reach of that digit. Project the relaxed wrist into the
    # intersection. Lower the arch a little for octaves and wide voicings.
    var basis:=Basis(Vector3.UP,_turn)*Basis(Vector3.RIGHT*direction,Vector3.UP*direction,Vector3.BACK)*base
    for _pass in 5:
        var correction:=Vector3.ZERO
        var count:=0
        for j in 5:
            var n:=notes[j]
            if n<0: continue
            var delta:=_strike(j,n,1.)-v-basis*relaxed[j*3].origin
            var d:=delta.length()
            if d>_span[j]:
                correction+=delta*((d-_span[j])/d)
                count+=1
        if not count: break
        v+=correction/float(count)
        v.y=maxf(.805,v.y)
    return v

func plan(group: Array,dt: float,anticipate: int) -> void:
    _fingering(group)
    var x:=shift
    var touch:=not group.is_empty()
    var black:=false
    for n in group:
        if Board.black(n): black=true
    var upcoming:=not touch and anticipate>=21
    _idle=.0 if touch else _idle+dt
    if _idle>.19: _rest.x=lerpf(_rest.x,-.094*direction,1.-exp(-dt*5.2))
    if not touch:
        x=Board.at(anticipate)-.013*direction if upcoming else _rest.x
    var distance:=absf(x-wrist.x)
    _lift=lerpf(_lift,minf(.041,distance*.25),1.-exp(-dt*29.))
    var thumb:=notes[0]>=21
    var short:=knuckles.z<.09
    var v:=Vector3(x,.831 if not short else .824,-.167 if not short else -.147)
    if thumb: v.z+=.021
    if black:
        v.y+=.012
        v.z+=.041
    v.y+=.009 if upcoming else .017 if not touch else .0
    if touch: v=_project(v)
    var speed:=1.-exp(-dt*(59. if touch else 24. if upcoming else 10.))
    wrist=wrist.lerp(v,speed)
    if touch: _rest.x=lerpf(-.093*direction,x,.81)
    _turn=lerp_angle(_turn,clampf((x+.145*direction)*.8,-.25,.25),speed)
    for j in 5:
        _weight[j]=move_toward(_weight[j],1. if notes[j]>0 else .0,dt*24.)

func _finger(h: Human,j: int,tip: Vector3,w: float) -> void:
    var i: int=chain[3][j*3]
    var pose:=h.matrices
    var base_point:=pose[i].origin
    var middle:=pose[i+1].origin
    var end:=pose[i+2].origin
    var length:=.017 if j in [1,2,3] else .015
    var last:=middle.direction_to(end)
    var reach:=base_point.distance_to(middle)+middle.distance_to(end)
    var down:=Vector3(.0,-.701,.713).lerp(Vector3(.0,-.936,.352),_weight[j]).normalized()
    if j==0: down=Vector3(.26*direction,-.66,.704).normalized()
    var aim:=tip-down*length
    if aim.distance_to(base_point)>reach-.001:
        # Extend the distal phalanx for wide intervals instead of growing bones.
        var direct:=base_point.direction_to(tip)
        down=down.lerp(direct,smoothstep(reach-.001,reach+.012,aim.distance_to(base_point))).normalized()
        aim=tip-down*length
    var target:=end.lerp(aim,w)
    var pole:=Vector3(.0,1.,.47) if j>0 else Vector3(.3*direction,.61,-.3)
    h._chain([i,i+1,i+2,[]],target,pole)
    var direction_now:=pose[i+1].origin.direction_to(pose[i+2].origin)
    var final:=last.lerp(down,w).normalized()
    pose[i+2].basis=Basis(Quaternion(direction_now,final))*pose[i+2].basis
    tips[j]=pose[i+2].origin+final*length
    desired[j]=tip
    if notes[j]>0 and w>.98: contact=maxf(contact,tip.distance_to(tips[j]))

func _align(line: Vector3,skin: Basis,dest: Basis) -> Vector2:
    var turn:=Vector2.ZERO
    for axis in 3:
        turn.x+=skin[axis].slide(line).dot(dest[axis])
        turn.y+=line.cross(skin[axis]).dot(dest[axis])
    return turn

func place(h: Human,actor_origin: Vector3,amount: float,depth: PackedFloat32Array) -> void:
    contact=.0
    if amount<.001: return
    var local:=wrist-actor_origin+Vector3.UP*_lift
    var f:=Vector3(sin(_turn),.0,cos(_turn))
    var frame:=Basis(f.cross(Vector3.DOWN)*direction,Vector3.UP*direction,f)
    var pose:=h.matrices
    var elbow: int=chain[1]
    var hand: int=chain[2]
    reach(h,local+frame*knuckles,f,Vector3.DOWN,amount)
    # The seated capture bends each wrist differently. Solve the forearm
    # roll in skin space so the jacket and watch follow the palm on both
    # scans. Only rotation about the elbow-wrist axis leaves the IK intact.
    var line:=pose[elbow].origin.direction_to(pose[hand].origin)
    var forearm: Basis=(pose[elbow].basis*h.model.inverse[elbow].basis).orthonormalized()
    var cuff: Basis=(pose[hand].basis*h.model.inverse[hand].basis).orthonormalized()
    var upper: int=chain[0]
    var sleeve: Basis=(pose[upper].basis*h.model.inverse[upper].basis).orthonormalized()
    var best:=_align(line,forearm,cuff)*.725+_align(line,forearm,sleeve)*.275
    _twist+=angle_difference(_twist,best.angle())
    pose[elbow].basis=Basis(line,_twist*amount)*pose[elbow].basis
    if amount<.1: return
    for j in 5:
        var n:=notes[j]
        var first: int=chain[3][j*3]
        var end:=pose[first+2].origin
        var pad:=actor_origin+end+pose[first+1].origin.direction_to(end)*(.016 if j in [1,2,3] else .014)
        pad.y=maxf(.795 if pad.z>-.02 else .782,pad.y+.003)
        if n>0:
            _offset[j]=_strike(j,n,depth[n-21])
        var tip:=pad.lerp(_offset[j],_weight[j])
        _finger(h,j,tip-actor_origin,smoothstep(.33,1.,amount))
