extends Node3D
## Directed Frankfurt traffic. Call setup once after Leben.setup and tick(dt)
## after each Leben.tick, including tick(0) after fast travel. All clocks pause
## with the game. NPCs circulate independently of camera position.
##
## Control hand-off: nearby(point) returns vehicle handles in distance order.
## var car = verkehr.take_over(handle.id) detaches an unoccupied parked vehicle.
## car.drive(ground_transform, speed_m_s, steering_rad, dt, brake, indicator)
## before tick updates its pose and wheel rotation, including in reverse.
## car.driver_seat(), door_hinge(right), entry_point(right), wheelbase,
## wheel_angle(right), set_door(right, angle_rad) use the fitted car dimensions.
## car.registration is the text printed on both plates. Park the stopped car
## using park(car.id) after placing the player beside the car (entry_point).
## The caller owns driving physics while the autonomous collider is disabled.
const Packed=preload("res://packed.gd")
const Route=preload("res://verkehr/route.gd")
const Wagen=preload("res://verkehr/wagen.gd")
const Fleet=preload("res://verkehr/flotte.gd")
const TYPES=["hatch","sedan","wagon","suv","hatch","sedan","wagon","van","suv","hatch","sedan","coupe","roadster","wagon"]
const COLOURS=["17191d","353b42","f4f4ef","a9b0ba","182640","cfdbde","3c4650","173967","99232a","21242a","265045","00718b","bcb8ae","52222c","e3e1da","728399","24272d","8c999d","374455","e0d7c2"]
const SPORT=["b30915","f6ac13","19376b","f2f0e9","24282c","0b6767"]
const LINES="res://content/strasse/ampeln.json"
const CELL=32.
const NEIGHBORS=[-4097,-4096,-4095,-1,0,1,4095,4096,4097]
var cars: Array[Wagen]=[]
var routes: Array[Route]=[]
var fleet:=Fleet.new()
var clock:=.0
var patrol: Wagen
var _driver: Wagen
var _personal: Wagen
var _district
var _player: Node3D
var _camera: Camera3D
var _crowd
var _rng:=RandomNumberGenerator.new()
var _priority: Dictionary={}
var _grid: Dictionary={}
var _visible: Array[Wagen]=[]
var _active: Array[Wagen]=[]
var _refresh:=.0
var _last:=Vector3.INF
var _step:=0
var _moving: Array[Wagen]=[]
var _displaced: Array[Wagen]=[]
var _tier: int=-1
var _radius:=220.

func setup(district,player: Node3D,camera: Camera3D,leben) -> void:
    _district=district
    _player=player
    _camera=camera
    _crowd=leben
    _rng.seed=69887
    fleet.setup(self)
    if district and "street_glass" in district:
        for mat in fleet.materials:
            if mat.shader==Fleet.PAINT or mat.shader==Fleet.GLASS:
                district.street_glass.bind_surface(mat)
    var net:=Packed.new("res://content/verkehr/netz.cars")
    var lines: Array=[]
    if FileAccess.file_exists(LINES):
        lines=JSON.parse_string(FileAccess.get_file_as_string(LINES))
    for desc in net.header.loops:
        var route:=Route.new(net,desc)
        route.install_signals(lines)
        routes.append(route)
    _join_gates()
    assert(net.done())
    for slot in net.header.parked:
        var w:=_make(false)
        w.place(Vector3(slot.x,0.,slot.z),slot.yaw)
        w.original_parking=w.pose
        # The metallic blue saloon at the Biebergasse starting point.
        if w.position.distance_squared_to(Vector3(182.88,0.,-623.35))<1.:
            w.paint=Color("2362a4")
        cars.append(w)
    for route in routes:
        var step:=route.length/route.count
        for i in route.count:
            var w:=_make(true)
            w.route=route
            var free:=false
            for j in 9:
                w.on_road(step*(i+_rng.randf_range(.1,.90)),.0)
                if w.position.distance_squared_to(player.global_position)<19.:
                    continue
                free=true
                for other in _active:
                    if w.position.distance_squared_to(other.position)<90.:
                        free=false
                        break
                if free:
                    break
            # Leave a gap for the first pull-out onto the Biebergasse.
            # Two overlapping routes used to seed slow cars immediately in
            # front of the starter. Both loops continue here after spawn.
            if free and w.position.x>39. and w.position.x<189. and absf(w.position.z-.10*w.position.x+638.4)<3.6:
                continue
            if free:
                w.speed=minf(w.limit,w.route.red_distance(w.s,0.,10.,w.half_length)*.4)
                w.speed=maxf(.0,w.speed)
                cars.append(w)
                _active.append(w)
    tick(.0)

