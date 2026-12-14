extends RefCounted

## Live rider on the original Human skeleton. Everything through apply()
## is in bicycle metres, so the crank, bar and shoes share the same frame
## even far from the map origin. No scene queries or animation assets.
const Human=preload("res://humans/human.gd")
const Bike=preload("res://rad/masse.gd")
const Limb=preload("res://rad/koerper/seite.gd")
const Stop=preload("res://rad/koerper/stand.gd")
const Mount=preload("res://rad/koerper/aufstieg.gd")
const Shoe=preload("res://rad/koerper/sohle.gd")
var pedal_pitch:=Vector2.ZERO
var _h:Human
var _sides:Array[Limb]=[]
var _neutral:Array[Basis]=[]
var _offset:=PackedVector3Array()
var _extras:=PackedInt32Array()
var _parents:=PackedInt32Array()
var _phase:=.0
var _steer:=.0
var _speed:=.0
var _power:=.0
var _accel:=.0
var _air:=.0
var _landing:=.0
var _slow:=.0
var _look:=.0
var _bend:=.0
var _bank:=.0
var _slope:=.0
var _road:=Basis.IDENTITY
var _t:=1.
var _approach:=Transform3D.IDENTITY
var _root:=Transform3D.IDENTITY
var _from:=1.
var _fresh:=true
var _support:=Stop.new()
var _plant:=Transform3D.IDENTITY
var _entry:Array[Transform3D]=[]
var _entry_yaw:=.0
var _approach_step:=.0
var _previous_height:=.0
var _vertical:=.0
var _compression:=.0
var _impulse:=.0
var _breath:=.0
var _old_lock:=false
var _old_lean:=.0
var _old_yaw:=.0
var _old_pitch:=.0
var _old_load:=.0
var _seat:=.0
var _style:=.0
var _wind:=.0
var _beat:=.0
var _push:=.0
var _stand:=.0
var _drift:=.0
var _turn:=.0
var _swing:=.0

func setup(human) -> void:
    if is_instance_valid(_h):
        release()
    _h=human
    _old_lock=_h.lock_pose
    _old_lean=_h.lean
    _old_yaw=_h.look_yaw
    _old_pitch=_h.look_pitch
    _old_load=_h.carrying
    _entry.assign(_h.matrices)
    _entry_yaw=.0
    _support.clear()
    _h.play("stand",.0)
    _h.lock_pose=true
    _h.lean=.0
    _h.look_pitch=.0
    _h.look_yaw=.0
    _h.carrying=.0
    if _h.hold:
        _h.hold.reset()
    if _h.stand:
        _h.stand.clear()
    if _h.body_motion:
        _h.body_motion.prepare(.0,Vector3.ZERO,.0,Vector3.ZERO,false,false)
    var stand:Dictionary=_h.model.clips.stand
    var rest:Array[Transform3D]=[]
    _sides.clear()
    _extras.clear()
    _parents.clear()
    _neutral.clear()
    _offset.resize(_h.matrices.size())
    for j in _h.matrices.size():
        var q:Vector4=stand.q[j]
        rest.append(Transform3D(Basis(Quaternion(q.x,q.y,q.z,q.w).normalized()),stand.p[j]))
        _neutral.append(_h.model.inverse[j].basis.inverse().orthonormalized())
        var name:=_h.model.bones[j]
        if j>0 and j<6:
            _offset[j]=rest[j-1].inverse()*rest[j].origin
        elif name.begins_with("Bust") or name.begins_with("Jiggle"):
            var parent:=3 if name.begins_with("Bust") else 0
            _extras.append(j)
            _parents.append(parent)
            _offset[j]=rest[parent].inverse()*rest[j].origin
    for i in 2:
        _sides.append(Limb.new(_h.person_id,_h.slots,rest,i))
    _seat=Bike.SADDLE.y+clampf(.102+(_h.height-1.82)*.20,.064,.114)
    if _h.person_id=="kaan":
        _seat+=.018
    elif _h.person_id=="jessi":
        _seat-=.007
    _style=clampf((1.82-_h.height)*6.,-.5,1.)
    _compression=.0
    _impulse=.0
    _vertical=.0
    _breath=fmod(_h.clock+_h._phase,TAU)
    _fresh=true
    _t=1.
    pedal_pitch=Vector2.ZERO

