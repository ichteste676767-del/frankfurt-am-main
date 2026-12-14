extends Node3D

## MONA runs on the same water, solid piers and quay geometry as the swimmer.
## Heading is measured from +Z. Positive wheel input turns to port.
const Pilot=preload("res://play/fahren_sitz.gd")
const Camera=preload("res://play/camera.gd")
const Actor=preload("res://play/player.gd")
const River=preload("res://river/main.gd")
const Traffic=preload("res://river/schifffahrt.gd")
const Contact=preload("res://river/schifffahrt_kontakt.gd")
const Spray=preload("res://river/schifffahrt_gischt.gd")
const Echo=preload("res://mainfunk/hafenecho.gd")
const HOME:=Vector3(716.,-4.,-23.)
const DOCK_SPEED:=3.
const DOCK_DISTANCE:=14.
const COURSE:=[Vector2(-392.,552.),Vector2(-267.,460.),Vector2(-140.,336.),
    Vector2(-14.,231.),Vector2(37.,198.6),Vector2(106.,157.),Vector2(196.,119.),Vector2(317.,77.),
    Vector2(437.,42.),Vector2(598.,-1.),Vector2(715.,-23.),Vector2(838.,-19.),
    Vector2(960.,-8.),Vector2(1110.,45.),Vector2(1370.,92.),Vector2(1580.,139.),
    Vector2(1770.,170.),Vector2(1960.,182.),Vector2(2195.,198.)]
const EAST:=COURSE+[Vector2(2405.,211.),Vector2(2530.,219.),Vector2(2760.,233.)]
const INLET:=[Vector2(2384.,162.),Vector2(2470.,74.)]
const NORTH:=INLET+[Vector2(2576.,-32.),Vector2(2673.,-136.),Vector2(2762.,-181.)]
const SOUTH:=INLET+[Vector2(2535.,34.),Vector2(2637.,24.),Vector2(2715.,32.),Vector2(2771.,24.)]
var _channel: Array=EAST if River.extended_course else COURSE
var _dock_course:=false
var game
var river
var player: Actor
var cam: Camera
var hull
var mix
var pilot:=Pilot.new()
var active:=false
var speed:=.0
var steer:=.0
var yaw:=.0
var _turn:=.0
var _velocity:=Vector3.ZERO
var _centre:=Vector3.ZERO
var _guide:=false
var _eyes:=false
var _warn:=.0
var _height:=.0
var _lift:=.0
var _trim:=.0
var _roll:=.0
var _pitch_rate:=.0
var _roll_rate:=.0
var _surge:=.0
var _range:=8.
var _previous_mode:=0
var _query:=PhysicsShapeQueryParameters3D.new()
var _traffic: Traffic
var _spin:=.0
var _shock:=.0
var _incoming:=.0
var _contact_delay:=.0
var _spray: Spray
var _roller:=Vector3.ZERO
var _slap:=.0
var _echo: Echo

func setup(app) -> void:
    game=app
    player=game.player
    pilot.player=player
    river=game.city.river
    cam=game.camera
    mix=game.klang.mix
    var box:=BoxShape3D.new()
    box.size=Vector3(2.24,1.96,6.12)
    _query.shape=box
    _query.collision_mask=1
    _bind_fleet(game.city.sectors.get("schifffahrt"),game.city.sectors.get("uferpark"))
    game.departing.connect(leave)

func _bind_fleet(fleet: Traffic,park: Node3D=null) -> void:
    _traffic=fleet
    if _traffic:
        _traffic.bind_quay(park)
        # A second response from Jolt's box would turn a glancing blow
        # into a quay strike. Every other layer-1 obstacle stays active.
        _query.exclude=_traffic.bodies

func near_quay() -> bool:
    return player.state=="foot" and not game.club.in_club and not game.fahren.active and player.position.distance_squared_to(game.nav.point(1))<24.

