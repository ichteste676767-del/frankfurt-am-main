extends RefCounted
## Keep a few close pedestrians between the broad crowd scans. Pressure
## follows their rendered stride. Offscreen and bag/phone takes fall back
## to distance travelled, never to the listener's walking clock.
const Shoes = preload("res://klang/schuh.gd")
const Floor = preload("res://klang/schuhboden.gd")
const Mixer = preload("res://klang/mischung.gd")
const NEAR := 3
const MAX_RANGE := 6.8

class Track:
    var actor
    var last: Vector3
    var distance := .0
    var pressure := Vector2.ONE
    var age := .0
    var brushed := false
    var cuff: AudioStreamPlayer3D
    var cuff_clip: AudioStream
    var pitch := 1.
    var style := "sohle"
    var variant := 0

    func _init(person) -> void:
        actor = person
        last = actor.global_position
        var n := absi(int(actor.uid))
        distance = .042*(n%7)
        pitch = [.883, .941, 1.042, 1.146, .989][n%5]
        style = ["lauf","sohle","absatz","absatz","sohle"][n%5]
        variant = n%5

var tracks: Array[Track] = []
var _floor := Floor.new()
var _ray := PhysicsRayQueryParameters3D.new()
var _cloth := .0
var _rng := RandomNumberGenerator.new()
var _game
var _mix: Mixer
var _shoe: Shoes

func setup(game, mix: Mixer, shoe: Shoes) -> void:
    _game = game
    _mix = mix
    _shoe = shoe
    _ray.collision_mask = 1
    _rng.seed = 604186

func clear() -> void:
    tracks.clear()
    _cloth = .0

func _consider(nearest: Array, actor, p: Vector3) -> void:
    var d := p.distance_squared_to(actor.global_position)
    if d > MAX_RANGE*MAX_RANGE or actor.velocity.length_squared() < .18:
        return
    var index := 0
    for other in nearest:
        if d < p.distance_squared_to(other.global_position):
            break
        index += 1
    if index < NEAR:
        nearest.insert(index,actor)
        if nearest.size() > NEAR:
            nearest.pop_back()

func locate(p: Vector3, street: Array) -> void:
    var nearest := []
    for actor in street:
        _consider(nearest,actor,p)
        # Leben.nearby is already sorted by distance.
        if nearest.size() == NEAR:
            break
    # The travellers have their own population, separate from Leben.
    if p.x < -830. and p.z > 97. and p.z < 310. and "hbf" in _game and _game.hbf:
        for actor in _game.hbf.people.people:
            if not actor.in_coach and not actor.seat:
                _consider(nearest,actor,p)
    var next: Array[Track] = []
    for actor in nearest:
        var found: Track
        for track in tracks:
            if track.actor == actor:
                found = track
                break
        next.append(found if found else Track.new(actor))
    tracks = next
    if tracks.is_empty():
        _cloth = .0

func tick(dt: float, p: Vector3, closed: float, surface: Callable) -> void:
    _cloth = maxf(.0,_cloth-dt)
    for track in tracks:
        var actor = track.actor
        if typeof(actor) == TYPE_OBJECT and not is_instance_valid(actor):
            continue
        var point: Vector3 = actor.global_position
        var delta := point-track.last
        track.last = point
        track.age += dt
        var motion := Vector2(delta.x,delta.z).length()
        var speed: float = actor.velocity.length()
        var distance := point.distance_to(p)
        # A planted step stays on the ground. The soft brush of a coat
        # travels with its owner as the two shoulders pass one another.
        if track.cuff:
            if track.cuff.stream == track.cuff_clip and track.cuff.playing and motion < 1.27:
                track.cuff.global_position = point+Vector3.UP*1.19
            else:
                track.cuff = null
                track.cuff_clip = null
        if speed < .31 or motion > 1.27 or distance > MAX_RANGE:
            track.pressure = Vector2.ONE
            track.distance = .0
            continue
        track.distance += motion
        var grip = actor.avatar.hold if "avatar" in actor else null
        var sampled: bool = grip and grip.weight > .45 and grip._ground
        var foot := -1
        if sampled:
            var pressure: Vector2 = grip.contacts
            for i in 2:
                if pressure[i] >= .48 and track.pressure[i] < .48:
                    foot = i
            track.pressure = pressure
        else:
            track.pressure = Vector2.ONE
        if track.age < .177 or track.distance < .045:
            continue
        var stride := clampf(.43+.192*speed,.49,1.53)
        if foot < 0 and track.distance < stride*(1.54 if sampled else 1.):
            continue
        if foot >= 0:
            var body = actor.avatar
            var heel: Vector3 = grip.heel_at(body.matrices,foot)
            var toe: Vector3 = grip.toe_at(body.matrices,foot)
            point = body.global_transform * heel.lerp(toe,grip.toes[foot])
        track.age = .0
        track.distance = .0
        _strike(track,point,p,distance,speed,closed,surface.call(point,false))

func _strike(track: Track, point: Vector3, p: Vector3, distance: float, speed: float,
        closed: float, street: String) -> void:
    var gain := (.045+.018*smoothstep(1.23,3.8,speed))*(1.-smoothstep(1.,MAX_RANGE,distance))
    if gain < .002:
        return
    _floor.sample(_game,_shoe._film,point,street,false)
    var together := _floor.outdoors == (closed < .48)
    if not together:
        gain *= .22
    if _shoe.speaking() or _game.player.state != "foot":
        gain *= .48
    if Engine.is_in_physics_frame() and distance > 1.18:
        _ray.from = p+Vector3.UP*1.35
        _ray.to = point+Vector3.UP*.43
        if not _game.player.get_world_3d().direct_space_state.intersect_ray(_ray).is_empty():
            gain *= .16
    if gain < .002:
        return
    var pitch := track.pitch*_rng.randf_range(.966,1.037)
    track.variant = (track.variant+_rng.randi_range(1,4))%5
    var key := _floor.material+str(track.variant)
    if not _floor.outdoors and together and _shoe.bank.ready():
        # A traveller a metre away is on this side of the glass.
        _shoe.bank.play(key,gain,pitch,point)
    else:
        _mix.play(key,gain,pitch,point)
    if not together or distance > 3.65:
        track.brushed = false
        return
    var texture := track.style if _floor.detail == "" else _floor.detail
    if _floor.pool > .47:
        texture = "nass"
    _shoe.bank.play(texture+str(track.variant%4),gain*.57,pitch,point)
    if not track.brushed and _cloth <= .0 and distance < 1.85 and gain > .026:
        var relative: Vector3 = track.actor.velocity-_game.player.velocity
        if relative.length_squared() > 3.6:
            track.brushed = true
            _cloth = .87
            track.cuff = _shoe.bank.play("stoff"+str(track.variant%4),gain*.53,pitch,track.last+Vector3.UP*1.19)
            if track.cuff:
                track.cuff_clip = track.cuff.stream
