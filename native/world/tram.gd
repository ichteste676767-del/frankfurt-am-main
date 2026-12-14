extends Node3D
## Line 16, Hauptbahnhof towards Ginnheim. One unit, three sprung sections,
## four independently steered bogies. All timers run on District.tick().
## Optional after actor setup: bind_mobility(leben,verkehr). The tram reads
## positions only. blocks() and avoid() are for the owner's pedestrian solver.
const Pack = preload("res://packed.gd")
const Props = preload("res://world/props.gd")
const DETAIL := preload("res://fx/mirror.gd").FINE_DETAIL
const ROOT := "res://content/tram/"
const LAYOUT := {"uv":true, "rgba":true, "custom":["finish"]}
const RAIL := .0168
const HALF := 15.02
const HINGE := 5.005
const END_CENTRE := 5.195
const OUTER_PIVOT := 10.92
const BOGIES := [OUTER_PIVOT,2.68,-2.68,-OUTER_PIVOT]
const MAX_SPEED := 6.85
const DWELL := 13.65
const APPROACH := 19.4
const ACTIVE_RANGE := 274.
const DOOR_Z := [ -2.094, 0., -2.094, 2.477 ]
const DOOR_CAR := [ 0, 1, 2, 0 ]
const MAIN_STATION := "Hauptbahnhof"
const NEXT_STATION := "Platz der Republik"
enum Phase { INBOUND, PLATFORM, OUTBOUND, INTERVAL }

var statistics: Dictionary
var phase := Phase.INBOUND
var speed := .0
var doors := .0
var s := .0
var halt := .0
var _acceleration := .0
var _brake := .0
var _roll := .0
var _pitch := .0
var _clock := .0
var _timer := .0
var _warning := .0
var _wipe := .0
var _fresh := true
var _fade := 1.
var _near := false
var _samples: PackedVector3Array
var _spacing: float
var _length: float
var _station: Vector3
var _car: Array[Node3D] = []
var _bogie: Array[Node3D] = []
var _joint: Array[Node3D] = []
var _solid: Array[AnimatableBody3D] = []
var _feet: Array[MeshInstance3D] = []
var _paint := ShaderMaterial.new()
var _glass := ShaderMaterial.new()
var _contact := ShaderMaterial.new()
var _beam := SpotLight3D.new()
var _ground: Node
var _weather: Node
var _last_weather := Vector4.INF
var _last_travel := Vector4.INF
var _departed := false
var _crowd: Node
var _traffic: Node
var _nose := Vector2.ZERO
var _forward := Vector2.ZERO
var _position := Vector2.ZERO
var _survey_time := .0
var _clearance := INF
var _wait := .0
var _service := Vector4.ZERO
var _sound := preload("res://world/tram_klang.gd").new()
var _passengers := preload("res://world/tram_fahrgaeste.gd").new()
var _forecourt: PackedVector3Array
var _forecourt_length: float
var _forecourt_halt: float
var _through := false
var _terminus := INF
var _continued := false
var _terminal := Vector3.INF
var _extended: PackedVector3Array
var _out_end := INF
var _return_path: PackedVector3Array
var _return_start := INF
var _return_end := INF
var returning := false
var _stations: Node3D
var _north_labels: Texture2D
var _south_labels: Texture2D
var _interlock := false
var _onboard := false
var _landing := Vector2.INF
var _exit_axis := Vector2.ZERO
var _swing := .0
var _swing_rate := .0

# These are the centres of the existing yellow strap handles in door space.
# The two end cars have mirrored strap layouts, see tram-kasten.mjs.
func grip_position(which: int) -> Vector3:
    var u: float = [.236,.71,.664,.0][which]
    return Vector3(.609,2.219-.26*cos(_swing),u+.26*sin(_swing))

