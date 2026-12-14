extends CharacterBody3D

const Swimmer = preload("res://humans/swimmer.gd")
const District = preload("res://world/district.gd")
const Indoor = preload("res://world/innenraum.gd")
const Parkour = preload("res://play/parkour.gd")
const River = preload("res://river/main.gd")
const PLAYER_LAYER = 1 << 10
const BODY_LAYER = 1 << 11
const WALK := 1.53
const JOG := 3.08
const RUN := 5.79
const JUMP_GRAVITY := 13.1
const FLY := 4.28

signal stepped(point: Vector3,speed: float)
signal splashed(point: Vector3,speed: Vector3)
signal action_requested
signal recovered
var avatar: Swimmer
var view_yaw:=INF
var district: District
var river: River
var collider: CollisionShape3D
var radius := .305
var yaw := .0
var state := "foot"
var state_time := .0
var wet := .0
var stamina := 1.
var pace := .0
var stride := .0
var step_phase := 0
var saved_ground := Vector3.ZERO
var subject := "kaan"
var current_target := ""
var social_lock := 0.
var _jump_buffer := .0
var _can_jump := .0
var _was_grounded := false
var _placed := false
var _takeoff := false
var parkour: Parkour
var _last_stride:=Vector3.ZERO
var _since_air := .0
var _landing := .0
var _climb_from := Vector3.ZERO
var _climb_to := Vector3.ZERO
var _climb_align := Vector3.ZERO
var _climb_yaw := .0
var _climb_len := .0
var _stair := false
var _last_action := ""
var _action_duration := 0.
var _pose_clock := .0
var _feet_grip := .0
var _last_safe := 0.
var _sprint_lock := false
var _intent := Vector3.ZERO
var _slow := false
var _sprinting := false
var _tread:=.0
var _steering:=.0
var _pressure:=Vector2.ONE
var _since_step:=1.

func setup(world: District,id: String,where: Vector3,heading: float) -> void:
    name = "Spieler"
    collision_layer = 2
    collision_mask = 1 | 4
    # Articulated actors change collider orientation as they fall. Their
    # apparent velocity must never launch a player stepping across them.
    platform_floor_layers = 1
    platform_on_leave = CharacterBody3D.PLATFORM_ON_LEAVE_DO_NOTHING
    floor_snap_length = .272
    floor_max_angle = deg_to_rad(50.)
    floor_stop_on_slope = true
    floor_constant_speed = true
    floor_block_on_wall = true
    max_slides = 5
    safe_margin = .004
    collider = CollisionShape3D.new()
    add_child(collider)
    district = world
    river = district.river
    switch_body(id)
    warp(where,heading)

func switch_body(id: String) -> void:
    if is_instance_valid(avatar):
        remove_child(avatar)
        avatar.queue_free()
    avatar = Swimmer.new()
    add_child(avatar)
    avatar.setup(id)
    avatar.blend_arms(true)
    _reset_motion()
    subject = id
    var shell := CapsuleShape3D.new()
    shell.height = clampf(avatar.height-.048,1.56,1.88)
    shell.radius = radius
    collider.shape = shell
    collider.position.y = shell.height*.5
    avatar.rotation.y = yaw
    for key in avatar.parts:
        avatar.parts[key].layers = BODY_LAYER if key in ["body","crown"] else PLAYER_LAYER

func _reset_motion() -> void:
    if parkour:
        velocity.y=minf(velocity.y,FLY)
    parkour=null
    _last_stride=Vector3.ZERO
    avatar.body_motion=avatar.BodyMotion.new(avatar)
    var street=district.sectors.get("strassenprofil",district.sectors.get("boden"))
    if street:
        avatar.body_motion.ground_contact.street=street.footprint
        street.footprint.stations(district.sectors.get("tram"))

