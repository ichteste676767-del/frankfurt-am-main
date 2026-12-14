extends Node3D
## A paid ride in a living traffic car. The dispatcher has three boarding
## points. Once seated, there is no warp, time skip or invisible tow.
const Tour=preload("res://ruecksitz/runde.gd")
const Car=preload("res://ruecksitz/wagen17.gd")
const Route=preload("res://verkehr/route.gd")
const Cast=preload("res://ruecksitz/insassen.gd")
const Lens=preload("res://ruecksitz/fenster.gd")
const Radio=preload("res://ruecksitz/nuri.gd")
const Display=preload("res://ruecksitz/anzeige.gd")
const FARE:=800
const DOOR_TIME:=1.68
enum {STATION,CLUB,EXCHANGE}
enum {FREE,ORDER,BOARD,RIDE,EXIT}
var game
var car: Car
var tour:=Tour.new()
var cast:=Cast.new()
var lens:=Lens.new()
var driver:=Radio.new()
var panel:=Display.new()
var active: bool:
    get: return phase!=FREE
var phase:=FREE
var origin:=STATION
var time:=.0
var length:=.0
var requested:=false
var glass:=.0
var lowered:=false
var outside:=Vector3.ZERO
var _departing:=false
var _landing:=BoxShape3D.new()
var _lost:=false
var _tries:=0
var _boarding_shift:=.0
var _after_merge:=false


func _init() -> void:
    add_child(cast)
    add_child(driver)

func setup(app) -> void:
    name="Wagen17"
    game=app
    driver.setup(self)
    app.departing.connect(reset)

func _nearest() -> int:
    var at: Vector3=game.player.global_position
    var best:=INF
    var slot:=STATION
    for i in 3:
        var anchor: Vector3=[Tour.STATION,Tour.CLUB,Tour.EXCHANGE][i]
        var d:=at.distance_squared_to(anchor)
        if d<best:
            best=d
            slot=i
    return slot

func offer() -> String:
    return ["Taxi · Hbf → Rouge","Taxi · Rouge → Hbf","Taxi · Börse → Rouge"][_nearest()]+" · 8 €"

func destination() -> String:
    return "Hauptbahnhof" if origin==CLUB else "Cabaret Rouge"

func begin() -> bool:
    if active or not game.handy.available() or game.linse.active:
        return false
    if game.fahren._delivery or game.fahren._request or game.taxi._driver or game.taxi._queued>.0:
        game.hud.notice("Erst die andere Fahrt beenden.",1.8)
        return false
    if game.ordnung.level()>0 or game.jobs.active>=0:
        game.hud.notice("Taxi erst nach der Fahndung oder dem Auftrag.",2.2)
        return false
    if game.cash<FARE:
        game.hud.notice("Die Fahrt kostet 8 €.",2.)
        return false
    if game.handy.active: game.handy.reset()
    origin=_nearest()
    requested=false
    phase=ORDER
    return true

# Check the actual terrain and car door sweep. Never leave a passenger
# in a building, on a moving tram or between two parked car bodies.
func _foot(at: Transform3D) -> Vector3:
    var space:=get_world_3d().direct_space_state
    var ignore: Array[RID]=[game.player.get_rid()]
    if car and car.collider: ignore.append(car.collider.get_rid())
    var q:=PhysicsShapeQueryParameters3D.new()
    q.shape=_landing
    q.exclude=ignore
    q.collision_mask=1|4
    q.margin=.008
    _landing.size=Vector3(1.05,1.58,1.32)
    q.transform=at.translated_local(Vector3(-1.48,1.,-.556))
    if not space.intersect_shape(q,1).is_empty(): return Vector3.INF
    # The kerb bends away from the stop on Taunusstraße. Land with
    # both shoes on the pavement, keeping the narrower gaps as fallbacks.
    var rouge:=at.origin.distance_squared_to(Tour.CLUB)<16.*16.
    for side: float in ([2.14,1.94,1.71] if rouge else [1.94,1.71,2.14]):
        var p:=at*Vector3(-side,.0,-.96)
        var ray:=PhysicsRayQueryParameters3D.create(p+Vector3.UP*.43,p-Vector3.UP*.46,1,ignore)
        var hit:=space.intersect_ray(ray)
        if hit.is_empty() or hit.normal.y<.83: continue
        var feet: Vector3=hit.position+Vector3.UP*.008
        _landing.size=Vector3(.685,1.78,.685)
        q.transform=Transform3D(at.basis,feet+Vector3.UP*.947)
        if space.intersect_shape(q,1).is_empty(): return feet
    return Vector3.INF