func _clear(at: Vector3,heading: float,shore_only:=false) -> bool:
    var frame:=Basis(Vector3.UP,heading)
    if not river.water_at(at) or not river.water_at(at+frame.z*3.1) or not river.water_at(at-frame.z*3.1):
        return false
    if not river.water_at(at+frame.x*1.14) or not river.water_at(at-frame.x*1.14):
        return false
    if not shore_only and _traffic and _traffic.sweep(at,at,heading,.0):
        return false
    _query.transform=Transform3D(frame,Vector3(at.x,-3.38,at.z))
    return get_world_3d().direct_space_state.intersect_shape(_query,1).is_empty()

func _call() -> void:
    var p:=player.position
    p.y=-4.
    # Keep manual boarding local, with room for both the stern and bow.
    for radius: float in [.0,3.8,7.,12.,18.,25.]:
        for i in (1 if radius==.0 else 12):
            var v:=Vector2.from_angle(i*TAU/12.+.31)*radius
            var dest:=p+Vector3(v.x,0.,v.y)
            for heading: float in [cam.yaw,-1.2,1.9]:
                if _clear(dest,heading):
                    board(dest,heading)
                    return
    game.hud.notice("Zu wenig Platz am Ufer. Schwimm ein Stück hinaus.",2.2)

func board(at: Vector3,heading: float) -> void:
    if active:
        return
    if not hull:
        hull=load("res://river/boot_modell.gd").new()
        add_child(hull)
        hull.setup()
        _spray=Spray.new()
        add_child(_spray)
        _spray.setup(river._water)
        if mix and mix.sounds.has("motor"):
            mix.layer("innenborder","motor")
            mix.stream_layer("heckwasser",mix.layers.gischt.stream,false)
    game.streit.stow()
    game.fahren.leave()
    game.encounter.cancel()
    _previous_mode=cam.mode
    _eyes=false
    _guide=false
    _dock_course=false
    _channel=EAST if River.extended_course else COURSE
    _velocity=Vector3.ZERO
    steer=.0
    _turn=.0
    _spin=.0
    _shock=.0
    _incoming=.0
    _contact_delay=.0
    _roller=Vector3.ZERO
    _slap=.0
    speed=.0
    _warn=.0
    _height=river.base_level(at)
    _lift=.0
    _trim=.0
    _roll=.0
    _pitch_rate=.0
    _roll_rate=.0
    _surge=.0
    _centre=Vector3(at.x,-4.,at.z)
    yaw=heading
    player.collider.disabled=true
    player.state="boat"
    player.state_time=.0
    player.pace=.0
    player.velocity=Vector3.ZERO
    player.avatar.water_blend=.0
    player.avatar.lock_pose=false
    player.avatar.jump_weight=.0
    player.avatar.lean=.0
    player.avatar.look_pitch=.0
    if player.avatar.hold:
        player.avatar.hold.reset()
    cam.mode=0
    cam._panorama=false
    cam.yaw=yaw
    cam.pitch=-.127
    cam._turn_input=.0
    cam.fov=52.
    cam.far=3150.
    hull.global_transform=Transform3D(Basis(Vector3.UP,yaw),_centre)
    hull.visible=true
    active=true
    if _traffic and not _traffic._ships.is_empty():
        if not _echo:
            _echo=Echo.new()
            add_child(_echo)
            _echo.setup(self)
        _echo.begin()
    _present(.016)
    player.reset_physics_interpolation()
    hull.reset_physics_interpolation()
    cam.reset_physics_interpolation()
    game.hud.notice("MONA   ·   W Gas   S zurück   A / D lenken   Umschalt Vollgas",4.)

func leave() -> void:
    if _echo and not (active and _echo.swimming):
        _echo.finish()
    if not active:
        return
    active=false
    if _traffic:
        _traffic.motor_axis=Vector2.ZERO
    hull.hide()
    _spray.clear()
    pilot.release()
    river.clear_boat()
    if mix and mix.layers.has("innenborder"):
        mix.fade("innenborder",.0,1.)
        mix.fade("heckwasser",.0,1.)
    player.collider.disabled=false
    player.state="foot"
    player.velocity=Vector3.ZERO
    cam.far=2180.
    cam.mode=_previous_mode
    cam.set_cull_mask_value(11,true)
    cam.set_cull_mask_value(12,true)

