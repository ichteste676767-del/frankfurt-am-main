extends Node3D
## Wohnung 45 • Driven by the transport controller's simulation clock.
## Positions are in world metres except for sources attached to the lift.
const Sources = preload("res://turmklang/quellen.gd")
const Zone = Sources.Zone
const CENTRE := Vector3(-270.8, 179.1, -435.7)
const HEIGHTS := [0.,179.1,198.]
const TAP := Vector3(-5.76,.885,-2.16)
const FRIDGE := Vector3(11.98,.61,-3.04)
const FIRE := Vector3(-12.12,.777,5.87)
const WIND := Vector3(.9261,.0,.3773) # Mean horizontal drift in regen.gdshader.
const SPEAKER := Vector3(.33,2.13,-.22)
const RAIL := Vector3(.0,2.31,-.11)
const ACTIONS := {
    "light": ["schalter",.173], "sleep": ["decke",.156],
    "sofa": ["polster",.135], "doorbell": ["glocke",.239]
}

var _game
var _bank := Sources.new()
var _failed := false
var _awake := false
var _foreground := false
var _duck := 1.
var _clock := .0
var _opening := -1.
var _coupling := .0
var _riding := false
var _up := true
var _height := .0
var _peak := .0
var _speed := .0
var _braking := false
var _passed := false
var _destination := 0
var _announce := -1
var _delay := .0
var _speech := .0
var _water := false
var _cool := false
var _thermostat := 13.
var _last_hour := -1.
var _next_road := 5.3
var _next_ping := 8.
var _next_drop := .35
var _hanger := .0
var _asleep := false

func setup(game) -> void:
    _game = game

func foreground(busy: bool) -> void:
    _foreground = busy

func _connect_sound() -> bool:
    if is_instance_valid(_bank.mixer):
        return _bank.mixer._active and not _bank.mixer._pause
    if _failed or not _game or not "klang" in _game or not _game.klang or not "mix" in _game.klang:
        return false
    var mix = _game.klang.mix
    if not mix is Sources.Mixer or not mix._active or mix._pause:
        return false
    if not _bank.strikes.is_empty():
        _bank.release()
    _failed = not _bank.attach(mix)
    return not _failed

func _listen(p: Vector3) -> void:
    _bank.ears = p + Vector3.UP*1.52
    if "camera" in _game and _game.camera:
        _bank.offset = _game.camera.global_position - _bank.ears

func _busy() -> bool:
    if _foreground:
        return true
    if "state" in _game.player and _game.player.state in ["klavier","drive"]:
        return true
    if "funk" in _game and _game.funk and _game.funk.busy():
        return true
    return false

func _door(key: String, p: Vector3, level: float) -> void:
    _bank.strike(key, Zone.DOOR, p, level, 11., _bank.rng.randf_range(.967,1.032))

