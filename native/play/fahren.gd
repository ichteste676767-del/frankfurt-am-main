extends Node
## Own one vehicle until the player steps back onto solid ground.
## Queue F so that all shape queries happen in the regular physics step.
const Wagen=preload("res://verkehr/wagen.gd")
const Player=preload("res://play/player.gd")
const Follow=preload("res://play/camera.gd")
const Drive=preload("res://play/fahren_physik.gd")
const Seat=preload("res://play/fahren_sitz.gd")
const Skid=preload("res://play/fahren_spur.gd")
const Trail=preload("res://verkehr/blech_spur.gd")
const BOARD_TIME:=1.12
const EXIT_TIME:=1.07
enum {APPROACH,ENTER,DRIVE,EXIT}
var game
var player: Player
var camera: Follow
var active: bool:
    get: return car!=null
var car: Wagen
var motion: Drive
var seat: Seat
var _skid: Skid
var _blech: Trail
var _contact_age:=1.
var _contact_force:=Vector3.ZERO
var _candidate: Wagen
var _request:=false
var _delivery:=false
var _delivery_wait:=.0
var _right:=false
var _other_exit:=false
var _nearest: Wagen
var _corner:=Vector3.INF
var _corner_fraction:=.0
var _rush:=.0
var _impact_lift:=.0
var _crash_delay:=.0
var _drift_length:=.0
var _drift_display:=.0
var _rear_view:=.0
var _horn_at:=-10.
var _passenger: MeshInstance3D
var _scan:=.0
var _stage:=APPROACH
var _time:=.0
var _duration:=.0
var _start:=Vector3.ZERO
var _outside:=Vector3.ZERO
var _heading:=.0
var _previous_mode:=0
var _arm:=.0
var _focus_y:=.0
var _lean:=.0
var _surge:=.0
var _opening:=BoxShape3D.new()
var _warning:=""

func setup(app) -> void:
    game=app
    player=game.player
    camera=game.camera
    game.departing.connect(leave)
    _blech=Trail.new()
    add_child(_blech)
    _blech.sound.warm()
    _blech.setup(game.verkehr)
    game.departing.connect(_blech.reset)

func use() -> void:
    if game.screen=="play" and not game.club.in_club and (not active or _stage==DRIVE):
        _request=true

func call_car() -> void:
    if game.screen!="play" or game.club.in_club or active:
        return
    _delivery=true
    _delivery_wait=.55

func honk() -> void:
    if not active or _stage!=DRIVE or game.elapsed-_horn_at<.43:
        return
    var repeated: bool=game.elapsed-_horn_at<2.1
    _horn_at=game.elapsed
    game.funk.sound("hupe")
    var heckled:=false
    for person in game.leben.nearby(car.position,15.):
        if person.busy or person.down or person.flee_time>.0:
            continue
        var delta: Vector3=person.global_position-car.position
        var ahead:=car.forward.dot(delta)
        if ahead< -2.:
            continue
        var side:=car.left.dot(delta)
        if ahead>.0 and absf(side)<car.half_width+1.:
            person.flee(person.global_position-car.left*(1. if side>.0 else -1.)-car.forward*.18,1.38)
        else:
            person.interest_at=Vector2(car.position.x,car.position.z)
            person.interest=1.+.13*(person.uid%6)
            person.next_look=person.interest+.48
        if repeated and not heckled and delta.length()<8. and not game.funk.busy():
            heckled=game.say_line("nb_auto_w2" if person.avatar.model.info.female else "nb_auto_m2",1)

# The HUD can call this every frame without searching the entire fleet.
func car_point() -> Variant:
    if active or player.state!="foot" or game.club.in_club:
        return null
    if _candidate:
        return _candidate.position
    return _nearest.position if _nearest else null

func _warn(message: String) -> void:
    _warning=message
    game.hud.notice(message,1.8)

func _clear_warning() -> void:
    if _warning!="" and game.hud._notice==_warning:
        game.hud.notice("",.0)
    _warning=""

