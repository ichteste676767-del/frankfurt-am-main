extends RefCounted
## A free window seat in each section, on the side opposite the entry.
## The two raised walkways give way to the low floor at the door. Walk
## along the aisle before stepping up, then use the clip's actual hip path.
const SEAT_Z := [1.251,1.768,1.197,.706]
const Shoes = preload("res://world/tram_schuhe.gd")
const FLOOR := .374
const PLINTH := Shoes.DECK
const SIT := 1.31
const STRIDE := .408
var wanted := true
var progress := .0
var seated := false
var _source: Vector3
var _seat: Vector3
var _walk: float
var _approach: Vector3
var _eye: Vector3
var _angle: float
var _pitch: float
var _body_exit := false
var _last_eyes := false
var _release := false
var _origin: Vector3
var _follow: float
var _exit_angle := .0
var _exit_pitch := .0
var _capture := .0
var _previous := .0
var _follow_after := false

func clear(ride) -> void:
    ride.player.avatar.position = _origin
    ride.player.avatar.lock_pose = false

func start(ride) -> void:
    var t: Transform3D = ride.line.door_frame(ride.door)
    _source = ride._offset
    _seat = Vector3(-.792,PLINTH,SEAT_Z[ride.door]+.093)
    _approach = Vector3(.026,FLOOR,_seat.z+STRIDE)
    _walk = maxf(.74,_source.distance_to(_approach)/1.44)
    _eye = ride._shoulder(t,Vector3(sin(ride.cam.yaw),.0,cos(ride.cam.yaw)),_source)
    _angle = wrapf(ride.cam.yaw-ride._axis,-PI,PI)
    _pitch = ride.cam.pitch
    _last_eyes = ride._view==ride.View.EYES
    _origin = ride.player.avatar.position
    _follow = atan2(_source.z-_eye.z,_source.x-_eye.x)
    _follow_after = ride._directed
    Shoes.prepare(ride.player.avatar)

func step(ride,t: Transform3D,dt: float) -> bool:
    if ride.cam._turn_input>.0:
        _follow_after = false
    var end := _walk+.56+SIT
    progress = clampf(progress+dt*(1. if wanted else -1.),.0,end)
    seated = progress>=end-.0001
    var u := clampf(progress/_walk,.0,1.)
    var sideways := smoothstep(_walk-.184,_walk+.552,progress)
    var sitting := clampf((progress-_walk-.56)/SIT,.0,1.)
    var pos := _source.lerp(_approach,u)
    pos.x = lerpf(pos.x,_seat.x,sideways)
    pos.y = lerpf(FLOOR,PLINTH,smoothstep(.35,.76,sideways))
    ride._offset = pos
    if progress<_walk-.179:
        clear(ride)
        ride._avatar(t,dt)
    else:
        _move(ride,t,dt,sitting)
    _frame(ride,t)
    if progress<=.00001:
        ride._speed = Vector3.ZERO
        ride.cam.yaw = ride._axis+_angle
        ride.cam.pitch = _pitch
        ride._directed = _follow_after
        return true
    return false

func _move(ride,t: Transform3D,dt: float,sitting: float) -> void:
    var actor = ride.player.avatar
    var p = ride.player
    var feet: Vector3 = ride._offset
    var sink := smoothstep(.19,.81,sitting)
    feet.z -= STRIDE*sink
    var seated_hip: float = 1.193-actor.model.clips.sit.p[0].y
    feet.y = lerpf(feet.y,seated_hip,sink)
    ride._offset = feet
    var path: Vector3 = (feet-ride._last)/maxf(dt,.001)
    var axis: float = ride._axis-PI*.5
    p.turn_to(axis,dt,7.3)
    actor.rotation.y = p.yaw
    var window := -.39-.23*sin(1.13*actor.clock)
    actor.look_yaw = window if seated and ride._view!=ride.View.EYES else clampf(wrapf(ride.cam.yaw-p.yaw,-PI,PI),-.69,.69)
    actor.look_pitch = -.065+.041*sin(.9*actor.clock) if seated else -.112
    actor.lean = -.013*ride.line._acceleration
    actor.lock_pose = false
    var before: String = actor.clip
    if seated:
        actor.play("sit",.23,.87)
        _body_exit = true
    elif sitting>.0:
        var exit := _body_exit and not wanted
        if wanted: _body_exit = false
        actor.play("stand_up" if exit else "sit_down",.167)
        actor.lock_pose = true
        var sample := .112+.628*(1.-sitting) if exit else sitting*.706
        actor.elapsed = sample*actor.duration()
    else:
        actor.play("stroll",.152,clampf(path.length(),.55,1.33))
        _body_exit = false
    # Keep the physical origin following the hips as the actor sits.
    # The captured clips store the same stride in their root bone. Change
    # reference frames with the exact animation fade, in both directions.
    var fade: float = smoothstep(.0,actor._fade_duration,actor.clock+dt-actor._fade_start) if actor._fade_duration>.0 else 1.
    if before!=actor.clip:
        _previous = _capture
    _capture = lerpf(_previous,1. if sitting>.0 else .0,fade)
    actor.position = _origin+actor.basis.z*(STRIDE*(sink-_capture))
    p.global_position = t*feet
    var relative: Vector3 = Basis(Vector3.UP,-p.yaw)*(t.basis*path)
    actor.locomotion(dt,relative,.0,relative,false)
    actor.advance(dt)
    # The stand-up and sit-down takes bottom out at slightly different
    # heights, particularly on Jessi. Stop the hips at the compressed
    # cushion, then bend the knees to keep the soles on the bogie cover.
    var hip: Vector3 = t.affine_inverse()*actor.joint("Hips")
    var support := maxf(.0,1.189-hip.y)*smoothstep(.26,.58,sitting)
    actor.position.y += support
    Shoes.ground(actor,PLINTH-feet.y-support,smoothstep(.03,.41,sitting))
    ride.line._passengers.contact(actor,PLINTH if feet.x<-.55 else FLOOR)
    p.velocity = t.basis*path+ride.line._car[1].basis.z*ride.line.speed
    p.pace = path.length()

