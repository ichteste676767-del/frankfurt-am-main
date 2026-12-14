extends RefCounted

## Hand-supported lateral speed vault and an unsupported hurdler's split.
## World positions are measured in metres. Only the limb choreography
## scales with the skeleton. +X is the runner's left, +Z is forward.
const Hold=preload("res://humans/hold.gd")
const Stand=preload("res://humans/standfuss.gd")
var time:=.0
var contact:=.0
var support:=0
var wrist:=Vector3.INF
var _rest: Array[Transform3D]
var _start: Array[Transform3D]
var _side:=.0
var _scale:=1.
var _origin: Vector3
var _along: Vector3
var _palm: Vector3
var _crest:=.0
var _front:=.0
var _back:=.0
var _duration:=.0
var _entry:=.20
var _fold_time:=.0
var _reach:=.0
var _hand_frame: Basis
var _toe:=Vector3.INF
var _push_foot:=0
var _arc: Array[Quaternion]

func _init(actor,path) -> void:
    _start.assign(actor.matrices)
    var feet: Hold=actor.hold
    _push_foot=0 if feet.sole_y(_start,0)<feet.sole_y(_start,1) else 1
    if feet.sole_y(_start,_push_foot)<.042:
        _toe=actor.global_transform*feet.toe_at(_start,_push_foot)
    for j in actor.matrices.size():
        _rest.append(Hold._reference(actor.model.clips.stand,j))
    if actor._arms.is_empty():
        actor._indices()
    _origin=path.origin
    _along=path.along
    _palm=path.palm
    if _palm.is_finite():
        # A rail approached from the back is within arm's reach much
        # sooner than the same rail approached across the seat.
        _entry=lerpf(.165,.20,smoothstep(.57,1.05,(_palm-_origin).dot(_along)))
    _front=path.near
    _back=path.far
    _duration=path.duration
    _fold_time=clampf(path.rise-.045,.177,.30)
    _crest=path.crest+path.origin.y
    _scale=actor.height/1.82
    # Carry the forward foot over the obstacle on a hurdle. For a vault
    # the available length of top rail decides which hand takes the load.
    _side=path.side if _palm.is_finite() else signf(_start[actor.slots.RightFoot].origin.z-_start[actor.slots.LeftFoot].origin.z)
    if is_zero_approx(_side):
        _side=-1.
    support=0 if _side>.0 else 1
    var arm: Array=actor._arms[support]
    var hand: int=arm[2]
    _reach=_rest[arm[0]].origin.distance_to(_rest[arm[1]].origin)+_rest[arm[1]].origin.distance_to(_rest[hand].origin)
    # Back of hand, middle metacarpal and span of the four knuckles.
    var fingers: Array=arm[3]
    var forward:=(_rest[fingers[6]].origin-_rest[hand].origin).normalized()
    var across:=(_rest[fingers[12]].origin-_rest[fingers[3]].origin)*_side
    var up:=forward.cross(across).normalized()
    _hand_frame=Basis(up.cross(forward),up,forward).transposed()

func _body(actor,hip: Vector3,lean: float,roll: float,twist: float) -> void:
    var pose: Array[Transform3D]=actor.matrices
    var chest:=Basis(Vector3.BACK,roll)*Basis(Vector3.RIGHT,lean)*Basis(Vector3.UP,twist)
    var pelvis:=Basis(Vector3.BACK,roll*.72)*Basis(Vector3.RIGHT,lean*.41)*Basis(Vector3.UP,twist*.6)
    var gaze:=Basis(Vector3.BACK,roll*.34)*Basis(Vector3.RIGHT,lean*.29)*Basis(Vector3.UP,twist*.39)
    pose[0]=Transform3D(pelvis*_rest[0].basis,hip)
    for j in range(1,pose.size()):
        var parent: int=actor._arm_parent[j]
        if parent<0:
            pose[j]=pose[3]*(_rest[3].inverse()*_rest[j])
            continue
        var turn:=pelvis if j>=actor.slots.LeftUpLeg else chest
        if j==1:
            turn=pelvis.slerp(chest,.68)
        elif j==4:
            turn=chest.slerp(gaze,.48)
        elif j==5:
            turn=gaze
        pose[j]=Transform3D(turn*_rest[j].basis,pose[parent]*actor._arm_offset[j])