func release() -> void:
    if not is_instance_valid(_h):
        return
    if _h.impact_pose==self:
        _h.impact_pose=null
    _h.lock_pose=_old_lock
    _h.look_pitch=_old_pitch
    _h.look_yaw=_old_yaw
    _h.lean=_old_lean
    _h.carrying=_old_load
    if _h.body_motion and _h.parts.has("body"):
        _h.body_motion.jacket.rest(_h.parts.body)
    if _h.stand:
        _h.stand.clear()
    # Return the sampled standing pose even if a warp interrupted a ride.
    if _h.is_inside_tree() and _t>.00001:
        _h._force_pose=true
        _h.advance(.0)
    _entry.clear()
    _support.clear()
    _h=null

func ride(dt:float,frame:Transform3D,phase:float,steer:float,speed:float,effort:float,lift:float,slow:float,look:float) -> void:
    _t=1.
    _entry.clear()
    _root=Transform3D.IDENTITY
    _step(dt,frame,phase,steer,speed,effort,lift,slow,look)

func mount(dt:float,frame:Transform3D,phase:float,steer:float,t:float,outside:Transform3D,side:float) -> void:
    _t=clampf(t,.0,1.)
    _from=signf(side)
    _approach=frame.affine_inverse()*outside
    _approach_step=maxf(.0,-.31-_approach.origin.z)
    if _fresh or _t>.95:
        _entry_yaw=angle_difference(_approach.basis.get_euler().y,-_from*.45)
    _root=_approach.interpolate_with(Transform3D.IDENTITY,smoothstep(.03,.93,_t))
    _step(dt,frame,phase,steer,.0,.0,.0,1.,.0)

func _step(dt:float,frame:Transform3D,phase:float,steer:float,speed:float,effort:float,lift:float,slow:float,look:float) -> void:
    if not is_instance_valid(_h):
        return
    dt=maxf(.0,dt)
    var response:=1. if _fresh else 1.-exp(-dt*11.)
    _phase=phase
    _steer=steer
    var target:=clampf(slow,.0,1.)
    _slow=target if _fresh or target==.0 or target==1. else move_toward(_slow,target,dt*3.92)
    _bank=atan2(-frame.basis.x.y,frame.basis.y.y)
    _slope=asin(clampf(frame.basis.z.y,-1.,1.))
    _road=Basis(Vector3.BACK,_bank)
    _plant=_support.place(dt,frame,_road,_slow,_t)
    # Remove the ordinary climb rate. A kerb or landing first lifts the
    # bike under the moving rider, who absorbs it in knees and elbows.
    var vertical:=.0
    if not _fresh and dt>.001 and dt<.12:
        vertical=clampf((frame.origin.y-_previous_height)/dt-speed*sin(_slope),-5.,5.)
    _previous_height=frame.origin.y
    _impulse=clampf(_impulse*exp(-dt*9.)+maxf(.0,vertical-_vertical-.035)*.28,.0,1.)
    _compression=lerpf(_compression,_impulse,1.-exp(-dt*24.))
    _vertical=vertical
    _power=lerpf(_power,clampf(effort,.0,1.),response)
    var acceleration:=.0 if _fresh or dt<.001 else clampf((speed-_speed)/dt,-7.,5.)
    _accel=lerpf(_accel,acceleration,response)
    _speed=speed
    var up:=clampf(lift,.0,1.)
    _landing=.0 if _fresh else _landing*exp(-dt*7.)+maxf(.0,_air-up)*response
    _air=lerpf(_air,up,1. if _fresh else 1.-exp(-dt*18.))
    _bend=lerpf(_bend,clampf(.84*_bank+.42*_steer,-.64,.64),response)
    _look=lerpf(_look,clampf(look,-1.23,1.23),1. if _fresh else 1.-exp(-dt*8.6))
    _breath=fmod(_breath+dt*(2.11+1.93*_power),TAU)
    _fresh=false
    _wind=smoothstep(.4,11.5,speed)
    _stand=smoothstep(.04,.93,_slow)
    _push=_power*(1.-_stand)
    _beat=sin(_phase-.27)*_push
    _drift=sin(_breath*.52)*(.003+.005*_stand)
    _turn=clampf(_steer*.50+_bend*.20+_look*.12,-.55,.55)
    _swing=Mount.swing(_t)
    if _h.is_inside_tree():
        _h.global_transform=frame*_root
    else:
        _h.transform=frame*_root
    if _h._quality>2:
        return
    # The final-pose callback runs before Human uploads skin matrices,
    # derives eye orientation and simulates hair. Never send a second,
    # standing skeleton to the GPU or run terrain IK from the bike.
    var body:=_h.body_motion
    _h.body_motion=null
    _h.impact_pose=self
    _h._force_pose=true
    _h.advance(dt)
    _h.impact_pose=null
    _h.body_motion=body
    if body and _h._quality==0 and _h.parts.has("body"):
        body.jacket.advance(_h,dt)

