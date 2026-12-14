extends Node3D
## Poses live in the frame of the actual open door. The car body is a single
## Jolt collider for traffic. While boarding, our own capsule follows the
## doorway instead, and is restored only once we are clear of the train.
const Line = preload("res://world/tram.gd")
const Player = preload("res://play/player.gd")
const Follow = preload("res://play/camera.gd")
const Seat = preload("res://play/tramsitz.gd")
const FLOOR := .374
const INSIDE := Vector3(.031,FLOOR,.0)
const GATE := Vector3(1.944,.004,.0)
const CABIN_LOOK := -.626
const AT_DOOR := 1.12
const CLEAR := 1.56
const HEAD_ROOM := .385
enum Stage { BOARD, RIDE, ALIGHT }
enum View { SHOULDER, EYES, STREET }
var game
var line: Line
var player: Player
var cam: Follow
var active := false
var stage := Stage.RIDE
var door := 1
var requested := false
var _view := View.SHOULDER
var _before := 0
var _origin := Vector3.ZERO
var _offset := INSIDE
var _exit := Vector3.ZERO
var _to_door := .0
var _to_street := .0
var _arm := 1.
var _reframe := .0
var _outside_end := Vector3.ZERO
var _time := .0
var _duration := .0
var _axis := .0
var _speed := Vector3.ZERO
var _last := Vector3.ZERO
var _turn := .0
var _lens := Transform3D.IDENTITY
var _look := .0
var _pitch := .0
var _start_fov := .0
var _pressed := .0
var _in_car := false
var _hand := preload("res://play/tramgriff.gd").new()
var _home := INSIDE
var _directed := false
var chair: Seat

func setup(app) -> void:
    game = app
    player = app.player
    cam = app.camera
    line = app.city.sectors.tram
    app.departing.connect(leave)
    app.arrived.connect(_platform_arrival)

func _platform_arrival() -> void:
    if game.nav.index==game.nav.tram_index and player.global_position.distance_squared_to(game.nav.point(game.nav.tram_index))<.035:
        line.call_service(cam.global_position,player.global_position,game.city.weather)

func arrive() -> bool:
    if active:
        leave()
    var sky = game.city.weather
    if not line.begin_arrival(cam.global_position,player.global_position,sky.rain,sky.daylight):
        game.hud.notice("Gleis besetzt. Die nächste 16 kommt gleich.",2.8)
        return false
    _take(1,false)
    return true

func _nearest() -> int:
    if not line or not line.may_board() or active or player.state!="foot" or game.club.in_club or game.lens_scope.engaged:
        return -1
    var best := INF
    var found := -1
    for i in Line.DOOR_CAR.size():
        var t := line.door_frame(i)
        var local := t.affine_inverse()*player.global_position
        if local.x<1.17 or local.x>4.65 or absf(local.z)>2.49 or absf(local.y)>.71:
            continue
        if local.x>2.42 and cam.movement(Vector2.DOWN).dot(t.basis.x)>.47:
            continue
        var distance := local.distance_squared_to(GATE)
        if distance<best:
            best = distance
            found = i
    return found

func near_door() -> bool:
    return _nearest()>=0

func _take(which: int,boarding: bool) -> void:
    game.streit.stow()
    game.encounter.cancel()
    _before = cam.mode
    _view = View.EYES if _before==2 else View.SHOULDER
    active = true
    door = which
    _hand.reset()
    _home = Vector3(.031,FLOOR,.179) if door==3 else Vector3(.37 if player.subject=="jessi" else .303,FLOOR,.026 if door==0 else .299)
    line.take_passenger(true,door)
    line.hold_doors(boarding)
    _time = .0
    _reframe = .0
    requested = false
    _pressed = .0
    _in_car = not boarding
    stage = Stage.BOARD if boarding else Stage.RIDE
    var t := line.door_frame(door)
    _origin = t.affine_inverse()*player.global_position if boarding else _home
    _offset = _origin
    _speed = Vector3.ZERO
    _duration = _origin.distance_to(GATE)/1.61+1.48
    _turn = .0
    _directed = true
    _axis = _yaw(t.basis.x)
    _last = _offset
    _remember_cam()
    cam._panorama = false
    cam.conversation(Vector3.INF)
    cam._turn_input = .0
    player.collider.disabled = true
    player.state = "tram"
    player.state_time = .0
    player.velocity = Vector3.ZERO
    player.pace = .0
    player.social_lock = .0
    player.view_yaw = INF
    player.avatar.lock_pose = false
    player.avatar.water_blend = .0
    player.avatar.jump_weight = .0
    player.avatar.lean = .0
    if player.avatar.hold:
        player.avatar.hold.reset()
    if not boarding:
        player.yaw = _axis-.27
        cam.yaw = _axis+CABIN_LOOK
        cam.pitch = -.092
        player.avatar.play("stand",.0)
        _avatar(t,.001)
        _present(t,.001)
        cam.reset_physics_interpolation()
        player.reset_physics_interpolation()