func _shoe(actor,leg: Array,roll: float,pitch: float,yaw: float) -> void:
    var pose: Array[Transform3D]=actor.matrices
    var foot: int=leg[2]
    var toe: int=leg[3][0]
    var turn:=Basis(Vector3.BACK,roll)*Basis(Vector3.RIGHT,pitch)*Basis(Vector3.UP,yaw)
    pose[foot].basis=turn*_rest[foot].basis
    pose[toe]=pose[foot]*(_rest[foot].inverse()*_rest[toe])

func _press(actor,arm: Array,weight: float,push: float) -> void:
    var pose: Array[Transform3D]=actor.matrices
    var hand: int=arm[2]
    # Lead with the heel of the palm, roll off the fingers. A direct
    # wrist slerp from a twisting forearm can flip as it passes vertical.
    var pitch:=lerpf(lerpf(1.09,1.97,push),.058,weight)
    var roll:=-_side*.61*(1.-weight)
    var flat:=Basis(Vector3.UP,_side*.086)*Basis(Vector3.RIGHT,pitch)*Basis(Vector3.BACK,roll)*_hand_frame
    var old:=pose[hand]
    pose[hand].basis=flat*_rest[hand].basis
    var transform:=pose[hand]*old.inverse()
    for i in arm[3]:
        pose[i]=transform*pose[i]
    if weight<.001:
        return
    # Relaxed stand has curled fingers. Open them from the knuckles so
    # the wrist can bear weight without closing a fist through the slat.
    for i in range(1,5):
        var j: int=arm[3][3*i]
        for k in range(j,j+2):
            var distal: Vector3=(pose[k+1].origin-pose[k].origin).normalized()
            var reach:=Vector3(_side*(.10+.075*i),-.08-.09*(k-j),1.).normalized()
            var bend:=Basis(Quaternion.IDENTITY.slerp(Quaternion(distal,reach),weight))
            var delta:=Transform3D(bend,pose[k].origin-bend*pose[k].origin)
            for m in range(k,j+3):
                pose[m]=delta*pose[m]

func _vault(actor,world: Vector3,distance: float) -> void:
    var pose: Array[Transform3D]=actor.matrices
    var s:=_side
    var plant: Vector3=actor.to_local(_palm)
    var over:=smoothstep(_front-.71,_front+.08,distance)
    var away:=smoothstep(_back-.03,_back+.92,distance)
    var reach:=smoothstep(-.272,.182,plant.z)*(1.-smoothstep(.565,1.10,plant.z))
    contact=reach*smoothstep(.08,_entry+.002,time)
    var push:=smoothstep(.0,.76,-plant.z+.22)
    var tuck:=(1.-away)*over
    var bank:=.61+.26*reach+.176*tuck-.46*away
    var airborne:=smoothstep(-.095,.242,time)*smoothstep(-.05,.17,_duration-time)
    var top:=_crest+(.37+.087*push+.023*tuck)*_scale
    var hip:=Vector3(-s*(.047+.066*over)*(1.-away),.0,-.035*(1.-away))*_scale
    hip.y=lerpf(_origin.y+_rest[0].origin.y,top,airborne)-world.y
    _body(actor,hip,.56+.405*reach+.19*tuck-.24*away,-s*bank,s*(.13-.45*push))
    var arm: Array=actor._arms[support]
    wrist=plant+Vector3(-s*.004,.035,-.036)*_scale
    # Push up through a bent arm. Near full extension lower the shoulder
    # girdle with the trunk instead of stretching the forearm.
    var shoulder: Vector3=pose[arm[0]].origin
    var relative:=wrist-shoulder
    var correction:=relative.normalized()*clampf(relative.length()-_reach+.045,.0,.19)*contact
    if correction.length_squared()>.000001:
        for j in pose.size():
            pose[j].origin+=correction
    var swing:=pose[arm[0]].origin+Vector3(s*.23,-.286-.06*push,lerpf(.28,-.30,push))*_scale
    actor._chain(arm,swing.lerp(wrist,contact),Vector3(s*.88,.71,-1.))
    _press(actor,arm,contact,push)
    var free: Array=actor._arms[1-support]
    var counter:=Vector3(-s*(.29+.117*tuck),-.18+.26*tuck,.31-.23*away)*_scale
    actor._chain(free,pose[free[0]].origin+counter,Vector3(-s*.75,-1.,-.53))
    var lead: Array=actor._legs[1-support]
    var trail: Array=actor._legs[support]
    var kick:=Vector3(-s*lerpf(.27,.60,over),-.36+.294*over,.255+.096*over)
    var fold:=Vector3(-s*lerpf(.02,.38,over),-.32+.312*over,-.49+.225*over)
    kick=kick.lerp(Vector3(-s*.15,-.68,.37),away)
    fold=fold.lerp(Vector3(s*.09,-.59,-.34),smoothstep(_back+.21,_back+1.09,distance))
    actor._chain(lead,pose[0].origin+kick*_scale,Vector3(-s*.65,-.04,1.))
    actor._chain(trail,pose[0].origin+fold*_scale,Vector3(-s*.93,-.21,.69))
    _shoe(actor,lead,-s*.85*tuck,.12+.17*(1.-tuck),-s*.24*tuck)
    _shoe(actor,trail,-s*1.04*tuck,.41+.42*(1.-tuck),s*.31*tuck)