func setup() -> void:
    if not statistics.is_empty():
        return
    var city := get_parent()
    if city and "weather" in city:
        _weather = city.weather
    if city and "sectors" in city:
        _ground = city.sectors.get("boden")
    var data := Pack.new(ROOT+"s254.pack")
    statistics = data.header.stats
    var track: Dictionary = data.header.track
    _length = track.length
    _spacing = track.spacing
    halt = track.halt
    _samples = data.next()
    _forecourt = _samples
    _forecourt_length = _length
    _forecourt_halt = halt
    _station = point_at(halt)
    _paint.shader = preload("res://world/tram.gdshader")
    _paint.set_shader_parameter("departed",_departed)
    _north_labels = Pack.texture(ROOT+"schrift.png")
    _paint.set_shader_parameter("signs",_north_labels)
    _paint.set_shader_parameter("riders",Pack.texture(ROOT+"fahrgaeste.png"))
    _paint.set_shader_parameter("grime",Pack.texture("res://content/vorplatz/patina.png"))
    _glass.shader = preload("res://world/tram_glas.gdshader")
    if city and "street_glass" in city and city.street_glass:
        city.street_glass.bind_surface(_glass)
    _contact.shader = preload("res://world/tram_kontakt.gdshader")
    _contact.render_priority = -3
    for part in ["A","M","B"]:
        var node := _group(part)
        var middle: bool = part=="M"
        _car.append(node)
        _shadow(middle,part=="B")
        _collider(middle)
    for i in 2:
        _joint.append(_group("Faltenbalg%d"%i))
    for i in 4:
        _bogie.append(_group("Drehgestell%d"%i))
    var groups := {"A":[_car[0]],"M":[_car[1]],"B":[_car[2]],"joint":_joint,"bogie":_bogie}
    for row in data.header.surfaces:
        var mesh := Props.mesh(data,LAYOUT)
        mesh.surface_set_material(0,_glass if row.key=="pane" else _paint)
        for group: Node3D in groups[row.part]:
            var piece := MeshInstance3D.new()
            piece.name = row.key
            piece.mesh = mesh
            if row.part=="B" and row.key in ["detail","pane"]:
                piece.set_instance_shader_parameter("swing_axis",-1.)
            piece.visibility_range_end = row.range
            piece.visibility_range_end_margin = 4.
            piece.extra_cull_margin = .94 if row.part!="bogie" else .13
            if row.key!="body":
                piece.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
                if row.key!="pane":
                    piece.layers = DETAIL
            group.add_child(piece)
    assert(data.done())
    _load_extension()
    _load_cabin()
    _beam.light_bake_mode = Light3D.BAKE_DISABLED
    _beam.light_color = Color("fff4df")
    _beam.spot_range = 15.
    _beam.spot_angle = 33.
    _beam.spot_attenuation = 1.35
    _beam.light_specular = .62
    _beam.light_volumetric_fog_energy = .31
    _beam.visible = false
    _car[0].add_child(_beam)
    _beam.transform = Transform3D(Basis.looking_at(Vector3(0.,-.17,1.),Vector3.UP),Vector3(0.,.935,4.873))
    _arrive(halt-APPROACH)
    _place(.0)
    visible = false

func _load_cabin() -> void:
    if not FileAccess.file_exists(ROOT+"innen.pack"):
        return
    var data := Pack.new(ROOT+"innen.pack")
    _paint.set_shader_parameter("cabin_print",Pack.texture(ROOT+"innen.png"))
    for i in _car.size():
        var trim := MeshInstance3D.new()
        trim.name = "Einstieg"
        trim.mesh = Props.mesh(data,LAYOUT)
        trim.mesh.surface_set_material(0,_paint)
        trim.visibility_range_end = 17.
        trim.visibility_range_end_margin = 2.
        trim.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
        trim.layers = DETAIL
        _car[i].add_child(trim)
        if i==2:
            trim.set_instance_shader_parameter("swing_axis",-1.)
    _sound.passenger_clips(data)
    assert(data.done())