func _remember_cam() -> void:
    _lens = cam.global_transform
    _look = cam.yaw
    _pitch = asin(clampf(-_lens.basis.z.y,-1.,1.))
    _start_fov = cam.fov

func leave() -> void:
    if not active:
        return
    line.hold_doors(false)
    line.take_passenger(false)
    active = false
    if chair:
        chair.clear(self)
    chair = null
    requested = false
    player.collider.disabled = false
    player.state = "foot"
    player.state_time = .0
    player.velocity = Vector3.ZERO
    player.pace = .0
    player.avatar.lean = .0
    player.avatar.look_pitch = .0
    player.avatar.look_yaw = .0
    player.avatar.lock_pose = false
    player.avatar.body_motion.ground_contact.doorway(Transform3D.IDENTITY,false)
    player.avatar.play("stand",.18)
    cam.mode = _before
    cam.set_cull_mask_value(11,true)
    cam.set_cull_mask_value(12,true)

func key(k: Key) -> bool:
    if not active:
        if k not in [KEY_E,KEY_F]:
            return false
        var gate := _nearest()
        if gate<0:
            return false
        _take(gate,true)
        return true
    match k:
        KEY_E,KEY_F:
            if stage==Stage.RIDE:
                if _open():
                    if chair:
                        chair.wanted = false
                        requested = true
                        line.hold_doors(true)
                    else:
                        _alight()
                else:
                    requested = not requested
                    line.stop_request(requested)
            elif stage==Stage.BOARD:
                requested = true
                line.stop_request(true)
        KEY_V,KEY_C:
            if stage==Stage.RIDE:
                if chair:
                    _view = View.SHOULDER if _view==View.EYES else View.EYES
                    chair._frame(self,line.door_frame(door))
                    cam.reset_physics_interpolation()
                    return true
                if k==KEY_V:
                    _view = View.SHOULDER if _view==View.EYES else View.EYES
                else:
                    _view = (_view+1)%3
                if _view==View.STREET:
                    cam.yaw = _axis-PI+.405
                    cam.pitch = -.178
                else:
                    cam.yaw = _axis+CABIN_LOOK
                    cam.pitch = -.092
                _present(line.door_frame(door),.016)
                cam.reset_physics_interpolation()
        KEY_SPACE:
            if stage==Stage.RIDE and not _getting_off():
                if chair:
                    chair.wanted = false
                else:
                    if _view==View.STREET:
                        _view = View.SHOULDER
                        cam.yaw = _axis+CABIN_LOOK
                        cam.pitch = -.092
                        _ride_cam(line.door_frame(door))
                    chair = Seat.new()
                    chair.start(self)
                    _directed = false
        KEY_H,KEY_TAB,KEY_Y,KEY_Z,KEY_K:
            return false
    return true

func _open() -> bool:
    return line.phase==Line.Phase.PLATFORM and line.doors>.89 and line._timer<10.98

func _getting_off() -> bool:
    if line.terminal():
        return true
    if not requested:
        return false
    if line.phase==Line.Phase.INBOUND:
        return line.halt-line.s<19.
    if line.phase==Line.Phase.PLATFORM and line._timer<10.98:
        return true
    return line._terminus-line.s<19.

func _yaw(d: Vector3) -> float:
    return atan2(d.x,d.z)