func warp(where: Vector3,heading: float) -> void:
    global_position = where
    velocity = Vector3.ZERO
    view_yaw=INF
    yaw = heading
    avatar.rotation.y = yaw
    avatar.climbing = false
    avatar.water_blend = 0.
    if avatar.hold:
        avatar.hold.reset()
    if avatar.stand:
        avatar.stand.clear()
    avatar.body_motion.jacket.rest(avatar.parts.body)
    _reset_motion()
    avatar.jump_weight = 0.
    avatar.lock_pose = false
    _was_grounded = false
    _placed = true
    _jump_buffer = 0.
    _can_jump = 0.
    _takeoff = false
    _since_air = 0.
    _landing = 0.
    _tread=.0
    _steering=.0
    stride=.0
    _pressure=Vector2.ONE
    _since_step=1.
    pace = .0
    collider.disabled = false
    state = "foot"
    if where.y > -.6:
        saved_ground = where
    elif river and river.water_at(where) and where.y < River.LEVEL+.12:
        _enter_water(false)
        avatar.water_blend = 1.
        global_position.y = river.surface_at(global_position)-1.12
    avatar.play("stand",.0,1.,true)
    avatar.advance(.001)
    state_time = .0
    reset_physics_interpolation()

func forward() -> Vector3:
    return Vector3(sin(yaw),0.,cos(yaw))

func turn_to(target: float,dt: float,maximum := 7.9) -> void:
    var change := wrapf(target-yaw,-PI,PI)
    var step := clampf(change*(1.-exp(-dt*13.4)),-maximum*dt,maximum*dt)
    yaw += step
    avatar.lean = clampf(-step*pace*.014/maxf(.001,dt),-.145,.145)

func play_event(what: String,duration := -1.,fade := .16) -> void:
    if state != "foot" or not avatar.model.clips.has(what):
        return
    _last_action = what
    _action_duration = duration if duration > 0 else avatar.duration(what)
    social_lock = _action_duration
    avatar.lock_pose = false
    avatar.play(what,fade,1.,true)

func interact() -> bool:
    if state == "swim":
        var dest: Variant = river.exit_point(global_position)
        if dest != null:
            _start_exit(dest)
            return true
    if state == "foot":
        action_requested.emit()
    return false

func advance(dt: float,desired: Vector3,sprint: bool,slow: bool,jump: bool,use: bool) -> void:
    if _placed:
        _placed=false
        # The map stores a little clearance for the capsule. Use the same
        # support range as on a kerb, before measuring speed or airborne
        # time. A spawn above a real drop must still fall normally.
        if state=="foot" and not collider.disabled:
            apply_floor_snap()
            if is_on_floor():
                _was_grounded=true
                reset_physics_interpolation()
    var yaw_was:=yaw
    var position_was:=global_position
    state_time += dt
    _pose_clock += dt
    _since_step+=dt
    _jump_buffer = .185 if jump else maxf(.0,_jump_buffer-dt)
    social_lock = maxf(.0,social_lock-dt)
    _intent = Vector3(desired.x,0.,desired.z).limit_length(1.)
    _slow = slow
    _sprinting = sprint
    var falling:=Indoor.rain(district.sectors,global_position,district.weather.rain)
    wet = maxf(falling,wet-dt*.017)
    avatar.wetness = wet
    if use or (state == "swim" and jump):
        interact()
    if parkour and (state!="foot" or collider.disabled or social_lock>.0 or is_finite(view_yaw)
            or (parkour.elapsed<parkour.rise+parkour.cross_time and global_position.distance_squared_to(parkour.sample(parkour.elapsed))>.0225)):
        velocity.y=minf(velocity.y,FLY)
        parkour=null
    match state:
        "swim": _swim(dt)
        "climb": _leave_water(dt)
        "foot": _walk(dt)
    avatar.rotation.y = yaw
    var turn_rate:=wrapf(yaw-yaw_was,-PI,PI)/maxf(.001,dt)
    var local_frame:=Basis(Vector3.UP,-yaw)
    var measured:=local_frame*(global_position-position_was)/maxf(.001,dt)
    var wish:=local_frame*_intent*(RUN if sprint and not _sprint_lock else WALK if slow else JOG)
    if measured.length_squared()<.032 and _intent.length_squared()>.21 and is_on_wall():
        wish=Vector3.ZERO
    # Keep the supporting leg through the instant the capsule rolls
    # off a shallow step. A real jump releases the anchors immediately.
    var supported:=is_on_floor() or _tread>.0 or (_since_air<.081 and avatar.hold!=null and avatar.hold.weight>.3)
    var walking:=state=="foot" and supported and social_lock<=.0 and not _takeoff and _landing<.1
    avatar.body_motion.prepare(dt,measured,turn_rate,wish,walking,is_finite(view_yaw),true)
    avatar.body_motion.jump.prepare(state=="foot" and social_lock<=.0 and not is_finite(view_yaw),_takeoff,_since_air,_landing)
    avatar.body_motion.jump.vault=parkour.pose if parkour else null
    avatar.locomotion(dt,measured,turn_rate,wish,walking)
    # Other systems also drive this skeleton (boarding, poses and
    # rides). Keep the free-stride corrections local to this sample.
    if avatar.stand:
        avatar.stand.free_step=avatar.body_motion.free_step
    avatar.advance(dt)
    if avatar.stand:
        avatar.stand.free_step=false
    _footfall(walking)
    if not global_position.is_finite() or global_position.y < -11.:
        warp(saved_ground+Vector3.UP*.15,yaw)
        recovered.emit()