func _load_extension() -> void:
    if not FileAccess.file_exists(ROOT+"dienst.pack"):
        return
    var data := Pack.new(ROOT+"dienst.pack")
    _extended = data.next()
    _return_path = data.next()
    _out_end = data.header.halt
    _return_start = data.header.back_start
    _return_end = data.header.back_end
    _terminal = _extended[roundi(_out_end/_spacing)]
    _south_labels = Pack.texture(ROOT+"rueckfahrt.png")
    assert(is_equal_approx(data.header.spacing,_spacing))
    _stations = Node3D.new()
    _stations.name = "Platz der Republik"
    # The platforms and overhead lines stay visible between services.
    get_parent().add_child(_stations)
    var paint := ShaderMaterial.new()
    paint.shader = preload("res://world/tram_bahnsteig.gdshader")
    paint.set_shader_parameter("signs",Pack.texture(ROOT+"republik.png"))
    paint.set_shader_parameter("grain",Pack.texture("res://content/vorplatz/patina.png"))
    for row in data.header.shapes:
        var item := MeshInstance3D.new()
        item.name = row[0]
        item.mesh = Props.mesh(data,LAYOUT)
        item.mesh.surface_set_material(0,paint)
        item.visibility_range_end = row[2]
        item.visibility_range_end_margin = 8.
        item.position = Vector3(data.header.origin[0],.0,data.header.origin[2])
        if row[0]!="dach":
            item.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
            item.layers = DETAIL
        _stations.add_child(item)
    var shell := StaticBody3D.new()
    _stations.add_child(shell)
    for f in data.header.fixtures:
        Props.box(shell,Vector3(f[0],f[1],f[2]),Vector3(f[3],f[4],f[5]),f[6])
    assert(data.done())

func _exit_tree() -> void:
    if is_instance_valid(_stations):
        _stations.queue_free()

# Door space: +X points out to the platform. This keeps entrance, threshold
# and passenger on the same sprung carriage even in the reversing end car.
func door_frame(which: int) -> Transform3D:
    var section := DOOR_CAR[which] as int
    var t := _car[section].global_transform
    var d := 1. if section==2 else -1.
    return Transform3D(Basis(t.basis.x*d,t.basis.y,t.basis.z*d),
        t*Vector3(0.,0.,DOOR_Z[which]))

func terminal() -> bool:
    return _through and s>_terminus-.05

func station_name(second: bool) -> String:
    return NEXT_STATION if second!=returning else MAIN_STATION

func may_board() -> bool:
    return not _extended.is_empty() and visible and phase==Phase.PLATFORM and doors>.89 and _timer<10.98 and not terminal()

func call_service(cam: Vector3,player: Vector3,sky: Node) -> void:
    if may_board() or _onboard:
        return
    _fresh = true
    tick(.0,cam,player,sky.rain,sky.daylight)
    reset_physics_interpolation()

func hold_doors(locked: bool) -> void:
    _interlock = locked
    if not locked:
        _landing = Vector2.INF

func reserve_exit(frame: Transform3D,at: Vector3) -> void:
    _landing = _xz(frame*at)
    _exit_axis = _xz(frame.basis.x).normalized()

func stop_request(on: bool) -> void:
    _paint.set_shader_parameter("requested",on)
    if on:
        _sound.chime("wunsch")

func take_passenger(on: bool,door: int=1) -> void:
    _onboard = on
    _passengers.board(_car,DOOR_CAR[door] if on else -1)
    _sound.on_board(on)
    if not on:
        stop_request(false)
    if on and not returning and not _extended.is_empty():
        _through = true
        _samples = _extended
        _length = (_extended.size()-1)*_spacing
    elif not on and not returning and s<=halt:
        _through = false
        _samples = _forecourt
        _length = _forecourt_length

# Reset only for the explicit map ride. Check the whole unit, including
# parked cars and walkers on the track, before showing it on the next frame.
func begin_arrival(cam: Vector3,player: Vector3,rain: float,daylight: float) -> bool:
    _fresh = false
    _interlock = false
    for advance: float in [65.,76.,53.,92.,42.,30.,19.4]:
        _arrive(_forecourt_halt-advance)
        _place(.0)
        if not _occupied(player):
            tick(.0,cam,player,rain,daylight)
            reset_physics_interpolation()
            return true
    _fresh = true
    _enable_collision(false)
    visible = false
    return false

func _group(title: String) -> Node3D:
    var node := Node3D.new()
    node.name = title
    add_child(node)
    return node

