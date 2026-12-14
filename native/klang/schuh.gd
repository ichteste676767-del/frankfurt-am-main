extends RefCounted
## A contact starts one close, centred heel. The moving ball of the foot,
## grit, wet tread and the first returning sound have their own positions.
const Floor = preload("res://klang/schuhboden.gd")
const Bank = preload("res://klang/schuhbank.gd")
const Mixer = preload("res://klang/mischung.gd")

var bank := Bank.new()
var floor_at := Floor.new()
var accent := ""
var side := 0
var wet := .0
var _game
var _mix: Mixer
var _film
var _random := RandomNumberGenerator.new()
var _variant := 0
var _take := 0
var _carry := Vector2.ZERO
var _previous := Vector3.ZERO
var _shear := .0
var _body := ""
var _ball := Vector3.ZERO
var _front := .0
var _wall := PhysicsRayQueryParameters3D.new()

func setup(game, mix: Mixer, film) -> void:
    _game = game
    _mix = mix
    _film = film
    _random.seed = 6032913
    _wall.collision_mask = 1
    bank.setup(mix)

func clear() -> void:
    bank.clear()
    _carry = Vector2.ZERO
    _previous = Vector3.ZERO
    _shear = .0
    side = 0
    wet = .0
    _body = _game.player.subject

func move(dt: float) -> void:
    var player = _game.player
    if _body != player.subject:
        clear()
    if player.state == "swim":
        _carry = Vector2.ONE
    elif _carry != Vector2.ZERO:
        _carry = _carry.move_toward(Vector2.ZERO,dt*.025)
    _shear = move_toward(_shear,.0,dt*4.8)
    if player.state != "foot":
        _previous = Vector3.ZERO
        _shear = .0
        return
    var v: Vector3 = player.velocity
    v.y = .0
    var before := _previous.length()
    if before > 1.32 and dt > .0:
        var slowing := smoothstep(5.5,15.,(before-v.length())/dt)
        var corner := smoothstep(5.,13.,(_previous-v).length()/dt)
        var sideways := corner*(1.-smoothstep(.0,.08,v.length()-before))
        _shear = maxf(_shear, maxf(slowing,sideways)*smoothstep(1.32,3.8,before))
    _previous = v

func speaking() -> bool:
    if not "funk" in _game or not _game.funk or not _game.funk.busy():
        return false
    # Keep the contact and wall return once a greeting falls behind us.
    return not _game.funk.has_method("ducking") or _game.funk.ducking() > .3

# The signal already carries the precise sole point. Identify its side
# after the pose, including reverse walks and interrupted transfers.
func _foot(point: Vector3) -> int:
    _ball = point
    _front = .0
    var avatar = _game.player.avatar
    var grip = avatar.hold
    if not grip or grip.weight < .45 or not "matrices" in avatar:
        return 1-side
    var closest := .017
    var found := 1-side
    for i in 2:
        var heel: Vector3 = grip.heel_at(avatar.matrices,i)
        var toe: Vector3 = grip.toe_at(avatar.matrices,i)
        var contact: Vector3 = avatar.global_transform*heel.lerp(toe,grip.toes[i])
        var d := contact.distance_squared_to(point)
        if d < closest:
            closest = d
            found = i
            _ball = point.lerp(avatar.global_transform*toe,.78)
            _front = smoothstep(.10,.52,grip.toes[i])
    return found

func _water(landing: bool, pace: float) -> float:
    var carry := _carry[side]
    if landing:
        carry = maxf(_carry.x,_carry.y)
    # A wet jacket must not turn every dry floor into a puddle. Each
    # shoe loses its own film on the first few contacts under shelter.
    var fresh := floor_at.water
    var pool := floor_at.pool
    var trail := maxf(carry*.55, minf(1.,fresh*.84+pool*.28))
    if floor_at.detail == "matte":
        trail *= .46
    _carry[side] = trail
    if landing:
        _carry[1-side] = trail
    var transfer := carry*(.074 if floor_at.detail == "matte" else .195)
    var rain: float = minf(fresh,_game.city.weather.rain)
    var spray := fresh*(.12+.09*pace)+pool*(.39+.12*pace)+.22*rain
    return minf(.74,maxf(transfer,spray))

