extends Node
## Frankfurt ambience. setup() after actors are present. tick() follows
## player and traffic physics. All event times use simulation seconds.
const Mixer = preload("res://klang/mischung.gd")
const FOUNTAIN := Vector3(434., 1.01, -209.1)
const ROUGE := preload("res://club/club.gd").DOOR + Vector3.UP * 1.24
const BELLS := [Vector3(237.93, 30., -534.85), Vector3(452., 26., -175.), Vector3(668., 39., -242.)]
const Indoor = preload("res://world/innenraum.gd")
const SHOPS := Indoor.STORES
const TRAFFIC := 3
const SCAN := .154

class Passing:
    var car
    var retiring := false
    var engine: String
    var tires: String
    var pitch := 1.
    func _init(index: int) -> void:
        engine = "motor%d" % index
        tires = "reifen%d" % index

var mix: Mixer
var _game
var _player
var _ground
var _weather
var _enabled := false
var _muted := false
var _volume := .8
var _purchase := false
var _time := 0.
var _scan := 0.
const SHORE_CELL := 64.
const SHORE_RADIUS := 46.
var _shore: Dictionary = {}
var _water := .0
var _depth := .0
var _inside := .0
var _below := .0
var _shop_target := .0
var _station_target := .0
var _room_position := Vector3.INF
var _pedestrians := .0
var _cafe := Vector3.INF
var _walkers := preload("res://klang/schuhgaeste.gd").new()
var _vehicles: Array[Passing] = []
var _drive := preload("res://klang/fahrt.gd").new()
var _rng := RandomNumberGenerator.new()
var _last_step := -1.
var _last_strike := -1.
var _contacts := Vector2.ZERO
var _shoes := preload("res://klang/schuh.gd").new()
var _posed_steps := false
var _stroke := 0
var _state := ""
var _next_bird := 0.
var _next_bell := 0.
var _next_dishes := 0.

func setup(game) -> void:
    if is_instance_valid(mix):
        return
    _game = game
    _player = game.player
    _ground = game.city.sectors.get("boden")
    _weather = game.city.weather
    _rng.seed = 692013
    mix = Mixer.new()
    add_child(mix)
    mix.master(_volume)
    mix.paused(_muted)
    _enabled = mix.setup()
    if not _enabled:
        return
    _load_shore()
    for clip in ["stadt", "laub", "platz", "main", "regen", "raum"]:
        mix.layer(clip, clip)
    mix.layer("brunnen", "brunnen", true)
    var beat := AudioStreamWAV.new()
    beat.format = AudioStreamWAV.FORMAT_16_BITS
    beat.mix_rate = 12000
    beat.data = FileAccess.get_file_as_bytes("res://content/club/tuer.pcm")
    beat.loop_mode = AudioStreamWAV.LOOP_FORWARD
    beat.loop_end = beat.data.size() >> 1
    mix.stream_layer("rouge", beat, true)
    for i in TRAFFIC:
        var channel := Passing.new(i)
        _vehicles.append(channel)
        mix.layer(channel.engine, "motor", true)
        mix.layer(channel.tires, "reifen", true)
    _drive.setup(mix)
    _shoes.setup(game,mix,_drive)
    _walkers.setup(game,mix,_shoes)
    _posed_steps = _player.has_method("_footfall")
    _player.stepped.connect(_step)
    _player.splashed.connect(_splash)
    game.service.purchase.connect(_paid)
    game.arrived.connect(_arrived)
    _arrived()

func master(v: float) -> void:
    _volume = clampf(v, 0., 1.)
    if is_instance_valid(mix):
        mix.master(_volume)

func paused(value: bool) -> void:
    _muted = value
    if is_instance_valid(mix):
        mix.paused(value)
        _shoes.bank.paused(value)
        if not value and _purchase:
            _paid("", "", 0)

func _paid(_shop: String, _product: String, _price: int) -> void:
    # The receipt is emitted while the shop sheet is still open.
    _purchase = _muted
    if not _muted:
        mix.play("kasse", .175, _rng.randf_range(.96, 1.03))

func _arrived() -> void:
    mix.reset()
    _drive.reset()
    _shoes.clear()
    _walkers.clear()
    for channel in _vehicles:
        channel.car = null
        channel.retiring = false
    _scan = 0.
    _last_step = _time - 1.
    _last_strike = _last_step
    _contacts = Vector2.ZERO
    _state = _player.state
    _stroke = floori(_player.avatar.stroke - .18)
    _depth = 0.
    _rooms(_player.global_position)
    _inside = _shop_target
    _below = _station_target
    _next_bird = _time + _rng.randf_range(3., 12.)
    _next_bell = _time + _rng.randf_range(19., 41.)
    _next_dishes = _time + _rng.randf_range(4., 13.)