func event(kind: String, at: Vector3, index: int) -> void:
    if not _game or not _game.player or not at.is_finite():
        return
    var p: Vector3 = _game.player.global_position
    if Vector2(p.x-CENTRE.x,p.z-CENTRE.z).length_squared() > 24.*24.:
        return
    if p.distance_squared_to(at) > 33.*33. or not _connect_sound():
        return
    _listen(p)
    _awake = true
    match kind:
        "call":
            _bank.strike("ruf",Zone.NEAR,at,.184,6.)
        "select":
            _bank.strike("wahl",Zone.NEAR,at,.172,7.)
        "error":
            _bank.strike("fehler",Zone.NEAR,at,.121,6.)
        "open":
            if _coupling <= .0:
                _door("entriegeln",RAIL,.184)
        "close":
            _door("einkuppeln",RAIL,.18)
        "reverse":
            _door("umkehr",RAIL,.199)
            _coupling = .16
        "start":
            _bank.strike("schuetz",Zone.CAR,Vector3(-.72,2.39,-1.89),.228)
        "arrive":
            _bank.strike("halt",Zone.CAR,Vector3(-.28,.11,-1.07),.19)
            _bank.strike("auf" if _up else "ab",Zone.SPEAKER,SPEAKER,.146)
            # A passenger hears the floor. A car called to the same floor
            # just opens, without announcing its address to the whole hall.
            if _riding and not _busy():
                _announce = index if index >= 0 and index <= 2 else _destination
                _delay = .526
        "water":
            _water = index != 0
            _bank.strike("hahn" if _water else "nachlauf",Zone.HOME,at,.204,14.)
        "coffee":
            _bank.strike("kaffee",Zone.HOME,at,.189,15.)
        "cup":
            var glass := index == 1
            _bank.strike("glas" if glass else "tasse",Zone.HOME,at,.19 if glass else .197,
                12.,_bank.rng.randf_range(.932,1.067))
        "drink":
            if index == 1:
                _bank.strike("giessen",Zone.HOME,at,.153,12.)
            else:
                _bank.strike("schluck",Zone.HOME,at,.104,4.,_bank.rng.randf_range(.96,1.06))
        "wardrobe":
            # Opening the wardrobe has weight. Paging through the clothes
            # only moves the hangers, even with repeated key presses.
            if _hanger < 1.47:
                var opening := _hanger <= .0
                _bank.strike("schrank" if opening else "stoff",Zone.HOME,at,
                    .153 if opening else .105,12.,_bank.rng.randf_range(.89,1.12))
                _hanger = 1.62
        _:
            if ACTIONS.has(kind):
                var cue: Array = ACTIONS[kind]
                var pitch := _bank.rng.randf_range(.958,1.046)
                _bank.strike(cue[0],Zone.HOME,at,cue[1],32. if kind=="doorbell" else 15.,
                    1. if kind=="doorbell" else pitch)

func _doors(dt: float, opening: float) -> void:
    _coupling = maxf(.0,_coupling-dt)
    var rate := .0
    if _opening >= .0:
        rate = absf(opening-_opening)/dt
        if opening >= .999 and _opening < .999:
            _door("offen",RAIL,.177)
        elif opening <= .001 and _opening > .001:
            _door("dicht",Vector3(.0,.97,.0),.262)
    _opening = opening
    var roll := smoothstep(.015,1.43,rate)
    var rail := _bank.frame*RAIL
    var gain := _bank.zones[Zone.DOOR]*Sources.range_gain(_bank.ears.distance_to(rail),10.5)
    _bank.bed("rollen",dt,.141*sqrt(roll)*gain,24.,.66+.49*roll,rail)

func _shaft(y: float, v: float, dt: float) -> void:
    # Space accelerates the ride, but the motor readout keeps physical
    # m/s. Predict acoustic crossings in elapsed playback seconds.
    var sweep := absf(y-_height)/dt
    var fast := sweep > maxf(4.,v*1.65)
    # Upper and lower shoes pass each splice separately, even at crawling
    # speed. Use the crossed section of rail, never a timer or floor count.
    for pair in (1 if fast else 2):
        var shift := .17 + 2.19*pair
        var section := floori((y+shift)/11.94)
        if section == floori((_height+shift)/11.94):
            continue
        var side := 1.29 if section%2 else -1.29
        var pos := Vector3(side,.19+pair*2.08,-1.35)
        var strength := (.057 if pair else .083)*smoothstep(.15,8.,v)
        if fast:
            strength *= .67
        _bank.strike("stoss_a" if pair else "stoss_b",Zone.CAR,pos,
            strength*_bank.rng.randf_range(.64,1.05),8.,_bank.rng.randf_range(.86,1.14))
    var opposite := (99.-y)*(1. if _up else -1.)
    var pitch := clampf(.72+.025*sweep,.84,1.53)
    if not _passed and (_height < 99.) == _up and opposite <= sweep*.525/pitch:
        _passed = true
        _bank.strike("begegnung",Zone.CAR,Vector3(-.99,1.32,-2.41),.143,9.,pitch)
    # Release the suspension's voice just before the car settles. Both
    # the long journey and 45 to 50 can use different speed profiles.
    var remaining := absf(HEIGHTS[_destination]-y)
    if not _braking and _peak > 1. and v < _peak*.86 and remaining < maxf(.47,sweep*.37):
        _braking = true
        var brake_pitch := (1. if _up else .93)*(1.17 if fast else 1.)
        _bank.strike("seufzen",Zone.CAR,Vector3(.67,2.32,-1.95),.136,10.,brake_pitch)

