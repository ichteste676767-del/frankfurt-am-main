extends Camera3D
const Player = preload("res://play/player.gd")
const PRESETS = [
    Vector4(4.09,1.712,.738,59.6),
    Vector4(1.81,1.454,.434,48.3),
    Vector4(.0,1.68,.0,64.7),
    Vector4(4.88,1.84,.22,65.8)
]
var target: Player
var yaw := .0
var pitch := -.177
var mode := 0
var _panorama:=false
var invert_y := false
var sensitivity := .00254
var auto_follow := true
var _turn_input := .0
var _distance := .0
var _side := .0
var _eye := .0
var _look := .0
var _swing := .0
var _anchor := Vector3.ZERO
var _obstacle := 6.
var _probe: PhysicsShapeQueryParameters3D
var _walk:=preload("res://play/kamerafahrt.gd").new()
var _kept := false
var _initialized := false
var _bob := .0
var _drift:=Vector3.ZERO
var _gaze_roll:=.0
var _lag:=Vector3.ZERO
var _prior_view:=0
var _velocity:=Vector3.ZERO
var movement_amount:=1.
var wide_angle:=false
var focus_weight:=.0
var _shoulder_velocity:=Vector3.ZERO
var _track:=Vector3.ZERO
var _rise:=.0
var _push_in:=.0
var _partner:=Vector3.INF
var _aim:=Vector3.ZERO
var _released:=false
var _duet:=.0
var _dancer:=Vector3.INF
var _duet_axis:=Vector3.ZERO
var _centre:=Vector3.ZERO

# Frame an interlocutor without steering the movement axes. A manual pan
# releases the shot immediately and stays released for this conversation.
func conversation(eyes_at: Vector3, dance_at:=Vector3.INF) -> void:
    if not eyes_at.is_finite() and not dance_at.is_finite():
        _released=false
    elif eyes_at.is_finite() and not _partner.is_finite():
        _aim=eyes_at
    _partner=eyes_at
    _dancer=dance_at

# Test both sides once, keeping the same side of the line of action while
# the dancers move. The regular camera sweep still handles passing objects.
func _stage(p: Vector3) -> void:
    var across:=_dancer-p
    across.y=.0
    if across.length_squared()<.04:
        return
    across=across.normalized()
    _centre=p.lerp(_dancer,.5)+Vector3.UP*.94
    var side:=across.cross(Vector3.UP)
    var back:=Vector3.UP*.48-across*1.14
    var a:=side*3.06+back
    var b:=side*(-3.06)+back
    _duet_axis=a if _clearance(_centre,_centre+a)+.09>=_clearance(_centre,_centre+b) else b

func setup(actor: Player) -> void:
    target = actor
    near = .052
    far = 2180.
    current = true
    var shell := SphereShape3D.new()
    shell.radius = .163
    _probe = PhysicsShapeQueryParameters3D.new()
    _probe.shape = shell
    _probe.collision_mask = 1
    _probe.margin = .017
    reset()

func reset() -> void:
    _panorama=false
    yaw = target.yaw
    pitch = -.079 if mode==2 else -.081
    _push_in=.0
    _duet=.0
    _duet_axis=Vector3.ZERO
    conversation(Vector3.INF)
    _shoulder_velocity=Vector3.ZERO
    _turn_input = .0
    _initialized = false
    _anchor = target.global_position
    _obstacle = 6.
    follow(.016)
    reset_physics_interpolation()

func panorama() -> void:
    _panorama=true
    _initialized=false
    pitch=.074
    follow(.016)
    reset_physics_interpolation()

func turn(delta: Vector2) -> void:
    if (_partner.is_finite() or _dancer.is_finite()) and delta.length_squared()>1.:
        _released=true
    yaw -= delta.x*sensitivity
    pitch = clampf(pitch-delta.y*sensitivity*.827*(-1. if invert_y else 1.),-1.439 if mode==2 else -1.10,1.098)
    _turn_input = 1.15