func _shadow(middle: bool,rear: bool) -> void:
    var mesh := PlaneMesh.new()
    mesh.size = Vector2(5.38,11.86)
    mesh.material = _contact
    var foot := MeshInstance3D.new()
    foot.name = "Kontaktschatten"
    foot.mesh = mesh
    foot.layers = DETAIL
    foot.visibility_range_end = 85.
    foot.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    foot.set_instance_shader_parameter("footprint",Vector4(4.95 if middle else 4.86,
        .0 if middle else -.194,-1. if rear else 1.,.0 if middle else -2.094))
    add_child(foot)
    _feet.append(foot)

func _collider(middle: bool) -> void:
    var solid := AnimatableBody3D.new()
    solid.sync_to_physics = false
    solid.collision_layer = 0
    solid.collision_mask = 0
    Props.box(solid,Vector3(0.,1.72,.0 if middle else -.21),
        Vector3(2.36,3.21,10.02 if middle else 9.92))
    add_child(solid)
    _solid.append(solid)

func _enable_collision(on: bool) -> void:
    if _near == on:
        return
    _near = on
    for solid in _solid:
        solid.collision_layer = 1 if on else 0

func bind_mobility(crowd: Node,traffic: Node = null) -> void:
    _crowd = crowd
    _traffic = traffic
    _survey_time = .0

## Optional after klang.setup(). All voices use the game's outdoor mix.
func bind_audio(mix: Node) -> void:
    _sound.setup(mix)

func _sample(distance: float) -> Vector3:
    var u := clampf(distance/_spacing,.0,_samples.size()-1.)
    var i := mini(int(u),_samples.size()-2)
    return _samples[i].lerp(_samples[i+1],u-i)

func point_at(distance: float) -> Vector3:
    var p := _sample(distance)
    p.y = RAIL
    return p

func _heading(distance: float,span: float) -> Vector3:
    return point_at(distance-span).direction_to(point_at(distance+span))

func _axis(d: Vector3) -> Basis:
    return Basis(Vector3(d.z,0.,-d.x),Vector3.UP,d)

func _xz(v: Vector3) -> Vector2:
    return Vector2(v.x,v.z)

func _place(dt: float) -> void:
    # Centre section spans the two inner bogies. End cabs rotate about
    # their own articulation and aim towards the outer bogie pivot.
    var p := point_at(s-2.68)
    var q := point_at(s+2.68)
    var mid := (p+q)*.5
    var axis := p.direction_to(q)
    var a := mid+axis*HINGE
    var b := mid-axis*HINGE
    var head := a.direction_to(point_at(s+OUTER_PIVOT))
    var tail := b.direction_to(point_at(s-OUTER_PIVOT))
    _position = _xz(mid)
    _forward = _xz(head)
    _nose = _xz(a+head*(END_CENTRE+4.82))
    var curve := axis.cross(head).y/10.
    var response := 1.-exp(-dt*5.7)
    _roll = lerpf(_roll,clampf(curve*speed*speed*.006,-.012,.012),response)
    _pitch = lerpf(_pitch,-.0026*_acceleration,response)
    _set_car(0,a+head*END_CENTRE,head,1.)
    _set_car(1,mid,axis,1.)
    _set_car(2,b+tail*END_CENTRE,tail,-1.)
    _set_joint(0,a,axis,head)
    _set_joint(1,b,-tail,axis)
    for i in 4:
        var u: float = s+BOGIES[i]
        var left := point_at(u-.9)
        var right := point_at(u+.9)
        _bogie[i].transform = Transform3D(_axis(left.direction_to(right)),(left+right)*.5)

func _set_car(i: int,p: Vector3,d: Vector3,direction: float) -> void:
    var base := _axis(d)
    var sprung := base*Basis(Vector3.BACK,direction*_roll)*Basis(Vector3.RIGHT,direction*_pitch)
    var height := .0018*sin(s*2.83+i*1.26)*minf(1.,speed*.24)
    _car[i].transform = Transform3D(sprung,p+Vector3.UP*height)
    _feet[i].transform = Transform3D(base,Vector3(p.x,.011,p.z))
    _solid[i].transform = Transform3D(base,p)