# Standing point slightly aft of the front door's swing. The same capsule
# used on foot has to fit through the full approach and on the landing.
func _landing(w: Wagen,approach: bool,right:=false) -> Vector3:
    var space:=player.get_world_3d().direct_space_state
    var excluded: Array[RID]=[]
    if w.collider:
        excluded.append(w.collider.get_rid())
    var target:=w.entry_point(right)-w.forward*.24
    var probe:=PhysicsRayQueryParameters3D.create(target+Vector3.UP*.29,target-Vector3.UP*.29,1,excluded)
    var hit:=space.intersect_ray(probe)
    if hit.is_empty() or hit.normal.y<.85:
        return Vector3.INF
    var feet: Vector3=hit.position+Vector3.UP*.008
    var query:=PhysicsShapeQueryParameters3D.new()
    query.exclude=excluded
    query.collision_mask=1|4
    query.margin=.014
    query.shape=player.collider.shape
    var offset:=player.collider.position+Vector3.UP*.035
    query.transform=Transform3D(Basis.IDENTITY,feet+offset)
    if not space.intersect_shape(query,1).is_empty():
        return Vector3.INF
    var from:=player.global_position if approach else w.driver_seat().origin
    from.y=maxf(from.y,feet.y) if approach else feet.y
    # A player approaching from a bumper turns the corner first. Never
    # lerp through the boot or bonnet, even on a short sprint to the door.
    _corner=Vector3.INF
    if approach:
        var local:=w.pose.affine_inverse()*from
        if absf(local.x)<w.half_width+.32 and absf(local.z)>w.half_length-.22:
            _corner=w.pose*Vector3((-1. if right else 1.)*(w.half_width+.53),.0,signf(local.z)*(w.half_length+.39))
            _corner.y=from.y
            if not _walk_clear(space,query,from,_corner,offset):
                return Vector3.INF
            from=_corner
    if not _walk_clear(space,query,from,feet,offset):
        return Vector3.INF
    # Cover the full hinge sweep, including the space behind the door
    # panel. This rejects a wall or a passing vehicle alongside the car.
    _opening.size=Vector3(1.34,minf(w.height,1.58)-.12,1.54)
    query.shape=_opening
    query.motion=Vector3.ZERO
    query.transform=w.pose.translated_local(Vector3((-1. if right else 1.)*(w.side.x+.59),.21+_opening.size.y*.5,w.side.z-.71))
    if not space.intersect_shape(query,1).is_empty():
        return Vector3.INF
    for actor in game.service.visible_actors:
        if actor.global_position.distance_squared_to(feet)<1.:
            return Vector3.INF
    return feet

func _walk_clear(space: PhysicsDirectSpaceState3D,query: PhysicsShapeQueryParameters3D,from: Vector3,to: Vector3,offset: Vector3) -> bool:
    query.transform.origin=from+offset
    query.motion=to-from
    if query.motion.is_zero_approx():
        return true
    var fraction:=space.cast_motion(query)
    return not fraction.is_empty() and fraction[0]>=1.

func _ready_on_foot() -> bool:
    return player.state=="foot" and player.is_on_floor() and not game.club.in_club and not game.lens_scope.engaged

# Input arbitration with other vehicles. A stopped car can come within
# reach between HUD scans. This query uses poses only, keeping all door
# clearance checks in the normal physics step after use().
func car_in_reach(max_gap:=1.16) -> bool:
    return active or _nearby(max_gap)!=null

func _nearby(max_gap:=2.68) -> Wagen:
    _nearest=null
    if not _ready_on_foot():
        return null
    var at:=player.global_position
    var best: Wagen
    var gap:=max_gap
    var distance:=84.*84.
    for w: Wagen in game.verkehr.cars:
        if w.controlled or absf(w.speed)>.28 or absf(w.position.y-at.y)>.36:
            continue
        var delta:=at-w.position
        var d:=delta.length_squared()
        if d<distance and not w.route:
            distance=d
            _nearest=w
        if d>36.:
            continue
        # Select by the visible hull, so a long van is as easy to enter
        # from behind as a small car. Ignore through-traffic.
        var side:=maxf(.0,absf(w.left.dot(delta))-w.half_width)
        var along:=maxf(.0,absf(w.forward.dot(delta))-w.half_length)
        var score:=Vector2(side,along).length()
        if score<gap:
            gap=score
            best=w
    return best