func _walk(dt: float) -> void:
    _tread=maxf(.0,_tread-dt)
    var on_ground := is_on_floor() or _tread>.0
    if on_ground and not _takeoff:
        _can_jump = .119
    else:
        _can_jump = maxf(.0,_can_jump-dt)
    var wants := _intent if social_lock <= .0 else Vector3.ZERO
    if parkour and parkour.elapsed<parkour.rise+parkour.cross_time:
        wants=parkour.along
    if stamina > .34:
        _sprint_lock = false
    elif stamina < .012:
        _sprint_lock = true
    var running := not _sprint_lock and _sprinting and wants.length_squared()>.14
    stamina = clampf(stamina+dt*(-.037 if running else .108),0.,1.)
    var speed := (RUN if running else WALK if _slow else JOG)
    var turn := .0
    if is_finite(view_yaw):
        _steering=.0
        turn_to(view_yaw,dt,16.)
    elif wants.length_squared() > .001:
        var target := atan2(wants.x,wants.z)
        turn = wrapf(target-yaw,-PI,PI)
        # A sprint has a wider turning circle. Let the eyes and shoulders
        # lead, then bring the hips through the turn on the planted foot.
        var limit:=lerpf(8.4,5.25,smoothstep(1.48,5.6,pace)) if on_ground else 5.1
        var omega:=clampf(turn*(1.-exp(-dt*13.4))/maxf(.001,dt),-limit,limit)
        if signf(_steering)!=signf(omega):
            _steering=.0
        _steering=move_toward(_steering,omega,dt*(79. if absf(omega)>absf(_steering) else 123.))
        yaw+=clampf(_steering*dt,-absf(turn),absf(turn))
        avatar.lean=clampf(-_steering*pace*.014,-.145,.145)
    else:
        _steering=.0
        avatar.lean = .0
    var horizontal := Vector3(velocity.x,.0,velocity.z)
    var turning := clampf((absf(turn)-.62)/1.69,.0,1.)
    var cap := speed*(1.-.77*turning)
    var dir := wants.lerp(forward()*wants.length(),.27*turning)
    # One short push before the legs get under the hips. Keep strong
    # braking when changing direction at speed or close to an obstacle.
    var accel:=3.72
    if on_ground:
        var effort:=smoothstep(.0,3.8,horizontal.length())
        if wants.is_zero_approx():
            accel=lerpf(10.24,19.8,effort)
        else:
            var start:=7.85 if _slow and not running else 11.7
            accel=lerpf(start,15.26,maxf(turning,effort))
    horizontal = horizontal.move_toward(dir*cap,accel*dt)
    velocity.x = horizontal.x
    velocity.z = horizontal.z
    if _can_jump > .0 and _jump_buffer > .0 and social_lock <= .0:
        if on_ground and not _takeoff:
            parkour=Parkour.attempt(self,horizontal,wants,_last_stride)
        avatar.body_motion.jump.launch(avatar.matrices)
        _takeoff = true
        _tread=.0
        _since_air = .0
        _jump_buffer = .0
        _can_jump = .0
        velocity.y = FLY
        _landing = .0
        avatar.play("jump",.073,1.,true)
    elif not on_ground:
        velocity.y = maxf(-31.,velocity.y-JUMP_GRAVITY*dt)
    else:
        velocity.y = -.43
    if parkour:
        var flight:=parkour.drive(dt)
        velocity=flight if parkour.elapsed<parkour.rise+parkour.cross_time+dt else horizontal+Vector3.UP*flight.y
    var before := global_position
    var landing_speed := velocity.y
    var requested:=velocity*dt
    move_and_slide()
    # A head-on collision can erase the run-up a few frames before
    # Space arrives. Remember its direction briefly, never move the
    # player automatically and don't turn a standing jump into a vault.
    if is_on_wall() and on_ground and not _takeoff and horizontal.length_squared()>3.5:
        _last_stride=horizontal.normalized()*.226
    elif not _last_stride.is_zero_approx():
        _last_stride=_last_stride.move_toward(Vector3.ZERO,dt) if on_ground and not _takeoff else Vector3.ZERO
    if parkour:
        # An ascent directly against the rail can report a tangent
        # contact even though Jolt allowed the whole upward motion.
        var blocked:=is_on_wall() and (global_position-before-requested).length_squared()>.0001
        if blocked or is_on_ceiling() or is_on_floor() or parkour.elapsed>=parkour.duration:
            if (blocked or is_on_ceiling()) and not is_on_floor():
                # Blend from the actual tuck when something enters the
                # path after launch. Do not restart the airborne clock.
                avatar.body_motion.jump.launch(avatar.matrices,_since_air)
            velocity.y=minf(velocity.y,FLY)
            parkour=null
    if is_on_wall() and on_ground and not _takeoff and horizontal.length_squared()>.08:
        # Step over a low sill or curb only if the lifted capsule and the
        # whole projected motion are free. The ground below must support it.
        var delta := horizontal*dt
        var progressed := (global_position-before).dot(delta.normalized())
        if progressed < .49*delta.length():
            if _try_step(delta,progressed):
                velocity.x=horizontal.x
                velocity.z=horizontal.z
                velocity.y=.0
                _tread=.061
    var travel := global_position-before
    var moved := Vector2(travel.x,travel.z).length()
    pace = lerpf(pace,moved/maxf(dt,.001),1.-exp(-dt*15.3))
    if river and global_position.y < River.LEVEL+.12 and river.water_at(global_position) and global_position.y < river.surface_at(global_position)-.045:
        _enter_water(true)
        return
    if is_on_floor() or _tread>.0:
        if not _was_grounded and _since_air > .145:
            _landing = .206
            avatar.body_motion.jump.land(-landing_speed)
            _since_step=.0
            stride=.0
            stepped.emit(global_position,clampf(-landing_speed*.84,1.,6.))
        _since_air = 0.
        _takeoff = false
        _last_safe += dt
        if _last_safe > .45 and global_position.y > -.18:
            saved_ground=global_position
            _last_safe=.0
        if pace> .212 and moved>.0003 and social_lock<=.0:
            stride += moved
        elif pace < .1:
            stride = .0
    else:
        _since_air += dt
    _was_grounded = is_on_floor()
    _foot_pose(dt)