func _landing(t: Transform3D) -> Vector3:
    var space := get_world_3d().direct_space_state
    var query := PhysicsShapeQueryParameters3D.new()
    query.shape = player.collider.shape
    query.collision_mask = 1 | 4
    query.exclude = [player.get_rid()]
    var best := Vector3(2.84,.005,0.)
    var score := -INF
    # Stay away from the stop poles and from people moving past the door.
    for away: float in [3.04,2.52,2.03,3.54]:
        for side: float in [.0,.48,-.48,.96,-.96]:
            var candidate := Vector3(away,.0,side)
            var p := t*candidate
            var ray := PhysicsRayQueryParameters3D.create(p+Vector3.UP*.56,p-Vector3.UP*.58,1)
            var hit := space.intersect_ray(ray)
            if hit.is_empty() or hit.normal.y<.81:
                continue
            p.y = hit.position.y+.006
            query.transform = Transform3D(Basis.IDENTITY,p+player.collider.position)
            if not space.intersect_shape(query,1).is_empty():
                continue
            var room := 1.
            var xy := Vector2(p.x,p.z)
            for person in game.leben.people:
                room = minf(room,xy.distance_to(person.pos+person.motion*.43))
            var value := room-.17*absf(away-3.04)-.23*absf(side)
            if value>score:
                score = value
                best = t.affine_inverse()*p
            if value>.99:
                return best
    return best

func _alight() -> void:
    var t := line.door_frame(door)
    line.hold_doors(true)
    _exit = _landing(t)
    line.reserve_exit(t,_exit)
    _origin = _offset
    _time = .0
    _to_door = Vector2(AT_DOOR-_origin.x,_origin.z).length()
    _to_street = Vector2(_exit.x-CLEAR,_exit.z).length()
    _duration = (_to_door+CLEAR-AT_DOOR+_to_street)/1.56+.31
    # The normal camera collides with the train's solid hull. Finish just
    # clear of it even if the free standing spot is close to the door.
    _arm = clampf((_exit.x-1.42)/1.32,.455,1.)
    _remember_cam()
    if _view==View.STREET:
        var target := t*_exit+Vector3.UP*1.55
        var desired := target+_lens.basis.z*3.94
        var space := clampf(cam._clearance(target,desired)-.043,.31,3.94)
        _outside_end = target+_lens.basis.z*space
    elif _view==View.SHOULDER:
        # A player looking down the carriage may have the lens on the
        # platform side of the actor. Orbit back before crossing the sill.
        _reframe = .97*smoothstep(.81,2.52,absf(wrapf(_axis-_look,-PI,PI)))
        _duration += _reframe
        if _reframe>.0:
            _pitch = cam.pitch
    stage = Stage.ALIGHT
    requested = false
    line.stop_request(false)

func _riding(dt: float,move: Vector2,t: Transform3D) -> void:
    if cam._turn_input>.0 or move.length_squared()>.1:
        _directed = false
    if _directed and _view==View.SHOULDER and cam.auto_follow:
        var destination := line._terminus if line.phase==Line.Phase.OUTBOUND else line.halt
        var aim := lerpf(.043,CABIN_LOOK,smoothstep(1.5,26.,destination-line.s))
        cam.yaw = lerp_angle(cam.yaw,_axis+aim,1.-exp(-dt*2.35))
    var intent := t.basis.inverse()*cam.movement(move)
    intent.y = .0
    _speed = _speed.move_toward(intent*1.04,dt*4.86)
    _offset += _speed*dt
    _offset.x = clampf(_offset.x,-.493,.674)
    var width := .21 if door==3 else .469
    _offset.z = clampf(_offset.z,-width,width)
    _offset.y = FLOOR
    if _open():
        _pressed = _pressed+dt if intent.x>.63 and _offset.x>.49 else .0
        if requested or _pressed>.135 or (line.terminal() and line._timer>5.):
            _alight()
    else:
        _pressed = .0