func _landing():
    var best:=INF
    var result
    for e in river.landings:
        var dist: float=e.water.distance_squared_to(_centre)
        if dist<best:
            best=dist
            result=e
    return result

# An oblique hit can kill the forward component while we are still
# sliding along the quay. Count that motion before offering a landing.
func _way() -> float:
    return maxf(absf(speed),_velocity.length())

func _disembark(dock: bool) -> void:
    var e=_landing()
    if dock:
        if _way()>DOCK_SPEED:
            game.hud.notice("Leertaste halten, dann mit E anlegen.",2.)
            return
        if e.water.distance_to(_centre)>DOCK_DISTANCE:
            game.hud.notice("Nächster Ausstieg   ·   %d m     F   ins Wasser"%roundi(e.water.distance_to(_centre)),2.)
            game.nav.set_pin(e.top,"Anleger")
            return
        var bank: Vector3=e.top
        game.nav.set_pin(Vector3.INF)
        game.warp(bank+Vector3.UP*.13,atan2(-e.normal.x,-e.normal.y))
        return
    var side:=Basis(Vector3.UP,yaw).x
    var at:=_centre+side*1.66
    if not _clear(at,yaw):
        at=_centre-side*1.66
        if not _clear(at,yaw):
            at=_centre
    if _echo:
        _echo.swim()
    game.warp(at,yaw)
    river.splash(at,Vector3.DOWN*4.)

func key(k: Key) -> bool:
    if not active:
        if (k==KEY_F and player.state=="swim") or (k in [KEY_E,KEY_F] and near_quay() and (k==KEY_F or game.prompt=="Motorboot nehmen")):
            _call()
            return true
        return false
    match k:
        KEY_Q,KEY_1,KEY_2,KEY_4:
            if _echo:
                _echo.signal_key(k)
        KEY_E,KEY_F:
            _disembark(k==KEY_E)
        KEY_V,KEY_C:
            if _echo:
                _echo.glance=.0
            _eyes=not _eyes
            cam.pitch=-.176 if _eyes else -.127
            cam.yaw=yaw
            cam._turn_input=.0
            cam.reset_physics_interpolation()
        KEY_I:
            _guide=not _guide
            if _guide:
                _choose_channel()
            var label:="Hafenkurs" if _dock_course else "Flusskurs"
            game.hud.notice(label+"   ·   A oder D übernimmt das Steuer" if _guide else "Freie Fahrt",2.)
        KEY_H,KEY_TAB,KEY_Y,KEY_Z,KEY_K,KEY_SPACE:
            return false
    return true

static func _channel_z(channel: Array,x: float) -> float:
    var a: Vector2=channel[0]
    var b: Vector2=channel[1]
    for i in range(1,channel.size()):
        a=channel[i-1]
        b=channel[i]
        if b.x>=x:
            break
    return lerpf(a.y,b.y,(x-a.x)/(b.x-a.x))

func _at_basin() -> bool:
    if not River.Osthafen.active or _centre.x<2366.:
        return false
    var main:=absf(_centre.z-_channel_z(EAST,_centre.x))
    var north:=absf(_centre.z-_channel_z(NORTH,_centre.x))
    var south:=absf(_centre.z-_channel_z(SOUTH,_centre.x))
    return minf(north,south)<main

func _choose_channel() -> void:
    # Commit to a basin until manual steering takes over. Never cut across
    # the quay at the fork to rejoin the channel of the passenger boats.
    _channel=EAST if River.extended_course else COURSE
    _dock_course=_at_basin()
    if not _dock_course:
        return
    var north:=absf(_centre.z-_channel_z(NORTH,_centre.x))
    var south:=absf(_centre.z-_channel_z(SOUTH,_centre.x))
    _channel=NORTH if north<=south else SOUTH