func _point(line: Route,s: float) -> Transform3D:
    var forward:=line.heading(s)
    return Transform3D(Basis(Vector3.UP.cross(forward),Vector3.UP,forward),line.point(s))

func _clear(at: Vector3) -> bool:
    for other in game.verkehr.nearby(at,5.6):
        if other!=car: return false
    return true

func _reserve(line: Route,from: float) -> float:
    for gap: float in [.0,6.1,-6.1,12.2,-12.2,18.3,-18.3,25.,-25.]:
        var at:=_point(line,from+gap)
        if not _clear(at.origin): continue
        _boarding_shift=.0
        if origin==EXCHANGE:
            var shift:=_bay(line,from+gap,at,.0)
            if shift>.0 and _clear(at.origin-at.basis.x*shift):
                at.origin-=at.basis.x*shift
                _boarding_shift=shift
        outside=_foot(at)
        if outside.is_finite(): return fposmod(from+gap,line.length)
    return INF

func _send() -> void:
    phase=FREE
    if game.player.state!="foot" or game.cash<FARE: return
    var traffic=game.verkehr
    tour.setup(traffic)
    if not tour.short:
        game.hud.notice("Wagen 17 hat heute frei.",2.)
        return
    var line:=tour.main if origin==EXCHANGE else tour.short
    var nominal: float=[tour.station,tour.club,tour.start][origin]
    var terminal: float=[tour.club,tour.station,tour.arrival][origin]
    var from:=_reserve(line,nominal)
    if not is_finite(from):
        game.hud.notice("Wagen 17 · Der Stand ist gerade belegt.",2.)
        return
    # The on-foot takeover mechanic may have taken the previous taxi out
    # of service at a light. Leave that car parked at the player's spot.
    if not car or not car.route:
        car=Car.new(traffic.cars.size(),"taxi",traffic.fleet.models.taxi.meta)
        car.plate=17%traffic.fleet.registrations.size()
        car.registration=traffic.fleet.registrations[car.plate]
        car.paint=Color("f1debb")
        car.driver=3
        car.driver_position=car.seat
        car.driver_position.y=minf(car.seat.y,car.height-.108-traffic.fleet.heights[car.driver])
        traffic.cars.append(car)
        traffic._active.append(car)
    # A previous passenger might have left this cab in another gate.
    for gate in traffic._priority.keys():
        if traffic._priority[gate]==car: traffic._priority.erase(gate)
    car.dispatch(line,from)
    if _boarding_shift>.0:
        car.pull_over(.0,_boarding_shift,1.)
        car.on_road(from,.0)
    length=fposmod(terminal-from,line.length)
    car.goal=length
    _lost=false
    _after_merge=false
    _tries=0
    glass=.0
    lowered=false
    var carried:=requested
    game.warp(outside,car.yaw+1.12)
    requested=carried
    # Refresh the local index immediately, before the traffic controller
    # next evaluates following distances for cars behind the boarding bay.
    traffic._index()
    game.streit.stow()
    game.encounter.cancel()
    game.player.collider.disabled=true
    game.player.state="mietfahrt"
    game.player.state_time=.0
    game.player.avatar.lean=.0
    game._use=false
    game._jump=false
    game.hud.notice("",.0)
    phase=BOARD
    time=.0
    cast.start(self)
    lens.begin(self)
    driver.begin()
    _pose(.001)
    game.player.reset_physics_interpolation()
    game.camera.reset_physics_interpolation()