func _travel(dt: float, level: int, goal: int, riding: bool, v: float, busy: bool) -> void:
    var y := _bank.frame.origin.y
    if riding:
        if not _riding:
            _up = goal > level
            _peak = .0
            _braking = false
            _passed = false
            _announce = -1
        else:
            if absf(y-_height) > .001:
                _up = y > _height
            _shaft(y,v,dt)
        _peak = maxf(_peak,v)
    _destination = clampi(goal,0,2)
    _height = y
    _riding = riding
    _speech = maxf(.0,_speech-dt)
    if _announce >= 0:
        _delay -= dt
        if busy:
            _announce = -1
        elif _delay <= .0:
            var line := "etage"+str(_announce)
            _bank.strike(line,Zone.SPEAKER,SPEAKER,.36,11.)
            _speech = _bank.clips[line].get_length()
            _announce = -1
    var shade := 1.-.39*smoothstep(.0,.36,_speech)
    _speed = lerpf(_speed, v if riding else .0, 1.-exp(-dt*12.))
    var load := clampf(_speed/15.,.0,1.4)
    var car := _bank.zones[Zone.CAR]*shade
    _bank.bed("luft",dt,.063*car,6.,1.,_bank.frame*Vector3(-.37,2.36,-1.96))
    _bank.bed("zug",dt,.131*smoothstep(.0,.62,load)*car,10.,
        (.593+.561*load)*(1. if _up else .96),_bank.frame*Vector3(.24,.09,-1.77))
    # A shorter column of air at the ends of the shaft shifts the
    # resonance before the traction motor has quite changed speed.
    var terminal := 1.-smoothstep(.0,49.,minf(y,198.-y))
    _bank.bed("schacht",dt,.111*smoothstep(.08,1.13,load)*car,6.,.751+.29*load+.132*terminal)

func _inside(dt: float, local: Vector3, home: float, night: float) -> void:
    _thermostat -= dt*home
    if _thermostat <= .0:
        _cool = not _cool
        _thermostat = _bank.rng.randf_range(24.,51.)
        _bank.strike("relais",Zone.HOME,CENTRE+FRIDGE,.077,7.,.85 if _cool else .98)
    var kitchen := Sources.range_gain(local.distance_to(FRIDGE),10.) if _cool else .0
    _bank.bed("kuehlung",dt,.051*kitchen*home,2.,1.,CENTRE+FRIDGE)
    var tap := Sources.range_gain(local.distance_to(TAP),16.) if _water else .0
    _bank.bed("strahl",dt,.152*tap*Sources.partition(local,TAP)*home,12.,1.,CENTRE+TAP)
    var hearth := Sources.range_gain(local.distance_to(FIRE),7.2)*Sources.partition(local,FIRE)
    _bank.bed("kamin",dt,.061*hearth*home,5.,.97,CENTRE+FIRE)
    _next_ping -= dt*home
    if _next_ping <= .0:
        _next_ping = _bank.rng.randf_range(13.,35.)
        var at := FIRE if hearth > .13 else Vector3(_bank.rng.randf_range(-6.,6.),2.98,14.01)
        _bank.strike("glasrand",Zone.HOME,CENTRE+at,.067-.013*night,9.,_bank.rng.randf_range(.58,.93))