func _hurdle(actor,world: Vector3,distance: float) -> void:
    var pose: Array[Transform3D]=actor.matrices
    var s:=_side
    var u:=time/_duration
    var over:=smoothstep(.17,.56,u)
    var away:=smoothstep(_back-.045,_back+.87,distance)
    var stride:=smoothstep(.39,.87,u)
    var drive:=sin(PI*smoothstep(.04,.91,u))
    var lift:=4.*u*(1.-u)
    var y:=lerpf(_origin.y+_rest[0].origin.y,_crest+.545*_scale,lift)
    _body(actor,Vector3(.0,y-world.y,-.042),.32+.41*drive,s*.17*drive,-s*(.24+.19*drive-.60*stride))
    var lead: Array=actor._legs[1-support]
    var trail: Array=actor._legs[support]
    var kick:=Vector3(-s*.131,-.34+.096*drive,.25+.437*over)
    var fold:=Vector3(s*(.16+.30*drive),-.32+.131*drive,-.53+.258*over+.085*stride)
    actor._chain(lead,pose[0].origin+kick.lerp(Vector3(-s*.09,-.67,.37),away)*_scale,Vector3(-s*.12,.3,1.))
    actor._chain(trail,pose[0].origin+fold.lerp(Vector3(s*.11,-.59,-.36),smoothstep(_back+.22,_back+1.04,distance))*_scale,Vector3(s*.91,-.21,.66))
    _shoe(actor,lead,.0,-.39*drive,-s*.07)
    _shoe(actor,trail,s*1.19*drive,.78-.54*drive,-s*.26)
    var front: Array=actor._arms[support]
    var rear: Array=actor._arms[1-support]
    actor._chain(front,pose[front[0]].origin+Vector3(-s*.19*drive,.09-.31*stride,.33+.095*drive-.27*stride)*_scale,Vector3(s*.35,-1.,-.51))
    actor._chain(rear,pose[rear[0]].origin+Vector3(-s*(.16+.103*drive),-.33+.105*drive,-.18-.12*drive+.38*stride)*_scale,Vector3(-s*.55,-.08,-1.))