func _start_x() -> float:
    return 2408. if _dock_course else -366.

# Advertise the actual remaining course up to the braking point, never
# a straight chord across the piers or the quay that splits the basins.
func course_line() -> PackedVector2Array:
    var line:=PackedVector2Array()
    if not active or not _guide: return line
    var west:=sin(yaw)<.0
    var finish:=_start_x() if west else _end_x()
    var sign_x:=-1. if west else 1.
    if (finish-_centre.x)*sign_x<=.0: return line
    line.append(Vector2(_centre.x,_centre.z))
    for k in _channel.size():
        var q: Vector2=_channel[-1-k] if west else _channel[k]
        if (q.x-_centre.x)*sign_x>.0 and (finish-q.x)*sign_x>.0:
            line.append(q)
    line.append(Vector2(finish,_channel_z(_channel,finish)))
    return line

func river_course() -> float:
    var west:=sin(yaw)<0.
    var x:=_centre.x+(-1. if west else 1.)*clampf(10.+absf(speed)*1.24,12.,42.)
    var z:=_channel_z(_channel,x)
    return atan2(x-_centre.x,z-_centre.z)

func _sail(dt: float,move: Vector2,full: bool,brake: bool) -> void:
    _contact_delay=maxf(.0,_contact_delay-dt)
    _shock=maxf(.0,_shock-dt*1.33)
    _spin*=exp(-dt*3.37)
    var helm:=-move.x
    if absf(helm)>.08:
        _guide=false
    var gas:=move.y
    if _guide:
        var error:=wrapf(river_course()-yaw,-PI,PI)
        helm=clampf((error-_turn*.34)*2.65,-1.,1.)
        if brake or gas<-.05:
            _guide=false
        elif speed<-.12:
            # Arrest a rebound before asking the helm for a forward turn.
            # Otherwise the reversed rudder can steer onto the other course.
            helm=.0
            gas=.0
            brake=true
        elif (_centre.x<_start_x() and sin(yaw)<.0) or (_centre.x>_end_x() and sin(yaw)>.0):
            brake=true
            gas=.0
            if absf(speed)<.5:
                _guide=false
                game.hud.notice("Hafenbecken   ·   A oder D zum Wenden" if _dock_course else "Ende des Flusskurses   ·   A oder D zum Wenden",2.4)
        else:
            gas=maxf(gas,.73*(1.-smoothstep(.41,1.3,absf(error))))
    steer=lerpf(steer,helm,1.-exp(-dt*5.7))
    var v:=absf(speed)
    var thrust:=gas*(10.8 if full else 6.05) if gas>=.0 else gas*4.6
    if thrust>.0:
        thrust*=1.-smoothstep(.0,.65,_shock)
    if brake:
        thrust=.0
    var drag:=.134+.0116*v+.077*absf(steer)
    speed=clampf(speed+(thrust-speed*drag)*dt,-4.8,24.5)
    if brake or gas*speed<-.01:
        speed=move_toward(speed,.0,dt*(10.4 if brake else 4.65))
    var sign_yaw:= -1. if speed<-.12 else 1.
    var rate:=steer*sign_yaw*(.48+.65*smoothstep(.15,5.1,v)-.39*smoothstep(8.,23.,v))
    _turn=lerpf(_turn,rate,1.-exp(-dt*4.8))
    var heading:=yaw+dt*(_turn+_spin)
    var forward:=Vector3(sin(heading),0.,cos(heading))
    var drift: Vector3=river.current_at(_centre)*(.16 if brake else .8)
    var grip:=lerpf(6.6,2.1,_shock)
    _velocity=_velocity.lerp(forward*speed+drift,1.-exp(-dt*(grip if not brake else 12.)))
    var dest:=_centre+dt*_velocity
    _warn=maxf(.0,_warn-dt)
    if _traffic:
        var hit:=_traffic.sweep(_centre,dest,heading,dt)
        if hit:
            dest=_deflect(hit,forward,dt)
    if _clear(dest,heading,true):
        yaw=heading
        _centre=dest
    else:
        if absf(speed)>3. and _warn<=.0:
            river.splash(_centre+forward*2.35,_velocity)
            game.hud.notice("Untiefe oder Pfeiler   ·   S zurücksetzen",1.4)
            _warn=2.
        _guide=false
        # Back off along the last safe heading. Allow rotation separately
        # to keep the rudder responsive when pressed against a quay.
        if _clear(_centre,heading):
            yaw=heading
        speed=-clampf(speed*.18,-.83,1.47)
        _velocity=Vector3(sin(yaw),0.,cos(yaw))*speed
    if _traffic:
        _traffic.motor_axis=Vector2(sin(yaw),cos(yaw))