func _set_joint(i: int,p: Vector3,start: Vector3,end: Vector3) -> void:
    var d := (start+end).normalized()
    _joint[i].transform = Transform3D(_axis(d),p)
    var turn := tan(.5*start.signed_angle_to(end,Vector3.UP))/.415
    var bellows: MeshInstance3D = _joint[i].get_node("body")
    bellows.set_instance_shader_parameter("bend",turn)

func _arrive(start: float,back := false) -> void:
    _swing = .0
    _swing_rate = .0
    if back!=returning:
        _paint.set_shader_parameter("signs",_south_labels if back else _north_labels)
        _paint.set_shader_parameter("returning",back)
    returning = back
    _through = back
    _continued = false
    _samples = _return_path if back else _forecourt
    _length = (_return_path.size()-1)*_spacing if back else _forecourt_length
    halt = _return_start if back else _forecourt_halt
    _terminus = _return_end if back else _out_end
    phase = Phase.INBOUND
    s = start
    speed = 6.05
    doors = .0
    _acceleration = .0
    _timer = .0
    _brake = .0
    _warning = .0
    _wait = .0
    _survey_time = .0
    _clearance = INF
    _fade = 1.
    _roll = .0
    _pitch = .0

# A curved continuation of the cab centreline, in world XZ. The projection
# onto the straight tangent alone would miss a walker halfway round a bend.
func _approach(at: Vector2) -> Vector4:
    var along := (at-_nose).dot(_forward)
    var d := _forward
    var centre := _nose
    if along>3. or along< -6.:
        var u := s+HALF+along
        d = _xz(_heading(u,1.42))
        centre = _xz(point_at(u))
        along += (at-centre).dot(d)
    var side := Vector2(d.y,-d.x)
    return Vector4(along,(at-centre).dot(side),side.x,side.y)

## World XZ, metres and seconds. Use for pedestrian spawning and proposed
## steps. The section boxes follow the swing of the tails in both curves.
func blocks(at: Vector2,margin := .43,seconds := .0) -> bool:
    var reach := HALF+margin+1.+seconds*(speed+.52*seconds)
    if phase==Phase.INTERVAL or _fade<.12 or at.distance_squared_to(_position)>reach*reach:
        return false
    for i in _solid.size():
        var t := _solid[i].transform
        var v := at-_xz(t.origin)
        if absf(v.dot(_xz(t.basis.x)))>1.204+margin:
            continue
        if absf(v.dot(_xz(t.basis.z))+(.0 if i==1 else .185))<5.02+margin:
            return true
    if seconds<=.0:
        return false
    var q := _approach(at)
    var advance := seconds*(speed+.52*seconds)
    if phase==Phase.INBOUND:
        advance = minf(advance,halt-s)
    if phase==Phase.PLATFORM and _timer+seconds<DWELL:
        advance = .0
    return q.x>=.0 and q.x<advance+margin and absf(q.y)<1.25+margin