# Probe both sides and several orientations near the player. A car can
# only appear where all tyres are supported, the door works and the body
# fits. The same personal coupé is reused on every successful delivery.
func _summon() -> Wagen:
    var at:=player.global_position
    if absf(at.y)>.29:
        return null
    var trial: Wagen=game.verkehr.delivery_preview()
    var fit:=Drive.new()
    fit.setup(game,trial)
    var space:=player.get_world_3d().direct_space_state
    var query:=fit.chassis
    var box:=query.shape as BoxShape3D
    box.size+=Vector3(.32,.08,.52)
    var best:=-INF
    var best_pose:=Transform3D.IDENTITY
    var best_corner:=Vector3.INF
    # On a crowded pavement, first try the kerb on this side of the
    # street. Both the car and the whole walk to its door must fit.
    var road: Transform3D=game.nav.drive.curb(at)
    if road.origin.is_finite():
        var lateral: float=road.basis.x.dot(at-road.origin)
        var right:=lateral<.0
        var yaw:=atan2(road.basis.z.x,road.basis.z.z)
        for ahead: float in [.35,2.4,-2.,4.3,-4.]:
            for lane: float in [1.73,.46,2.91]:
                var test:=road.translated_local(Vector3(signf(lateral)*lane,.0,ahead))
                var ground:=fit._ground(space,test)
                if not ground.origin.is_finite():
                    continue
                trial.place(ground.origin,yaw)
                query.transform=fit._box(trial.pose)
                if not space.intersect_shape(query,1).is_empty() or _actor_in_way(trial):
                    continue
                var room:=fit._clearance(space,trial.forward*14.)
                if room<2.8:
                    continue
                var outside:=_landing(trial,true,right)
                if not outside.is_finite() or outside.distance_squared_to(at)>36.:
                    continue
                var score:=room+3.4-.31*at.distance_to(outside)
                if score>best:
                    _outside=outside
                    _right=right
                    best=score
                    best_pose=trial.pose
                    best_corner=_corner
                    if score>15.:
                        return game.verkehr.deliver(trial)
    for angle: float in [.0,.52,-.52,1.05,-1.05,PI*.5,-PI*.5,PI]:
        var yaw:=camera.yaw+angle
        var basis:=Basis(Vector3.UP,yaw)
        for right: bool in [false,true]:
            for ahead: float in [.64,1.92,-1.19]:
                var offset:=Vector3((1. if right else -1.)*(trial.half_width+.88),.0,ahead)
                var origin:=at+basis*offset
                var ground:=fit._ground(space,Transform3D(basis,origin))
                if not ground.origin.is_finite():
                    continue
                trial.place(ground.origin,yaw)
                query.transform=fit._box(trial.pose)
                if not space.intersect_shape(query,1).is_empty():
                    continue
                if _actor_in_way(trial):
                    continue
                # Prefer an open pull-out over the first technically legal
                # spot facing a bollard. Keep the requested view direction
                # as a tie-breaker and retain cramped but usable fallbacks.
                var room:=fit._clearance(space,trial.forward*14.)
                var score:=room-2.2*absf(angle)
                if room<1.1 or score<=best:
                    continue
                var outside:=_landing(trial,true,right)
                if not outside.is_finite():
                    continue
                _outside=outside
                _right=right
                best=score
                best_pose=trial.pose
                best_corner=_corner
                if score>13.99:
                    return game.verkehr.deliver(trial)
    if not is_finite(best):
        return null
    _corner=best_corner
    trial.place(best_pose.origin,atan2(best_pose.basis.z.x,best_pose.basis.z.z))
    return game.verkehr.deliver(trial)

# The parked bikes do not have a solid body. Leave enough space for
# both wheels and for the front door opening next to the handlebars.
func _bike_in_way(w:Wagen,centre:Vector3,yaw:float) -> bool:
    var d:=centre-w.position
    if d.length_squared()>55. or absf(d.y)>1.35: return false
    var axis:=Vector3(sin(yaw),.0,cos(yaw))
    var x:=absf(w.left.dot(axis))
    var z:=absf(w.forward.dot(axis))
    return absf(w.left.dot(d))<w.half_width+.69+.89*x and absf(w.forward.dot(d))<w.half_length+.82+.89*z

func _actor_in_way(trial: Wagen) -> bool:
    if "rad" in game and game.rad:
        for stand in game.rad.depots.stands:
            if _bike_in_way(trial,stand.centre,stand.yaw): return true
        for ride in game.rad.radler.rides:
            if _bike_in_way(trial,Vector3(ride.at.x,.0,ride.at.y),ride.yaw): return true
    for group in [game.leben.people,game.ordnung.remotes,game.service.visible_actors]:
        for person in group:
            var delta: Vector3=person.global_position-trial.position
            if absf(delta.y)<1.9 and absf(trial.left.dot(delta))<trial.half_width+.55 and absf(trial.forward.dot(delta))<trial.half_length+.72:
                return true
    return false