# Publish the contact after posing the real shoe. The floor material can
# change under one foot at a doorway. Clips without recorded pressure,
# and prolonged lateral slides, retain a distance-based fallback.
func _footfall(walking: bool) -> void:
    if not walking or pace<.27:
        _pressure=Vector2.ONE
        return
    var h:=avatar.hold
    var sampled:=h!=null and h.weight>.45 and h._ground
    var foot:=-1
    if sampled:
        for i in 2:
            if h.contacts[i]>=.48 and _pressure[i]<.48:
                if foot<0 or h.contacts[i]>h.contacts[foot]:
                    foot=i
        _pressure=h.contacts
    else:
        # A shoe that already carries weight during the fade has not just
        # landed. Wait for a new transfer before playing its first step.
        _pressure=Vector2.ONE
    if _since_step<.16 or stride<.017:
        return
    var length:=clampf(.43+.192*pace,.54,1.59)
    var point:=global_position
    if foot>=0:
        var heel:=h.heel_at(avatar.matrices,foot)
        var toe:=h.toe_at(avatar.matrices,foot)
        point=avatar.global_transform*heel.lerp(toe,h.toes[foot])
    elif stride<length*(1.55 if sampled else 1.):
        return
    stride=.0
    _since_step=.0
    step_phase+=1
    stepped.emit(point,pace)

