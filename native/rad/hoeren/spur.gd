extends RefCounted
## Contact along a single tyre track. Keep pending impacts in metres so
## they slow down, or wait at a stop, between the two wheels.
const Bike = preload("res://rad/masse.gd")
const Wheelbase := Bike.FRONT.z - Bike.REAR.z
const Water = preload("res://klang/fahrt.gd")
const Profile = preload("res://world/trittprofil.gd")

var material := "asphalt"
var film := .0
var grain := .0
var gust := .0
var front := .0
var rear := .0
var front_metal := false
var rear_metal := false
var travel := .0
var _point := Vector3.INF
var _probe := Vector3.INF
var _forward := Vector3.ZERO
var _mark := Vector2i.ZERO
var _edge := .0
var _pending: Array[Vector3] = []
var _water := Water.new()
var turn := .0
var _profile: Profile
var _profile_gap := .0

func bind(ground) -> void:
    if ground and "footprint" in ground and ground.footprint:
        # Share only immutable street geometry. The player's shoes and
        # wheels must not overwrite each other's spatial query windows.
        _profile = Profile.new()
        _profile._tiles = ground.footprint._tiles
        _profile._stops = ground.footprint._stops

func reset() -> void:
    _pending.clear()
    _point = Vector3.INF
    _probe = Vector3.INF
    _forward = Vector3.ZERO
    material = "asphalt"
    film = .0
    grain = .0
    gust = .0
    turn = .0
    travel = .0
    _edge = .0
    _profile_gap = .0
    front = .0
    rear = .0
    front_metal = false
    rear_metal = false

# Sweep the contact strip between successive probes. A 15 mm tram rail
# can pass completely between two physics frames even at moderate speed.
func _ridge(to: Vector3) -> float:
    if not _profile or not _probe.is_finite() or absf(to.y) > .35 or travel < _profile_gap:
        return .0
    if not _profile.focus(to):
        return .0
    var a := Vector2(_probe.x, _probe.z)
    var b := Vector2(to.x, to.z)
    var n := clampi(ceili(a.distance_to(b) / .037), 1, 24)
    var start := _profile.height(a)
    var high := start
    for i in range(1, n + 1):
        high = maxf(high, _profile.height(a.lerp(b, float(i) / n)))
    var rise := high - start
    if rise < .005:
        return .0
    _profile_gap = travel + .45
    if high < .024:
        for strip in _profile._near:
            if strip.section.part in [Profile.Part.RAIL, Profile.Part.COVER, Profile.Part.DRAIN,
                Profile.Part.CITY_COVER, Profile.Part.CITY_DRAIN]:
                front_metal = true
                break
    return lerpf(.36, 1., smoothstep(.005, .029, rise))

# Match the principal pitches and staggered rows in boden.gdshader.
# For the promenade use the same local alignment as its riverside blocks.
func _slab(p: Vector3, bank: bool) -> Vector2i:
    var axis := Vector2(.982, -.1889)
    var size := Vector2(.61, .40)
    if bank:
        size = Vector2(.78, .45)
        if p.z >= 53.:
            axis = Vector2(.9058, -.4237) if p.x < 363.4 else Vector2(.9456, -.3252) if p.x < 410.5 else Vector2(.9721, -.2348)
        elif p.x < 281.1:
            axis = Vector2(.879, -.4768)
        elif p.x < 407.4:
            axis = Vector2(.9345, -.356)
        elif p.x < 529.3:
            axis = Vector2(.9746, -.2239)
        elif p.x < 678.2:
            axis = Vector2(.9861, -.1664)
        else:
            axis = Vector2(.9998, -.0208)
    var q := Vector2(p.x, p.z)
    var row := floori(q.dot(Vector2(-axis.y, axis.x)) / size.y)
    return Vector2i(floori(q.dot(axis) / size.x + .5 * (row & 1)), row)

func _joint(p: Vector3, bank: bool, surface: String, first: bool) -> float:
    var tile: Vector2i
    match surface:
        "sidewalk": tile = _slab(p, bank)
        "cobble": tile = Vector2i((Vector2(p.x, p.z) * 2.4).floor())
        "asphalt": tile = Vector2i((Vector2(p.x, p.z) * .32).floor())
        _: return .0
    var crossed := _mark != tile
    _mark = tile
    if first or travel < _edge:
        return .0
    if material != surface:
        return .74
    if not crossed:
        return .0
    # Raised edges recur at the same spot when riding past again.
    var wear := float(hash(tile) & 65535) / 65535.
    var threshold := .87 if surface == "asphalt" else .62 if surface == "cobble" else .68
    if wear < threshold:
        return .0
    return .17 + .53 * smoothstep(threshold, 1., wear)

func tick(dt: float, p: Vector3, metres: float, grounded: bool, ground, rain: float, bank: bool) -> void:
    front = .0
    rear = .0
    front_metal = false
    rear_metal = false
    var delta := p - _point
    _point = p
    delta.y = .0
    var angle := .0
    if delta.is_finite() and delta.length_squared() > .000016:
        var direction := delta.normalized()
        if _forward.is_zero_approx() or _forward.dot(direction) < .0:
            # The first metre of travel and a change into reverse both
            # relocate the leading contact without crossing intervening kerbs.
            _probe = Vector3.INF
            _pending.clear()
        else:
            angle = clampf(_forward.cross(direction).y / dt, -1.4, 1.4)
        _forward = direction
    turn = lerpf(turn, angle, 1. - exp(-dt * 11.))
    if not grounded:
        _pending.clear()
        _probe = Vector3.INF
        film = .0
        return
    travel += metres
    if not _pending.is_empty() and travel >= _pending[0].x:
        var due: Vector3 = _pending.pop_front()
        rear = due.y
        rear_metal = due.z > .0
    var at := p + _forward * Bike.FRONT.z
    if at.distance_squared_to(_probe) < .043:
        return
    var surface: String = ground.surface_at(at) if ground else "asphalt"
    # The terrain below high bridges reports water, even on dry decks.
    if surface == "water":
        surface = "sidewalk" if at.x > 380. and at.x < 516. else "asphalt"
    front = _joint(at, bank, surface, not _probe.is_finite())
    front = maxf(front, _ridge(at))
    if front > .0 and metres > .0:
        _pending.append(Vector3(travel + Wheelbase, front, float(front_metal)))
        _edge = travel + .62
    material = surface
    _probe = at
    # Two contact patches in the fine wear field from boden.gdshader.
    # Even long runs on one material vary with the street, independently
    # of the sample cursor. Air pressure changes over much longer spans.
    var xy := Vector2(at.x, at.z)
    var back := xy - Vector2(_forward.x, _forward.z) * Wheelbase
    grain = _water._band(xy * .83) + _water._band(back * .83) - 1.
    gust = 2. * _water._band(xy * .089 + Vector2.ONE * 17.03) - 1.
    var wet := maxf(rain, ground.retained_water() if ground else .0)
    film = .0
    if wet > .02 and not material in ["grass", "gravel"]:
        # Same continuous puddle field sampled by the car tyres.
        film = .25 * wet + .75 * _water.depth(xy, wet)