func _skyline(dt: float, local: Vector3, home: float, roof: float, hours: float, rain: float) -> void:
    var night := 1.-smoothstep(4.7,8.,hours)*(1.-smoothstep(19.2,23.95,hours))
    _inside(dt,local,home,night)
    var r := Vector2(local.x,local.z).length()
    var glass := smoothstep(6.6,15.1,r)
    var direction := Vector3(local.x,.0,maxf(-3.55,local.z)).normalized()
    var pane := CENTRE+direction*15.51+Vector3.UP*1.72
    var breeze := .79+.14*sin(.54*_clock)+.11*sin(.188*_clock+.53)+.07*sin(1.27*_clock)
    var open_air := smoothstep(4.1,13.6,r)
    var field := roof*(.7+.3*open_air)+home*(.11+.42*glass)
    # Wind shadow of the 4.29 m service core. The 48 joints in the
    # parapet whistle a little more when one comes into line with the ear.
    var downwind := local.dot(WIND)
    var across := absf(local.x*WIND.z-local.z*WIND.x)
    var shadow := smoothstep(2.,5.,downwind)*(1.-smoothstep(2.8,6.4,across))
    shadow *= 1.-smoothstep(7.,15.,downwind)
    var wind := roof*breeze*(.42+.58*open_air)*(1.-.57*shadow)
    _bank.zones[Zone.DISTANT] = field
    var rush := exp(-pow((hours-7.9)/1.64,2.))+exp(-pow((hours-17.5)/1.83,2.))
    _bank.bed("horizont",dt,field*(.096-.041*night+.021*rush),2.6,.93+.077*rush)
    _bank.bed("dach",dt,wind*(.116+.054*rain),3.7,.87+.161*breeze)
    var rim := Vector3(local.x,.0,local.z).normalized()*14.46
    var seam := .88+.12*cos(48.*atan2(local.x,local.z)) if roof > .0 else .0
    _bank.bed("fuge",dt,.082*wind*open_air*seam,7.,.88+.23*breeze,CENTRE+rim+Vector3.UP*21.59)
    var wet := rain*(.94-.19*direction.dot(WIND))
    _bank.bed("tropfen",dt,(.018+.088*glass)*wet*home,4.,1.,pane)
    _next_drop -= dt*wet*home*glass
    if _next_drop <= .0:
        _next_drop = _bank.rng.randf_range(.3,1.37)
        var pos := CENTRE+direction.rotated(Vector3.UP,_bank.rng.randf_range(-.24,.24))*15.53
        pos.y += _bank.rng.randf_range(.61,3.38)
        _bank.strike("perle",Zone.HOME,pos,.086*rain,7.,_bank.rng.randf_range(.76,1.21))
    # No bells after a time jump, sleep, reset or while time is frozen.
    if not _asleep and _last_hour >= .0 and hours > _last_hour and hours-_last_hour < .002 and hours >= 7. and hours < 22.:
        if floori(hours*4.) != floori(_last_hour*4.) and field > .14:
            _bank.strike("viertel",Zone.DISTANT,Vector3(237.93,30.,-534.85),.108,.0)
    _last_hour = hours
    _next_road -= dt*minf(1.,field*2.5)*(.87-.46*night+.2*rush)
    if _next_road <= .0:
        _next_road = _bank.rng.randf_range(23.,47.)
        _bank.strike("ferne",Zone.DISTANT,CENTRE+Vector3(-14.,-41.,68.),.105,.0,
            _bank.rng.randf_range(.87,1.09))