func _cross(dt: float) -> void:
    var progress := clampf((_time-_reframe)/(_duration-_reframe),.0,1.)
    if stage==Stage.BOARD:
        var first := _duration-1.48
        if _time<first:
            _offset = _origin.lerp(GATE,_time/first)
        else:
            var u := clampf((_time-first)/1.48,.0,1.)
            _offset = GATE.lerp(_home,u+u*u*(1.-u))
            _offset.y = lerpf(FLOOR,GATE.y,smoothstep(.90,1.63,_offset.x))
    else:
        # A constant walking pace between short ease-in and braking phases.
        # Smoothstep over the entire traversal made the middle step a jog.
        var ease := .151
        var run := (progress-.5*ease)/(1.-ease)
        if progress<ease:
            run = progress*progress/(2.*ease*(1.-ease))
        elif progress>1.-ease:
            run = 1.-(1.-progress)*(1.-progress)/(2.*ease*(1.-ease))
        # Spend actual walking time on the two diagonal approaches. A
        # crowd can force a lateral step of almost a metre on the platform.
        var dist := run*(_to_door+CLEAR-AT_DOOR+_to_street)
        if dist<_to_door:
            var u := dist/_to_door
            _offset.x = lerpf(_origin.x,AT_DOOR,u)
            _offset.z = _origin.z*(1.-smoothstep(.0,1.,u))
        elif dist<_to_door+CLEAR-AT_DOOR:
            _offset.x = AT_DOOR+dist-_to_door
            _offset.z = .0
        else:
            var u := (dist-_to_door-CLEAR+AT_DOOR)/_to_street
            _offset.x = lerpf(CLEAR,_exit.x,u)
            _offset.z = _exit.z*smoothstep(.0,1.,u)
        _offset.y = lerpf(FLOOR,_exit.y,smoothstep(.99,1.67,_offset.x))
    if _offset.x>1.3 and _in_car or _offset.x<1.17 and not _in_car:
        _in_car = not _in_car
        player.stepped.emit(player.global_position,1.53)

func step(dt: float,move:=Vector2.ZERO) -> void:
    if not active:
        return
    if not line.visible:
        # Keep a way out if a custom city unloads its rail district.
        game.travel(12)
        return
    _time += dt
    player.state_time += dt
    var t := line.door_frame(door)
    var yaw := _yaw(t.basis.x)
    var turn := wrapf(yaw-_axis,-PI,PI)
    _axis = yaw
    cam.yaw += turn
    player.yaw += turn
    cam._turn_input = maxf(.0,cam._turn_input-dt)
    _last = _offset
    if chair:
        if _getting_off() or (chair.seated and move.length_squared()>.21):
            chair.wanted = false
        if _open() and requested:
            line.hold_doors(true)
            chair.wanted = false
        if chair.step(self,t,dt):
            chair = null
            if _open() and (requested or line.terminal()):
                _alight()
        return
    if stage==Stage.RIDE:
        _riding(dt,move,t)
    else:
        _cross(dt)
    _avatar(t,dt)
    _present(t,dt)
    if _time>=_duration:
        if stage==Stage.BOARD:
            line.hold_doors(false)
            stage = Stage.RIDE
            _time = .0
            _speed = Vector3.ZERO
        elif stage==Stage.ALIGHT:
            _handoff()

func _avatar(t: Transform3D,dt: float) -> void:
    var v := t.basis*(_offset-_last)/maxf(dt,.001)
    v.y = .0
    var speed := v.length()
    var walking := speed>.14
    var direction := _yaw(v) if walking else (_axis if _view==View.STREET else cam.yaw)
    if stage==Stage.BOARD:
        # Turn back towards the doors on the last step. That gives the
        # body and its reaching hand time to settle before the car moves.
        direction = lerp_angle(direction,_axis-.27,smoothstep(_duration-.56,_duration-.09,_time))
    var old_yaw := player.yaw
    if walking or absf(wrapf(direction-player.yaw,-PI,PI))>1.16 or stage!=Stage.RIDE:
        player.turn_to(direction,dt,7.2 if walking else 4.2)
    var actor := player.avatar
    player.global_position = t*_offset
    player.velocity = v+line._car[1].basis.z*line.speed
    player.pace = speed
    actor.rotation.y = player.yaw
    var clip := ("quickwalk" if speed>1.27 else "walk") if walking else "stand"
    var rate := clampf(speed/maxf(.25,actor.natural_speed(clip)),.56,1.41) if walking else .92
    actor.play(clip,.17,rate)
    actor.look_yaw = .0 if _view==View.STREET else clampf(wrapf(cam.yaw-player.yaw,-PI,PI),-.81,.81)
    actor.look_pitch = .0 if _view==View.STREET else cam.pitch*.58
    actor.lean = clampf(-line._acceleration*.034+.013*sin(line.s*.81)*line.speed*.16,-.072,.072)
    var relative := Basis(Vector3.UP,-player.yaw)*v
    actor.locomotion(dt,relative,wrapf(player.yaw-old_yaw,-PI,PI)/maxf(.001,dt),relative,walking)
    actor.body_motion.ready = false
    actor.body_motion.ground_contact.doorway(t,stage!=Stage.RIDE)
    actor.advance(dt)
    if _offset.x<1.17:
        line._passengers.contact(actor,FLOOR)
    _hand.apply(actor,line,t,door,dt,stage==Stage.RIDE and not chair and not walking and line.doors<.25)

