extends RefCounted

## Keep the loaded part of a shoe in the same patch of world space. Capture
## and body have different sizes, and the controller can brake or slide on
## a wall in the middle of a recorded step. Don't pin the whole foot flat.
const Hold=preload("res://humans/hold.gd")
var heel:=[Vector3.ZERO,Vector3.ZERO]
var toe:=[Vector3.ZERO,Vector3.ZERO]
var offset:=[Vector3.ZERO,Vector3.ZERO]
var strength:=Vector2.ZERO
var last:=Vector3.INF
var elapsed:=0.
var _plant:=[Vector3.ZERO,Vector3.ZERO]
var _first:=-1
var _request:=[Vector3.ZERO,Vector3.ZERO]
var _drop:=.0
var _forward:=.0
var release:=Vector2.ZERO
var destination: Array[Vector3]=[Vector3.ZERO,Vector3.ZERO]
var _heading:=Vector3.ZERO
var _turning:=.0
var _push:=Vector2.ZERO
var _lift:=Vector2.ZERO
var free_step:=false
var _stance:=-1
var _sole_yaw:=Vector2.ZERO

func _release() -> void:
    _push=Vector2.ZERO
    _lift=Vector2.ZERO
    _sole_yaw=Vector2.ZERO
    _stance=-1

func clear() -> void:
    last=Vector3.INF
    strength=Vector2.ZERO
    offset[0]=Vector3.ZERO
    offset[1]=Vector3.ZERO
    _drop=.0
    _forward=.0
    release=Vector2.ZERO
    _heading=Vector3.ZERO
    _turning=.0
    _release()

# Remember the actual idle stance before the first moving sample. A
# character can start walking with either foot ahead of the other one.
func support(pose: Array[Transform3D],h: Hold,world: Transform3D,now: float) -> void:
    last=world.origin
    elapsed=now
    _drop=.0
    _forward=.0
    _first=-1
    release=Vector2.ZERO
    _heading=world.basis.z
    _turning=.0
    _release()
    for i in 2:
        heel[i]=world*h.heel_at(pose,i)
        toe[i]=world*h.toe_at(pose,i)
        offset[i]=Vector3.ZERO
        strength[i]=1.

# The idle take may have a different stance width or even the opposite
# foot in front. Transfer the weight one shoe at a time during HOLD's
# release instead of sliding both soles over the pavement simultaneously.
func settle(pose: Array[Transform3D],idle: Array[Transform3D],h: Hold,world: Transform3D,stopping: bool) -> void:
    release=Vector2.ZERO
    if not stopping:
        _first=-1
        return
    if h.weight>.999:
        _first=0 if h.contacts.x<h.contacts.y else 1
        for i in 2:
            _plant[i]=world*h.heel_at(pose,i)
        return
    if _first<0:
        return
    var inverse:=world.affine_inverse()
    var progress:=1.-h.weight
    var low:=Vector2(h.sole_y(pose,0),h.sole_y(pose,1))
    var arc:=Vector2.ZERO
    # Lead horizontal travel with a little knee lift. Keep both shoes down
    # at the weight transfer half way through the final adjustment.
    for i in 2:
        var start:Vector3=inverse*_plant[i]
        var end:=h.heel_at(idle,i)
        var distance:=Vector2(start.x-end.x,start.z-end.z).length()
        var u:=clampf(2.*progress-(.0 if i==_first else 1.),.0,1.)
        var height:=sin(PI*u)
        arc[i]=minf(.035,distance*.22)*height*height
    # A straight supporting knee cannot reach lower. Settle the pelvis
    # first, then recover the free shoe's arc with the two-bone solve.
    var settle_by:=clampf(maxf(low.x-arc.x,low.y-arc.y)-.001,.0,.029)
    if free_step:
        # A lifted swing foot can still be several centimetres up on
        # the first frame of the blend. It cannot pull the pelvis down
        # until it has actually taken the weight from the other foot.
        var supported:=lerpf(low[1-_first],low[_first],smoothstep(.38,.57,progress))
        settle_by=clampf(supported-.001,.0,.029)*smoothstep(.0,.21,progress)
    if settle_by>.0:
        for j in pose.size():
            pose[j].origin.y-=settle_by
    for i in 2:
        var start:Vector3=inverse*_plant[i]
        var end:=h.heel_at(idle,i)
        var t:=smoothstep(.02,.48,progress) if i==_first else smoothstep(.52,.98,progress)
        var delta:=start.lerp(end,t)-h.heel_at(pose,i)
        delta.y=.0
        delta=delta.limit_length(.126)
        delta.y=maxf(.0,arc[i]+settle_by-low[i])
        if delta.length_squared()>.0000004:
            _place(pose,h._ids[14+i*4],delta)
        if h.controlled:
            heel[i]=world*h.heel_at(pose,i)
            toe[i]=world*h.toe_at(pose,i)
            strength[i]=1.-smoothstep(.003,.017,arc[i])
            # The capture still reports pressure while the final step
            # blends into a different idle stance. Let the terrain pass
            # see where the shoe is about to go before the heel moves.
            var phase:=progress-(.0 if i==_first else .5)
            release[i]=smoothstep(-.215,.063,phase)*(1.-smoothstep(.31,.481,phase))
            destination[i]=world*start.lerp(end,smoothstep(.02,.48,phase+.27))-heel[i]
            destination[i].y=.0