func _try_step(delta: Vector3,progressed: float) -> bool:
    # A rounded capsule touches a 14 cm curb roughly 26 cm ahead of
    # its centre. A single tick of travel would probe the steep edge,
    # not the tread. Check the swept headroom out to the leading toe,
    # but advance only the remaining fraction of this physics tick.
    var lift := Vector3.UP*.192
    var t := global_transform
    if test_move(t,lift):
        return false
    t.origin += lift
    var across:=delta.normalized()*(radius+.037)
    if test_move(t,across):
        return false
    t.origin += across
    var result := KinematicCollision3D.new()
    if not test_move(t,-lift*1.1,result,.004) or result.get_normal().y < .86 or result.get_collider() is RigidBody3D:
        return false
    var dy := (lift+result.get_travel()).y
    if dy < .009 or dy > .192:
        return false
    var forward_step:=delta.normalized()*maxf(.0,delta.length()-maxf(.0,progressed))
    t.origin+=forward_step-across
    if not test_move(t,-lift*1.1,result,.004):
        return false
    var height:=(lift+result.get_travel()).y
    if height<-.004 or height>dy+.008:
        return false
    global_position += Vector3.UP*(height+.004)+forward_step
    apply_floor_snap()
    return true

func _foot_pose(dt: float) -> void:
    avatar.water_blend = move_toward(avatar.water_blend,0.,dt*5.7)
    avatar.look_pitch = 0.
    avatar.look_yaw = 0.
    if _takeoff or _since_air > .128:
        avatar.play("jump",.14)
        avatar.lock_pose = true
        avatar.elapsed = clampf(.535+_since_air*.855,.535,1.101)
        if parkour:
            avatar.elapsed=.535+.566*parkour.elapsed/parkour.duration
        avatar.jump_weight = 1.
        return
    avatar.jump_weight = move_toward(avatar.jump_weight,.0,dt*6.6)
    if _landing > .0:
        if avatar.clip == "jump":
            avatar.lock_pose = true
            avatar.elapsed=1.106+(.206-_landing)*2.67
        _landing = maxf(0.,_landing-dt)
        if _landing>.083 and pace<2.1:
            return
    avatar.lock_pose = false
    if social_lock>.0:
        return
    var style := "stand"
    var tempo := 1.
    if pace>.19 and (_intent.length_squared()>.01 or pace>.43):
        if pace<.95:
            style="stroll"
        elif pace<1.32:
            style="walk"
        elif pace<1.985:
            style="quickwalk"
        elif pace<2.65:
            style="jog"
        elif pace<3.96:
            style="run2"
        else:
            style="run"
        if pace < 2.45 and _intent.length_squared()>.01 and not _slow:
            style = "run2" if pace>1.18 else "quickwalk"
        tempo = clampf(pace/maxf(.25,avatar.natural_speed(style)),.48,1.32)
    avatar.play(style,.157 if style=="stand" else .19,tempo)

func _enter_water(with_splash: bool) -> void:
    state = "swim"
    state_time = .0
    _jump_buffer = .0
    _can_jump = .0
    _takeoff = false
    _landing = .0
    _was_grounded = false
    social_lock = .0
    wet = 1.
    avatar.lock_pose = false
    avatar.play("stand",.32)
    avatar.jump_weight = .0
    if with_splash:
        var point := global_position
        point.y = river.surface_at(point)
        river.splash(point,velocity)
        splashed.emit(point,velocity)
    velocity *= .46
    velocity.y = minf(-.81,velocity.y)

