extends RefCounted
## Sit in the actual first carriage. The seat and the camera move with the
## coach. From the aisle the player can walk freely or finish disembarking.
const Plan=preload("res://hbf/lage.gd")
const Shoes=preload("res://world/tram_schuhe.gd")
const Human=preload("res://humans/human.gd")
const HIP:=Vector3(-12.60,1.491,-.94)
const TO_AISLE:=1.995
const RISE:=1.21
const FRONT:=-8.5
const BACK:=-21.5
const SEATS:=[11,12,31,32]
const SHOULDER:=0
const WINDOW:=1
const EYES:=2
enum Phase { IN, REST, RISE_UP, OUT }
var game
var station
var player
var cam
var active:=false
var requested:=false
var seat:=11
var phase:=Phase.REST
var body:=HIP
var _source:=Vector3.ZERO
var _basis:=Transform3D.IDENTITY
var _chair:=HIP
var _stand:=Vector3.ZERO
var _lane:=Vector3.ZERO
var _axis:=Plan.TOWARD_CITY
var _view:=0
var _prior_view:=0
var _start_yaw:=.0
var _start_eye:=Transform3D.IDENTITY
var _last_pos:=Vector3.ZERO
var _start_fov:=.0
var _progress:=.0
var _wait:=.0
var _clock:=.0
var _last_step:=.0
var _course: Array[Vector3]=[]
var _length:=.0
var _free:=false
var _stance:=Vector3.ZERO
var _requested_stand:=false
var _side:=1.
var _angle:=.0
var _tilt:=.0
var _directed:=true
var _arriving:=false
var _composition:=.0
var _lens:=preload("res://hbf/sitzblick.gd").new()
var _armrest:=preload("res://hbf/sitzblick_auflage.gd").new()

func setup(app,host) -> void:
    game=app
    station=host
    cam=app.camera
    player=app.player

static func cushion(n: int) -> Vector3:
    return Vector3(HIP.x-(3.92 if n>=30 else .0),HIP.y,HIP.z if n%2 else -HIP.z)

func nearest() -> int:
    if active or not station.train or station.opening<.98 or player.state!="foot" or player.pace>2.38:
        return -1
    var u: Vector3=station.train.to_local(player.global_position)
    if absf(u.z)>.605 or u.y>1.17 or u.y<.83 or u.x> -11.2 or u.x< -16.96:
        return -1
    var best:=INF
    var choice:=-1
    var side:=sin(cam.yaw-Plan.TOWARD_CITY)
    for n: int in SEATS:
        var target:=cushion(n)
        var along:=absf(u.x-target.x-.45)
        if along>.808:
            continue
        var distance:=along+absf(u.z-target.z)*.58+side*target.z*.36
        if distance<best:
            best=distance
            choice=n
    return choice

func take(n: int,arriving: bool) -> void:
    if active or n not in SEATS:
        return
    seat=n
    _arriving=arriving
    _composition=.0
    active=true
    requested=false
    _requested_stand=false
    _progress=.0
    _wait=.0
    _clock=.0
    _last_step=.0
    _free=false
    _directed=true
    _prior_view=cam.mode
    _view=EYES if cam.mode==2 else SHOULDER
    _chair=cushion(n)
    _lens.reading_light(station.train,_chair)
    _armrest.reset()
    _stand=Vector3(_chair.x+.45,Plan.PLATFORM,_chair.z)
    _lane=Vector3(_stand.x,Plan.PLATFORM,.0)
    _side=-signf(_chair.z)
    _start_eye=cam.global_transform
    _start_fov=cam.fov
    _start_yaw=player.yaw
    _basis=station.train.global_transform
    _source=_basis.affine_inverse()*player.global_position
    _source.y=Plan.PLATFORM
    _stance=player.avatar.position
    _angle=cam.yaw
    _tilt=cam.pitch
    phase=Phase.REST if arriving else Phase.IN
    body=_stand if arriving else _source
    _last_pos=body
    cam.conversation(Vector3.INF)
    cam._panorama=false
    cam._turn_input=.0
    game.streit.stow()
    player.collider.disabled=true
    player.state="zug"
    player.state_time=.0
    player.pace=.0
    player.velocity=Vector3.ZERO
    player.view_yaw=INF
    player.social_lock=.0
    var a=player.avatar
    a.lean=.0
    a.lock_pose=false
    a.water_blend=.0
    a.jump_weight=.0
    if a.hold: a.hold.reset()
    if a.stand: a.stand.clear()
    Shoes.prepare(a)
    if arriving:
        player.yaw=_axis
        a.rotation.y=player.yaw
        a.play("sit",.0,.925,true)
        cam.yaw=_axis+_side*.665
        cam.pitch=-.131
        _place(.001)
        _look(.001,true)
        player.reset_physics_interpolation()
        cam.reset_physics_interpolation()