func _shoulder(t: Transform3D,heading: Vector3,feet: Vector3) -> Vector3:
    var side := heading.cross(Vector3.UP)
    var along := absf(t.basis.z.dot(heading))
    var aisle := smoothstep(.72,.955,along)
    var offset := lerpf(.258 if door==3 else .388,.13,aisle)
    var local := feet+t.basis.inverse()*(side*offset-heading*1.07)
    local.x = clampf(local.x,-.927,.924)
    local.x = lerpf(local.x,clampf(local.x,-.399,.399),aisle)
    # When looking along the train the camera can use the aisle. The
    # narrow front entrance has the actual cab divider behind it.
    var bay := .975 if door==1 else (.61 if door==3 else .821)
    var width := lerpf(.441,bay,smoothstep(.12,.64,along))
    local.z = clampf(local.z,-.362 if door==3 else -width,width)
    local.y = feet.y+1.611-_duck(local.x,local.z)
    return local

func _duck(x: float,z: float) -> float:
    if door==3 or absf(absf(x)-.609)>.331:
        return .0
    var nearest := absf(absf(z)-.71)
    if door!=1:
        var u := z if door==0 else -z
        nearest = minf(absf(u-.236),minf(absf(u+.194),absf(u+.664)))
    var gap := Vector2(absf(x)-.609,nearest).length()
    return .163*(1.-smoothstep(.124,.331,gap))

func _tilt(eye: Vector3,feet: Vector3) -> float:
    return atan2(feet.y+1.611-eye.y,Vector2(eye.x-feet.x,eye.z-feet.z).length())

func _ride_cam(t: Transform3D) -> void:
    if _view==View.STREET:
        var outside := _axis-PI
        cam.yaw = outside+clampf(wrapf(cam.yaw-outside,-PI,PI),-1.071,1.071)
        cam.pitch = clampf(cam.pitch,-.7,.164)
    var heading := Vector3(sin(cam.yaw),.0,cos(cam.yaw))
    var look := heading*cos(cam.pitch)+Vector3.UP*sin(cam.pitch)
    var eye := _view==View.EYES
    var pos := player.global_position
    var body := not eye
    if _view==View.STREET:
        var target := t*Vector3(.0,1.43,.0)
        var arm := maxf(.23,cam._clearance(t*Vector3(1.66,1.74,.0),target-look*6.37))
        pos = target-look*minf(6.37,arm+1.32)
        cam.fov = 52.3
    elif eye:
        pos += Vector3.UP*(player.avatar.height-.136)+heading*.104
        cam.fov = 69.
    else:
        var local := _shoulder(t,heading,_offset)
        pos = t*local
        var distance := Vector2(local.x-_offset.x,local.z-_offset.z).length()
        body = distance>HEAD_ROOM
        var pitch := cam.pitch+_tilt(local,_offset)
        look = heading*cos(pitch)+Vector3.UP*sin(pitch)
        cam.fov = 65.
    cam.set_cull_mask_value(11,body)
    cam.set_cull_mask_value(12,body)
    cam.look_at_from_position(pos,pos+look)
    var sway := cam.movement_amount*(line._roll*.43+line._acceleration*.0037)
    if _view!=View.STREET:
        cam.rotate_object_local(Vector3.BACK,sway)