## Optional local steering after the pedestrian planner, before integrate().
## Keep the along-platform component. A crossing walker can simply wait.
func avoid(at: Vector2,course: Vector2) -> Vector2:
    if phase==Phase.INTERVAL or _fade<.12 or at.distance_squared_to(_position)>1681.:
        return course
    # Give a person stepping down room to plant both feet. This changes
    # desired velocity only. Walkers still check pavement and neighbours.
    if _landing.is_finite() and at.distance_squared_to(_landing)<5.76:
        var tangent := _exit_axis.orthogonal()
        var now := at-_landing
        var nearest := now+course*clampf(-now.dot(course)/maxf(.01,course.length_squared()),.0,.87)
        if nearest.length_squared()<1.04:
            var escape := nearest.normalized()
            if escape.dot(_exit_axis)<-.21 or nearest.length_squared()<.065:
                escape = tangent*signf(now.dot(tangent)+.0001)
            var demand := clampf((1.12-nearest.length())*1.52,.0,1.31)
            course = (course+escape*maxf(.0,demand-course.dot(escape))).limit_length(maxf(1.43,course.length()))
    var q := _approach(at)
    if q.x< -30.62 or q.x>maxf(4.4,3.15*speed+2.6) or absf(q.y)>4.4:
        return course
    var room := 1.91+.26*(1.-smoothstep(.2,2.52,absf(q.x)))
    if phase==Phase.INBOUND and q.x>halt-s+1.94:
        return course
    if phase==Phase.PLATFORM and _timer<DWELL-2. and q.x>1.02:
        return course
    var side := Vector2(q.z,q.w)
    var cross_speed := course.dot(side)
    var sign_y := signf(q.y) if absf(q.y)>.19 else (1. if cross_speed>.0 else -1.)
    var outward := cross_speed*sign_y
    var distance := absf(q.y)-room
    if distance>maxf(.0,-outward)*1.57:
        return course
    if q.x>1.2 and absf(cross_speed)>.61 and (q.y*signf(cross_speed)+q.x*absf(cross_speed)/maxf(1.,speed)>room+.82):
        return course
    var shift := clampf(-distance*1.72,-1.7,1.43)
    var steer := course+side*sign_y*maxf(.0,shift-outward)
    # Escape diagonally around the rounded nose. A purely lateral step
    # can be blocked at the edge of a crossing, leaving both parties stuck.
    if q.x>-.02 and q.x<1.6 and distance<.0:
        var along := Vector2(-side.y,side.x)
        steer += along*maxf(.0,.93-q.x*.62-steer.dot(along))
    return steer.limit_length(maxf(1.43,course.length()))

func _obstacle(at: Vector2,pace: Vector2,margin: float) -> float:
    var rel := at-_nose
    if rel.length_squared()>1089. or rel.dot(_forward)<-.12:
        return INF
    var q := _approach(at)
    if q.x<-.12 or q.x>30. or absf(q.y)>margin+5.:
        return INF
    var sideways := Vector2(q.z,q.w)
    var eta := clampf(q.x/maxf(2.,speed),.0,1.44)
    var drift := pace.dot(sideways)
    var predicted := q.y+drift*eta
    if absf(q.y)>1.24+margin and absf(predicted)>1.30+margin and q.y*predicted>.0:
        return INF
    if q.x>4. and q.y*drift>.0 and absf(predicted)>2.1+margin:
        return INF
    var closer := minf(.0,pace.dot(_forward)*eta)
    return maxf(.0,q.x+closer-margin)

func _scan(player: Vector3,dt: float) -> float:
    var immediate := INF
    if player.y> -1.6 and player.y<3.36:
        immediate = _obstacle(_xz(player),Vector2.ZERO,.42)
    _survey_time -= dt
    if _survey_time<=.0:
        _survey_time = .067
        _clearance = INF
        if is_instance_valid(_crowd):
            for group in [_crowd.people,_crowd.patrols]:
                for person in group:
                    var gap := _obstacle(person.pos,person.motion,.72 if person.down else .46)
                    _clearance = minf(_clearance,gap)
        # No regular vehicle routes intersect this track. A player can
        # still park a car across it, or drive up from the taxi rank.
        if is_instance_valid(_traffic):
            var front := Vector3(_nose.x,.0,_nose.y)
            for car in _traffic.nearby(front,32.):
                if not car.relocated and not car.controlled:
                    continue
                var axis := _xz(car.forward)
                for k in [-1.,.0,1.]:
                    var at: Vector2 = _xz(car.position)+axis*float(k)*(car.half_length-.55)
                    _clearance = minf(_clearance,_obstacle(at,axis*car.speed,car.half_width+.25))
    return minf(immediate,_clearance)

func _platform(dt: float) -> void:
    _timer += dt
    if _interlock:
        _timer = minf(_timer,9.3)
    var open := clampf((_timer-.61)/1.34,.0,1.)
    var close := clampf((_timer-10.83)/1.61,.0,1.)
    doors = open-close
    _warning = 1. if _timer>9.44 and _timer<12.54 and fposmod(_timer-9.44,.48)<.268 else .0
    _brake = 1.-smoothstep(.0,1.2,_timer)
    if _timer>=DWELL:
        if terminal():
            _continued = true
        phase = Phase.OUTBOUND
        _acceleration = .0
        _survey_time = .0