func _frame(ride,t: Transform3D) -> void:
    var cam = ride.cam
    var eye: bool = ride._view==ride.View.EYES
    var follow := smoothstep(.0,_walk*.73,progress)
    var seated_view := smoothstep(_walk+.36,_walk+1.548,progress)
    var arc := smoothstep(_walk-.125,_walk+1.113,progress)
    # Follow the actor up the aisle. Swing out to the other side only
    # once they step across to the window. Keep clear of the vertical
    # stop poles and of the backs of the opposite row of seats.
    var theta := lerp_angle(_follow,1.735,follow)
    var radius := lerpf(Vector2(_source.x-_eye.x,_source.z-_eye.z).length(),1.093,follow)
    var at: Vector3 = ride._offset
    var pos := Vector3(at.x-radius*cos(theta),_eye.y,at.z-radius*sin(theta))
    pos.x = lerpf(pos.x,.251,smoothstep(_walk*.64,_walk-.063,progress))
    var room := -.362 if ride.door==3 else -.441
    pos.z = maxf(pos.z,minf(_eye.z,room))
    pos.z = lerpf(pos.z,_seat.z+.955,arc)
    pos.x = lerpf(pos.x,.187,seated_view)
    pos.y = lerpf(_eye.y,2.079,follow)
    pos.y = lerpf(pos.y,1.775,seated_view)
    var aim := at+Vector3(.0,1.433,.0)
    aim = aim.lerp(_seat+Vector3(.089,.939,.169),seated_view)
    var along := t.basis*(aim-pos)
    var yaw := atan2(along.x,along.z)
    var pitch := asin(along.normalized().y)
    var ease := smoothstep(.0,.366,progress)
    var head: Vector3 = t.affine_inverse()*ride.player.avatar.joint("Head")
    if eye:
        var standing: Vector3 = at+Vector3.UP*(ride.player.avatar.height-.136)
        pos = standing.lerp(head+Vector3.UP*.096,ease)
        yaw = ride._axis-lerpf(1.571,2.348,seated_view)
        pitch = -.064
    else:
        # A taller actor's crown comes up before the hips leave the chair.
        # Keep some headroom on that beat without inheriting gait bob.
        var crown := head+Vector3.UP*.21-pos
        var top := atan2(crown.y,Vector2(crown.x,crown.z).length())
        pitch = maxf(pitch,top-.409)
    if _release and not seated:
        _exit_angle = wrapf(cam.yaw-yaw,-PI,PI)
        _exit_pitch = cam.pitch-pitch
    if not seated or _last_eyes!=eye or not _release:
        var regain := smoothstep(_walk+1.03,_walk+.56+SIT,progress)
        cam.yaw = lerp_angle(ride._axis+_angle,yaw+_exit_angle*regain,ease)
        var correction: float = .0 if eye else ride._tilt(_eye,_source)
        cam.pitch = lerpf(_pitch+correction,pitch+_exit_pitch*regain,ease)
    var heading := Vector3(sin(cam.yaw),.0,cos(cam.yaw))
    var look := heading*cos(cam.pitch)+Vector3.UP*sin(cam.pitch)
    var world := t*pos
    if eye:
        world += heading*.097
    var distance := world.distance_to(ride.player.avatar.joint("Head"))
    var visible := not eye and distance>.42
    cam.set_cull_mask_value(11,visible)
    cam.set_cull_mask_value(12,visible)
    cam.fov = 69. if eye else lerpf(65.,59.,seated_view)
    cam.look_at_from_position(world,world+look)
    _last_eyes = eye
    _release = seated