func _clearance(actor) -> void:
    var pose: Array[Transform3D]=actor.matrices
    var world: Transform3D=actor.global_transform
    var h: Hold=actor.hold
    var progress:=(world.origin-_origin).dot(_along)
    for i in 2:
        var heel:=world*h.heel_at(pose,i)
        var toe:=world*h.toe_at(pose,i)
        var a:=(heel-_origin).dot(_along)
        var b:=(toe-_origin).dot(_along)
        var low:=world.origin.y+h.sole_y(pose,i)
        var above:=smoothstep(_front-.76,_front-.045,maxf(a,b))*(1.-smoothstep(_back+.06,_back+.56,minf(a,b)))
        # Fold the trailing leg a fraction of a stride later. Make this
        # a lower bound on sole height, not a second upward impulse.
        var delay:=.033 if i==support else .0
        var t:=_fold_time+delay
        var lift:=smoothstep(.012+delay,t,time)
        var anticipation:=smoothstep(_front-1.48,_front-.62,progress)*(1.-smoothstep(t,t+.14,time))
        var target:=lerpf(_origin.y,_crest+.047,maxf(above,anticipation)*lift)
        var change:=Vector3.ZERO
        if time<.122 and i==_push_foot and _toe.is_finite():
            # Finish the last push on the ball of the foot before it lifts.
            var pressure:=(1.-smoothstep(.018,.113,time))*(1.-smoothstep(.035,.106,low-_origin.y))
            change=world.basis.transposed()*(_toe-toe).limit_length(.18)*pressure
        if time<t+.094:
            var retreat:=maxf(.0,maxf(a,b)-_front+.056)
            change-=world.basis.transposed()*_along*minf(.34,retreat)*(1.-smoothstep(t-.006,t+.094,time))
        change.y=maxf(.0,target-low) if above>.0 or time<.3 else .0
        var top:=h._ids[14+i*4]
        if change.length_squared()>.000001:
            Stand._place(pose,top,change)
        # The folded shin swings well behind the knee. Let the shoe
        # follow it even after the clearance correction has bent the leg.
        var ankle:=pose[top+2].origin
        var shin:=(ankle-pose[top+1].origin).normalized()
        var forward:=(pose[top+3].origin-ankle).normalized()
        var flex:=forward.angle_to(shin)
        if flex>1.50:
            var rot:=Basis(Quaternion.IDENTITY.slerp(Quaternion(forward,shin),(flex-1.50)/flex))
            var pivot:=Transform3D(rot,ankle-rot*ankle)
            pose[top+2]=pivot*pose[top+2]
            pose[top+3]=pivot*pose[top+3]
            var clearance:=target-world.origin.y-h.sole_y(pose,i)
            if clearance>.001:
                Stand._place(pose,top,Vector3.UP*clearance)

func _transition(actor,source: Array[Transform3D],weight: float) -> void:
    # Shoulder and elbow can each sweep a large arc. Interpolating a
    # moving wrist in world space can switch between opposite half-turns
    # at 180 degrees. Keep the chosen arc in each joint's parent frame.
    var pose: Array[Transform3D]=actor.matrices
    if _arc.is_empty():
        _arc.resize(pose.size())
        _arc.fill(Quaternion.IDENTITY)
    var goal: Array[Transform3D]=pose.duplicate()
    for j in pose.size():
        var parent: int=actor._arm_parent[j]
        if j>0 and parent<0:
            pose[j]=pose[3]*(_rest[3].inverse()*_rest[j])
            continue
        var before:=source[j].basis
        var after:=goal[j].basis
        if parent>=0:
            before=source[parent].basis.transposed()*before
            after=goal[parent].basis.transposed()*after
        var diff:=(before.transposed()*after).orthonormalized().get_rotation_quaternion()
        if diff.dot(_arc[j])<.0:
            diff=-diff
        _arc[j]=diff
        var local:=before*Basis(Quaternion.IDENTITY.slerpni(diff,weight).normalized())
        if parent<0:
            pose[j]=Transform3D(local,source[j].origin.lerp(goal[j].origin,weight))
        else:
            pose[j]=Transform3D(pose[parent].basis*local,pose[parent]*actor._arm_offset[j])

func apply(actor) -> void:
    var pose: Array[Transform3D]=actor.matrices
    var world: Vector3=actor.global_position
    var distance: float=(world-_origin).dot(_along)
    var entering:=time<_entry
    var blend:=smoothstep(.015,.204,_duration-time)
    if entering:
        var u:=time/_entry
        blend=lerpf(smoothstep(.0,1.,u),u,.49)
    var base: Array[Transform3D]
    if blend<.99999:
        base=_start.duplicate() if entering else pose.duplicate()
    if _palm.is_finite():
        _vault(actor,world,distance)
    else:
        _hurdle(actor,world,distance)
    if blend<.99999:
        if entering:
            for j in base.size():
                base[j].origin.y-=world.y-_origin.y
        else:
            var settle:=maxf(.0,base[0].origin.y+world.y-_crest-.426*_scale)
            for j in base.size():
                base[j].origin.y-=settle
        _transition(actor,base,blend)
    elif not _arc.is_empty():
        _arc.clear()
    _clearance(actor)
