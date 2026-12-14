extends RefCounted
## Private voices on the city's existing buses. Ownership of the players
## by Mischung is important for its pause, fast travel and volume controls.
const Mixer = preload("res://klang/mischung.gd")
const PATH := "res://content/radklang/069.bin"
const BEDS := ["gummi", "stein", "splitt", "film", "wind", "backe"]
const CHAIN := [20, 36, 64]
const PAWL := [14, 25, 45, 80]

var mix: Mixer
var clips := {}
var layers := {}
var shots: Array[AudioStreamPlayer] = []
var bells: Array[AudioStreamPlayer] = []
var outside: Array[AudioStreamPlayer3D] = []
var facade: AudioStreamPlayer3D
var _rng := RandomNumberGenerator.new()
var _last := {}
var _bands := {"kette":0, "nabe":0}
var _cursor := 0
var _thumb := 0

func _read() -> bool:
    var file := FileAccess.open(PATH, FileAccess.READ)
    if not file:
        return false
    var length := file.get_32()
    if length <= 0 or length > 16384:
        return false
    var header = JSON.parse_string(file.get_buffer(length).get_string_from_utf8())
    if not header is Dictionary or header.get("rate") != 24000 or not header.get("clips") is Dictionary:
        return false
    for key in header.clips:
        var spec = header.clips[key]
        if not spec is Array or spec.size() != 3 or not int(spec[0]) in [1, 2]:
            return false
        var size := 2 * int(spec[0]) * int(spec[1])
        if size <= 0 or size > file.get_length() - file.get_position():
            return false
        var wave := AudioStreamWAV.new()
        wave.mix_rate = int(header.rate)
        wave.format = AudioStreamWAV.FORMAT_16_BITS
        wave.stereo = int(spec[0]) == 2
        wave.data = file.get_buffer(size)
        if spec[2]:
            wave.loop_mode = AudioStreamWAV.LOOP_FORWARD
            wave.loop_end = int(spec[1])
        clips[key] = wave
    return file.get_position() == file.get_length() and clips.size() == 73

func _local() -> AudioStreamPlayer:
    var voice := AudioStreamPlayer.new()
    voice.bus = mix.body
    voice.volume_db = -80.
    mix.add_child(voice)
    return voice

func _layer(key: String) -> void:
    var voice := _local()
    voice.stream = clips[key]
    layers[key] = voice

func setup(parent: Mixer) -> bool:
    if not _read():
        clips.clear()
        push_warning("Stadtrad 069: Fahrradklänge fehlen oder sind unvollständig.")
        return false
    _rng.seed = 612069
    mix = parent
    for key in BEDS:
        _layer(key)
    for hz in CHAIN:
        _layer("kette" + str(hz))
    for hz in PAWL:
        _layer("nabe" + str(hz))
    for i in 8:
        shots.append(_local())
    for i in 2:
        bells.append(_local())
    for i in 4:
        var voice := AudioStreamPlayer3D.new()
        voice.bus = mix.exterior
        voice.panning_strength = .91
        voice.max_db = .0
        mix.add_child(voice)
        if i == 0:
            facade = voice
            voice.max_distance = 112.
            voice.unit_size = 24.
        else:
            voice.unit_size = 4.2
            voice.max_distance = 42.
            outside.append(voice)
    return true

func take(kind: String, count: int) -> String:
    var slot := (_last.get(kind, 0) as int) + _rng.randi_range(1, count - 1)
    _last[kind] = slot % count
    return kind + str(_last[kind])

func _play(voice: AudioStreamPlayer, key: String, level: float, pitch: float) -> void:
    voice.stop()
    voice.stream = clips[key]
    voice.volume_linear = level
    voice.pitch_scale = pitch
    voice.play()

func tap(key: String, level: float, pitch := 1.) -> void:
    if level <= .001:
        return
    for i in shots.size():
        _cursor = (_cursor + 1) % shots.size()
        if not shots[_cursor].playing:
            break
    _play(shots[_cursor], key, level, pitch)

func thumb(take_id: String, level: float) -> void:
    _thumb = 1 - _thumb
    _play(bells[_thumb], "bell" + take_id, level, 1.)

func call_at(at: Vector3, level: float, pitch: float, take_id: String) -> void:
    var idle: AudioStreamPlayer3D
    for voice in outside:
        if not voice.playing:
            idle = voice
        elif at.distance_squared_to(voice.global_position) < 1. and voice.get_playback_position() < .32:
            return
    if idle:
        idle.global_position = at
        idle.stream = clips["ruf" + take_id]
        idle.volume_linear = level
        idle.pitch_scale = pitch
        idle.play()

func echo(at: Vector3, level: float, take_id: String) -> void:
    facade.global_position = at
    facade.stream = clips["hall" + take_id]
    facade.volume_linear = level
    facade.play()

func fade(key: String, level: float, pitch: float, alpha: float) -> void:
    var voice: AudioStreamPlayer = layers[key]
    if level < .00042 and not voice.playing:
        return
    var gain := lerpf(voice.volume_linear, level, alpha)
    if gain <= .00042 and level < .00042:
        voice.stop()
        voice.volume_db = -80.
        return
    voice.volume_linear = maxf(.0001, gain)
    voice.pitch_scale = pitch
    if not voice.playing:
        voice.play(_rng.randf() * voice.stream.get_length() * .98)

# Each recording represents the same mechanism at a different rate.
# Hysteresis keeps a rider near the crossover from retriggering the teeth.
func teeth(kind: String, rate: float, level: float, alpha: float) -> void:
    var rates := CHAIN if kind == "kette" else PAWL
    var index: int = _bands[kind]
    while index + 1 < rates.size() and rate > rates[index] * 1.40:
        index += 1
    while index > 0 and rate < rates[index] * .705:
        index -= 1
    _bands[kind] = index
    for i in rates.size():
        var hz: int = rates[i]
        fade(kind + str(hz), level if i == index else .0, clampf(rate / hz, .52, 1.5), alpha)

func stop_motion() -> void:
    for voice: AudioStreamPlayer in layers.values():
        voice.stop()
        voice.volume_db = -80.

func release() -> void:
    for group in [shots, bells, outside, [facade], layers.values()]:
        for voice in group:
            if is_instance_valid(voice):
                voice.stop()
                voice.stream = null
                voice.queue_free()
    layers.clear()
    shots.clear()
    bells.clear()
    outside.clear()
    clips.clear()
    mix = null