# A flat outsole resists spinning in place. Once the heel rises,
# release its heading so the toe can finish the turn.
func _orient(i: int,line: Vector3,grip: float,weight: float,dt: float) -> float:
    var old: Vector3=toe[i]-heel[i]
    var angle:=angle_difference(atan2(line.x,line.z),atan2(old.x,old.z))
    var flat:=1.-smoothstep(.012,.053,absf(line.y))
    var drag:=grip*flat*_turning
    var limit:=dt*lerpf(14.,5.8,grip)
    var wanted:=lerpf(_sole_yaw[i]*exp(-dt*12.),clampf(angle,-.237,.237),drag)
    _sole_yaw[i]=clampf(move_toward(angle,wanted,limit),-.326,.326)*weight
    return _sole_yaw[i]

# Pass the load onto the forefoot before a trailing leg is fully
# extended. Rotate the hindfoot around the toe joint. The toe stays
# put, including its bend relative to the contact patch.
func _roll(pose: Array[Transform3D],h: Hold,i: int,j: int,low: float) -> Vector3:
    var joint:=pose[j+3].origin
    var lever:=pose[j+2].origin-joint
    var axis:=Vector3(-lever.z,.0,lever.x)
    if axis.length_squared()<.0003:
        return Vector3.ZERO
    var turn:=Basis(axis.normalized(),_push[i])
    var shift:=turn*lever-lever
    pose[j+2].basis=turn*pose[j+2].basis
    pose[j+3].origin-=shift
    shift.y=low-h.sole_y(pose,i)
    return shift

