extends RefCounted
## Small, separated scenes at ear height. Local Hbf metres, +X towards
## Kaiserstraße. No dependency on geometry or NPC packages being installed.
const Bank = preload("res://hbf/schall/bank.gd")
const GATES := [-9.07, .0, 9.07]
const COUNTERS := [
    Vector3(-18.,1.24,-12.56), Vector3(-18.,1.24,12.56),
    Vector3(-36.,1.24,-12.56), Vector3(-36.,1.24,12.56)]
const TRADE := ["dampf", "papier", "drucker", "wein"]
const ORDERS := [["kranz","kaffee"], ["kiosk","lesen"], ["auskunft","karte"], ["bembel","glas"]]
const TRACK_CHAT := ["hier","koffer","eile","telefon"]
const HALL_CHAT := ["uhr","eile","koffer","hier"]
const GATE_CHAT := ["platz","taxi","telefon","uhr"]

var _audio: Bank
var _rng := RandomNumberGenerator.new()
var _time := .0
var _next_chat := .0
var _next_case := .0
var _next_rail := .0
var _next_shop := .0
var _shop_time := Vector4.ZERO
var _shop_count := Vector4i.ZERO
var _order := -1
var _answer := .0
var _chat := 0
var _case := 0
var _rail := 0
var _phase := Vector3.ZERO
var _seen_gate := false
var _last_p := Vector3.INF
var _direction := 1.
var _gate_wait := Vector3.ZERO
var passengers
var _greeting := 0
var _reply := .0
var _last_actor := 0
var _scan := .0
var _mass := 1.
var _target := 1.

func _init(bank: Bank) -> void:
    _audio = bank
    _rng.seed = 604871
    reset()

func reset() -> void:
    _time = .0
    _next_chat = _rng.randf_range(3.,6.)
    _next_case = _rng.randf_range(.89,2.1)
    _next_rail = _rng.randf_range(6.,12.)
    _next_shop = .0
    _shop_time = Vector4.ZERO
    _order = -1
    _seen_gate = false
    _phase = Vector3.ZERO
    _gate_wait = Vector3.ZERO
    _last_p = Vector3.INF
    _greeting = 0
    _reply = .0
    _last_actor = 0
    _scan = .0
    _mass = 1.
    _target = 1.

func arrival() -> void:
    _greeting = 1

func _live() -> bool:
    return is_instance_valid(passengers) and "people" in passengers and not passengers.people.is_empty()

func density(dt: float, p: Vector3) -> float:
    # Estimate a local crowd on a slow clock. Distant voices still come
    # through the open roof bays when the nearby platform is deserted.
    if not _live():
        return 1.
    _scan -= dt
    if _scan <= .0:
        _scan = .214
        var nearby := .0
        for g in passengers.people:
            if is_instance_valid(g) and not g.in_coach:
                nearby += 1.-smoothstep(20.,338.,p.distance_squared_to(g.position))
        _target = .611+.538*(1.-exp(-.173*nearby))
    _mass = lerpf(_mass,_target,1.-exp(-dt*2.7))
    return _mass

func talking() -> bool:
    return _live() and "chat" in passengers and passengers.chat and passengers.chat.speaker != null

# The girl carrying flowers catches sight of her friend as she steps down.
# Their conversation belongs to them, not to the PA timer. If the actors
# are absent or have not disembarked we leave the moment unscored.
func reunion(dt: float, p: Vector3, busy: bool) -> bool:
    if _greeting == 0 or not _live() or not "cast" in passengers:
        return false
    var a = passengers.cast.get("mara")
    var b = passengers.cast.get("jule")
    if not is_instance_valid(a) or not is_instance_valid(b) or b.in_coach:
        return false
    if busy or a.position.distance_squared_to(p)>196. or a.position.distance_squared_to(b.position)>36.:
        _greeting = 0
        return false
    _reply -= dt
    if _reply <= .0:
        if _greeting == 3:
            _greeting = 0
            return false
        var who = a if _greeting == 1 else b
        var key := "mara" if _greeting == 1 else "jule"
        var pitch := .967 if _greeting == 1 else 1.079
        # These raised voices arrive along the open front doorway. Applying
        # the diffuse crowd's glazing loss as well hides the first call.
        var gain := .512 if _greeting == 1 else .371
        _audio.hit(key,who.position+Vector3.UP*1.52,gain,24.,pitch,Vector3.ZERO,false,who)
        _reply = _audio.clips[key].get_length()/pitch-.52
        _greeting += 1
    return true