# A junction can contain several overlapping conflict zones. Reserving
# each separately lets two cars take them in opposite order and wait forever
# midway across the Untermainbrücke. Give the entire cluster a single owner.
func _join_gates() -> void:
    var owner: Dictionary={}
    for route in routes:
        for a in route.gates:
            for b in route.gates:
                if a.x==b.x or fposmod(b.y-a.y,route.length)>a.z:
                    continue
                var first: float=owner.get(a.x,a.x)
                var second: float=owner.get(b.x,b.x)
                if first==second:
                    continue
                for id in owner:
                    if owner[id]==second:
                        owner[id]=first
                owner[b.x]=first
    for route in routes:
        for i in route.gates.size():
            route.gates[i].x=owner.get(route.gates[i].x,route.gates[i].x)

func _make(moving: bool,model: String="") -> Wagen:
    var key: String=model if model!="" else TYPES[_rng.randi()%TYPES.size()]
    if moving and _rng.randf()<.088:
        key="taxi"
    var w:=Wagen.new(cars.size(),key,fleet.models[key].meta)
    var palette:=SPORT if key=="coupe" or key=="roadster" else COLOURS
    w.paint=Color("f1debb" if key=="taxi" else palette[_rng.randi()%palette.size()])
    if key=="van" and _rng.randf()>.3:
        w.paint=Color("eceee8")
    w.plate=(17*w.id+31)%fleet.registrations.size()
    w.registration=fleet.registrations[w.plate]
    w.driver=_rng.randi()%6
    w.driver_position=w.seat
    if key!="roadster":
        w.driver_position.y=minf(w.seat.y,w.height-.108-fleet.heights[w.driver])
    w.temperament=_rng.randf_range(.89,1.04)
    return w

func nearby(at: Vector3,radius:=4.) -> Array[Wagen]:
    var local: Array[Wagen]=[]
    for w in cars:
        if w.position.distance_squared_to(at)<=radius*radius:
            local.append(w)
    local.sort_custom(func(a: Wagen,b: Wagen)->bool:
        return a.position.distance_squared_to(at)<b.position.distance_squared_to(at))
    return local

# Only commit a new slot once the caller has verified the landing and the
# chassis. Reuse that slot on all later calls, even after fast travel.
func delivery_preview() -> Wagen:
    var trial:=_make(false,"coupe")
    trial.paint=Color("df561c")
    return trial

func deliver(trial: Wagen) -> Wagen:
    if _driver or trial.type!="coupe" or not trial.pose.is_finite():
        return null
    if not _personal:
        _personal=trial
        cars.append(_personal)
    else:
        _personal.place(trial.position,trial.yaw)
    return take_over(_personal.id)

func take_over(id: int,stopped_traffic:=false) -> Wagen:
    if id<0 or id>=cars.size() or _driver or absf(cars[id].speed)>.28:
        return null
    var w:=cars[id]
    if w.route:
        if not stopped_traffic:
            return null
        # The car remains in the spatial index as a manual obstacle, but is
        # no longer advanced by the traffic loop or reserving a junction.
        _active.erase(w)
        w.route=null
        for key in _priority.keys():
            if _priority[key]==w:
                _priority.erase(key)
        w.acceleration=.0
        w.motion_time=.0
        w.queue=false
    if not _displaced.has(w):
        _displaced.append(w)
    w.controlled=true
    w.relocated=true
    w.speed=.0
    w.braking=false
    w.turn=.0
    w.steer=.0
    _driver=w
    fleet.occupants(w)
    fleet.collision(w,false)
    _refresh=.0
    return w