func tick(dt: float) -> void:
    # Never make the first keypress wait for the worker. The city mixer
    # is installed later in boot than the vehicle fleet.
    if _blech.sound.prepared() and game.klang.mix:
        _blech.sound.setup(game.klang.mix)
    # Keep debris, settling suspension and residual steam in the world
    # after a normal F exit. Only a departure clears the transient batch.
    if _skid:
        _blech.tick(dt,car)
    if active:
        return
    _scan-=dt
    if _delivery or _request or _scan<=.0:
        _scan=.13
        _candidate=_nearby()
    if not _request and not _delivery:
        return
    if _delivery and _delivery_wait>.0 and player.state=="foot" and not player.is_on_floor():
        _delivery_wait-=dt
        return
    var summon:=_delivery
    _delivery=false
    _request=false
    if not _ready_on_foot():
        _warn("Erst auf festen Boden zurückkehren.")
        return
    if summon:
        car=_summon()
        if not car:
            _warn("Hier ist es zu eng. Ruf das Coupé mit G auf freier Fläche.")
            return
    else:
        if not _candidate:
            _warn("F am stehenden Auto drücken oder mit G ein Coupé rufen.")
            return
        _right=_candidate.left.dot(player.global_position-_candidate.position)<.0
        _outside=_landing(_candidate,true,_right)
        if not _outside.is_finite():
            _warn("Tür blockiert. Geh zur anderen Seite oder drück G.")
            return
        var occupied:=_candidate.route!=null
        car=game.verkehr.take_over(_candidate.id,true)
        if not car:
            _warn("Das Auto fährt schon. Mit G ein Coupé rufen.")
            return
        if occupied:
            game.street_event("car",0)
    _other_exit=false
    _rush=.0
    _impact_lift=.0
    _crash_delay=.0
    _contact_age=1.
    _drift_length=.0
    _drift_display=.0
    _rear_view=.0
    _candidate=null
    _clear_warning()
    game.prompt=""
    _previous_mode=camera.mode
    camera.mode=0
    var walk: Vector4=Follow.PRESETS[0]
    _arm=maxf(.05,camera.global_position.distance_to(player.global_position+Vector3.UP*walk.y))
    _focus_y=player.global_position.y+walk.y
    _lean=.0
    _surge=.0
    _time=.0
    _stage=APPROACH
    _start=player.global_position
    _heading=player.yaw
    var distance:=_start.distance_to(_outside)
    _corner_fraction=.0
    if _corner.is_finite():
        var first:=_start.distance_to(_corner)
        distance=first+_corner.distance_to(_outside)
        _corner_fraction=clampf(first/distance,.01,.99)
    _duration=clampf(distance/4.15,.12,1.56)
    player.collider.disabled=true
    player.state="drive"
    player.state_time=.0
    player.velocity=Vector3.ZERO
    player.pace=.0
    player.social_lock=.0
    motion=Drive.new()
    motion.setup(game,car,true)
    if not _skid:
        _skid=Skid.new()
        add_child(_skid)
        _skid.setup(game.klang.mix)
    seat=Seat.new()
    seat.setup(player,car)
    player.avatar.lock_pose=false
    player.avatar.play("quickwalk" if _duration>.28 else "stand",.18)

func _exit_request() -> void:
    _request=false
    if absf(car.speed)>.12:
        _warn("Zum Aussteigen erst anhalten.")
        return
    var landing:=_landing(car,false,_right)
    if not landing.is_finite() and _other_exit:
        landing=_landing(car,false,not _right)
        if landing.is_finite():
            _right=not _right
    if not landing.is_finite():
        _warn("Beide Türen blockiert. Bitte umparken." if _other_exit else "Tür blockiert. Mit F die andere Seite probieren.")
        _other_exit=true
        return
    _other_exit=false
    _clear_warning()
    _outside=landing
    _stage=EXIT
    _time=.0
    _heading=car.yaw
    car.drive(car.pose,.0,.0,.0,true)
    player.velocity=Vector3.ZERO