func apply(pose:Array[Transform3D],_sample:float) -> bool:
    if not _entry.is_empty() and _t<.22:
        var w:=smoothstep(.0,.22,_t)
        for j in pose.size():
            pose[j]=_entry[j].interpolate_with(pose[j],w)
    if _t<=.000001:
        pedal_pitch=Vector2.ZERO
        return true
    if _t<1.:
        var approach:=_approach
        # The walk can arrive from any street heading. Turn into the
        # handlebars before committing the supporting foot to the pedal.
        var pivot:=_entry_yaw*smoothstep(.0,.282,_t)
        approach.basis=Basis(_road.y,pivot)*approach.basis
        for j in pose.size():
            pose[j]=approach*pose[j]
    var before:=pose[3]
    for i in 2:
        _feet(_sides[i],pose,i)
        _prepare_grip(_sides[i])
    _body(pose)
    for s in _sides:
        s.pedal(pose,_t)
        _hands(s,pose,before)
    if _t<1.:
        var inverse:=_root.inverse()
        for j in pose.size():
            pose[j]=inverse*pose[j]
    return true

func _feet(s:Limb,pose:Array[Transform3D],i:int) -> void:
    var sign_x:=s.side
    var c:=cos(_phase)*sign_x
    var f:=sin(_phase)*sign_x
    # Push with a level foot. Let the heel rise through bottom dead
    # centre, then draw the shoe back under the rider on the upstroke.
    var stroke:=.182-.16*c-.136*f+.055*c*f+_push*.044
    var angle:=lerpf(.066-.063*c-.111*f,stroke,smoothstep(.02,.48,_push))
    angle+=_air*.092
    if i==0:
        angle*=1.-_stand
    pedal_pitch[i]=angle*smoothstep(.43,.75,_t)
    var pedal:=Basis(Vector3.RIGHT,pedal_pitch[i])
    var patch:=Transform3D(pedal*Basis(Vector3.UP,sign_x*.044),
        Bike.pedal(sign_x,_phase)+pedal.y*Shoe.PLATFORM)
    if i==0 and _slow>.0:
        var w:=smoothstep(.0,.97,_slow)
        var arc:=sin(PI*w)
        patch=patch.interpolate_with(_plant,w)
        patch.origin+=Vector3(.095,.092,.032)*arc
        patch.basis=Basis(Vector3.RIGHT,.164*arc)*patch.basis
    var wide:=.064+.080*maxf(.0,c)+.055*_push
    s.orbit=.0
    s.knee_pole=Vector3(sign_x*wide+_bend*.102,.0,1.)
    if i==0:
        s.knee_pole.x+=.26*_stand
    if _t<1.:
        var anchor:=Vector3.INF
        if (not _entry.is_empty() or _approach_step>.0) and _t<.55:
            anchor=(_approach*s.shoe.patch(_entry[s.thigh+2]).origin if not _entry.is_empty()
                else s.shoe.patch(pose[s.thigh+2]).origin)
            if sign_x!=_from:
                # The last walking stride can leave the trailing foot
                # well behind the body. Take a small step into the turn
                # before the other shoe takes the rider's weight.
                var across:=clampf(.436+.60*(absf(_approach.origin.x)-.58),.40,.53)
                var inside:=_road*Vector3(_from*across,.001,clampf(_approach.origin.z,-.33,.092))
                var step:=smoothstep(.0,.127+.094*_approach_step,_t)
                var height:=minf(.072,anchor.distance_to(inside)*.20)
                anchor=anchor.lerp(inside,step)+_road.y*height*sin(PI*step)
            else:
                anchor+=_road.y*(.001-anchor.dot(_road.y))*smoothstep(.0,.080,_t)
        patch=Mount.foot(s,pose,patch,_t,_from,anchor)
    s.shoe.place(patch)