func _present(t: Transform3D,dt: float) -> void:
    if stage==Stage.RIDE:
        _ride_cam(t)
        return
    var boarding := stage==Stage.BOARD
    var eye := _view==View.EYES
    if not boarding and _view==View.STREET:
        var end := smoothstep(.0,_duration,_time)
        var target := (t*Vector3(.0,1.43,.0)).lerp(t*_exit+Vector3.UP*1.55,end)
        var pos := _lens.origin.lerp(_outside_end,end)
        var direction := pos.direction_to(target)
        cam.yaw = _yaw(direction)
        cam.pitch = asin(clampf(direction.y,-1.,1.))
        cam.fov = lerpf(_start_fov,59.6,end)
        cam.look_at_from_position(pos,target)
        return
    var part := smoothstep(.0,minf(.78 if boarding else .59+_reframe,_duration*.56),_time)
    var end := smoothstep(_duration-1.11,_duration,_time) if boarding else .0
    var gaze := _axis+PI if boarding else _axis
    cam.yaw = lerp_angle(lerp_angle(_look,gaze,part),_axis+CABIN_LOOK,end)
    cam.pitch = lerpf(_pitch,-.092,part)
    var correction := .0
    var pos: Vector3
    if eye:
        var heading := Vector3(sin(cam.yaw),0.,cos(cam.yaw))
        pos = player.global_position+Vector3.UP*(player.avatar.height-.136)+heading*.101
    else:
        var width := .157 if door==3 else .271
        var z := width
        var x := _offset.x+(1.64 if boarding else -1.32)
        x = clampf(x,-.95,4.36)
        var y := lerpf(1.617+FLOOR,1.727,smoothstep(1.15,2.67,_offset.x))
        if boarding:
            var forward := _axis+CABIN_LOOK
            var rest := _shoulder(t,Vector3(sin(forward),.0,cos(forward)),_home)
            # Go around the outside shoulder, not through the actor's head.
            # Resolve the same endpoint as the live view for every doorway.
            if door==3:
                # Pass between the shoulder and the driver's partition.
                x = _offset.x+lerpf(1.235,rest.x-_home.x,end)
                z = lerpf(-width,-.362,smoothstep(.0,.41,end))
                z = lerpf(z,rest.z,smoothstep(.74,1.,end))
            else:
                x = lerpf(x,rest.x,end)
                z = lerpf(-width,rest.z,end)-.391*sin(PI*end)
            y = lerpf(y,_home.y+1.611,end)-_duck(x,z)
            var focus := t.basis*Vector3(_offset.x-x,.0,_offset.z-z)
            correction = _tilt(rest,_home)*smoothstep(.71,1.,end)
            var aim := lerp_angle(_yaw(focus),forward,smoothstep(.71,1.,end))
            cam.yaw = lerp_angle(_look,aim,part)
        else:
            var outside := smoothstep(1.25,_exit.x,_offset.x)
            z = lerpf(width,.271*_arm,outside)+_offset.z*smoothstep(1.17,CLEAR,_offset.x)
            x = _offset.x-1.32*lerpf(1.,_arm,outside)
            y = lerpf(y,_exit.y+1.609+.122*_arm,outside)
        pos = t*Vector3(x,y,z)
    if _reframe>.0 and part<1.:
        var forward := Vector3(sin(cam.yaw),.0,cos(cam.yaw))
        var local := _shoulder(t,forward,_offset)
        var regain := smoothstep(.64,1.,part)
        correction = _tilt(local,_offset)*(1.-regain)
        pos = (t*local).lerp(pos,regain)
    elif part<1.:
        pos = _lens.origin.lerp(pos,part)
    var body := not eye and Vector2(player.global_position.x-pos.x,player.global_position.z-pos.z).length()>HEAD_ROOM
    cam.set_cull_mask_value(11,body)
    cam.set_cull_mask_value(12,body)
    cam.fov = lerpf(_start_fov,69. if eye else 65.,part)
    var heading := Vector3(sin(cam.yaw),0.,cos(cam.yaw))
    var pitch := cam.pitch+correction
    var look := heading*cos(pitch)+Vector3.UP*sin(pitch)
    cam.look_at_from_position(pos,pos+look)