# Read actual door strokes when available. The standalone scene also
# works without the facade and uses the same three approach sensors.
func doors(dt: float, p: Vector3, facade) -> float:
    var actual: bool = is_instance_valid(facade) and "_phase" in facade and facade._phase is Vector3
    # The current facade supplies its own belt sound. Standalone scenes
    # without that optional sound use this bank's paired gate samples.
    var rollers: bool = actual and "_rollers" in facade and not facade._rollers.is_empty()
    var x := absf(p.x-.398)
    var opening := .0
    var speed := .0 if not _last_p.is_finite() else (p.x-_last_p.x)/dt
    if absf(speed) > .27:
        _direction = signf(speed)
    for i in 3:
        var z := absf(p.z-GATES[i])
        var next: float
        if actual:
            next = facade._phase[i]
        else:
            var fast := smoothstep(2.18,5.63,-speed*signf(p.x-.398))
            if x < 3.14+2.58*fast and z < 2.18:
                _gate_wait[i] = .98
            else:
                _gate_wait[i] = maxf(.0,_gate_wait[i]-dt)
            next = move_toward(_phase[i],1. if _gate_wait[i] > .0 else .0,dt*1.07)
        if _seen_gate and x < 13. and not rollers:
            var at := Vector3(.398,2.66,GATES[i])
            if _phase[i] <= .001 and next > .001:
                _audio.hit("portal_auf",at,.204,14.,1.05)
            if _phase[i] >= .999 and next < .999:
                _audio.hit("portal_zu",at,.18,14.,.92)
        _phase[i] = next
        opening = maxf(opening,smoothstep(.0,.82,next)*(1.-smoothstep(1.69,5.29,z)))
    _seen_gate = true
    _last_p = p
    return opening

func _trade(p: Vector3, quiet: bool) -> void:
    if _order >= 0 and _time >= _answer:
        var point: Vector3 = COUNTERS[_order]
        if quiet and p.distance_squared_to(point) < 70.56:
            return
        if p.distance_squared_to(point) < 70.56:
            var who := (_shop_count[_order]-1)%2
            _audio.hit(ORDERS[_order][who],point+Vector3.UP*.43,.181,12.4,_rng.randf_range(.973,1.04),Vector3.ZERO,true)
        _order = -1
    if _time < _next_shop or p.x < -52.:
        return
    var nearest := 14.8*14.8
    var index := -1
    for i in 4:
        var d := p.distance_squared_to(COUNTERS[i])
        if _time >= _shop_time[i] and d < nearest:
            nearest = d
            index = i
    if index < 0:
        return
    _next_shop = _time+_rng.randf_range(5.4,8.7)
    _shop_time[index] = _time+_rng.randf_range(14.,25.)
    _shop_count[index] += 1
    _audio.hit(TRADE[index],COUNTERS[index],.222,21.,_rng.randf_range(.934,1.071),Vector3.ZERO,true)
    _order = index
    _answer = _time + _rng.randf_range(2.38,3.2)
    _next_chat = maxf(_next_chat,_answer+3.1)

