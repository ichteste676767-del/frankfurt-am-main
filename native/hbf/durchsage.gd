extends Node3D
## Frankfurt (Main) Hbf • a journey heard from the passenger's position.
## Called by the Hbf simulation. No independent clock or global bus.
const Bank = preload("res://hbf/schall/bank.gd")
const Train = preload("res://hbf/schall/mainstern.gd")
const Hall = preload("res://hbf/schall/halle.gd")
const CONNECTIONS := ["kassel","gepaeck","fulda","flughafen","rhein"]
const AXIS := {"kassel":-3.78, "gepaeck":.0, "fulda":9.4, "flughafen":-16.5, "rhein":-9.76, "zwoelf":.13, "stadt":.13}

var _bank := Bank.new()
var _train := Train.new(_bank)
var _hall := Hall.new(_bank)
var _game
var _facade
var _active := false
var _failed := false
var _journey := false
var _clock := .0
var _stopped := .0
var _sent := false
var _line := ""
var _left := .0
var _next_pa := 2.85
var _index := -1
var _duck := 1.
var _conversation := 1.
var _hours := 20.
var _rng := RandomNumberGenerator.new()

func setup(game) -> void:
    _game = game
    _rng.seed = 60329
    # In isolation there need not be a city, other pieces or even sound.
    var host = get_parent()
    if host and "tor" in host:
        _facade = host.tor
    if host and "people" in host and host.people is Node:
        _hall.passengers = host.people
    _connect_mixer()

func _connect_mixer() -> bool:
    if is_instance_valid(_bank.mixer):
        return true
    if _failed or not _game or not "klang" in _game or not _game.klang or not "mix" in _game.klang:
        return false
    var mixer = _game.klang.mix
    if not is_instance_valid(mixer) or not mixer is Bank.Mixer or mixer.output == &"":
        return false
    _failed = not _bank.setup(mixer)
    return not _failed

func reset() -> void:
    _bank.stop()
    _train.reset()
    _hall.reset()
    _active = false
    _journey = false
    _clock = .0
    _stopped = .0
    _sent = false
    _line = ""
    _left = .0
    _next_pa = 2.85
    _index = -1
    _duck = 1.
    _conversation = 1.

func arrival() -> void:
    reset()
    _train.arrival()
    _hall.arrival()
    _journey = true

func _announce(key: String, p: Vector3) -> void:
    var source := Vector3.ZERO
    if key != "bord":
        # Pick an overhead horn, fixed for the duration of this call.
        # The stereo reverberant field continues between speaker rows.
        var shed := p.x < -54.
        var x := clampf(roundf(p.x/18.)*18.-2.,-47.,-6.)
        if shed:
            x = -58.-roundf(clampf((-58.-p.x)/14.375,.0,12.))*14.375
        var z: float = AXIS[key] if shed else clampf(roundf(p.z/9.07)*9.07,-9.07,9.07)
        source = Vector3(x,7.65 if shed else 5.86,z)
    _line = key
    _left = _bank.call_pa(key,source)
    _next_pa = _left + _rng.randf_range(19.,33.)

func _schedule(dt: float, p: Vector3, opening: float, cabin: float, busy: bool) -> void:
    _left = maxf(.0,_left-dt)
    if _left <= .0:
        _line = ""
    if _journey:
        _clock += dt
        if not _sent and _clock >= 1.63 and opening <= .001:
            _announce("bord",p)
            _sent = true
        if opening >= .96:
            _stopped += dt
        # The welcome follows the doors, never the invitation to sit in
        # an already parked train. Give someone rising a moment to step out.
        if _stopped > 1.86 and (cabin < .61 or _stopped > 7.8) and _left <= .0 and not busy:
            _journey = false
            _index = 0
            _announce("stadt",p)
        return
    if p.x > -.38:
        return
    _next_pa -= dt
    if _next_pa > .0 or busy or _left > .0:
        return
    if _index < 0:
        _announce("zwoelf",p)
        _index = 0
    else:
        _announce(CONNECTIONS[_index],p)
        _index = (_index+1)%CONNECTIONS.size()

