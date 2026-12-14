extends Node3D
## Rider sound is near-field stereo even with a trailing camera. Passing
## cyclists ring in the world. The city owns the mixer and its listeners.
const Bike = preload("res://rad/masse.gd")
const Station = preload("res://hbf/lage.gd")
const Voices = preload("res://rad/hoeren/stimmen.gd")
const Track = preload("res://rad/hoeren/spur.gd")
const WHEEL := TAU * Bike.RADIUS
const PAWLS := 18.
# Match chain_link in the bicycle shader. The crank advances 46 teeth.
const LINKS := 46.

var _game
var _voices := Voices.new()
var _track := Track.new()
var _rng := RandomNumberGenerator.new()
var _ground
var _weather
var _radio
var _camera
var _shops
var _enabled := false
var _failed := false
var _active := false
var _position := Vector3.INF
var _phase := .0
var _cadence := .0
var _ratio := .0
var _wheel := .0
var _driving := false
var _braking := false
var _leaning := false
var _timbre := 1.
var _release := 1.
var _level := 1.
var _ambience := 1.
var _cooldown := {}
var _echo := .0
var _echo_point := Vector3.ZERO
var _echo_gain := .0
var _echo_id := ""

func setup(game) -> void:
    if _enabled:
        return
    _game = game
    _rng.seed = 60329
    _bind()

func _bind() -> bool:
    if _enabled:
        return is_instance_valid(_voices.mix) and _voices.mix._active
    if not _game or _failed:
        return false
    var city_sound = _game.get("klang")
    if not city_sound or not is_instance_valid(city_sound.mix) or not city_sound.mix._active:
        return false
    var city = _game.get("city")
    if city:
        _ground = city.sectors.get("boden")
        _track.bind(_ground)
        _weather = city.weather
    _radio = _game.get("funk")
    _camera = _game.get("camera")
    _shops = _game.get("kaiser")
    _enabled = _voices.setup(city_sound.mix)
    _failed = not _enabled
    return _enabled

func _stop() -> void:
    _voices.stop_motion()
    _track.reset()
    _active = false
    _position = Vector3.INF
    _cadence = .0
    _ratio = .0
    _wheel = .0
    _driving = false
    _braking = false
    _leaning = false
    _timbre = 1.
    _release = 1.
    _echo = .0
    _cooldown.clear()

func _ring(at: Vector3, strength: float) -> void:
    var take := _voices.take("bell", 3).right(1)
    if not _active or at.distance_squared_to(_position) > .49:
        # Keep each passing bicycle's tuning stable during a double ring.
        var pitch := .87 + float(hash(Vector2i(floori(at.x / 16.), floori(at.z / 16.))) & 63) * .004
        _voices.call_at(at, .231 * strength, pitch, take)
        return
    if _cooldown.get("bell", .0) > .0:
        return
    _cooldown["bell"] = .238
    _voices.thumb(take, .326 * strength * _level)
    # A quiet, delayed return from the station facade. The player moves
    # away from this world-space reflection while the dry ring follows.
    var local := Station.local(at)
    if local.x > 2. and local.x < 72. and absf(local.z) < 70.:
        _echo = local.x * 2. / 343.
        _echo_point = Station.FRAME * Vector3(.0, 3.6, local.z)
        _echo_gain = strength * _level * .090
        _echo_id = take

func press(action: String, strength: float, at: Vector3) -> void:
    if not _bind() or _voices.mix._pause or _voices.mix._master <= .0:
        return
    if strength <= .0 or not at.is_finite():
        return
    strength = clampf(strength, .0, 1.)
    if action == "bell":
        _ring(at, strength)
        return
    if _cooldown.get(action, .0) > .0:
        return
    var pitch := _rng.randf_range(.932, 1.058)
    var gain := _level * sqrt(strength)
    match action:
        "mount", "unmount":
            _voices.tap(action, .31 * gain, pitch)
            _cooldown[action] = .42
        "land", "hop", "bump", "skid":
            var impact := action == "land" or action == "bump"
            var weight := .272 if action == "land" else .21 if action == "bump" else .169
            _voices.tap(_voices.take(action, 3), weight * gain, pitch * (1.11 - .21 * strength if impact else 1.))
            _cooldown[action] = .29 if action == "skid" else .105