func stop(carry_stride:=false) -> void:
    if not active:
        return
    _lens.fade_light(.0)
    active=false
    requested=false
    player.collider.disabled=false
    player.state="foot"
    player.state_time=.0
    player.velocity=Vector3.ZERO
    player.pace=.0
    player.avatar.position=_stance
    player.avatar.lock_pose=false
    player.avatar.lean=.0
    player.avatar.look_yaw=.0
    player.avatar.look_pitch=.0
    player.avatar.play("stand",.16)
    if not carry_stride:
        if player.avatar.hold: player.avatar.hold.reset()
        if player.avatar.stand: player.avatar.stand.clear()
    cam.mode=_prior_view
    cam.set_cull_mask_value(11,true)
    cam.set_cull_mask_value(12,true)

func key(k: Key) -> bool:
    if not active: return false
    match k:
        KEY_C,KEY_V:
            if phase!=Phase.REST: return true
            _view=(EYES if _view!=EYES else SHOULDER) if k==KEY_V else (_view+1)%3
            cam.yaw=_axis+_side*[.665,1.397,1.09][_view]
            cam.pitch=-.131 if _view!=WINDOW else -.061
            cam._turn_input=.0
            _directed=true
            cam.reset_physics_interpolation()
            _look(.001,true)
            return true
        KEY_F,KEY_E:
            if phase==Phase.OUT:
                _free=true
            elif phase==Phase.RISE_UP:
                requested=not requested
            else:
                requested=not requested
                _requested_stand=false
            return true
        KEY_SPACE:
            _requested_stand=true
            requested=false
            return true
    return k not in [KEY_H,KEY_TAB,KEY_L,KEY_Z,KEY_Y]

func _stand_up() -> void:
    phase=Phase.RISE_UP
    _progress=.0
    _start_eye=cam.global_transform
    _start_fov=cam.fov
    _angle=cam.yaw if _view==EYES else angle_difference(_lens.yaw,cam.yaw)
    _tilt=cam.pitch if _view==EYES else cam.pitch-_lens.pitch
    _directed=true
    _requested_stand=false
    cam._turn_input=.0
    _course=[_lane,Vector3(FRONT-.55,Plan.PLATFORM,.0)]
    for i in range(1,11):
        var t:=i*.05*PI
        _course.append(Vector3(FRONT-.55+.55*sin(t),Plan.PLATFORM,.55*(cos(t)-1.)))
    _course.append(Vector3(FRONT,Plan.PLATFORM,-3.65))
    _length=.0
    for i in range(1,_course.size()):
        _length+=_course[i].distance_to(_course[i-1])

func _exit_path(metres: float) -> Vector3:
    for i in range(1,_course.size()):
        var span:=_course[i-1].distance_to(_course[i])
        if metres<span:
            return _course[i-1].lerp(_course[i],metres/span)
        metres-=span
    return _course[-1]

func step(dt: float,move: Vector2) -> void:
    if not active: return
    _basis=station.train.global_transform
    _clock+=dt
    player.state_time+=dt
    cam._turn_input=maxf(.0,cam._turn_input-dt)
    _progress+=dt
    _last_pos=body
    if phase==Phase.IN and _progress>=TO_AISLE:
        phase=Phase.REST
        _progress=.0
    if phase==Phase.REST and station.speed<.015:
        _wait+=dt
        if move.length_squared()>.216 and _wait>.22 and not requested:
            _requested_stand=true
        if (requested and station.opening>.64) or _requested_stand:
            _stand_up()
    if phase==Phase.RISE_UP and _progress>=TO_AISLE:
        if requested:
            phase=Phase.OUT
            _progress=.0
        else:
            _free=true
    if phase==Phase.OUT:
        var d:=_progress*1.68
        body=_exit_path(d)
        if move.length_squared()>.15 and _progress>.18: _free=true
        if d>=_length: _free=true
    _place(dt)
    _look(dt,false)
    if _free:
        _handoff()

