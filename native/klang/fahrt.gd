extends RefCounted
## The driver has a short gear train and two continuous stereo textures.
## Reuse the three nearby traffic voices for pass-bys and the engine.
const Mixer = preload("res://klang/mischung.gd")
const TOP := [10., 17., 25., 34., 46.]
var gear := 0
var shift := .0
var pitch := 1.
var body := 1.
var tread := 1.
var tread_pitch := 1.
var _mix: Mixer
var _sample_at := Vector3.INF
var _surface := "asphalt"
var _warned
var _cooldown := .0
var _driving := false

func setup(mix: Mixer) -> void:
    _mix = mix
    mix.stream_layer("fahrtwind", _noise(false), false)
    mix.stream_layer("gischt", _noise(true), false)
    mix.stream_layer("warnruf", _warning(), true)

func reset() -> void:
    _warned = null
    _cooldown = .0
    _sample_at = Vector3.INF
    _driving = false
    gear = 0
    shift = .0
    tread_pitch = 1.

# Air buffets the mirrors in the lower midrange. Loose water produces
# a brighter hiss with small groups of droplets. Crossfade the loop seam.
func _noise(water: bool) -> AudioStreamWAV:
    var stream := AudioStreamWAV.new()
    stream.format = AudioStreamWAV.FORMAT_16_BITS
    stream.mix_rate = 16000
    stream.stereo = true
    stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
    stream.loop_end = 26400 if water else 34200
    var rng := RandomNumberGenerator.new()
    rng.seed = 692882 if water else 692830
    var pcm := PackedByteArray()
    pcm.resize(stream.loop_end * 4)
    for channel in 2:
        var low := .0
        var high := .0
        var gust := .0
        var burst := .0
        for i in stream.loop_end + 1024:
            var x := rng.randf_range(-1., 1.)
            low = lerpf(low, x, .25 if water else .026)
            high = lerpf(high, x, .88 if water else .152)
            gust = lerpf(gust, x, .002)
            burst = .977 * burst + (.72 if x > .994 else .0)
            var sample := (high - low) * ((.30 + burst) if water else (1.14 + 2.9 * gust))
            var index := (i % stream.loop_end) * 4 + 2 * channel
            var value := sample * 27900.
            if i >= stream.loop_end:
                var f := (i - stream.loop_end) * (PI / 2048.)
                value = value * cos(f) + pcm.decode_s16(index) * sin(f)
            pcm.encode_s16(index, clampi(roundi(value), -32000, 32000))
    stream.data = pcm
    return stream

func _warning() -> AudioStreamWAV:
    var stream := AudioStreamWAV.new()
    stream.format = AudioStreamWAV.FORMAT_16_BITS
    stream.mix_rate = 16000
    var pcm := PackedByteArray()
    pcm.resize(11520)
    for i in 5760:
        var t := i / 16000.
        var amp := smoothstep(.0, .018, t) * (1. - smoothstep(.21, .36, t))
        var phase := TAU * (t + .00048 * (1. - exp(-t * 113.)))
        var tone := sin(347. * phase) + .77 * sin(431. * phase) + .41 * sin(1041. * phase)
        pcm.encode_s16(2 * i, roundi(tone * amp * 8750.))
    stream.data = pcm
    return stream

# The two broadest frequencies of wet_surface in boden.gdshader follow the
# same depressions as the picture. Fine aggregate is averaged across a tyre.
func _hash(p: Vector2) -> float:
    var v := Vector3(p.x, p.y, p.x) * Vector3(.1031, .1030, .0973)
    v -= v.floor()
    v += Vector3.ONE * v.dot(Vector3(v.y, v.z, v.x) + Vector3.ONE * 33.33)
    return fposmod((v.x + v.y) * v.z, 1.)

func _band(p: Vector2) -> float:
    var base := p.floor()
    var f := p - base
    f = f * f * (Vector2.ONE * 3. - 2. * f)
    return lerpf(lerpf(_hash(base), _hash(base + Vector2.RIGHT), f.x),
        lerpf(_hash(base + Vector2.DOWN), _hash(base + Vector2.ONE), f.x), f.y)