func _drive(dt: float, phase: float, speed: float, effort: float, brake: float, contact: float) -> void:
    # Absolute phase is shared with the feet. No independent cadence clock.
    var delta := wrapf(phase - _phase, -PI, PI)
    _phase = phase
    var backing := speed < -.05
    speed = absf(speed)
    if backing:
        delta = -delta
    if delta < .0 or delta > dt * 21.:
        delta = .0
    # Compare wheel and crank motion under tension. Cadence already
    # eases through the gear change, so the drop spans several ticks.
    if _driving and effort > .36 and brake < .05 and speed > 3. and contact > .9 and delta > 4. * dt:
        var ratio := speed * dt / (Bike.RADIUS * delta)
        if _ratio > .0 and ratio > _ratio * 1.093 and _cooldown.get("shift", .0) <= .0:
            _voices.tap(_voices.take("zug", 3), _level * (.08 + .064 * effort), _rng.randf_range(1.09, 1.24))
            _cooldown["shift"] = .265
            _ratio = ratio
        _ratio = lerpf(_ratio, ratio, 1. - exp(-dt * 5.2)) if _ratio > .0 and ratio > _ratio else ratio
    else:
        _ratio = .0
    _cadence = lerpf(_cadence, delta / dt, 1. - exp(-dt * 27.))
    var load := .0 if backing else effort * contact * (1. - brake)
    var pulling := load > .072 and _cadence > .18
    if pulling:
        if not _driving and _release > .125:
            _voices.tap(_voices.take("zug", 3), _level * (.090 + .076 * load), _rng.randf_range(.94, 1.07))
        _release = .0
        # The pressure sound itself has ~40 ms of cloth before the axle
        # takes the load, starting shortly after the top of each stroke.
        if fposmod(phase - .77, PI) < delta:
            var foot := "links" if sin(phase - .77 + .01) >= .0 else "rechts"
            _voices.tap(_voices.take(foot, 6), _level * (.046 + .101 * load), _rng.randf_range(.89, 1.092))
    else:
        _release += dt
    _driving = pulling
    var engaged := smoothstep(.015, .18, load) * smoothstep(.05, .72, _cadence)
    if backing:
        engaged = contact
    var weight := .57 + .43 * absf(sin(phase - .21))
    var chain := _level * engaged * weight * (.048 + .088 * load)
    if _cooldown.get("shift", .0) > .21:
        chain *= .52
    var response := 1. - exp(-dt * 47.)
    _voices.teeth("kette", _cadence * LINKS / TAU, chain, response)

    # The freewheel comes forward as soon as the rider backs off. At
    # walking speed play individual pawls, even on a very slow last turn.
    var rate := speed * PAWLS / WHEEL
    var coast := .0 if backing else _level * contact * (1. - engaged) * (1. - .56 * brake)
    var spacing := smoothstep(9., 12., rate)
    var pawls := coast * (.051 + .048 * smoothstep(.0, 7., speed))
    _voices.teeth("nabe", rate, pawls * spacing, response)
    var old := _wheel
    _wheel = fposmod(_wheel + speed * dt / WHEEL, 1.)
    if spacing < 1. and coast > .05 and floori(old * PAWLS) != floori(_wheel * PAWLS):
        _voices.tap(_voices.take("zahn", 4), .079 * coast * (1. - spacing), _rng.randf_range(.92, 1.06))