func _place(dt: float) -> void:
    var a: Human=player.avatar
    var later:=phase==Phase.OUT
    var entering:=phase==Phase.IN
    var seated:=phase==Phase.REST
    var t:=TO_AISLE-_progress if entering else _progress
    if seated: t=.0
    if entering or phase==Phase.RISE_UP:
        # Keep the trunk facing down the car until the outer leg leads
        # through the seat gap. A raised pelvis always clears the cushion.
        body=_stand.lerp(_source if entering else _lane,smoothstep(RISE-.16,TO_AISLE,t))
    if seated:
        body=_stand
    var rise:=clampf(t/RISE,.0,1.) if not later else 1.
    var sink:=1.-smoothstep(.17,.79,rise)
    var direction:=_axis
    var path: Vector3=(body-_last_pos)/maxf(dt,.001)
    path.y=.0
    var speed:=path.length()
    if later:
        var forward:=_exit_path(_progress*1.68+.46)-body
        direction=Plan.YAW+atan2(forward.x,forward.z) if forward.length()>.01 else Plan.YAW+PI
        if body.z< -1.84:
            direction=lerp_angle(direction,_axis,smoothstep(1.84,3.55,-body.z))
    elif entering:
        direction=lerp_angle(_start_yaw,_axis,smoothstep(.03,.71,_progress))
    var before: float=player.yaw
    player.turn_to(direction,dt,7.3)
    player.global_position=_basis*body
    player.velocity=_basis.basis*(path+Vector3.RIGHT*station.speed)
    player.pace=speed
    a.rotation.y=player.yaw
    a.position=_stance
    a.lock_pose=false
    if seated:
        a.play("sit",.13,.91)
    elif not later and rise<1.:
        a.play("sit_down" if entering else "stand_up",.134)
        a.lock_pose=true
        a.elapsed=a.duration()*(.705*(1.-rise) if entering else .112+.628*rise)
    elif speed>.09:
        var action:="quickwalk" if speed>1.39 else "stroll"
        var rate:=clampf(speed/maxf(.25,a.natural_speed(action)),.65,1.37)
        a.play(action,.165,rate)
    else:
        a.play("stand",.15)
    var movement: Vector3=Basis(Vector3.UP,-player.yaw)*(_basis.basis*path)
    a.look_yaw=clampf(wrapf(cam.yaw-player.yaw,-PI,PI),-.85,.85) if seated else clampf(wrapf(direction-player.yaw,-PI,PI),-.48,.48)
    a.look_pitch=-.085+.035*sin(a.clock*.82) if seated else -.075
    var prior_smile:=a.smile
    if seated and _view!=EYES and _directed:
        # Follow a passing sign, drop the eyes to the table and pick out
        # the nameboard at our stop. Check the aisle before getting up.
        var glance:=smoothstep(4.86,5.62,_clock)*(1.-smoothstep(6.83,7.44,_clock))
        var scan:=smoothstep(1.3,2.44,_clock)*(1.-smoothstep(3.36,4.52,_clock))
        var passing:=smoothstep(8.76,10.2,_clock)*(1.-smoothstep(12.75,13.97,_clock))
        var board:=smoothstep(15.7,18.86,_clock)*(1.-smoothstep(21.54,22.64,_clock))
        var rest:=smoothstep(22.09,23.21,_clock)
        var toward:=.164+.074*sin(_clock*.861)+(.154 if player.subject=="kaan" else .0)
        if _arriving:
            toward+=.36*scan+.38*passing+.52*board-.14*glance-.38*rest
            a.look_pitch+=glance*.32-.084*scan-.21*board+rest*.13
            a.smile=maxf(prior_smile,.215*smoothstep(19.2,21.8,_clock)*(1.-smoothstep(22.8,23.75,_clock)))
        a.look_yaw=_side*toward
    a.lean=-.011*station.speed*.1
    var sidestep:=phase==Phase.RISE_UP and rise>=1.
    a.locomotion(dt,movement,wrapf(player.yaw-before,-PI,PI)/dt,movement,later or sidestep)
    a.body_motion.ready=false
    a.advance(dt)
    a.smile=prior_smile
    if not later:
        # The source sit/stand clips differ in root translation and seat
        # depth. Register both to the same actual cushion, not the pelvis
        # of a particular character. Preserve small breathing movements.
        var hip: Vector3=_basis.affine_inverse()*a.joint("Hips")
        # The stand-up take contains a forward stride in the hips.
        # Register it to the standing mark until the walk fade has
        # finished, otherwise the pelvis springs back into the headrest.
        var seated_x:=_chair.x+(.057 if player.subject=="kaan" else .044)
        var support:=lerpf(seated_x,body.x,smoothstep(.16,.88,rise))
        var dx:=clampf(support-hip.x,-.72,.72)*(1.-smoothstep(RISE,RISE+.226,t))
        var dy:=clampf(_chair.y-hip.y,-.32,.32)
        var dz:=clampf(_chair.z-hip.z,-.21,.21)
        a.position=_stance+_basis.basis*Vector3(dx,dy*sink,dz*sink)
        _backrest(a,sink)
        if seated or phase==Phase.RISE_UP:
            _armrest.brace(a,_basis,_chair,_side,dt,seated,requested and station.opening>.001,t)
        Shoes.ground(a,-a.position.y,1.-smoothstep(.51,1.,rise))
    if later and speed>.15:
        _last_step+=dt*speed
        if _last_step>.69:
            _last_step-=.69
            player.stepped.emit(player.global_position,speed)