func _body(pose:Array[Transform3D]) -> void:
    var breath:=sin(_breath)
    var surge:=smoothstep(.65,1.,_power)*smoothstep(.8,3.8,_speed)*(1.-_stand)
    var double:=cos(2.*_phase-.66)*_push
    var load:=sin(_phase-.61)*_push*(.037+.041*surge)
    var hip_roll:=-load-.095*_stand+_drift
    var hip_turn:=-.068*_beat+.030*_stand+.024*_bend
    var bow:=.408+.191*_wind+.119*_push+.093*surge+.105*_air
    bow+=.014*_accel+.019*double+.015*breath+.047*_style
    bow+=.109*_compression
    bow=lerpf(bow,.263+.012*breath,_stand)
    var sit:=Vector3(.019*_beat+.019*surge*_beat+.019*_bend+_drift,
        _seat-.006*double+.049*surge+.076*_air-.040*_landing-.067*_compression,
        Bike.SADDLE.z+.033+.060*surge+.008*_push+.003*_accel+.052*_air)
    var stopped:=_road*Vector3(.071+_drift-.32*_support.lift,.904-.043*_style,-.011+.005*breath)
    sit=sit.lerp(stopped,_stand)
    var pelvis:=Transform3D(Basis.from_euler(Vector3(.61*bow,hip_turn,hip_roll))*_neutral[0],sit)
    var body_weight:=1.
    if _t<1.:
        body_weight=smoothstep(.0,.75,_t)
        # A wall can force the controller to select an exit beside the
        # rear rack. Include the step along the bike before reaching up.
        var walk:=pose[0].origin+Vector3.BACK*_approach_step*smoothstep(.0,.274,_t)
        pelvis.origin=walk.lerp(sit,smoothstep(.015,.731,_t))
        pelvis.origin+=Vector3(_from*.041,.143,-.045)*_swing
        pelvis.origin.x+=_from*.151*smoothstep(.287,.466,_t)*(1.-smoothstep(.50,.646,_t))
        pelvis.origin.z+=.044*smoothstep(.535,.663,_t)*(1.-smoothstep(.671,.86,_t))
        pelvis.basis=pose[0].basis.slerp(pelvis.basis,body_weight)
        pelvis.basis=Basis.from_euler(Vector3(.568,-_from*.677,-_from*.36)*_swing)*pelvis.basis
    # The ankle targets win over vertical bounce. A soft reach limit
    # distributes any necessary drop before either knee goes straight.
    var reserve:=lerpf(.003,.018,(1.-_stand)*body_weight)
    var room:=minf(_sides[0].clearance(pelvis,reserve),_sides[1].clearance(pelvis,reserve))
    var soft:=.012
    pelvis.origin.y+=minf(.0,room)-pow(maxf(.0,soft-absf(room)),2.)/(4.*soft)
    pose[0]=pelvis
    var roll:=_bank*.27-.078*_bend+sin(_phase-.94)*_push*(.047+.066*surge)+_drift
    var twist:=_turn+.074*_push*sin(_phase+.72)
    var pitch:=bow+.017*breath+.59*_swing
    twist-=_from*.17*_swing
    roll+=_from*.126*_swing
    var face:=_look+.40*_bend+.041*sin(_breath*.61)-_from*.55*_swing
    var sight:=.037+.036*_wind+.011*breath+.70*_slope+.34*_swing+.022*double
    for j in range(1,6):
        var axis:Basis
        if j==1:
            axis=Basis.from_euler(Vector3(.89*pitch,lerpf(hip_turn,twist,.31),lerpf(hip_roll,roll,.31)))
        elif j==2:
            axis=Basis.from_euler(Vector3(1.11*pitch,.67*twist,.64*roll))
        elif j==3:
            axis=Basis.from_euler(Vector3(1.18*pitch,twist,roll))
        elif j==4:
            axis=Basis.from_euler(Vector3(.45*pitch+.55*sight,lerpf(twist,face,.50),.45*_bank))
        else:
            axis=Basis(Vector3.BACK,.81*_bank)*Basis.from_euler(Vector3(sight,face,.009*breath))
        var desired:=axis*_neutral[j]
        if body_weight<1.:
            desired=pose[j].basis.slerp(desired,body_weight)
        pose[j]=Transform3D(desired,pose[j-1]*_offset[j])
    # Keep eye orientation independent of reaching over the outside
    # grip, e.g. braking hard at full lock. The legs stay on the pedals.
    var pivot:=pose[1].origin
    var extra:=maxf(_sides[0].lean(pose[3],pivot),_sides[1].lean(pose[3],pivot))
    extra*=smoothstep(.60,.88,_t)
    if extra>.00001:
        var flex:=Basis(Vector3.RIGHT,extra)
        for j in range(1,5):
            pose[j].origin=pivot+flex*(pose[j].origin-pivot)
            pose[j].basis=(flex if j<4 else Basis(Vector3.RIGHT,.48*extra))*pose[j].basis
        pose[5].origin=pose[4]*_offset[5]
    for i in _extras.size():
        var j:=_extras[i]
        var parent:=_parents[i]
        pose[j]=Transform3D(pose[parent].basis*_neutral[parent].transposed()*_neutral[j],pose[parent]*_offset[j])

func _prepare_grip(s:Limb) -> void:
    var grip:=s.grip
    grip.brake=smoothstep(1.35,5.2,-_accel)*smoothstep(.2,1.2,_speed)
    var roll:=-.012*_accel+.029*_beat*s.side-.037*_air+.15*grip.brake
    grip.weight=1.
    grip.goal=grip.target(_steer,roll)

func _hands(s:Limb,pose:Array[Transform3D],before:Transform3D) -> void:
    var grip:=s.grip
    if _t<1.:
        var weight:=smoothstep(.014,.308,_t) if s.side==_from else smoothstep(.163,.628,_t)
        var follow:=pose[3]*before.inverse()
        for j in range(s.arm-1,s.arm+18):
            pose[j]=follow*pose[j]
        grip.weight=weight
        grip.goal=pose[grip.hand].interpolate_with(grip.goal,weight)
        grip.goal.origin+=Vector3(.053*s.side,.171,.035)*sin(PI*weight)
    var forward:=.58+.121*_stand+.100*_wind+.061*_push-.021*s.side*_beat
    var width:=.58+.22*_push+.16*_air+.17*_compression-.16*s.side*_bend
    s.bars(pose,forward*grip.weight,width)