func step(dt: float,move: Vector2,sprint: bool,brake: bool) -> void:
    if not active:
        return
    if _request and _stage==DRIVE:
        _exit_request()
    _time+=dt
    player.state_time+=dt
    player.stamina=minf(1.,player.stamina+dt*.11)
    var orbit:=.0
    var returning:=.0
    match _stage:
        APPROACH:
            var f:=clampf(_time/_duration,.0,1.)
            var stride:=_outside-_start
            if _corner_fraction>.0 and f<_corner_fraction:
                player.global_position=_start.lerp(_corner,f/_corner_fraction)
                stride=_corner-_start
            elif _corner_fraction>.0:
                player.global_position=_corner.lerp(_outside,(f-_corner_fraction)/(1.-_corner_fraction))
                stride=_outside-_corner
            else:
                player.global_position=_start.lerp(_outside,f)
            var yaw:=atan2(stride.x,stride.z) if _duration>.28 else car.yaw
            player.yaw=lerp_angle(_heading,yaw,smoothstep(.0,.48,f))
            player.yaw=lerp_angle(player.yaw,car.yaw,smoothstep(.42,1.,f))
            player.avatar.rotation.y=player.yaw
            player.avatar.advance(dt)
            orbit=f
            if f>=1.:
                _stage=ENTER
                _heading=car.yaw
                _time=.0
        ENTER, EXIT:
            var exiting:=_stage==EXIT
            if not exiting and absf(move.y)>.1:
                _time+=dt*.48
            var t:=clampf(1.-_time/EXIT_TIME if exiting else _time/BOARD_TIME,.0,1.)
            if exiting and not _landing(car,false,_right).is_finite():
                # Someone entered the opening after F. Reverse the motion
                # from here rather than making the actor cross them.
                _stage=ENTER
                _time=t*BOARD_TIME
                exiting=false
                _warn("Ausstieg jetzt blockiert.")
            car.set_door(_right,1.12*smoothstep(.0,.25,t)*(1.-smoothstep(.76,1.,t)))
            car.dip=move_toward(car.dip,.0,dt*.08)
            car.lean=move_toward(car.lean,.0,dt*.08)
            seat.pose(dt,t,exiting,_outside,_heading,_right)
            orbit=1.-smoothstep(.6,1.,t)
            if exiting:
                returning=1.-smoothstep(.0,.47,t)
                if t<=.0:
                    _latch()
                    var yaw:=car.yaw
                    leave()
                    player.warp(_outside,yaw)
                    camera.reset()
                    return
            elif t>=1.:
                _latch()
                _stage=DRIVE
                _time=.0
        DRIVE:
            var prior:=car.position
            motion.step(dt,move,sprint,brake)
            _skid.tick(dt,motion)
            var travelled:=car.position-prior
            player.velocity=travelled/maxf(dt,.00001)
            _crash_delay=maxf(.0,_crash_delay-dt)
            var hit:=motion.strike
            if hit:
                _blech.touch(hit)
                if hit.first:
                    _crash_delay=.28
                    _contact_age=.0
                    var scale:=clampf(hit.speed*hit.weight/19.,.0,1.)
                    _contact_force=Vector3(-car.left.dot(hit.normal)+hit.torque*.38,1.,-car.forward.dot(hit.normal))*scale
            elif motion.impact>3.5 and _crash_delay==.0:
                _crash_delay=.32
                bump(motion.impact)
                game.funk.sound("crash")
            if absf(motion.slip)>.15 and car.speed>5.:
                if _drift_display<=.0:
                    _drift_length=.0
                _drift_length+=travelled.length()
                _drift_display=.92
            else:
                _drift_display=maxf(.0,_drift_display-dt)
            seat.pose(dt,1.,false,_outside,car.yaw,_right)
    _banker()
    _follow(dt,orbit,returning)

func _latch() -> void:
    # Pair a low thud with the upholstery rustle on the local sound bus.
    game.klang.mix.play("steg1",.18,.68)
    game.klang.mix.play("sitz",.15,1.14)

# The first seated model is the businessman. Give him his own transform
# rather than reusing the autonomous driver who sits on the other side.
func _banker() -> void:
    if game.jobs.active!=0 or _stage!=DRIVE:
        if _passenger:
            _passenger.visible=false
        return
    var fleet=game.verkehr.fleet
    if not _passenger:
        _passenger=MeshInstance3D.new()
        _passenger.mesh=fleet.seats[0]
        _passenger.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
        _passenger.set_instance_shader_parameter("passenger",true)
        add_child(_passenger)
    _passenger.visible=true
    var hip:=car.seat
    hip.x=-hip.x
    if car.type!="roadster":
        hip.y=minf(hip.y,car.height-.108-fleet.heights[0])
    _passenger.set_instance_shader_parameter("footwell",.284-hip.y)
    var tilt:=Basis(Vector3.RIGHT,car.dip)*Basis(Vector3.BACK,car.lean)
    var axle:=Vector3.UP*car.radius
    _passenger.global_transform=car.pose*Transform3D(tilt,axle+tilt*(hip-axle))