func _deflect(hit: Contact.Hit,forward: Vector3,dt: float) -> Vector3:
    var f:=Vector2(forward.x,forward.z)
    var n:=hit.normal
    var before:=Vector2(_velocity.x,_velocity.z)
    var at:=Vector2(_centre.x,_centre.z)+before*(dt*hit.fraction)
    var arm:=hit.point-at
    var relative:=before-hit.velocity
    var across:=relative.dot(n)
    var closing:=maxf(.0,-across)
    var slide:=relative.slide(n)
    var rubbing:=slide.length()
    # Take the energy across the rail. Sliding friction is limited by the
    # normal impulse so a light brush carries the boat past the other hull.
    var force:=smoothstep(.0,17.,closing)
    # A rotating corner can touch even as the centre is backing away.
    # Keep any existing separating velocity and only repel an approach.
    var bounce:=maxf(across,minf(4.65,closing*(.08+.165*force)))
    var after:=hit.velocity+slide.move_toward(Vector2.ZERO,.215*closing)+n*bounce
    after=after.limit_length(25.)
    _velocity=Vector3(after.x,.0,after.y)
    speed=clampf(after.dot(f),-4.8,24.5)
    if across<=.0:
        _guide=false
    var lever:=clampf(n.cross(arm)/3.,-1.,1.)
    _spin=clampf(_spin+lever*minf(2.15,closing*.222),-2.15,2.15)
    if _contact_delay<=.0 and (closing>.78 or (rubbing>3. and across<.5)):
        _contact_delay=.48
        _shock=maxf(_shock,force)
        _incoming=before.dot(f)
        var kick:=maxf(force,.13+minf(.19,rubbing*.013))
        _pitch_rate-=kick*clampf(arm.dot(f)*.74,-2.,2.)
        _roll_rate+=kick*(2.83*n.cross(f)+lever*1.45)
        _lift+=kick*1.87
        _traffic.impact(hit,closing,rubbing)
        if _echo:
            _echo.contact(hit.index,closing,rubbing)
        var p:=Vector3(hit.point.x,River.LEVEL,hit.point.y)
        var spray:=Vector3(n.x,.0,n.y)*(3.+6.*kick)+_velocity*.42
        spray.y=-2.2-8.6*kick
        river.splash(p,spray)
        if _spray:
            _spray.burst(p,n,kick,slide.dot(n.orthogonal()))
        if _warn<=.0 and (closing>2. or rubbing>6.):
            var text:="Streifkontakt"
            if closing>=rubbing or (closing>7. and absf(speed)<6.):
                text=("W vorwärts" if _incoming<-.1 else "S zurücksetzen")+"   ·   A / D abdrehen"
            game.hud.notice(hit.title+"   ·   "+text,1.9)
            _warn=2.
    # Complete the unused part of this tick along the separating plane.
    var end:=at+n*(hit.depth+.012)+after*(dt*(1.-hit.fraction))
    return Vector3(end.x,_centre.y,end.y)