func depth(p: Vector2, wet: float) -> float:
    var basin := .50 * _band(p * .139 + Vector2.ONE * 7.13) + .28 * _band(p * .33 + Vector2.ONE * 17.03) + .10
    var level := lerpf(.766, .563, smoothstep(.06, 1., wet))
    return smoothstep(.10, .52, wet) * smoothstep(level - .071, level + .061, basin)

func tick(dt: float, car, ground, wet: float) -> void:
    _cooldown = maxf(.0, _cooldown - dt)
    if _warned:
        var source: AudioStreamPlayer3D = _mix.layers.warnruf
        if source.playing:
            source.global_position = _warned.position + Vector3.UP * .72
        else:
            _warned = null
    if not car:
        if _driving:
            _mix.fade("fahrtwind", .0, 1.)
            _mix.fade("gischt", .0, 1.)
            reset()
        return
    _driving = true
    var speed := absf(car.speed)
    var load_factor := smoothstep(.1, 7., car.acceleration * signf(car.speed))
    var previous := gear
    while gear < TOP.size() - 1 and speed > TOP[gear]:
        gear += 1
    while gear > 0 and speed < TOP[gear - 1] * .76:
        gear -= 1
    shift = .14 if previous < gear else maxf(.0, shift - dt)
    var cut := smoothstep(.0, .10, shift)
    pitch = .77 + 1.49 * speed / TOP[gear] + .24 * load_factor - .11 * cut
    body = (1. + .26 * load_factor) * (1. - .32 * cut)
    if ground and car.position.distance_squared_to(_sample_at) > 1.:
        _sample_at = car.position
        _surface = ground.surface_at(_sample_at)
    var soft := _surface in ["grass", "gravel"]
    var rough := _surface in ["cobble", "gravel"]
    # Anchor the paving rhythm to wheel travel. Ease the spectral change
    # where a tyre crosses the kerb, including while rolling in reverse.
    var paving := .5 + .5 * sin(car.spin * 2.) if rough else .0
    tread = .97 + .32 * paving if rough else .65 if soft else 1.
    var timbre := .64 if _surface == "cobble" else .78 if soft else 1.
    tread_pitch = lerpf(tread_pitch, timbre, 1. - exp(-dt * 12.))
    var air := smoothstep(7., 37., speed)
    var spray := .0
    if wet > .02 and speed > .7 and not soft:
        var at: Vector3 = car.position + car.forward * car.wheelbase * .5 * signf(car.speed)
        var pool := depth(Vector2(at.x, at.z), wet)
        spray = (.041 * wet + .128 * pool) * smoothstep(.7, 15., speed)
    var hiss: float = .123 * air * (1.37 if car.type == "roadster" else 1.)
    _mix.fade("fahrtwind", hiss, 1. - exp(-dt * 4.7), .81 + .30 * air)
    _mix.fade("gischt", spray, 1. - exp(-dt * (32. if spray > _mix.layers.gischt.volume_linear else 9.)), .82 + .25 * smoothstep(.0, 26., speed))

# Time to front-bumper contact, projected at relative velocity. Suppress
# adjacent-lane traffic and give the driver time to hear other cues.
func oncoming(car, other, doppler: float) -> void:
    if _cooldown > .0 or car.speed < 8. or other.speed < 1.5 or car.forward.dot(other.forward) > -.81:
        return
    var gap: Vector3 = other.position - car.position
    var closing: Vector3 = car.forward * car.speed - other.forward * other.speed
    var eta: float = (car.forward.dot(gap) - car.half_length - other.half_length) / car.forward.dot(closing)
    if eta < .07 or eta > .55 or absf(gap.y) > 1.2:
        return
    if absf(car.left.dot(gap - eta * closing)) > car.half_width + other.half_width + .38:
        return
    _warned = other
    _cooldown = 7.
    var source: AudioStreamPlayer3D = _mix.layers.warnruf
    source.global_position = other.position + Vector3.UP * .72
    source.pitch_scale = doppler * (.9 if other.type in ["suv", "van"] else 1.02)
    source.volume_linear = .19 * (1. - .56 * smoothstep(5., 26., gap.length()))
    source.play()