func park(id: int) -> bool:
    if not _driver or _driver.id!=id or absf(_driver.speed)>.28:
        return false
    _driver.drive(_driver.pose,.0,.0,.0)
    _driver.controlled=false
    _driver.relocated=not _driver.pose.is_equal_approx(_driver.original_parking)
    if not _driver.relocated:
        _displaced.erase(_driver)
    _driver.doors=Vector2.ZERO
    _driver=null
    _refresh=.0
    return true

func _cell(p: Vector3) -> int:
    return floori(p.x/CELL)+4096*floori(p.z/CELL)

func _index() -> void:
    _grid.clear()
    # Fixed parking bays never occupy the lanes. Include any car taken
    # over or parked elsewhere, even if it is now outside the render radius.
    for group in [_active,_displaced]:
        for w: Wagen in group:
            var k:=_cell(w.position)
            _grid.get_or_add(k,[]).append(w)

# Comfortable stopping envelope. Allow for the finite response time of
# the drivetrain and brake actuator before reaching steady deceleration.
func _stop_speed(distance: float) -> float:
    return sqrt(7.6*maxf(.0,distance)+3.61)-1.9

func _pedestrian(w: Wagen,at: Vector3,velocity: Vector3,margin: float) -> void:
    var rel:=at-w.position
    if absf(rel.y)>1.65 or rel.length_squared()>784.:
        return
    var along:=w.forward.dot(rel)
    if along<-.12:
        return
    var lateral:=w.left.dot(rel)
    var gap:=along-w.half_length
    var reach:=w.half_width+margin
    var eta:=clampf(gap/maxf(w.speed,2.65),.0,1.75)
    var drift:=w.left.dot(velocity)
    var ahead:=rel+velocity*eta
    var predicted:=lateral+drift*eta
    # Compare against the actual road ahead, including a bend.
    if along>4. and absf(w.steer)>.034:
        var look:=clampf(w.forward.dot(ahead),.0,23.)
        var p:=w.route.point(w.s+look)-w.position
        predicted=w.left.dot(ahead-p)
    if absf(lateral)>reach and absf(predicted)>reach+.24 and lateral*predicted>0.:
        return
    if absf(lateral)>reach and absf(drift)>.1:
        gap+=minf(.0,w.forward.dot(velocity)*eta)
    var room:=maxf(.0,gap-.75)
    w.desired=minf(w.desired,_stop_speed(room-.57))
    w.clearance=minf(w.clearance,room)

# Two groups walking abreast can trap each other in a narrow crossing.
# A walker still looking both ways can wait for an approaching car. The
# people already on the crossing keep priority and their original route.
func _crossing(w: Wagen,here: Vector2,red: float) -> void:
    var change:=false
    if red<INF:
        if red>3.: return
        for pole in w.route.signals:
            var gap:=fposmod(pole.x-w.s,w.route.length)-w.half_length
            if absf(gap-red)<.01:
                change=fposmod(clock+pole.y,44.)>38.
                break
        if not change: return
    var jam:=w.stalled>1.25 and w.clearance<.65
    if not (change or jam or w.speed>1.): return
    var forward:=Vector2(w.forward.x,w.forward.z)
    var ways=_crowd.ways
    for p in _crowd.people:
        if not (p.follows or p.crossing>.0) or p.busy or p.down or p.flee_time>.0:
            continue
        var offset: Vector2=p.pos-here
        var along:=forward.dot(offset)
        var lateral:=absf(forward.cross(offset))
        if along<.0 or along>14. or lateral>7.: continue
        if p.follows:
            if (change or jam) and ((ways.cell(p.pos)&192)==ways.ROAD or (p.partner and (ways.cell(p.partner.pos)&192)==ways.ROAD)):
                p.falling_back=minf(1.,p.falling_back+.28)
            continue
        if lateral<w.half_width+.94 or (ways.cell(p.pos)&192)==ways.ROAD: continue
        if p.cursor>=p.route.size() or (ways.cell(p.route[p.cursor])&192)!=ways.ROAD: continue
        var step: Vector2=p.route[p.cursor]-here
        var d:=forward.dot(step)
        if absf(forward.cross(step))>4. or d<.0 or d>15.: continue
        # If the stream is directly across the bonnet, leave a full
        # crossing time for the last group to reach the opposite kerb.
        # Even here a stranded car cannot hold new walkers indefinitely.
        var clearing:=10. if d<w.half_length+.45 else 4.
        if change or (jam and w.stalled<clearing) or (w.speed>.6 and d<w.half_length+1.6*w.speed):
            p.crossing=maxf(p.crossing,1.1)