func strike(point: Vector3, speed: float, surface: String, landing: bool) -> void:
    var player = _game.player
    if player.subject != _body:
        clear()
    floor_at.sample(_game,_film,point,surface,true)
    side = _foot(point)
    var strength := smoothstep(.42,5.85,speed)
    var light: bool = player.subject == "jessi"
    var gain := (.112+.105*strength)*_random.randf_range(.932,1.016)
    var pitch := (1.055 if light else .963) * (1.013 if side else .989) * _random.randf_range(.973,1.032)
    if speed < 1.1 and not landing:
        gain *= lerpf(.42,1.,smoothstep(.26,1.1,speed))
    if landing:
        gain *= 1.17
        pitch *= .925
    if speaking():
        gain *= .76
    _variant = (_variant+_random.randi_range(1,4))%5
    _take = (_take+_random.randi_range(1,3))%4
    var heel := .29 if floor_at.detail == "matte" and bank.ready() else 1.
    # A shoe already rolling onto the ball has less heel to drop and a
    # shorter, firmer transfer. Preserve a whole-body jump landing.
    var front := .0 if landing else _front
    heel *= 1.025-.14*front
    _mix.play(floor_at.material+str(_variant),gain*heel,pitch)
    wet = _water(landing,strength)
    if wet > .023:
        _mix.play("nass"+str(_take),gain*wet,pitch*_random.randf_range(.89,1.07))
    if not bank.ready():
        return
    accent = "absatz" if light else "sohle"
    var level := .47
    var roll := pitch*lerpf(.97,1.16,smoothstep(1.34,3.12,speed))
    if landing:
        accent = "landung"
        level = 1.08
        roll = pitch
    elif floor_at.detail != "":
        accent = floor_at.detail
        level = .79 if accent == "matte" else .72
    elif _shear > .37:
        accent = "brems"
        level = .44+.25*_shear
        _shear = .0
    elif speed > 2.81:
        accent = "lauf"
        level = .58
        roll = pitch*lerpf(.91,1.13,strength)
    elif floor_at.material in ["gras","kies"]:
        level = .32
    level *= 1.+.21*front
    roll *= 1.+.155*front
    bank.play(accent+str(_take),gain*level,roll,_ball+Vector3.UP*.053)
    if floor_at.room != "":
        bank.play(floor_at.room+str(_take),gain*floor_at.reflection,pitch)
    elif floor_at.outdoors and floor_at.material not in ["gras","kies"] and not speaking():
        _reflect(point,gain,pitch)

# One short reflection from the nearer solid flank of the street. Cast
# only on contact. Do not mix the entire street, dialogue or music through
# this effect. A plaza with open sides has no wall return.
func _reflect(point: Vector3, gain: float, pitch: float) -> void:
    if not Engine.is_in_physics_frame() or not _game.player.avatar is Node3D:
        return
    var avatar: Node3D = _game.player.avatar
    var space := avatar.get_world_3d().direct_space_state
    var axis := avatar.global_basis.x.normalized()
    var nearest := 10.
    var source := Vector3.INF
    _wall.from = point+Vector3.UP*1.17
    for sign_ in [-1.,1.]:
        _wall.to = _wall.from+axis*sign_*nearest
        var hit := space.intersect_ray(_wall)
        if hit.is_empty() or absf(hit.normal.y) > .54:
            continue
        nearest = _wall.from.distance_to(hit.position)
        source = hit.position
    if source.is_finite():
        var level := .31*(1.-smoothstep(1.,10.,nearest))
        var delay := clampi(roundi((nearest-1.)/2.),0,3)
        bank.play("wand"+str(delay),gain*level,pitch,source)