func _drive(dt: float,gap: float,watching: bool) -> void:
    var end := _length-HALF-.25
    var second := phase==Phase.OUTBOUND and _through and not _continued
    var goal := halt if phase==Phase.INBOUND else (_terminus if second else end)
    var room := maxf(.0,goal-s)
    var target := MAX_SPEED
    # A walker clear of the final resting position need not hold up an
    # inbound unit. Obstacle distances already include the walker radius,
    # projected motion and car width. Keep a further half metre in hand.
    if (phase==Phase.INBOUND or second) and room<5.4 and gap>room+.58:
        gap = INF
    if phase==Phase.INBOUND or watching or second:
        target = minf(target,sqrt(.2916+2.20*room)-.54)
    if gap<2.74:
        _wait = .62
    else:
        _wait = maxf(.0,_wait-dt)
    target = minf(target,sqrt(.49+2.98*maxf(.0,gap-1.11))-.7)
    if _wait>.0 and speed<.45:
        target = .0
    var danger := gap<speed*speed*.389+1.23
    var demand := clampf((target-speed)*4.3,-2.62 if danger else -1.35,1.06)
    _acceleration = move_toward(_acceleration,demand,dt*(6.8 if danger else 1.76))
    var next := clampf(speed+_acceleration*dt,.0,MAX_SPEED)
    var distance := .5*(speed+next)*dt
    if distance>maxf(.0,gap-.31):
        distance = maxf(.0,gap-.31)
        next = .0
        _acceleration = .0
    _brake = move_toward(_brake,1. if _acceleration<-.23 or next<.06 else .0,dt*6.4)
    speed = next
    s += minf(distance,room)
    _clearance -= distance
    if room-distance<.003:
        s = goal
        speed = .0
        _acceleration = .0
        if phase==Phase.INBOUND or second:
            phase = Phase.PLATFORM
            _timer = .0
    if phase==Phase.OUTBOUND:
        # A follower can approach after the fade has already begun, or
        # leave again while the cab waits at the end of the modelled rail.
        var target_fade := 1. if watching else smoothstep(.0,17.,end-s)
        _fade = move_toward(_fade,target_fade,dt*(1.55 if watching else .76))
        if s>=end and _fade<=.0:
            phase = Phase.INTERVAL
            _timer = 1.4 if _through else 12.
    elif phase==Phase.INBOUND and s<HALF+22.:
        _fade = smoothstep(HALF,HALF+21.,s)

func _materials(dt: float,cam: Vector3,rain: float,daylight: float) -> void:
    if cam.distance_squared_to(_car[1].position)<32.*32.:
        var target := clampf(atan(_acceleration/9.81),-.217,.217)
        var step := minf(dt,.042)
        _swing_rate += (39.*(target-_swing)-3.4*_swing_rate)*step
        _swing += _swing_rate*step
        _paint.set_shader_parameter("swing",_swing)
    var lamps: float = _weather.street_lights if _weather else 1.-smoothstep(.09,.77,daylight)
    var film: float = _ground.retained_water() if _ground else rain
    var weather := Vector4(lamps,maxf(rain,film*.37),rain,daylight)
    if weather.distance_squared_to(_last_weather)>.000001:
        _last_weather = weather
        for mat in [_paint,_glass,_contact]:
            mat.set_shader_parameter("weather",weather)
    if rain>.023 or _wipe>.0:
        _wipe = fposmod(_wipe+dt/(3.68-2.25*rain),1.)
        if rain<=.023 and _wipe<.05:
            _wipe = .0
    var a := smoothstep(.0,.27,_wipe)-smoothstep(.31,.61,_wipe)
    var stroke := 1.348*a
    # Wire samples store the centre of a 16 mm radius hexagonal wire.
    # Keep a few millimetres of contact through sprung body motion.
    var lift := _sample(s).y-RAIL-5.566-.008
    var travel := Vector4(doors,stroke,fposmod(s/.30,TAU),lift)
    var beam := maxf(lamps,.66*rain)
    var service := Vector4(beam,_brake,_warning,_fade)
    _paint.set_shader_parameter("ride_time",_clock)
    if rain>.018 and cam.distance_squared_to(_car[1].position)<23.*23.:
        _glass.set_shader_parameter("runoff",Vector2(_clock,speed))
    var departed := s>halt+1.6
    if _departed!=departed:
        _departed = departed
        _paint.set_shader_parameter("departed",_departed)
    if travel!=_last_travel:
        _last_travel = travel
        for mat in [_paint,_glass,_contact]:
            mat.set_shader_parameter("travel",travel)
    if service!=_service:
        _service = service
        for mat in [_paint,_glass,_contact]:
            mat.set_shader_parameter("service",_service)
    var distance := _car[0].position.distance_to(cam)
    _beam.visible = beam>.035 and distance<47. and (not _weather or _weather.quality>0)
    if _beam.visible:
        _beam.light_energy = 8.29*beam*(1.-smoothstep(27.,47.,distance))*_fade