func _backrest(a: Human,weight: float) -> void:
    if weight<=.0001: return
    # One capture reclines much further than the other. Place the back
    # and both shoulder blades in front of the bolster, pivoting at the
    # pelvis. Keep the legs anchored and the gaze level as the rider rises.
    var torso:=.201 if player.subject=="kaan" else .103
    var hip:=a.matrices[0].origin
    var motion: float=station.speed*.0014*sin(_clock*4.3)
    var around:=Basis(Vector3.RIGHT,weight*(torso+motion))
    var gaze:=Basis(Vector3.RIGHT,-weight*torso*.84)
    var upper: int=a.slots.LeftUpLeg
    for j in range(1,upper):
        var bone:=a.matrices[j]
        bone.origin=hip+around*(bone.origin-hip)
        bone.basis=around*bone.basis
        if j==5: bone.basis=gaze*bone.basis
        a.matrices[j]=bone
        RenderingServer.skeleton_bone_set_transform(a.skeleton,j,bone*a.model.inverse[j])

func _look(_dt: float,cut: bool) -> void:
    var eye:=_view==EYES
    var sitting:=phase==Phase.REST
    var out:=phase==Phase.OUT
    var rise_t:=TO_AISLE-_progress if phase==Phase.IN else _progress
    var lift:=.0 if sitting else (1. if out else smoothstep(.0,1.58,rise_t))
    _lens.fade_light(1. if sitting else (.0 if out else 1.-smoothstep(.052,.873,rise_t)))
    if cam._turn_input>.0 and sitting:
        _directed=false
    var amount: float=cam.movement_amount
    var pos: Vector3
    var fov:=68.
    if eye:
        pos=_basis.affine_inverse()*player.avatar.eyes_world()
        pos.x+=.094*sin(cam.yaw-Plan.YAW)
        pos.z+=.094*cos(cam.yaw-Plan.YAW)
        if not sitting and _directed:
            cam.yaw=lerp_angle(_angle,player.yaw,lift)
            cam.pitch=lerpf(_tilt,-.086,lift)
    else:
        var tall: bool=player.subject=="kaan"
        if out:
            var preset: Vector4=cam.PRESETS[0 if cam.mode==2 else cam.mode]
            _lens.walk(body,_side,tall,FRONT,_progress*1.68-_length+3.65,preset)
        else:
            if _directed and sitting: _composition=_clock
            if _view==WINDOW:
                _lens.window(_chair,_side)
            else:
                _lens.passenger(_chair,_side,tall,_composition if _arriving else 24.,amount)
            if not sitting:
                _lens.rise(_chair,body,_side,tall,rise_t,_view==WINDOW)
        pos=_lens.pos
        fov=_lens.fov
        if phase==Phase.RISE_UP:
            # Keep the direction the player chose. Blend its offset away
            # once, without re-selecting a shortest arc at every frame.
            cam.yaw=_lens.yaw+_angle*(1.-lift)
            cam.pitch=_lens.pitch+_tilt*(1.-lift)
        elif phase==Phase.IN:
            var ease:=smoothstep(.0,1.02,_progress)
            cam.yaw=_axis+lerpf(angle_difference(_axis,_angle),angle_difference(_axis,_lens.yaw),ease)
            cam.pitch=lerpf(_tilt,_lens.pitch,ease)
        elif _directed:
            cam.yaw=_lens.yaw
            cam.pitch=_lens.pitch
        if lift<1.:
            var breath:=Vector3(.013*sin(_clock*1.14),.008*sin(_clock*2.52),.009*sin(_clock*.73))
            breath.y+=.0041*sin(_clock*13.9)*station.speed*.1
            pos+=breath*(amount*(1.-lift))
    var front:=Vector3(sin(cam.yaw),.0,cos(cam.yaw))
    var sight:=front*cos(cam.pitch)+Vector3.UP*sin(cam.pitch)
    var pivot:=_basis*pos
    var lens:=Transform3D(Basis.looking_at(sight),pivot)
    if phase==Phase.IN and not cut:
        var w:=smoothstep(.0,.72,_progress)
        lens.origin=_start_eye.origin.lerp(lens.origin,w)
        fov=lerpf(_start_fov,fov,w)
    elif phase==Phase.RISE_UP and eye and not cut:
        lens.origin=_start_eye.origin.lerp(lens.origin,smoothstep(.0,.52,_progress))
    var show:=not eye and (_view!=WINDOW or out or phase==Phase.RISE_UP and rise_t>.38)
    cam.set_cull_mask_value(11,show)
    cam.set_cull_mask_value(12,show)
    cam.fov=fov
    cam.global_transform=lens