func _cross_wash(dt: float,forward: Vector3) -> void:
    if not _traffic:
        return
    var before:=_roller
    _roller=_traffic.wash_plane(_centre,forward)
    _slap=maxf(.0,_slap-dt)
    if _roller==Vector3.ZERO and before==Vector3.ZERO:
        return
    var change:=_roller-before
    # Encounter speed matters. The steep face of a passing roller lifts
    # one chine first even if the engine is idling. Keep course control.
    _pitch_rate+=change.x*8.
    _lift+=change.y*7.
    _roll_rate+=change.z*7.
    var rise:=change.y/maxf(.001,dt)
    if _slap>.0 or _contact_delay>.0 or rise<.36 or _roller.y<.014:
        return
    _slap=.47
    var kick:=smoothstep(.24,1.48,rise)
    var at:=_centre+forward*1.14
    at.y=river.base_level(at)+_roller.y
    river._spray.bow(at,forward,speed,.46+.54*kick,Vector2(3.1,1.13),roundi(26.+52.*kick))
    if mix and mix.sounds.has("nass1"):
        mix.play("nass1",.09+.18*kick,.68+.17*kick,at)

func _end_x() -> float:
    if _dock_course:
        return 2735.
    return 2718. if River.extended_course else 2168.

func step(dt: float,move: Vector2,full: bool,brake: bool) -> void:
    player.state_time+=dt
    var old_speed:=speed
    _sail(dt,move,full,brake)
    if _echo and (absf(move.x)>.08 or brake):
        _echo.glance=.0
    var accel:=clampf((speed-old_speed)/maxf(.001,dt),-13.,10.)
    _surge=lerpf(_surge,accel,1.-exp(-dt*6.))
    _present(dt)
    if _echo:
        _echo.tick(dt)