func _density() -> float:
    if "city" in _game and _game.city and "weather" in _game.city and _game.city.weather:
        _hours = _game.city.weather.hours
    var midday := smoothstep(4.4,7.2,_hours)*(1.-smoothstep(20.8,24.,_hours))
    return .53+.47*midday

func tick(dt: float, local_player: Vector3, nose_x: float, speed: float, opening: float, riding: bool) -> void:
    if dt <= .0:
        return
    var p := local_player
    # The only acoustic opening to the street is the row of portals.
    # No voices through the long side walls, from above or underground.
    var width := 26.65 if p.x < -56. else 17.14
    if p.x > 18. or p.x < -239.25 or absf(p.z) > width or p.y > 6. or p.y < -.43:
        if _active:
            reset()
        return
    if not _connect_mixer() or _bank.mixer._pause:
        return
    _active = true
    var cabin := _train.cover(dt,p,nose_x,opening,riding)
    var shed := smoothstep(46.,68.,-p.x)
    var front := smoothstep(-1.88,1.24,p.x)
    var spill := 1.-smoothstep(11.9,18.,p.x)
    var gate_z := clampf(roundf(p.z/9.07),-1.,1.)*9.07
    var distance := Vector2(maxf(.0,p.x-.398),p.z-gate_z).length()
    var leak := (1.-smoothstep(3.,16.,distance))/(1.+distance*.329)
    var hall := lerpf(1.,.24*leak,front)
    var busy: bool = "funk" in _game and _game.funk and _game.funk.has_method("busy") and _game.funk.busy()
    var host = get_parent()
    busy = busy or _hall.talking() or (host and host.has_method("at_counter") and host.at_counter())
    _conversation = lerpf(_conversation,.29 if busy else 1.,1.-exp(-dt*9.))
    _bank.begin(dt,global_transform,p,spill,hall*(1.-.91*cabin)*_conversation)
    var aperture := _hall.doors(dt,p,_facade)
    hall += front*aperture*.58*leak
    var greeting := _journey and opening > .96 and _hall.reunion(dt,p,busy)
    _schedule(dt,p,opening,cabin,busy or greeting)
    var density := _density()*_hall.density(dt,p)
    var speaking := _line != ""
    var emphasis := smoothstep(.15,2.4,_left) if speaking else .0
    var target := 1.-(.47 if _line == "bord" else .335)*emphasis
    _duck = lerpf(_duck,target,1.-exp(-dt*(6. if _duck > target else 2.)))
    var open := 1.-.89*cabin
    var crowd := (.192-.058*shed) * (1.-.51*smoothstep(93.,170.,-p.x))
    var cover := hall * _duck * lerpf(.65,1.,_conversation)
    _bank.loop("menge",crowd*cover*open*density)
    _bank.loop("dach",(.047+.097*shed)*cover*(1.-.75*cabin))
    var glass := cabin*.065*hall + front*leak*(1.-aperture)*.064
    _bank.loop("scheibe",glass*_duck)
    _train.tick(p,nose_x,speed,opening,cover,riding)
    _hall.tick(dt,p,cabin,busy or speaking or greeting,density)

    # Dry and diffuse stems deliberately have different shadowing.
    # Beyond the glass the words give way to a dim, long reflection.
    if _line == "bord":
        _bank.board.volume_linear = maxf(.0001,.481*hall*_conversation*(.17+.83*cabin))
    elif speaking:
        var direct := .51 * (1.-.879*cabin) * (1.-.38*front) * hall
        var diffuse := (.103+.073*shed)*(1.-.657*cabin)*(hall+.137*leak*front)
        _bank.horn.volume_linear = maxf(.0001,direct*_conversation)
        _bank.tail.volume_linear = maxf(.0001,diffuse*_conversation)

func _exit_tree() -> void:
    _bank.release()
    _game = null
    _facade = null