# Queue each conflict separately. Reservations are global even outside
# the render radius. Occupancy outranks an approach, then time of arrival.
func _junctions() -> void:
    var times: Dictionary={}
    var prior:=_priority
    _priority={}
    for w in _active:
        if not w.route.near_gate(w.s):
            continue
        for gate in w.route.gates:
            var delta:=fposmod(gate.y-w.s+gate.z,w.route.length)-gate.z
            if delta>Route.GATE_LOOKAHEAD:
                continue
            if delta>0. and w.route.red_distance(w.s,clock,w.speed,w.half_length)<delta:
                continue
            if delta>0. and w.queue:
                continue
            var eta:=delta/maxf(2.,w.speed) if delta>0. else -80.
            if delta>0.:
                eta-=minf(4.,w.stalled*.36)
            if prior.get(gate.x)==w:
                eta-=12.
            if eta<times.get(gate.x,INF):
                times[gate.x]=eta
                _priority[gate.x]=w

func _vehicle(w: Wagen,q: Wagen) -> void:
    if not q.route and not q.relocated:
        return
    var d:=q.position-w.position
    if absf(d.y)>1.45 or d.length_squared()>930.:
        return
    var forward:=d.dot(w.forward)
    if forward<=.0:
        return
    var align:=w.forward.dot(q.forward)
    var gap: float
    if w.route==q.route:
        gap=fposmod(q.s-w.s,w.route.length)-w.half_length-q.half_length
    elif q.route and ((w.route.shared_with==q.route and w.route.shares_lane(w.s,q.s)) or \
            (q.route.shared_with==w.route and q.route.shares_lane(q.s,w.s))):
        # A lead car can already be pointing across the lane in a tight
        # bend. The chord is a conservative gap even on a wider turn.
        gap=d.length()-w.half_length-q.half_length
    else:
        if q.route and align<.54:
            return
        var cross_angle:=absf(w.left.dot(q.forward))
        var lateral:=absf(align)*q.half_width+cross_angle*q.half_length
        var across:=d.dot(w.left)
        if absf(across)>w.half_width+lateral+.21:
            return
        if q.route and absf(across)>1.6:
            # The lead car may be in a separate lane after a bend.
            var ahead:=w.route.point(w.s+forward)
            if ahead.distance_squared_to(q.position)>5.29:
                return
        gap=forward-w.half_length-absf(align)*q.half_length-cross_angle*q.half_width
    var following:=maxf(.0,q.speed*align)
    var room:=maxf(.0,gap-.52)
    w.clearance=minf(w.clearance,room)
    var preferred:=maxf(.0,room-1.09)
    if preferred<.38:
        w.queue=true
    w.desired=minf(w.desired,minf(sqrt(following*following+6.6*preferred),preferred*.92))