static func _shore_cell(q: Vector2) -> Vector2i:
    return Vector2i(floori(q.x / SHORE_CELL),floori(q.y / SHORE_CELL))

func _add_shore(ring: PackedVector2Array) -> void:
    if ring.is_empty():
        return
    var a := ring[-1]
    for b in ring:
        if a != b:
            var lo := _shore_cell(a.min(b)-Vector2.ONE*SHORE_RADIUS)
            var hi := _shore_cell(a.max(b)+Vector2.ONE*SHORE_RADIUS)
            var edge := Vector4(a.x,a.y,b.x,b.y)
            for x in range(lo.x,hi.x+1):
                for y in range(lo.y,hi.y+1):
                    var cell:=Vector2i(x,y)
                    if not _shore.has(cell):
                        _shore[cell]=PackedVector4Array()
                    _shore[cell].append(edge)
        a = b

func _load_shore() -> void:
    _shore.clear()
    # Keep the sound aligned with the actual river, including optional docks.
    # Register a segment in every cell within the full audible distance.
    var river = _game.city.river
    if river:
        _add_shore(river._outline)
        for hole in river._holes:
            _add_shore(hole)
        return
    # Isolated sound scenes have no river mesh.
    var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://content/river/main.json"))
    for boundary in [data.p] + data.i:
        var ring := PackedVector2Array()
        for i in range(0, boundary.size(), 2):
            ring.append(Vector2(boundary[i], boundary[i + 1]))
        _add_shore(ring)

func _river_gain(p: Vector3) -> float:
    var q := Vector2(p.x, p.z)
    var water: bool = _game.city.river and _game.city.river.water_at(p)
    if water and p.y < -2.:
        return 1.
    var cell := _shore_cell(q)
    if not water and not _shore.has(cell):
        return 0.
    var nearest := SHORE_RADIUS * SHORE_RADIUS
    if _shore.has(cell):
        for e: Vector4 in _shore[cell]:
            var a := Vector2(e.x,e.y)
            var b := Vector2(e.z,e.w)
            nearest = minf(nearest, q.distance_squared_to(Geometry2D.get_closest_point_to_segment(q, a, b)))
    var d := sqrt(nearest)
    if water:
        return .71 + .21 * (1. - smoothstep(.5, 23., d))
    return (1. - smoothstep(.0, 43., d)) / (1. + d * .074)

func _rooms(p: Vector3) -> void:
    _room_position = p
    _shop_target = 0.
    for shop in _game.service.hosts:
        if not SHOPS.has(shop.id):
            continue
        var limit: Vector2 = SHOPS[shop.id]
        var offset: Vector3 = p - shop.door
        var inward: float = -offset.dot(shop.facing)
        if inward < -.25 or inward > limit.y + .1 or absf(offset.y) > 3.:
            continue
        if absf(offset.dot(Vector3.UP.cross(shop.facing))) < limit.x:
            _shop_target = smoothstep(-.24, 1.36, inward)
            break
    if _shop_target <= .0 and p.y > -.3:
        _shop_target = Indoor.depth(_game.city.sectors, p)
        if _player.state == "tram":
            _shop_target = .83
        if _player.state == "drive":
            _shop_target = .45
    _station_target = 0.
    if p.z < -488. and p.z > -659. and p.x > 136. and p.x < 322.:
        _station_target = smoothstep(.18, 3.1, -p.y)

func _surface(at: Vector3, local := true) -> String:
    if local and (_shop_target > .39 or _station_target > .04):
        return "fliese"
    var land: String = _ground.surface_at(at) if _ground else "sidewalk"
    match land:
        "asphalt": return "asphalt"
        "cobble": return "pflaster"
        "gravel": return "kies"
        "grass": return "gras"
        "water":
            # The terrain still reports water on elevated bridge decks.
            if at.x > 380. and at.x < 516. and at.y > -1.:
                return "steg"
    return "platten"

func _step(point: Vector3, speed: float) -> void:
    if not _enabled or _muted or _player.state != "foot":
        return
    # Player._footfall publishes after posing and already handles pressure
    # hysteresis, distance fallback, curbs and sliding. Do not detect a
    # second step at the capsule centre on the following sound tick.
    if _posed_steps:
        _sole(point, speed, _player._landing >= .10)
        return
    # Other hosts can still supply distance events and raw pressure.
    var hold = _player.avatar.hold
    if hold and hold.weight > .45 and _time - _last_strike < clampf(.23 + .66 / maxf(.1, speed), .38, .82):
        return
    _sole(point, speed)

func _sole(point: Vector3, speed: float, landing := false) -> void:
    if not _posed_steps and _time - _last_step < .158:
        return
    _last_step = _time
    _shoes.strike(point, speed, _surface(point, false), landing)