func _swim(dt: float) -> void:
    var power := _intent.length()
    var rush := _sprinting and stamina > .08
    var wish := _intent*(2.37 if rush else 1.65)
    if river.has_method("current_at"):
        wish += river.current_at(global_position)*.45
    var horizontal := Vector3(velocity.x,0.,velocity.z)
    var alpha := 1.-exp(-dt*(3.25 if power>.01 else 2.02))
    var wave := fposmod(avatar.stroke,1.)
    var surge := (1.-.17*sin(wave*TAU)) if power > .1 else 1.
    horizontal = horizontal.lerp(wish*surge,alpha)
    if power>.01:
        turn_to(atan2(_intent.x,_intent.z),dt,3.8)
    else:
        avatar.lean = 0.
    stamina=clampf(stamina+dt*(-.053 if rush and power>.1 else .071),.0,1.)
    # Follow the incident flow. Steering into our own outgoing wake
    # must not raise the swimmer with each consecutive stroke.
    var level := river.base_level(global_position)-1.162
    var error := level-global_position.y
    velocity.y += dt*(error*95.-velocity.y*11.4)
    velocity.x = horizontal.x
    velocity.z = horizontal.z
    move_and_slide()
    pace = horizontal.length()
    avatar.water_blend = move_toward(avatar.water_blend,1.,dt*2.83)
    avatar.swimming_power = lerpf(avatar.swimming_power,power,1.-exp(-dt*3.1))
    avatar.stroke += dt*lerpf(.52,.9 if rush else .715,avatar.swimming_power)
    avatar.look_pitch = -.06
    if global_position.y > River.LEVEL+.29 and is_on_floor():
        state = "foot"
        state_time = .0

func _start_exit(dest: Vector3) -> void:
    var surface := river.nearest_exit(global_position)
    _climb_from = global_position
    _climb_to = dest+Vector3.UP*.008
    _climb_align = Vector3(surface.x,_climb_from.y,surface.z)
    _climb_yaw = atan2(dest.x-surface.x,dest.z-surface.z)
    _stair = dest.y < -1.
    _climb_len = 1.2 if _stair else 4.12
    state = "climb"
    state_time = .0
    _jump_buffer = 0.
    velocity = Vector3.ZERO
    avatar.climbing = not _stair
    avatar.ascent = 0.
    avatar.root_level = _climb_from.y
    avatar.swimming_power=0.
    collider.disabled = true

func _leave_water(dt: float) -> void:
    var t := clampf(state_time/_climb_len,0.,1.)
    turn_to(_climb_yaw,dt,9.)
    avatar.lean = .0
    var from := _climb_from.lerp(_climb_align,smoothstep(.0,.18,t))
    var crossing := smoothstep(.16,.98,t) if _stair else smoothstep(.758,.998,t)
    var travel := clampf((t-.026)/.844,0.,1.)
    var up := smoothstep(.015,.867,t) if _stair else .71*travel+.29*smoothstep(.0,1.,travel)
    var track := from.lerp(_climb_to,crossing)
    track.y=lerpf(_climb_from.y,_climb_to.y,up)
    track.y+=sin(smoothstep(.6,.995,t)*PI)*.13
    global_position = track
    avatar.ascent = t
    avatar.root_level = track.y
    avatar.water_blend = 1.-smoothstep(.0,.62,t)
    if _stair:
        avatar.play("quickwalk",.4,.72)
    elif t > .79:
        avatar.play("quickwalk",.216,1.1)
    if t >= 1.:
        global_position = _climb_to
        collider.disabled = false
        avatar.climbing = false
        avatar.water_blend = 0.
        velocity = Vector3.DOWN*.3
        state = "foot"
        state_time = 0.
        _since_air=0.
        pace=.0
        avatar.play("stand",.21)
        move_and_slide()
        apply_floor_snap()