func key(k: Key) -> bool:
    if not active: return false
    match k:
        KEY_ESCAPE,KEY_P,KEY_F3,KEY_F11,KEY_TAB,KEY_H,KEY_Z,KEY_M: return false
        KEY_B:
            if phase==RIDE: lens.cinema()
        KEY_E:
            if phase==RIDE:
                lowered=not lowered
                driver.window()
        KEY_F:
            if phase in [ORDER,BOARD,RIDE]:
                requested=not requested
                if phase==RIDE:
                    if requested: _stop_request()
                    else:
                        _after_merge=false
                        car.cancel_bay()
                        car.goal=length
                    driver.request(requested)
        KEY_C,KEY_V:
            if phase==RIDE: lens.cycle(k)
        KEY_1,KEY_2,KEY_3:
            if phase==RIDE: driver.reply(k-KEY_1)
        KEY_Y:
            if phase==RIDE: driver.tune()
    return true

# Find a right-side berth on the signed street field. Reject median strips,
# junctions, sharp bends and sweeps through parked cars. On narrow streets
# the normal wheel track is often already in the correct place.
func _bay(line: Route,along: float,at: Transform3D,ramp: float) -> float:
    var ground=game.city.sectors.boden
    var feet:=at*Vector3(-1.94,.0,-.96)
    var road: float=ground.kerb_distance(feet)
    if road>.24: return .0
    var shift:=.0
    for i in 5:
        shift+=clampf(.415-road,.15,2.1)
        if shift>4.65: return -1.
        road=ground.kerb_distance(feet-at.basis.x*shift)
        if road>.27: break
    if road<.26 or road>1.17: return -1.
    var p:=at.origin-at.basis.x*shift
    if ground.kerb_distance(p)>-1.08: return -1.
    if ground.kerb_distance(feet-at.basis.x*(shift+.54))<.32: return -1.
    var direction:=at.basis.z
    if line.heading(along+3.1).dot(direction)<.978 or line.heading(along-3.1).dot(direction)<.978:
        return -1.
    # Check the curve actually driven, including the first few metres back
    # into the lane after the passenger has left.
    for i in range(-4 if ramp>.0 else 0,6):
        var u:=i*.2
        var slide:=1.-absf(u)
        var lateral:=shift*slide*slide*slide*(10.+slide*(-15.+6.*slide))
        var mark:=_point(line,along+u*(ramp if i<0 else Car.RETURN_SPAN))
        var centre:=mark.origin-mark.basis.x*lateral
        if ground.kerb_distance(centre)>-1.01:
            return -1.
    if not _foot(Transform3D(at.basis,p)).is_finite():
        return -1.
    # A car standing at the destination can be queued in the original lane.
    # Leave occupied bays alone, whether the other vehicle moves or parks.
    for other in game.verkehr.nearby(p,8.):
        if other!=car and absf((other.position-p).dot(at.basis.x))<2.17:
            return -1.
    return shift

func _at_kerb() -> bool:
    var feet:=_foot(car.pose)
    return feet.is_finite() and game.city.sectors.boden.kerb_distance(feet)>.15

func _stop_request() -> void:
    if car.speed<.17 and _at_kerb():
        car.goal=car.travel
        return
    var s:=3.2+car.speed*.28+car.speed*car.speed*.164
    var fallback:=INF
    # Allow a second request or a cancellation during the merge without
    # snapping the vehicle back to the original lane.
    if car.pull>.0:
        var remaining:=wrapf(car.bay-car.s,-car.route.length*.5,car.route.length*.5)
        if remaining>s-4.:
            car.goal=car.travel+remaining
            return
        # The previous bay is too close to brake. Finish merging before
        # selecting another one. Dropping pull here would move the entire
        # car sideways by the remaining offset in a single physics tick.
        _after_merge=true
        car.goal=length
        return
    # A traffic island or a junction can occupy the whole first block.
    # Look as far as the next bay before falling back to an unobstructed
    # right-hand exit. Never hold a passenger indefinitely for a kerb.
    for i in 92:
        var distance:=s+i*1.12
        if car.travel+distance>=length: break
        var along:=car.s+distance
        var at:=_point(car.route,along)
        if not is_finite(fallback) and _foot(at).is_finite():
            fallback=car.travel+distance
        var ramp:=minf(distance,32.)
        var shift:=_bay(car.route,along,at,ramp)
        if shift<.0 or shift*5.8*car.speed*car.speed>3.7*ramp*ramp:
            continue
        if shift>.0:
            if ramp<12.+shift*2.35: continue
            car.pull_over(distance,shift,ramp)
        elif not _foot(at).is_finite():
            continue
        car.goal=car.travel+distance
        return
    car.goal=fallback if is_finite(fallback) else minf(length,car.travel+s+26.)