func _traveller(p: Vector3, suitcase: bool):
    var best := 14.*14. if suitcase else 8.6*8.6
    var actor
    for g in passengers.people:
        if not is_instance_valid(g) or not g.visible or g.in_coach or g.exiting or g.listen > .0:
            continue
        var d: float = p.distance_squared_to(g.position)
        if d > best:
            continue
        if suitcase:
            if g.figure.prop != "roll" or g.velocity.length_squared() < .32:
                continue
        elif d < 5.29 or g.uid == _last_actor or (g.task != "call" and g.talking < .24 and not g.companion):
            continue
        best = d
        actor = g
    return actor

func _luggage(p: Vector3) -> void:
    if _live():
        var actor = _traveller(p,true)
        if actor:
            _audio.hit("rolle"+str(_case%2),actor.position+Vector3.UP*.13,.204,16.,1.,Vector3.ZERO,true,actor,true)
            _case += 1
        else:
            _next_case = _time+.715
        return
    # A suitcase rolls towards the listener in one of the passenger
    # lanes, passing on the opposite side to the train on Gleis 12.
    var side := -1. if p.x < -74. or _case%2 == 0 else 1.
    var z := clampf(p.z+side*2.08, -14.6, 14.6)
    if p.x < -74. and absf(p.z) < 6.:
        z = clampf(z,-4.88,1.45)
    var dir := -_direction
    var x := clampf(p.x-3.98*dir,-230.,-.89)
    var height := .14 + .92*smoothstep(48.,56.,-x)
    var point := Vector3(x,height,z)
    var motion := Vector3(1.45*dir,.0,.0)
    _audio.hit("rolle"+str(_case%2),point,.177,15.4,_rng.randf_range(.91,1.13),motion,true)
    _case += 1

func _conversation(p: Vector3) -> void:
    if _live():
        var actor = _traveller(p,false)
        if not actor:
            _next_chat = _time+1.23
            return
        _last_actor = actor.uid
        var woman: bool = actor.person_id in ["studentin","tuch","buero","gruen","pulli","jogger","oma"]
        var line := "uhr" if woman else "telefon"
        if actor.task != "call":
            if p.x < -67.:
                line = "eile" if woman else "koffer"
            elif p.x > -15.:
                line = "platz" if woman else "taxi"
            elif not woman:
                line = "hier"
        _audio.hit(line,actor.position+Vector3.UP*1.54,.166,13.,_rng.randf_range(.93,1.08),Vector3.ZERO,true,actor)
        return
    var words := TRACK_CHAT if p.x < -68. else (HALL_CHAT if p.x < -12. else GATE_CHAT)
    var side := 1. if _chat%2 == 0 else -1.
    var z := clampf(p.z+side*_rng.randf_range(2.7,4.7),-14.4,14.4)
    if p.x < -72. and absf(p.z) < 6.:
        z = clampf(p.z-3.5,-4.92,1.35)
    var point := Vector3(clampf(p.x+_direction*2.8,-222.,-1.),1.54+.92*smoothstep(48.,56.,-p.x),z)
    _audio.hit(words[_chat%4],point,.147,12.7,_rng.randf_range(.935,1.082),Vector3.ZERO,true)
    _chat += 1

func tick(dt: float, p: Vector3, cabin: float, quiet: bool, density: float) -> void:
    if p.x > .65 or cabin > .67:
        return
    _time += dt
    _trade(p,quiet)
    if _time >= _next_case:
        _next_case = _time+_rng.randf_range(5.7,12.8)/density
        _luggage(p)
    if _time >= _next_chat and not quiet and _order < 0:
        _next_chat = _time+_rng.randf_range(8.7,18.3)/density
        _conversation(p)
    if p.x < -53. and _time >= _next_rail:
        _next_rail = _time+_rng.randf_range(10.3,20.7)
        var at := Vector3(p.x-_rng.randf_range(4.,14.),1.18, -9.14 if _rail%2 == 0 else 14.7)
        _audio.hit("neben"+str(_rail%2),at,.31,55.,_rng.randf_range(.84,1.129),Vector3.ZERO,true)
        _rail += 1