func bump(strength: float) -> void:
    _impact_lift=maxf(_impact_lift,smoothstep(2.5,10.,strength)*.68)

func _follow(dt: float,orbit: float,returning: float) -> void:
    _impact_lift=maxf(.0,_impact_lift-dt)
    var lift:=sin(PI*_impact_lift/.68)*camera.movement_amount
    # The chase arm carries on into the stop, catches, then settles.
    # Bias its recovery toward the contacted corner inside the usual sweep.
    _contact_age=minf(1.,_contact_age+dt)
    var shock:=Vector3.ZERO
    if _contact_age<1.:
        var t:=_contact_age
        var scale:=camera.movement_amount*(1.-returning)
        shock=_contact_force*(sin(18.*t)*exp(-6.3*t)*scale)
        lift+=_contact_force.y*scale*sin(PI*minf(1.,t/.81))*.96
    var speed:=smoothstep(.5,23.,absf(car.speed))
    _rear_view=lerpf(_rear_view,smoothstep(.35,4.,-car.speed),1.-exp(-dt*5.7))
    var approach:=smoothstep(.0,.56,player.state_time)
    var driver:=approach*(1.-returning)
    var response:=1.-exp(-dt*5.7)
    var walk: Vector4=Follow.PRESETS[0]
    var movement:=driver*camera.movement_amount
    _lean=lerpf(_lean,car.lean*movement,response)
    _surge=lerpf(_surge,clampf(car.acceleration,-6.,4.)*movement,response)
    # At high speed a mouse nudge must not leave the camera facing across
    # the street for a whole second. Follow part of the momentum through
    # a slide, and lift over the roof in reverse instead of flipping 180°.
    camera._turn_input=maxf(.0,camera._turn_input-dt*(1.+1.45*speed))
    if camera._turn_input<=.0 or _stage!=DRIVE:
        var target:=car.yaw+(.82 if _right else -.82)*orbit*(1.-returning)
        target+=_lean*1.35-motion.slip*.60*movement
        camera.yaw=lerp_angle(camera.yaw,target,1.-exp(-dt*(6.1+speed*3.4)))
        camera.pitch=lerpf(camera.pitch,-.081-(.104+.070*speed+.23*_rear_view)*driver+_surge*.0022,response)
    camera.pitch=clampf(camera.pitch,-.83,lerpf(-.025,.81,camera.focus_weight))
    var kick:=smoothstep(2.,11.,car.speed) if motion.boosting else .0
    _rush=lerpf(_rush,kick,1.-exp(-dt*8.))
    var framing:=camera.focus_weight*driver
    var angle:=57.2+speed*9.3+_rush*5.3*camera.movement_amount
    camera.fov=lerpf(camera.fov,lerpf(walk.w,lerpf(angle,43.5,framing),driver),1.-exp(-dt*(4.9+framing*7.)))
    var direction:=Vector3(sin(camera.yaw)*cos(camera.pitch),sin(camera.pitch),cos(camera.yaw)*cos(camera.pitch))
    var centre:=player.global_position.lerp(car.position,driver)
    var clear_roof: float=game.streit.prop._lift if game.streit.selected!=game.streit.HANDS else .0
    var height:=lerpf(walk.y,maxf(1.48,car.height-.15)+.68*clear_roof,driver)
    _focus_y=lerpf(_focus_y,centre.y+height,1.-exp(-dt*9.3))
    var focus:=Vector3(centre.x,_focus_y,centre.z)
    var distance:=lerpf(walk.x,car.half_length+3.73+speed*.92+_rear_view*.63,driver)-.85*orbit*driver+_surge*.044
    var side:=direction.cross(Vector3.UP).normalized()*(walk.z*(1.-driver)-_lean*4.6)
    # Look around the near edge of the roof when the player aims. Keep
    # this offset inside the ordinary camera sweep against walls.
    side+=direction.cross(Vector3.UP).normalized()*framing*(car.half_width+.32)
    var end:=focus-direction*(distance-.85*shock.z)+side+Vector3.UP*(.79*lift+.21*shock.y)
    end+=car.left*(.44*shock.x)
    if lift>.0:
        direction=direction.lerp(end.direction_to(focus),.66*lift).normalized()
    var limit:=maxf(.045,camera._clearance(focus,end)-.055)
    _arm=minf(limit,lerpf(_arm,limit,1.-exp(-dt*6.8)))
    var eye:=focus+focus.direction_to(end)*_arm
    camera.set_cull_mask_value(11,true)
    camera.set_cull_mask_value(12,true)
    camera.look_at_from_position(eye,eye+direction)
    camera.rotate_object_local(Vector3.BACK,_lean*.38+.031*shock.x)