func _occupied(player: Vector3) -> bool:
    if player.y> -1.6 and player.y<3.36 and blocks(_xz(player),.61):
        return true
    if is_instance_valid(_crowd):
        for group in [_crowd.people,_crowd.patrols]:
            for person in group:
                if blocks(person.pos):
                    return true
    if is_instance_valid(_traffic):
        for car in _traffic.nearby(_car[1].position,23.):
            if not car.relocated and not car.controlled:
                continue
            var axis := _xz(car.forward)
            for k in [-1.,.0,1.]:
                var at: Vector2 = _xz(car.position)+axis*float(k)*(car.half_length-.55)
                if blocks(at,car.half_width+.25):
                    return true
    return false

func tick(dt: float,cam: Vector3,player: Vector3,rain: float,daylight: float) -> void:
    var from_main := minf(cam.distance_squared_to(_station),player.distance_squared_to(_station))
    var from_end := player.distance_squared_to(_terminal)
    var back := from_end<from_main and from_end<154.*154.
    var remote := from_main>ACTIVE_RANGE*ACTIVE_RANGE
    if remote and not back:
        visible = false
        _enable_collision(false)
        _sound.stop()
        _fresh = true
        return
    # Map arrival at the opposite stop. Never swap a visible train on foot.
    if not _onboard and from_main>244.*244. and back and not _through:
        _fresh = true
    if _fresh:
        _arrive((_return_start if back else _forecourt_halt)-APPROACH,back)
        _place(.0)
        # The first visit can be a map warp straight onto the line.
        while _occupied(player) and s>HALF+12.:
            _arrive(s-11.,back)
            _place(.0)
        if _occupied(player):
            return
        _fresh = false
    var watch := minf(cam.distance_squared_to(_car[1].position),player.distance_squared_to(_car[1].position))<74.*74.
    if phase==Phase.INTERVAL:
        _timer -= dt
        var inbound := (_return_path if back else _forecourt)[roundi((HALF+.25)/_spacing)]
        if _timer<=.0 and minf(cam.distance_squared_to(inbound),player.distance_squared_to(inbound))>81.*81.:
            _arrive(HALF+.25,back)
            _place(.0)
            if _occupied(player):
                phase = Phase.INTERVAL
                _timer = .5
                return
            _fade = .0
        else:
            return
    var before := s
    var left := maxf(.0,dt)
    var gap := _scan(player,dt) if phase!=Phase.PLATFORM else INF
    while left>.000001:
        var step := minf(left,1./60.)
        left -= step
        _clock += step
        if phase==Phase.PLATFORM:
            _platform(step)
        else:
            var prev := s
            _drive(step,gap,watch)
            gap -= s-prev
            if phase==Phase.INTERVAL:
                break
    # At a stop, moving doors, passengers and wipers only need shader
    # inputs. Let the articulated physics bodies sleep after settling.
    if before!=s or absf(_roll)+absf(_pitch)>.000001:
        _place(dt)
    visible = phase!=Phase.INTERVAL and _fade>.0
    _enable_collision(visible and _fade>.8 and player.distance_squared_to(_car[1].position)<58.*58.)
    if visible:
        _materials(dt,cam,rain,daylight)
        _passengers.update(_car,cam,player,speed,_acceleration,dt,_clock,doors,_roll)
        _sound.tick(dt,cam,self,gap)
    else:
        _sound.stop()