func _plan(w: Wagen,player: Vector3,distance_sq: float) -> void:
    w.queue=false
    w.desired=w.limit
    w.clearance=INF
    if w.route.near_gate(w.s):
        for gate in w.route.gates:
            var gap:=fposmod(gate.y-w.s,w.route.length)
            if gap<26. and _priority.get(gate.x)!=w:
                w.clearance=minf(w.clearance,maxf(.0,gap-.2))
                w.desired=minf(w.desired,_stop_speed(gap-.43))
    var red:=w.route.red_distance(w.s,clock,w.speed,w.half_length)
    if red<INF:
        w.clearance=minf(w.clearance,maxf(.0,red-.20))
        w.desired=minf(w.desired,_stop_speed(red-.69))
    var key:=_cell(w.position)
    for delta: int in NEIGHBORS:
        var row: Variant=_grid.get(key+delta)
        if row:
            for other: Wagen in row:
                if other!=w:
                    _vehicle(w,other)
    if patrol:
        _vehicle(w,patrol)
    if distance_sq<11025.:
        var velocity: Vector3=_player.velocity if _player is CharacterBody3D else Vector3.ZERO
        if not _driver:
            _pedestrian(w,player,velocity,.64)
        if _crowd:
            var here:=Vector2(w.position.x,w.position.z)
            for p in _crowd.people:
                if here.distance_squared_to(p.pos)<=784.:
                    _pedestrian(w,p.global_position,p.velocity,.49)
            if distance_sq<676. and _step%4==0 and not w.queue:
                _crossing(w,here,red)

func _lod(camera: Vector3,player: Vector3) -> void:
    _visible.clear()
    for w in cars:
        w.distance=w.position.distance_to(camera)
        var d:=w.distance
        var level:=-1
        if d<_radius+4.:
            var near:=13.+3.*_tier
            var mid:=38.+8.*_tier
            level=0 if d<near+(2. if w.level==0 else .0) else (1 if d<mid+(4. if w.level==1 else .0) else 2)
            _visible.append(w)
        if level!=w.level:
            fleet.set_level(w,level)
        var solid:=not w.controlled and w.position.distance_squared_to(player)<484.
        if solid!=is_instance_valid(w.collider):
            fleet.collision(w,solid)
    _last=camera
    _refresh=.16

func tick(dt: float) -> void:
    var camera:=_camera.global_position
    var player:=_player.global_position
    var quality:=2
    if _district and _district.weather:
        var weather=_district.weather
        quality=weather.quality
        var film: float=.0
        if _district.sectors.has("boden"):
            film=_district.sectors.boden.retained_water()*.49
        fleet.sky(weather.rain,weather.daylight,film)
        fleet.low_beam=maxf(fleet.low_beam,smoothstep(.35,.91,weather.twilight))
    if quality!=_tier:
        _tier=quality
        _radius=158.+float(_tier)*57.
        _refresh=.0
    var remaining:=dt
    while remaining>.000001:
        var t:=minf(remaining,1./30.)
        clock+=t
        # Distant traffic stays live at 30 Hz. Near the player, keep the
        # integrator at full rate. Stagger distant updates by vehicle ID
        # so they never all land on a single frame. A pending fraction is
        # consumed on the next step, including after a sudden fast travel.
        var stride:=2 if t<=1./60. else 1
        if _step%(3*stride)==0:
            _index()
            _junctions()
        _moving.clear()
        for w in _active:
            var tick_id:=_step+w.id
            var d:=w.position.distance_squared_to(player)
            w.motion_time+=t
            if d>96.*96. and tick_id%stride!=0 and _step>0 and w.motion_time<1./30.:
                continue
            if _step==0 or tick_id%(4*stride)==0 or d<676.:
                _plan(w,player,d)
            _moving.append(w)
        for w in _moving:
            w.apply_motion(w.motion_time)
            w.motion_time=.0
        remaining-=t
        _step+=1
    _refresh-=dt
    var rescan:=dt==0. or _refresh<=0. or camera.distance_squared_to(_last)>64.
    if rescan:
        _lod(camera,player)
    for w in _visible:
        # A parked car changes transform, lights or LOD only on a visibility
        # rescan or a handover. Skip identical render-server writes at 60 Hz.
        if w.controlled or rescan or (w.route and w.motion_time==.0):
            fleet.show(w,clock,1.-smoothstep(_radius-45.,_radius,w.distance))
    fleet.headlights(_visible,_tier)
