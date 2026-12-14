extends Node
## Own the streams, voices and buses of one game instance. No global
## volume changes. A paused game freezes one-shots as well as loop cursors.
const FILE := "res://content/klang/stadt.bin"
const FLOOR := .0001
const LOCAL_VOICES := 7
const STREET_VOICES := 9

var sounds: Dictionary = {}
var layers: Dictionary = {}
var local: Array[AudioStreamPlayer] = []
var street: Array[AudioStreamPlayer3D] = []
var output: StringName
var exterior: StringName
var body: StringName
var lowpass := AudioEffectLowPassFilter.new()
var room := AudioEffectReverb.new()
var _active := false
var _pause := false
var _master := .8
var _cursor := 0
var _near := 0
var _space := Vector3.INF
var _random := RandomNumberGenerator.new()

func _load_bank() -> bool:
    var file := FileAccess.open(FILE, FileAccess.READ)
    if not file:
        return false
    var length := file.get_32()
    if length <= 0 or length > 65536:
        return false
    var header = JSON.parse_string(file.get_buffer(length).get_string_from_utf8())
    if not header is Dictionary or not header.has("sounds") or not header.has("rate"):
        return false
    for data in header.sounds:
        var bytes := 2 * int(data[1]) * int(data[2])
        if bytes <= 0 or bytes > file.get_length() - file.get_position():
            return false
        var clip := AudioStreamWAV.new()
        clip.format = AudioStreamWAV.FORMAT_16_BITS
        clip.stereo = data[1] == 2
        clip.mix_rate = int(header.rate)
        clip.data = file.get_buffer(bytes)
        if data[3]:
            clip.loop_begin = 0
            clip.loop_end = int(data[2])
            clip.loop_mode = AudioStreamWAV.LOOP_FORWARD
        sounds[data[0]] = clip
    return file.get_position() == file.get_length() and sounds.size() == 61

func _bus(label: String, send: StringName, effect: AudioEffect) -> StringName:
    var tag := StringName("Frankfurt-%s-%d" % [label, get_instance_id()])
    var index := AudioServer.bus_count
    AudioServer.add_bus()
    AudioServer.set_bus_name(index, tag)
    AudioServer.set_bus_send(index, send)
    AudioServer.add_bus_effect(index, effect)
    return tag

func _source(spatial: bool, bus: StringName):
    var voice
    if spatial:
        voice = AudioStreamPlayer3D.new()
        # One consistent range law per source in stadt.gd. Godot retains
        # listener-relative panning and the rear high-frequency shadow.
        voice.attenuation_model = AudioStreamPlayer3D.ATTENUATION_DISABLED
        voice.panning_strength = .87
        voice.max_db = 0.
    else:
        voice = AudioStreamPlayer.new()
    voice.bus = bus
    voice.volume_db = -80.
    add_child(voice)
    return voice

func setup() -> bool:
    if _active:
        return true
    if not _load_bank():
        sounds.clear()
        push_warning("Frankfurt: Klangdaten fehlen oder sind unvollständig.")
        return false
    _random.seed = 60486
    var limiter := AudioEffectHardLimiter.new()
    limiter.ceiling_db = -2.0
    output = _bus("Stadt", &"Master", limiter)
    lowpass.cutoff_hz = 13000.
    lowpass.resonance = .08
    exterior = _bus("Draussen", output, lowpass)
    room.dry = 1.
    room.wet = .056
    room.room_size = .47
    room.damping = .71
    room.predelay_msec = 21.
    body = _bus("Nah", output, room)
    for i in LOCAL_VOICES:
        local.append(_source(false, body))
    for i in STREET_VOICES:
        street.append(_source(true, exterior))
    _active = true
    _set_output()
    return true

func _set_output() -> void:
    if _active:
        var index := AudioServer.get_bus_index(output)
        AudioServer.set_bus_volume_db(index, linear_to_db(maxf(FLOOR, _master)))
        AudioServer.set_bus_mute(index, _pause or _master <= 0.)

func master(value: float) -> void:
    _master = clampf(value, 0., 1.)
    _set_output()

func paused(value: bool) -> void:
    _pause = value
    if _active:
        for voice in get_children():
            voice.stream_paused = value
    _set_output()

func space(inside: float, under: float, submerged: float) -> void:
    var current := Vector3(inside, under, submerged)
    if current.distance_squared_to(_space) < .000001:
        return
    _space = current
    var closed := maxf(inside, under)
    var cutoff := lerpf(13000., 1290., sqrt(closed))
    lowpass.cutoff_hz = lerpf(cutoff, 440., submerged)
    room.wet = .052 + .10 * inside + .264 * under
    room.room_size = .47 + .32 * under

func layer(key: String, clip: String, spatial := false) -> void:
    stream_layer(key, sounds[clip], spatial, clip == "raum")

func stream_layer(key: String, stream: AudioStream, spatial: bool, indoor := false) -> void:
    var voice = _source(spatial, body if indoor else exterior)
    voice.stream = stream
    layers[key] = voice

func fade(key: String, goal: float, smoothing: float, pitch := 1., where := Vector3.INF) -> void:
    var voice = layers[key]
    var amplitude: float = lerpf(voice.volume_linear, goal, smoothing)
    if amplitude <= .00051 and goal <= .00051:
        if voice.playing:
            voice.stop()
            voice.volume_db = -80.
        return
    if where.is_finite():
        voice.global_position = where
    if absf(voice.volume_linear - amplitude) > .000006:
        voice.volume_linear = maxf(FLOOR, amplitude)
    if absf(voice.pitch_scale - pitch) > .0001:
        voice.pitch_scale = pitch
    if not voice.playing and not _pause:
        voice.play(_random.randf() * voice.stream.get_length() * .95)

func play(key: String, gain: float, pitch := 1., where := Vector3.INF) -> void:
    if not _active or _pause or _master <= 0. or gain < .001:
        return
    var voice
    if where.is_finite():
        # Do not cut the long decay of a tower bell for a footstep.
        for i in street.size():
            voice = street[_cursor]
            _cursor = (_cursor + 1) % street.size()
            if not voice.playing:
                break
        voice.global_position = where
    else:
        voice = local[_near]
        _near = (_near + 1) % local.size()
    voice.stop()
    voice.stream = sounds[key]
    voice.volume_linear = gain
    voice.pitch_scale = pitch
    voice.play()

func reset() -> void:
    for voice in get_children():
        voice.stop()
        voice.volume_db = -80.

func _exit_tree() -> void:
    if not _active:
        return
    reset()
    for voice in get_children():
        voice.stream = null
    for tag in [body, exterior, output]:
        var index := AudioServer.get_bus_index(tag)
        if index > 0:
            AudioServer.remove_bus(index)
    _active = false
    sounds.clear()
    local.clear()
    street.clear()
    layers.clear()