func eyes() -> void:
    _panorama=false
    if mode==2:
        mode=_prior_view
    else:
        _prior_view=mode
        mode=2
    _initialized=false
    pitch=clampf(pitch,-1.10,.99)
    follow(1./60.)
    reset_physics_interpolation()

func cycle() -> void:
    _panorama=false
    if mode!=2:
        _prior_view=mode
    mode = (mode+1)%PRESETS.size()
    pitch=maxf(-1.10,pitch)
    _initialized = false

func movement(axis: Vector2) -> Vector3:
    var direction := Vector3(sin(yaw),0.,cos(yaw))
    return (direction*axis.y+direction.cross(Vector3.UP)*axis.x).limit_length(1.)

func _clearance(from: Vector3,to: Vector3) -> float:
    var travel := to-from
    _probe.transform = Transform3D(Basis.IDENTITY,from)
    _probe.motion = travel
    var result := get_world_3d().direct_space_state.cast_motion(_probe)
    return result[0]*travel.length() if result.size() else travel.length()

func follow(dt: float) -> void:
    if not _initialized:
        _walk.clear()
    _turn_input = maxf(0.,_turn_input-dt)
    if _panorama and (target.pace>.16 or target.state!="foot" or focus_weight>.01 or _partner.is_finite()):
        _panorama=false
    var first := mode==2 or _panorama
    var water := target.state == "swim"
    var cycling := target.state=="rad"
    var spec: Vector4 = Vector4(.0,1.66,.0,31.) if _panorama else PRESETS[mode]
    var speed := smoothstep(.2,5.58,target.pace)
    var desired_fov := spec.w + (1.72 if first else 2.85)*speed
    if first and wide_angle and not _panorama:
        desired_fov+=8.7
    var p := target.global_position
    # Tucked legs pull the collision capsule well above the hip trajectory.
    if target.parkour and target.state=="foot" and not first:
        p.y=target.parkour.focus_height()
    var close:=_partner.is_finite() and not _released and target.state=="foot" and target.pace<.51 and mode<=1 and movement_amount>.0
    if _partner.is_finite():
        _aim=_aim.lerp(_partner,1.-exp(-dt*12.))
    _push_in=lerpf(_push_in,1. if close else .0,1.-exp(-dt*(5.2 if close else 9.4))) if _initialized else .0
    var framing:=smoothstep(.0,1.,_push_in)
    var dancing:=_dancer.is_finite() and not _released and target.state=="foot" and mode<=1 and movement_amount>.0
    if dancing:
        if _duet_axis==Vector3.ZERO:
            _stage(p)
        _centre=_centre.lerp(p.lerp(_dancer,.5)+Vector3.UP*.94,1.-exp(-dt*5.))
    _duet=lerpf(_duet,1. if dancing and _duet_axis!=Vector3.ZERO else .0,1.-exp(-dt*(5.6 if dancing else 8.3))) if _initialized and not first else .0
    if _duet<.001 and not dancing:
        _duet_axis=Vector3.ZERO
    var paired:=smoothstep(.0,1.,_duet)
    if cycling and _turn_input<=.0 and (auto_follow or first):
        var follow:=smoothstep(.0,1.67,target.pace)
        var response:=13.8 if first else 3.2+3.68*follow
        yaw=lerp_angle(yaw,target.yaw,1.-exp(-dt*response))
        if not first and (pitch>.037 or pitch<-.49):
            pitch=lerpf(pitch,-.116,1.-exp(-dt*follow*1.72))
    elif not is_finite(target.view_yaw) and mode!=2 and _turn_input <= .0 and auto_follow and target.pace>.67:
        var diff := wrapf(target.yaw-yaw,-PI,PI)
        if absf(diff)<1.02 and absf(diff)>.082:
            var align := 1.-smoothstep(.42,.98,absf(diff))
            yaw += diff*align*(1.-exp(-dt*(.92+.84*speed)))
    var distance := spec.x if not water or first else 2.71
    var offset_y := spec.y if not first else target.avatar.height-.136
    if water:
        offset_y = 1.322 if first else 1.327
    elif target.state == "climb":
        distance = .0 if first else 3.34
    var lateral := spec.z if not water else spec.z*.68
    if cycling:
        var rolling:=smoothstep(.2,11.4,target.pace)
        if not first:
            distance+=.51+.42*rolling
            lateral*=.46
            offset_y+=.064+.105*rolling
        desired_fov+=(9.5 if first else 2.52)+rolling*3.57
    if focus_weight>.0 and not water:
        desired_fov=lerpf(desired_fov,46. if first else 40.,focus_weight)
        if not first:
            distance=lerpf(distance,1.43,focus_weight)
            offset_y=lerpf(offset_y,1.52,focus_weight)
            lateral=lerpf(lateral,.45,focus_weight)
    if framing>.0001:
        var space:=clampf(p.distance_to(_aim-Vector3.UP*1.52),.85,2.4)
        desired_fov=lerpf(desired_fov,clampf(52./(space+.55),23.,37.),framing)
        offset_y=lerpf(offset_y,1.526,framing)
        lateral=lerpf(lateral,.55,framing)
        distance=lerpf(distance,.73,framing)
    desired_fov=lerpf(desired_fov,43.5,paired)
    var delta := 1.-exp(-dt*11.3) if _initialized else 1.
    _distance = lerpf(_distance,distance,delta)
    _side = lerpf(_side,lateral,delta)
    _eye = lerpf(_eye,offset_y,delta)
    fov = lerpf(fov,desired_fov,delta)
    var stride:=(p-_anchor)/maxf(dt,.001)
    stride.y=.0
    _anchor.x = p.x
    _anchor.z = p.z
    if _initialized and not first and (target.state=="foot" or cycling):
        # Ease onto high kerbs while keeping up with a jump or landing.
        var response:=27.4+minf(19.,absf(target.velocity.y)*3.2)
        var height:=_walk.damp(Vector2(_anchor.y,_rise),p.y,response,dt)
        _anchor.y=height.x
        _rise=height.y
    else:
        _anchor.y=lerpf(_anchor.y,p.y,1.-exp(-dt*(16. if water else 19.8))) if _initialized else p.y
        _rise=.0
    if absf(_anchor.y-p.y)>.54:
        _anchor.y=p.y
        _rise=.0
    var target_y := _anchor.y+_eye
    var focus := Vector3(p.x,target_y,p.z)
    var heading := Vector3(sin(yaw),0.,cos(yaw))
    var right := heading.cross(Vector3.UP)
    var direction := heading*cos(pitch)+Vector3.UP*sin(pitch)
    var pos := focus
    if first:
        _walk.clear()
        # Follow the measured head path. Filter the gait, not mouse aim. We
        # deliberately avoid imposing a second oscillation on top of motion capture.
        var head := target.avatar.joint("Head")
        var local:=head-p
        var standing:=target.avatar.height-.136
        var lift:=clampf(local.y+.104-standing,-.28,.135)
        if cycling:
            lift=clampf(local.y+.095-standing,-.47,.16)
        elif target.state=="seat":
            lift=clampf(local.y+.104-standing,-.69,.035)
        elif water:
            lift=clampf(local.y+.094-offset_y,-.19,.13)
        var lean:=Vector3(local.x,0.,local.z).limit_length(.50 if cycling else .23)
        var rate:=1.-exp(-dt*13.8)
        var v:=target.velocity
        if not _initialized:
            _velocity=v
            _lag=Vector3.ZERO
            _drift=lean
            _gaze_roll=.0
            _bob=lift
        _velocity=_velocity.lerp(v,1.-exp(-dt*7.9))
        # A small head lead at a stop settles back over the shoulders.
        var inertia:=(_velocity-v).limit_length(2.4)*.021
        _lag=_lag.lerp(inertia,rate)
        _bob=lerpf(_bob,lift,rate)
        _drift=_drift.lerp(lean,rate)
        var roll:=clampf(-_drift.dot(right)*.061-_lag.dot(right)*.15,-.008,.008)
        _gaze_roll=lerpf(_gaze_roll,roll,rate)
        var lift_weight:=1. if cycling or water or target.state=="seat" else .62*movement_amount
        var forward_offset:=.141+.061*smoothstep(.71,1.35,-pitch)
        var offset:=heading*forward_offset+(_lag+.64*_drift)*movement_amount
        if cycling:
            offset=heading*(.053)+(_lag+_drift*.56)*movement_amount
        pos=focus+offset.limit_length(.256)+Vector3.UP*_bob*lift_weight
        if water:
            pos.y = maxf(pos.y,target.river.surface_at(pos)+.123)
    else:
        # Use the distance actually travelled. On contact with a trunk
        # the actor's velocity can change abruptly within the same step.
        var speed_vec:=Vector3(target.velocity.x,.0,target.velocity.z)
        if not _initialized or stride.length_squared()>64. or _shoulder_velocity.is_zero_approx():
            _track=speed_vec
        else:
            _track=_track.lerp(stride,1.-exp(-dt*32.))
        _shoulder_velocity=_shoulder_velocity.lerp(speed_vec,1.-exp(-dt*6.4)) if _initialized else speed_vec
        var sway:=movement_amount*(1.-framing) if target.state=="foot" else .0
        var end := focus+right*_side-direction*_distance-_track*(.027*sway)
        if paired>.0001:
            focus=focus.lerp(_centre,paired)
            end=end.lerp(_centre+_duet_axis,paired)
        var arm:=end-focus
        var allowed:float
        var roaming:=focus_weight==.0 and framing<.0001 and paired<.0001 and _distance>1.6
        # A conversation can begin beside a trunk. Keep an existing
        # shoulder adjustment until the closer shot clears it naturally.
        if (target.state=="foot" or cycling) and (roaming or _walk.tucked()):
            arm=_walk.travel(get_world_3d().direct_space_state,_probe,focus,arm,right,pitch,_obstacle,dt)
            allowed=arm.length()
        else:
            _walk.clear()
            allowed=maxf(.035,_clearance(focus,end)-.038)
        if allowed < _obstacle or not _initialized:
            _obstacle=allowed
        else:
            _obstacle=lerpf(_obstacle,allowed,1.-exp(-dt*7.7))
        pos=focus+arm.limit_length(_obstacle)
        if framing>.0001:
            var look:=_aim-pos
            var pose:=look-Vector3.UP*.135-right*.186
            if pose.length_squared()>.09 and look.dot(direction)>.03:
                direction=direction.slerp(pose.normalized(),framing)
        if paired>.0001 and pos.distance_squared_to(_centre)>.08:
            direction=direction.slerp(pos.direction_to(_centre),paired)
        if target.river and pos.y < -2.05 and target.river.water_at(pos):
            pos.y = maxf(target.river.surface_at(pos)+.193,pos.y)
    # Lose the obstructing back of the local avatar only when compressed
    # completely against a wall. It stays visible to other cameras and shadows.
    set_cull_mask_value(11,not first and _obstacle > .625)
    var show_body:=not first and _obstacle>.625
    if first:
        show_body=(target.state=="foot" or cycling) and heading.dot(target.forward())>.34 and pitch<(-.12 if cycling else -.31)
    set_cull_mask_value(12,show_body)
    look_at_from_position(pos,pos+direction)
    if first:
        rotate_object_local(Vector3.BACK,_gaze_roll*movement_amount)
    elif target.state=="foot":
        rotate_object_local(Vector3.BACK,clampf(_shoulder_velocity.dot(right)*-.0025,-.009,.009)*movement_amount*(1.-framing))
    _initialized = true