func tick(dt: float, level: int, goal: int, threshold: Transform3D, opening: float, riding: bool, speed: float, indoors: bool) -> void:
    if dt <= .0 or not _game or not _game.player:
        return
    var p: Vector3 = _game.player.global_position
    var local := p-CENTRE
    var distance2 := local.x*local.x+local.z*local.z
    var street := p.y < 4. and not riding and p.distance_squared_to(threshold.origin) > 12.*12.
    if distance2 > 24.*24. or p.y < -1.5 or p.y > 203. or street:
        if _awake:
            reset()
        if distance2 > 96.*96. and is_instance_valid(_bank.mixer):
            _bank.release()
        return
    if not _connect_sound():
        return
    _awake = true
    _listen(p)
    _clock = fposmod(_clock+dt,86400.)
    _hanger = maxf(.0,_hanger-dt)
    _bank.frame = threshold
    var door := threshold.inverse()*p
    var near := 1.-smoothstep(2.6,4.6,absf(door.y))
    var cabin := near*(1.-smoothstep(-.44,.36,door.z))
    cabin *= (1.-smoothstep(1.19,1.57,absf(door.x)))*smoothstep(-3.14,-2.56,door.z)
    if riding:
        cabin = 1.
    var baffle := 1.-.89*(1.-cabin)*(1.-smoothstep(-.49,.47,door.z))
    var mouth := sqrt(clampf(opening,.0,1.))
    var leak := cabin+(1.-cabin)*(.024+.69*mouth)
    var level_gain := near*Sources.range_gain(door.length(),10.2)
    var outside := 1.-cabin*(.993-.69*mouth)
    var home := outside if indoors and not riding else .0
    var roof := outside if not riding and absf(p.y-198.) < 3.8 else .0
    var busy := _busy()
    if "wohnung" in _game and _game.wohnung:
        var flat = _game.wohnung
        # Follow the pose itself through the time lapse. Ring once only
        # after a completed sleep, never on a clock edit, cancel or warp.
        if "ruhe" in flat and flat.ruhe:
            var rest = flat.ruhe
            if _asleep and not rest.sleeping and rest.active and rest.rested and indoors:
                _bank.strike("wecker",Zone.HOME,CENTRE+Vector3(-9.884,.624,-1.44),.132,8.)
            _asleep = rest.sleeping
            if _asleep:
                home *= 1.-.65*rest.actor.sleeping
        if "gast" in flat and flat.gast:
            busy = busy or flat.gast.active
        if "fluegel" in flat and flat.fluegel:
            busy = busy or flat.fluegel.active
        if "flat" in flat:
            flat = flat.flat
        if flat and "water_running" in flat:
            _water = flat.water_running
        if flat and "record_playing" in flat:
            busy = busy or flat.record_playing
    _duck = lerpf(_duck,.237 if busy else 1.,1.-exp(-dt*(13. if busy else 2.55)))
    _bank.zones[Zone.NEAR] = .66+.34*_duck
    _bank.zones[Zone.CAR] = level_gain*leak*_duck*baffle
    _bank.zones[Zone.DOOR] = near*(.46+.54*_duck)*baffle
    _bank.zones[Zone.SPEAKER] = near*leak*_duck*baffle
    _bank.zones[Zone.HOME] = home*(.32+.68*_duck)
    _doors(dt,opening)
    _travel(dt,level,goal,riding,absf(speed),busy)
    var hours := 20.
    var rain := .0
    if "city" in _game and _game.city and _game.city.weather:
        hours = _game.city.weather.hours
        rain = _game.city.weather.rain
    _skyline(dt,_bank.ears-CENTRE,home*_duck,roof*_duck,hours,rain)
    _bank.tick(dt)

func reset() -> void:
    _bank.stop()
    _awake = false
    _foreground = false
    _duck = 1.
    _clock = .0
    _opening = -1.
    _coupling = .0
    _riding = false
    _up = true
    _peak = .0
    _speed = .0
    _braking = false
    _passed = false
    _hanger = .0
    _asleep = false
    _announce = -1
    _speech = .0
    _water = false
    _cool = false
    _thermostat = 13.
    _last_hour = -1.
    _next_road = 5.3
    _next_ping = 8.
    _next_drop = .35

func _exit_tree() -> void:
    _bank.release()
    _game = null