func _handoff() -> void:
    var eye:=_view==EYES
    var on_platform:=body.z< -3.2
    var location: Vector3=player.global_position
    var delta: Vector3=cam.global_position-location
    var heading:=Vector3(sin(cam.yaw),.0,cos(cam.yaw))
    var lateral:=heading.cross(Vector3.UP)
    # There is no cut or teleport here. Keep the planted foot until
    # normal locomotion finishes the last stride or carries it onwards.
    stop(phase==Phase.OUT)
    player.velocity=Vector3.DOWN*.19
    player._was_grounded=true
    player._since_air=.0
    player._jump_buffer=.0
    player._takeoff=false
    player._landing=.0
    player.saved_ground=location
    player._reset_motion()
    cam.mode=2 if eye else (0 if cam.mode==2 else cam.mode)
    cam._initialized=true
    cam._anchor=location
    # Invert the follow camera's actual pitched boom. Its eye is the
    # focus height, not the lens height, and its probe includes the
    # lateral offset. Both must match on the first player-driven frame.
    cam._side=delta.dot(lateral)
    cam._distance=.0 if eye else maxf(.0,-delta.dot(heading)/cos(cam.pitch))
    cam._eye=delta.y+cam._distance*sin(cam.pitch)
    cam._obstacle=Vector2(cam._distance,cam._side).length()
    cam._walk.clear()
    if cam.mode==1 and not on_platform and cam._distance>.01:
        # When taking the close shoulder in a doorway, start the normal
        # sweep immediately. Preserve the boom's direction and actual
        # length limit while testing its full extension past the jamb.
        var focus: Vector3=location+Vector3.UP*cam._eye
        cam._walk.travel(cam.get_world_3d().direct_space_state,cam._probe,focus,
            cam.global_position-focus,lateral,cam.pitch,cam._obstacle,.0)
        var extension: float=cam.PRESETS[1].x
        cam._side*=extension/cam._distance
        cam._distance=extension
    cam._rise=.0
    cam._shoulder_velocity=Vector3.ZERO
    cam._velocity=Vector3.ZERO
    cam._lag=Vector3.ZERO
    cam._drift=Vector3.ZERO
    cam._bob=.0
    if eye:
        cam.set_cull_mask_value(11,false)
        cam.set_cull_mask_value(12,false)
    if on_platform:
        station.leave_train()

func draw(d) -> void:
    if not active: return
    var w:=maxf(254.,d.width("Frankfurt (Main) Hbf",17,true)+79.)
    var pos:=Vector2(d.size.x*.974-w,d.size.y*.955-78.)
    d.draw_rect(Rect2(pos,Vector2(w,78.)),d.INK)
    d.draw_rect(Rect2(pos+Vector2(11.,11.),Vector2(50.,25.)),Color("ab402b"))
    d.words("MS 71",pos+Vector2(15.,29.),14,d.LIGHT,true)
    d.words("Frankfurt (Main) Hbf",pos+Vector2(70.,30.),17,d.LIGHT,true)
    var status: String="Aussteigen" if station.speed<=.01 else "Ausstieg vormerken"
    var button:=true
    if phase==Phase.OUT:
        status="Selbst weitergehen"
    elif phase==Phase.RISE_UP or phase==Phase.IN:
        status="Gleis 12" if requested else "Platz "+str(seat)
        button=false
    elif requested:
        status="Ausstieg aufheben"
    elif _requested_stand:
        status="Aufstehen bei Ankunft"
        button=false
    var at:=pos+Vector2(12.,60.)
    if button: at.x+=d._key("E",at,d.AMBER)+8.
    d.words(status,at,14,d.AMBER,true)
    if d._caption_left<=.0 and phase==Phase.REST and d.size.x>900.:
        var keys:=[["C","Ansicht"],["V","Augenhöhe" if _view!=EYES else "Zurück"]]
        if station.speed<.01 and d.size.x>1080.:
            keys.append(["Leertaste","Aufstehen"])
        d._legend(keys,d.size.x*.026+244.,d.size.y*.954-5.)