func leave() -> void:
    _clear_warning()
    _request=false
    _delivery=false
    _nearest=null
    _candidate=null
    _scan=.0
    if not active:
        return
    car.drive(car.pose,.0,.0,.0)
    car.dip=.0
    car.lean=.0
    car.acceleration=.0
    game.verkehr.park(car.id)
    if _passenger:
        _passenger.visible=false
    _skid.reset()
    seat.release()
    player.collider.disabled=false
    player.state="foot"
    player.velocity=Vector3.ZERO
    camera.mode=_previous_mode
    seat=null
    motion=null
    car=null

func draw(hud) -> void:
    if _candidate and game.prompt=="" and player.state=="foot" and (hud._intro<=.0 or hud._caption_left>.0):
        var title: String="Auto übernehmen" if _candidate.route else "Einsteigen"
        var span: float=hud.width(title,16,true)
        var baseline: float=minf(hud.size.y*.822,hud.size.y*.902-82.) if hud._caption_left>.0 else hud.size.y*.822
        var at:=Vector2((hud.size.x-span-47.)*.5,baseline)
        hud.draw_rect(Rect2(at-Vector2(15.,29.),Vector2(span+76.,46.)),hud.INK)
        hud._key("F",at,hud.AMBER)
        hud.words(title,at+Vector2(37.,.0),16,hud.LIGHT,true)
    if not active or _stage!=DRIVE:
        return
    var speed:=str(roundi(absf(car.speed)*3.6))
    var gear:="R" if car.speed<-.02 else ("D" if car.speed>.02 else "P")
    var at:=Vector2(hud.size.x*.974-177.,hud.size.y*.955-82.)
    var charge: Color=hud.AMBER if motion._empty else hud.AQUA
    hud.draw_rect(Rect2(at,Vector2(177.,82.)),hud.INK)
    hud.words(gear,at+Vector2(14.,35.),18,hud.AMBER,true)
    hud.words(speed,at+Vector2(112.-hud.width(speed,34,true),38.),34,hud.LIGHT,true)
    hud.words("km/h",at+Vector2(121.,35.),14,hud.GREY)
    hud.words("SHIFT",at+Vector2(14.,59.),11,hud.GREY,true)
    hud.words("TURBO",at+Vector2(57.,59.),11,charge,true)
    if motion.boosting:
        for i in 3:
            var x:=at+Vector2(133.+i*10.,55.)
            hud.draw_polyline(PackedVector2Array([x+Vector2(-3.,-4.),x+Vector2(1.,.0),x+Vector2(-3.,4.)]),charge,2.,true)
    hud.draw_rect(Rect2(at+Vector2(14.,67.),Vector2(149.,4.)),Color(charge,.24))
    hud.draw_rect(Rect2(at+Vector2(14.,67.),Vector2(149.*motion.boost,4.)),charge)
    if absf(car.speed)<.13:
        hud._key("F",at+Vector2(51.,-17.),hud.AMBER)
        hud.words("Aussteigen",at+Vector2(85.,-17.),15,hud.LIGHT,true,true)
        if _time<8.:
            hud.words("WASD  Fahren     E  Hupen",at+Vector2(-17.,-49.),15,hud.LIGHT,true,true)
    elif _drift_display>.0 and _drift_length>1.:
        var label:="DRIFT   %d m"%roundi(_drift_length)
        hud.words(label,at+Vector2(177.-hud.width(label,17,true),-17.),17,hud.AMBER,true,true)
    elif _time<8.:
        var hint:="S   Bremse     Leertaste + A/D   Drift"
        hud.words(hint,at+Vector2(177.-hud.width(hint,15,true),-17.),15,hud.LIGHT,true,true)