func apply(pose: Array[Transform3D],h: Hold,world: Transform3D,now: float) -> void:
    var dt:=now-elapsed
    elapsed=now
    var fresh:=dt>.072 or dt<=.0 or world.origin.distance_squared_to(last)>.44*.44
    if fresh:
        _first=-1
    var weight:=smoothstep(.26,.9,h.weight)
    if h.controlled and h._stopped<=.0:
        weight=smoothstep(.0,.164,h.weight)
    if fresh or weight<.001:
        clear()
    var travel:=world.basis.inverse()*(world.origin-last) if not fresh else Vector3.ZERO
    last=world.origin
    # A seek on a visible pedestrian resamples the clip at the same
    # simulation time. There is no velocity between these two poses.
    # The fresh anchor above starts a new contact on the next step.
    if weight<.001 or dt<=.0:
        return
    var inverse:=world.basis.inverse()
    var speed:=travel.z/dt
    var forward:=smoothstep(.38,1.31,speed)*(1.-smoothstep(.31,1.24,absf(travel.x)/dt))
    _forward=lerpf(_forward,forward,1.-exp(-dt*12.))
    var depth:=.0
    var softness:=.0026*weight
    var ceiling:=.034
    var walk:=.0
    if free_step:
        var pace:=Vector2(travel.x,travel.z).length()/dt
        walk=smoothstep(.35,1.08,pace)*(1.-smoothstep(1.7,2.4,pace))
        var strong:=0 if h.contacts.x>h.contacts.y else 1
        if h.contacts[strong]>.64:
            _stance=strong
    elif h.controlled:
        _release()
    if h.controlled:
        # A pivot can carry the hip a long way around a loaded shoe.
        # Bend the supporting knee and retain the anchor through the
        # brake, then release the extra margin as rotation dies away.
        var velocity:=_heading.distance_to(world.basis.z)/maxf(.001,dt) if not _heading.is_zero_approx() else .0
        _heading=world.basis.z
        _turning=maxf(smoothstep(1.67,4.2,velocity),_turning-dt*3.1)
        ceiling+=.028*_turning
    for i in 2:
        var a:=world*h.heel_at(pose,i)
        var b:=world*h.toe_at(pose,i)
        var pivot:=h.toes[i]
        # Roll off from the heel to the metatarsal head. Compare the same
        # material point at both times, including during heading changes.
        var low:=h.sole_y(pose,i)
        var confidence:=smoothstep(.18,.76,h.contacts[i])*(1.-smoothstep(.024,.068,low))*weight
        if free_step:
            confidence=smoothstep(.12,.58,h.contacts[i])*(1.-smoothstep(.022,.056,low))*weight
            # A change of recording sometimes leaves a short pressure
            # gap. In a walk the outgoing foot carries the body through
            # that gap until the incoming heel starts bearing weight.
            if i==_stance:
                var release_at:=smoothstep(.21,.56,h.contacts[1-i])
                var retain:=walk*(1.-release_at)*(1.-smoothstep(.016,.047,low))
                confidence=maxf(confidence,retain*weight)
        var j:=h._ids[14+i*4]
        var ankle:=pose[j+2].origin
        # A wider shoe and pelvis change the clearance of the captured
        # swing. Pass on the outside of the supporting ankle and flex the
        # knee just enough for the toe to clear the pavement.
        var side:=1. if i==0 else -1.
        var free:=(1.-smoothstep(.03,.61,h.contacts[i]))*weight*_forward
        var width:=clampf(.065-side*ankle.x,.0,.057)*free
        var slide: Vector3=(world.basis.x*side*width).lerp(offset[i],exp(-dt*18.))
        var grip:=minf(confidence,strength[i])
        if free_step and not fresh and (_turning>.0 or absf(_sole_yaw[i])>.0001):
            var twist:=_orient(i,b-a,grip,weight,dt)
            if absf(twist)>.0001:
                var heading:=Basis(Vector3.UP,twist)
                pose[j+2].basis=heading*pose[j+2].basis
                pose[j+3].basis=heading*pose[j+3].basis
                pose[j+3].origin=ankle+heading*(pose[j+3].origin-ankle)
                a=world*h.heel_at(pose,i)
                b=world*h.toe_at(pose,i)
        if grip>.001:
            var ground: Vector3=heel[i].lerp(toe[i],pivot)-a.lerp(b,pivot)
            ground.y=.0
            var support_radius:=.186+.154*_turning if h.controlled else .123
            if free_step:
                support_radius=.217+.17*_turning
            slide=slide.lerp(ground,grip).limit_length(support_radius)
        var request:=inverse*slide
        if free_step:
            # A sidestep in the middle of a pivot may finish after the
            # player has already resumed walking straight. Steer the
            # *free* ankle into its own lane before it takes the load.
            var x:=side*(ankle.x+request.x)
            var lane:=clampf(x,.057,.142)
            request.x+=side*(lane-x)*_forward*(1.-grip)
            if not fresh and _forward>.01:
                # Re-enter the lane over the swing. A supporting shoe
                # on the outside of an arc can be well beyond it.
                var previous: Vector3=inverse*(heel[i].lerp(toe[i],pivot)-a.lerp(b,pivot))
                var width_rate:=lerpf(2.,4.,smoothstep(1.6,4.7,speed))
                var lateral:=move_toward(previous.x,request.x,dt*lerpf(width_rate,.22,grip))
                request.x=lerpf(request.x,lateral,smoothstep(.13,.74,_forward)*weight)
        request.y=maxf(.0,.034-low)*free*(1.-smoothstep(.13,.41,absf(ankle.z)))
        if free_step and not fresh:
            # A change of take can put a fast swing shoe almost flat
            # on the road. Clear the surface as the sole accelerates.
            var path: Vector3=a.lerp(b,pivot)+world.basis*request-heel[i].lerp(toe[i],pivot)
            var sweep:=smoothstep(.72,3.8,Vector2(path.x,path.z).length()/dt)
            var height:=lerpf(.032,.054,smoothstep(1.71,4.2,speed))
            _lift[i]=lerpf(_lift[i],sweep*height,1.-exp(-dt*38.))
            var swing:=(1.-smoothstep(.07,.58,h.contacts[i]))*weight
            request.y=maxf(request.y,maxf(.0,_lift[i]-low)*swing)
            if i==_stance:
                request.y*=1.-walk*grip
        _request[i]=request
        # A horizontal lock alone forces straight legs to skid and can
        # snap the knee to the opposite side of the hip–ankle line. Solve
        # the pelvis height jointly for both legs before placing either.
        var knee:=pose[j+1].origin
        var top:=pose[j].origin
        var reach:=top.distance_to(knee)+knee.distance_to(ankle)-softness
        var span:=ankle+request-top
        var needed:=-span.y-sqrt(maxf(.0,reach*reach-span.x*span.x-span.z*span.z))
        if free_step:
            var rear:=smoothstep(.078,.27,-span.z)*smoothstep(.12,.82,confidence)
            var push:=.38*rear*smoothstep(.0,.047,needed+.006*maxf(.0,speed))
            _push[i]=lerpf(_push[i],push,1.-exp(-dt*(27. if push>_push[i] else 16.)))
            if _push[i]>.0001:
                var change:=_roll(pose,h,i,j,low)
                _request[i]+=change
                span+=change
                needed=-span.y-sqrt(maxf(.0,reach*reach-span.x*span.x-span.z*span.z))
                a=world*h.heel_at(pose,i)
                b=world*h.toe_at(pose,i)
        depth=maxf(depth,needed)
        strength[i]=confidence
        heel[i]=a
        toe[i]=b
    if free_step or _turning>.0:
        # Leave room between the ankles when they pass side by side.
        # Route the less loaded shoe around the planted one.
        var between: Vector3=pose[h._ids[16]].origin+_request[0]-pose[h._ids[20]].origin-_request[1]
        var narrow:=(1.-smoothstep(.098,.295,absf(between.z)))*(1.-smoothstep(.036,.16,absf(between.y)))
        # A capture selected in a hairpin can outlast the turn itself.
        # Keep the inside ankle clear until it has finished its swing.
        var gap:=maxf(.0,lerpf(.012,.098,narrow)-between.x) if free_step else maxf(.0,lerpf(.008,.093,narrow)-between.x)*_turning
        var left_share:=clampf(.5+.75*(strength.y-strength.x),.0,1.)
        _request[0].x+=gap*left_share
        _request[1].x-=gap*(1.-left_share)
    var desired:=clampf(depth,.004*weight,ceiling*weight)
    _drop=lerpf(_drop,desired,1.-exp(-dt*(24.+15.*_turning if desired>_drop else 12.)))
    _drop=minf(_drop,ceiling*weight)
    if _drop>.0:
        for j in pose.size():
            pose[j].origin.y-=_drop
    for i in 2:
        var request:Vector3=_request[i]+Vector3.UP*_drop
        var j:=h._ids[14+i*4]
        var delta:=_place(pose,j,request,minf(_drop*.73,softness))
        var actual:=world.basis*(delta-Vector3.UP*_drop)
        heel[i]+=actual
        toe[i]+=actual
        actual.y=.0
        offset[i]=actual