func _handoff() -> void:
    var first := _view==View.EYES
    var exterior := _view==View.STREET
    leave()
    if first:
        cam.mode = 2
    elif cam.mode==2:
        cam.mode = 0
    player.saved_ground = player.global_position
    player.velocity = Vector3.DOWN*.31
    player.social_lock = .0
    player._was_grounded = true
    player._since_air = .0
    player._jump_buffer = .0
    player._takeoff = false
    player._landing = .0
    cam._initialized = true
    cam._anchor = player.global_position
    cam._side = .271*_arm
    cam._eye = player.avatar.height-.136 if first else 1.609
    cam._obstacle = 1.355*_arm
    cam._distance = 1.326*_arm
    cam._shoulder_velocity = Vector3.ZERO
    if exterior:
        var distance := cam.global_position.distance_to(player.global_position+Vector3.UP*1.55)
        cam._eye = 1.55
        cam._side = .0
        cam._obstacle = distance
        cam._distance = distance
    if first:
        cam._velocity = Vector3.ZERO
        cam._lag = Vector3.ZERO
        cam._drift = Vector3.ZERO
        cam._bob = .0
        cam.set_cull_mask_value(11,false)
        cam.set_cull_mask_value(12,false)

func draw(d) -> void:
    if not active:
        return
    var second := line.s>line.halt+.5
    var stop := line.station_name(second)
    var action := "Ausstieg vormerken"
    var keycap := stage==Stage.RIDE
    if stage==Stage.BOARD:
        action = "Einstieg"
    elif stage==Stage.ALIGHT:
        action = "Ausstieg"
    elif chair and not chair.wanted and _open() and requested:
        keycap = false
        action = "Ausstieg"
    elif _open():
        keycap = not line.terminal()
        action = "Aussteigen" if keycap else "Ende der Fahrt"
    elif requested:
        action = "Ausstieg aufheben"
    elif line.phase==Line.Phase.PLATFORM:
        keycap = false
        action = "Türen schließen" if line._timer>9.44 else "Türen öffnen"
    var panel := maxf(233.,d.width(stop,17,true)+71.)
    var pos := Vector2(d.size.x*.974-panel,d.size.y*.955-76.)
    d.draw_rect(Rect2(pos,Vector2(panel,76.)),d.INK)
    d.draw_rect(Rect2(pos+Vector2(11.,11.),Vector2(37.,25.)),Color("00828d"))
    d.words("16",pos+Vector2(19.,30.),17,d.LIGHT,true)
    d.words(stop,pos+Vector2(58.,30.),17,d.LIGHT,true)
    var ink: Color = d.AMBER if _open() or requested else d.AQUA
    var at := pos+Vector2(12.,60.)
    if keycap:
        at.x += d._key("E",at,ink)+10.
    d.words(action,at,14,ink,true)
    if d._caption_left>.0 or stage!=Stage.RIDE or _getting_off() or (chair and not chair.seated):
        return
    # Keep the hints between minimap and destination. Narrow viewports
    # lose the least important key first. Never overprint the subtitle.
    var limits := Vector2(d.size.x*.026+231.,pos.x-22.)
    var legend := [["Leertaste","Aufstehen" if chair else "Hinsetzen"]]
    legend.append(["V","Schulter" if _view==View.EYES else "Augenhöhe"])
    if not chair:
        legend.append(["C","Kamera"])
    var width := -24.
    for i in legend.size():
        var pair: Array = legend[i]
        var space: float = maxf(24.,d.width(pair[0],13,true)+14.)+33.+d.width(pair[1],15)
        if width+space+24.>limits.y-limits.x:
            legend.resize(i)
            break
        width += space
    if legend.is_empty():
        return
    var left := roundf((limits.x+limits.y-width)*.5)
    var base := roundf(d.size.y*.955-14.)
    d.draw_rect(Rect2(left-14.,base-26.,width+28.,40.),Color(d.INK,.87))
    d._legend(legend,left,base)