func _splash(_point: Vector3, velocity: Vector3) -> void:
    if not _enabled or _muted:
        return
    var force := smoothstep(1.7, 10.1, velocity.length())
    _depth = .55 + force * .45
    mix.play("sprung", .29 + force * .34, 1.134 - .239 * force)

func _movement(p: Vector3) -> void:
    var state: String = _player.state
    var avatar = _player.avatar
    if not _posed_steps and state == "foot" and avatar.hold and avatar.hold.weight > .45 and _player.is_on_floor():
        var pressure: Vector2 = avatar.hold.contacts
        if _player.pace > .31 and _player.social_lock <= .0:
            for i in 2:
                if pressure[i] >= .48 and _contacts[i] < .48:
                    _last_strike = _time
                    _sole(p, _player.pace)
        _contacts = pressure
    else:
        _contacts = Vector2.ZERO
    if state == "swim":
        var cycle := floori(avatar.stroke - .18)
        if _state == state and cycle != _stroke and _depth < .45:
            var effort: float = avatar.swimming_power
            mix.play("zug" + str(_rng.randi_range(0, 3)), .056 + .214 * effort, _rng.randf_range(.93, 1.085))
        _stroke = cycle
    if _state != state:
        if state == "climb":
            mix.play("zug1", .21, .84)
        elif _state == "climb" and state == "foot" and _time-_last_step >= .158:
            _sole(p, 2.64)
        elif state == "seat" or _state == "seat":
            mix.play("sitz", .112, 1.04 if state == "seat" else .83)
    _state = state

func _people(p: Vector3) -> void:
    var amount := 0.
    var closest := 15. * 15.
    _cafe = Vector3.INF
    for group in _game.service.guests:
        var d := p.distance_squared_to(group.point)
        if d < 26. * 26.:
            amount += 1.76 * (1. - smoothstep(25., 676., d))
            if d < closest and group.topic in ["cafe", "ebbel"]:
                closest = d
                _cafe = group.point + Vector3.UP * .91
    var nearby: Array = _game.leben.nearby(p,23.) if _game.leben else []
    for actor in nearby:
        amount += 1. - smoothstep(4., 23., p.distance_to(actor.global_position))
    _walkers.locate(p, nearby)
    _pedestrians = 1. - exp(-amount * .095)

func _allocate(p: Vector3) -> void:
    # Stable channel ownership when two cars overtake. Fade a departing
    # source before putting a different car into its slot.
    var nearest := []
    if _game.verkehr:
        for car in _game.verkehr.nearby(p, 53.):
            if car.route or car.controlled:
                nearest.append(car)
                if nearest.size() == TRAFFIC:
                    break
    for channel in _vehicles:
        if channel.car:
            channel.retiring = not nearest.has(channel.car)
            nearest.erase(channel.car)
    for channel in _vehicles:
        if not channel.car and not nearest.is_empty():
            channel.car = nearest.pop_front()
            channel.retiring = false
            channel.pitch = .95

func _traffic(dt: float, p: Vector3, rain: float) -> void:
    var smooth := 1. - exp(-dt * 11.)
    var driver
    if _player.state == "drive":
        driver = _game.fahren.car
    var wet := maxf(rain, _ground.retained_water()) if _ground and _ground.has_method("retained_water") else rain
    _drive.tick(dt, driver, _ground, wet)
    for channel in _vehicles:
        var car = channel.car
        if not car:
            continue
        var pos: Vector3 = car.position + Vector3.UP * .59
        var speed := absf(car.speed)
        var velocity: Vector3 = car.forward * car.speed - _player.velocity
        var doppler := clampf(343. / (343. + velocity.dot(p.direction_to(pos))), .92, 1.085)
        var throttle := clampf(car.acceleration * .19, -.19, .39)
        var rpm := .79 + .112 * minf(speed, 5.6) + .043 * maxf(0., speed - 5.6) + throttle
        if car == driver:
            rpm = _drive.pitch
        elif driver and not channel.retiring:
            _drive.oncoming(driver, car, doppler)
        var type_factor := .79 if car.type in ["suv", "van"] else 1.11 if car.type in ["roadster", "coupe"] else .964
        var ratio: float = (1. + (car.id % 7 - 3) * .023) * type_factor
        channel.pitch = lerpf(channel.pitch, clampf(rpm * doppler * ratio, .62, 2.78 if car == driver else 2.27), smooth)
        var d := pos.distance_to(p)
        var distance := (1. - smoothstep(24., 53., d)) / (1. + .018 * d * d)
        if channel.retiring:
            distance = .0
        var motor := distance * (.139 + .062 * smoothstep(.0, 6.5, speed) + .14 * throttle)
        # After a shower the passing tyres still displace water. Sample
        # the same puddles as the player's car, which has its own spray.
        var film := rain
        if car != driver and wet > rain and speed > .68 and distance > .0:
            var pool := _drive.depth(Vector2(pos.x, pos.z), wet) if d < 24. else .0
            film += (wet - rain) * (.54 + .46 * pool)
        var road := distance * (.171 + .136 * film) * smoothstep(.68, 11., speed)
        var tire_pitch := doppler * (.731 + minf(.47, .038 * speed))
        if car == driver:
            motor *= _drive.body
            road *= _drive.tread
            tire_pitch *= _drive.tread_pitch
        elif driver and not channel.retiring:
            road *= 1. + .7 * smoothstep(10., 34., velocity.length()) * (1. - smoothstep(2., 9., d))
        mix.fade(channel.engine, motor, smooth, channel.pitch, pos + car.forward * 1.01)
        mix.fade(channel.tires, road, smooth, tire_pitch, pos)
        if channel.retiring and not mix.layers[channel.engine].playing and not mix.layers[channel.tires].playing:
            channel.car = null