func _exit() -> void:
    outside=_foot(car.pose)
    if not outside.is_finite():
        # A vehicle or a pedestrian may have moved into the doorway
        # while braking. Roll on to the next usable length of pavement.
        _tries+=1
        car.goal=car.travel+minf(8.,3.2+_tries*.4)
        return
    car.hold=true
    phase=EXIT
    time=.0
    driver.goodbye(requested,_lost)
    lens.door()

func _pose(dt: float,move:=Vector2.ZERO) -> void:
    var t:=1.
    if phase==BOARD: t=minf(1.,time/DOOR_TIME)
    elif phase==EXIT: t=1.-minf(1.,time/DOOR_TIME)
    cast.pose(dt,t)
    lens.frame(dt,move,t)

func step(dt: float,move:=Vector2.ZERO) -> void:
    if phase==ORDER:
        _send()
        return
    if not active:
        # A nearby red light can keep Nuri in view for half a minute.
        # Hand back to the fleet's ordinary driver only at distance.
        if _departing:
            if car.distance>34. or not car.route: _hide_driver()
            else: cast.pilot(dt)
        return
    time+=dt
    game.player.state_time+=dt
    if phase==BOARD and time>=DOOR_TIME:
        phase=RIDE
        time=.0
        car.hold=false
        if requested: _stop_request()
        lens.seat()
        driver.seated()
    elif phase==RIDE:
        glass=move_toward(glass,1. if lowered else .0,dt*1.41)
        driver.tick(dt)
        if _after_merge and car.pull<=.0:
            _after_merge=false
            if requested: _stop_request()
        if car.stalled>1. and car.speed<.12:
            var early: bool=(requested or (car.stalled>9. and car.goal-car.travel<16.)) and _at_kerb()
            if early or (car.stalled>39. and _foot(car.pose).is_finite()):
                _lost=not early
                car.goal=car.travel
        if car.stopped: _exit()
    elif phase==EXIT and time>=DOOR_TIME:
        _pose(dt)
        _finish()
        return
    _pose(dt,move)

func _release() -> void:
    cast.stand()
    lens.release()
    driver.end()
    game.player.collider.disabled=false
    game.player.velocity=Vector3.ZERO
    game.player.state="foot"
    game.player.state_time=.0
    game.player.pace=.0
    car.hold=false
    car.goal=INF
    phase=FREE

func _finish() -> void:
    _release()
    # Point straight at the real door trigger. The map pin is far enough
    # to the side that walking along it can miss the double doors.
    var target: Vector3=game.nav.point(12) if origin==CLUB else game.club.DOOR
    var direction:=target-outside
    var yaw:=car.yaw-1.42 if requested or _lost else atan2(direction.x,direction.z)
    game.player.warp(outside,yaw)
    game.camera.reset()
    _departing=true
    if _lost:
        game.hud.notice("Nuri · Kein Durchkommen. Die Fahrt geht auf mich.",3.1)
    elif requested and car.travel<1.:
        game.hud.notice("Nuri · Wir sind ja noch am Stand. Passt schon.",2.6)
    else:
        game.earn(-FARE,"Nuri · Guude!" if requested else destination()+" · Guude!")
    requested=false

func _hide_driver() -> void:
    _departing=false
    if car and car.person: car.person.show()
    cast.hide()

func reset() -> void:
    if phase==ORDER: phase=FREE
    elif active: _release()
    if _departing or cast.visible: _hide_driver()
    requested=false

func draw(canvas) -> void:
    if active and phase!=ORDER: panel.draw(self,canvas)