static func _place(pose: Array[Transform3D],i: int,delta: Vector3,softness:=.0) -> Vector3:
    var top:=pose[i].origin
    var old:=pose[i+1].origin
    var end:=pose[i+2].origin
    var thigh:=old-top
    var shin:=end-old
    var span:=end-top
    var reach:=thigh.length()+shin.length()-softness
    var target:=span+delta
    if target.length_squared()>reach*reach:
        # Keep the sole under load on the ground, even at full extension.
        # Slide it along the reachable arc instead of stretching the shins.
        target.y=maxf(target.y,-reach)
        var flat:=Vector2(target.x,target.z).limit_length(sqrt(maxf(.0,reach*reach-target.y*target.y)))
        target.x=flat.x
        target.z=flat.y
    var d:=target.length()
    if d<.08:
        return Vector3.ZERO
    var axis:=target/d
    var pole:=thigh.slide(span.normalized()).slide(axis)
    var front:=pose[i].basis.y.slide(axis).normalized()
    pole=(pole+front*.016).normalized() if pole.dot(front)>.0 else front
    var x:=(thigh.length_squared()-shin.length_squared()+d*d)/(2.*d)
    var new_thigh:=axis*x+pole*sqrt(maxf(0.,thigh.length_squared()-x*x))
    var new_shin:=target-new_thigh
    pose[i].basis=Basis(Quaternion(thigh.normalized(),new_thigh.normalized()))*pose[i].basis
    pose[i+1].basis=Basis(Quaternion(shin.normalized(),new_shin.normalized()))*pose[i+1].basis
    pose[i+1].origin=top+new_thigh
    pose[i+2].origin=top+target
    pose[i+3].origin+=target-span
    return target-span