func _landmarks(p: Vector3, rain: float, day: float) -> void:
    if _time >= _next_bell:
        _next_bell = _time + _rng.randf_range(119., 201.)
        if _weather.hours >= 7. and _weather.hours < 22.:
            var closest := 274.
            var index := -1
            for i in BELLS.size():
                var d := p.distance_to(BELLS[i])
                if d < closest:
                    closest = d
                    index = i
            if index >= 0:
                mix.play("glocke", .122 * (1. - smoothstep(31., 274., closest)), [1., 1.31, .71][index], BELLS[index])
    if _time >= _next_dishes:
        _next_dishes = _time + _rng.randf_range(7., 22.)
        if _cafe.is_finite() and day > .042:
            mix.play("tasse", .096 * (1. - smoothstep(1., 15., p.distance_to(_cafe))), _rng.randf_range(.82, 1.13), _cafe)
    if _time >= _next_bird:
        _next_bird = _time + _rng.randf_range(8., 26.)
        if rain < .57 and day > .17 and (_water > .06 or _pedestrians < .64):
            var bearing := _rng.randf_range(-PI, PI)
            var direction := Vector3(cos(bearing), .49, sin(bearing))
            var point := p + direction * _rng.randf_range(8., 27.)
            mix.play("amsel" + str(_rng.randi_range(0, 3)), .038 * day * (1. - rain), _rng.randf_range(.93, 1.124), point)

func tick(dt: float) -> void:
    if not _enabled or _muted:
        return
    _time += dt
    var p: Vector3 = _player.global_position
    var rain: float = _weather.rain
    var day: float = _weather.daylight
    _scan -= dt
    if _scan <= .0:
        _scan = SCAN
        _water = _river_gain(p)
        _rooms(p)
        _people(p)
        _allocate(p)
        _landmarks(p, rain, day)
    elif _player.state == "foot" and p.distance_squared_to(_room_position) > .21*.21:
        # A sprint covers almost a metre between crowd scans. Take the
        # doorway with the listener, without rescanning traffic or people.
        _rooms(p)
    var transition := 1. - exp(-dt * 9.7)
    _inside = lerpf(_inside, _shop_target, transition)
    _below = lerpf(_below, _station_target, transition)
    _movement(p)
    _shoes.move(dt)
    if not _walkers.tracks.is_empty():
        _walkers.tick(dt,p,maxf(_inside,_below),_surface)
    _depth = move_toward(_depth, .0, dt * 1.91)
    mix.space(_inside, _below, _depth)
    _traffic(dt, p, rain)
    var smooth := 1. - exp(-dt * 3.13)
    var shade := 1. - maxf(_inside, _below) * .64
    var daylevel := .55 + .45 * day
    mix.fade("stadt", (.09 - .042 * _water) * daylevel * shade, smooth)
    mix.fade("laub", (.027 + .03 * _water + .034 * rain) * shade, smooth)
    mix.fade("platz", .119 * _pedestrians * daylevel * shade * (1. - .39 * rain), smooth)
    mix.fade("main", (.154 + .052 * rain) * _water, smooth)
    mix.fade("regen", .197 * pow(rain, .78) * shade, smooth)
    mix.fade("raum", .076 * maxf(_inside, _below), smooth, 1. - _below * .278)
    var d := p.distance_to(FOUNTAIN)
    var jet := .226 * (1. - smoothstep(8., 29., d)) / (1. + d * d * .014)
    mix.fade("brunnen", jet, smooth, 1., FOUNTAIN)
    var bass := (.35 - .21 * day) * (1. - smoothstep(2., 23., p.distance_to(ROUGE)))
    mix.fade("rouge", bass, smooth, 1., ROUGE)

func _exit_tree() -> void:
    _enabled = false
    _vehicles.clear()
    _walkers.clear()