func _road(dt: float, speed: float, brake: float, contact: float, first: bool) -> void:
    var pace := smoothstep(.0, 10.8, speed)
    var travel := smoothstep(.0, 3.5, speed)
    var curve := smoothstep(.14, 1.3, absf(_track.turn)) * travel
    var rumble := _level * contact * (.31 + .28 * travel + .41 * pace)
    var pulse := 1. + .046 * sin(_wheel * TAU)
    var surface: String = _track.material
    var soft := surface == "grass" or surface == "gravel"
    var hard := surface == "cobble"
    var timbre := .67 if soft else .89 if hard else 1.09 if surface == "asphalt" else 1.
    _timbre = lerpf(_timbre, timbre, 1. - exp(-dt * 14.))
    var texture := rumble * _ambience * (1. + .205 * _track.grain)
    var roll := texture * (.048 if soft else .111) * (pulse + .33 * curve)
    var speed_pitch := .695 + .046 * minf(13., speed)
    var alpha := 1. - exp(-dt * (29. if contact > .0 else 47.))
    _voices.fade("gummi", roll, _timbre * speed_pitch * (1. + .038 * _track.grain), alpha)
    var rough := .133 if hard else .069 if surface == "gravel" else .029 if surface == "sidewalk" else .0
    _voices.fade("stein", rough * texture, speed_pitch, alpha)
    var grit := .121 if surface == "gravel" else .049 if soft else .019 if hard else .0
    _voices.fade("splitt", grit * texture, speed_pitch * (.68 if surface == "grass" else 1.), alpha)
    var wet := rumble * _track.film * (.082 + .053 * pace)
    _voices.fade("film", wet * _ambience, .76 + .31 * pace, 1. - exp(-dt * (37. if _track.film > .4 else 13.)))
    var air := smoothstep(2.6, 12.6, speed)
    var wind := (.148 if first else .109) * _level * _ambience * _ambience * air
    wind *= 1. + .22 * curve + .186 * _track.gust
    _voices.fade("wind", wind, .82 + .28 * air + .036 * _track.gust, 1. - exp(-dt * (7. if speed > 1. else 27.)))
    var leaning := curve > (.14 if _leaning else .45) and contact > .25
    if leaning and not _leaning and _cooldown.get("lean", .0) <= .0:
        var arm := "bogen_l" if _track.turn > .0 else "bogen_r"
        _voices.tap(_voices.take(arm, 3), _level * (.045 + .04 * pace), _rng.randf_range(.89, 1.07))
        _cooldown["lean"] = .63
    _leaning = leaning
    var braking := brake > (.085 if _braking else .25) and contact > .25
    if braking and not _braking:
        _voices.tap(_voices.take("griff", 3), _level * (.069 + .068 * brake), _rng.randf_range(.89, 1.06))
    _braking = braking
    var pads := rumble * brake * (.13 + .045 * sin(TAU * _wheel))
    _voices.fade("backe", pads, .81 + .22 * pace + .07 * brake, alpha)
    if _track.front > .0:
        var key := _voices.take("stahl", 3) if _track.front_metal else _voices.take("stoss", 6)
        _voices.tap(key, .155 * rumble * _track.front, _rng.randf_range(1.02, 1.18))
    if _track.rear > .0:
        var key := _voices.take("stahl", 3) if _track.rear_metal else _voices.take("stoss", 6)
        _voices.tap(key, .192 * rumble * _track.rear, _rng.randf_range(.82, .97))

func tick(dt: float, at: Vector3, speed: float, phase: float, effort: float, brake: float, grounded: bool, active: bool) -> void:
    if not _bind() or _voices.mix._pause:
        return
    for action in _cooldown:
        _cooldown[action] = maxf(.0, _cooldown[action] - dt)
    if not active or not at.is_finite() or _voices.mix._master <= .0:
        if _active:
            _stop()
        return
    if dt <= .0:
        return
    dt = minf(dt, .125)
    if _active and _position.distance_squared_to(at) > 36.:
        _stop()
    if not _active:
        _phase = phase
    _active = true
    _position = at
    if _echo > .0:
        _echo -= dt
        if _echo <= .0:
            _voices.echo(_echo_point, _echo_gain, _echo_id)
    var voice: bool = _radio and _radio.busy()
    var first: bool = _camera and "mode" in _camera and _camera.mode == 2
    var focus := (.59 if voice else 1.) * (1.09 if first else 1.)
    _level = lerpf(_level, focus, 1. - exp(-dt * (22. if voice else 4.)))
    # Leave the music itself alone. Reduce masking by the broad wind and
    # rolling textures while preserving individual contacts and the bell.
    var tape = _shops.vinyl if _shops else null
    var listening: bool = tape and tape.worn and tape.route == tape.TAPE
    _ambience = lerpf(_ambience, .77 if listening else 1., 1. - exp(-dt * 8.))
    var pace := clampf(absf(speed), .0, 22.)
    var rain: float = _weather.rain if _weather else .0
    var bank: bool = "_water" in _game.klang and _game.klang._water > .37
    var contact := smoothstep(.046, .54, pace) if grounded else .0
    _track.tick(dt, at, pace * dt, grounded, _ground, rain, bank)
    brake = clampf(brake, .0, 1.)
    _drive(dt, phase, signf(speed) * pace, clampf(effort, .0, 1.), brake, contact)
    _road(dt, pace, brake, contact, first)

func _exit_tree() -> void:
    _voices.release()
    _game = null
    _enabled = false