func _present(dt: float) -> void:
    var forward:=Vector3(sin(yaw),0.,cos(yaw))
    var v:=absf(speed)
    var plane:=smoothstep(1.7,16.,v)
    var buoyancy: Vector4=river.hull_plane(_centre,forward,6.2,2.26)
    _cross_wash(dt,forward)
    var normal:=Vector3(buoyancy.x,buoyancy.y,buoyancy.z)
    var cross:=Vector3(forward.z,.0,-forward.x)
    # Trim peaks before the boat planes. A closed throttle loads the bow,
    # and a tight turn banks the hull according to lateral acceleration.
    # Use separate damped axes so a crest doesn't jerk the steering wheel.
    var rise:=smoothstep(.75,8.,speed)
    var target_pitch:=rise*(.099-.046*smoothstep(8.,21.,speed))+.0041*_surge
    target_pitch+=_roller.x-asin(clampf(normal.dot(forward),-.23,.23))
    var bank:=-.246*atan(_turn*speed/13.6)
    var target_roll:=bank+_roller.z-asin(clampf(normal.dot(cross),-.22,.22))
    _pitch_rate+=((target_pitch-_trim)*57.-_pitch_rate*9.8)*dt
    _roll_rate+=((target_roll-_roll)*45.-_roll_rate*7.9)*dt
    _trim+=_pitch_rate*dt
    _roll+=_roll_rate*dt
    var level:=buoyancy.w+_roller.y+.117*plane-.041*rise*(1.-plane)
    _lift+=((level-_height)*98.-_lift*13.)*dt
    _height+=_lift*dt
    hull.global_basis=Basis(Vector3.UP,yaw)*Basis(Vector3.RIGHT,-_trim)*Basis(Vector3.BACK,_roll)
    hull.position=Vector3(_centre.x,_height,_centre.z)
    var wet: float=maxf(game.city.weather.rain,_echo.water.wet if _echo else .0)
    hull.tick(dt,speed,steer,wet,game.city.weather.daylight)
    _spray.tick(dt,game.city.weather.daylight)
    # A rebound is not a gear change. Leave the incoming trail behind us
    # to spread and dissipate instead of erasing it or turning it around.
    var recoil:=(_shock>.0 or _contact_delay>.0) and _incoming*speed<.0
    river.boat_wake(hull.position,forward,.0 if recoil else speed,6.2,2.26)
    player.global_position=hull.position
    player.velocity=_velocity
    player.yaw=yaw
    var before:=player.avatar.attention
    var wet_before:=player.avatar.wetness
    if _echo:
        var target_look:=_echo.pilot_look()
        if target_look.is_finite():
            player.avatar.attention=target_look
        player.avatar.wetness=maxf(wet_before,_echo.water.wet)
    pilot.helm(dt,hull.global_transform,hull.SITZ,hull.RAD,steer)
    if _echo:
        _echo.respond_at_helm()
        player.avatar.attention=before
        player.avatar.wetness=wet_before
    cam._turn_input=maxf(.0,cam._turn_input-dt)
    if not (_echo and _echo.look(dt)) and cam._turn_input<=.0:
        cam.yaw=lerp_angle(cam.yaw,yaw,1.-exp(-dt*(6.3 if _eyes else 4.3)))
        cam.pitch=lerpf(cam.pitch,-.176 if _eyes else -.128,1.-exp(-dt*1.94))
    var look:=Vector3(sin(cam.yaw)*cos(cam.pitch),sin(cam.pitch),cos(cam.yaw)*cos(cam.pitch))
    var target: Vector3=hull.position+Vector3.UP*1.32
    var eye:=target
    if _eyes:
        eye=hull.global_transform*(hull.SITZ+Vector3(.0,.886,.079))
    else:
        var arm:=8.12+plane*1.56
        var max_reach:=maxf(.23,cam._clearance(target,target-look*arm)-.12)
        _range=minf(max_reach,lerpf(_range,arm,1.-exp(-dt*3.3)))
        eye=target-look*_range
        eye.y=maxf(eye.y,_height+.29)
    cam.set_cull_mask_value(11,not _eyes and _range>1.)
    cam.set_cull_mask_value(12,not _eyes and _range>1.)
    cam.fov=lerpf(cam.fov,(66. if _eyes else 51.)+6.6*plane,1.-exp(-dt*5.3))
    cam.look_at_from_position(eye,eye+look)
    cam.rotate_object_local(Vector3.BACK,-_roll*(.37 if _eyes else .125)*cam.movement_amount)
    if mix and mix.layers.has("innenborder"):
        mix.fade("innenborder",.089+plane*.139,.14,.56+sqrt(v)*.263)
        mix.fade("heckwasser",minf(.41,v*.034),.115,.71+.53*plane)

func draw(d) -> void:
    var pos:=Vector2(d.size.x*.974-188.,d.size.y*.951-67.)
    d.draw_rect(Rect2(pos,Vector2(188.,67.)),d.INK)
    d.words("MONA" if not _guide else "KURS",pos+Vector2(13.,29.),14,d.AMBER,true)
    d.words("%3d"%roundi(_way()*3.6),pos+Vector2(73.,31.),26,d.LIGHT,true)
    d.words("km/h",pos+Vector2(141.,30.),13,d.GREY)
    var e=_landing()
    var distance:=_centre.distance_to(e.water)
    var label:="Anleger   ·   %d m"%ceili(distance)
    if distance<=DOCK_DISTANCE:
        label="E   Anlegen" if _way()<=DOCK_SPEED else "Leertaste   ·   Bremsen"
    d.words(label,pos+Vector2(13.,53.),14,d.AQUA,true)
    if _echo and _echo.draw(d):
        return
    if d.size.x>855. and d._caption_left<=.0:
        var course:="Übernehmen" if _guide else "Hafenkurs" if _at_basin() else "Flusskurs"
        var bindings:=[["I",course],["V","Cockpit"],["F","Schwimmen"],["E","Anleger"]]
        if _echo and d.size.x>=1040.:
            bindings.append(["Q","Horn"])
        d._legend(bindings,d.size.x*.5-187.,d.size.y*.945)
