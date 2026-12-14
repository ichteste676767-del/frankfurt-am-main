extends RefCounted
## Footwear belongs to the city mixer. The spare voices are mixer children
## too, so pausing, volume, fast travel and release need no extra buses.
const Mixer = preload("res://klang/mischung.gd")
const PATH := "res://content/schuhklang/schuh.bin"
const COUNT := 91
const SHOTS := 7
const RETURNS := 4

var _mix: Mixer
var _voices: Array[AudioStreamPlayer3D] = []
var _rooms: Array[AudioStreamPlayer] = []
var _pending: Array[AudioStreamPlayer3D] = []
var _clips: Dictionary = {}
var _next := 0
var _room := 0

func setup(mixer: Mixer) -> void:
    _mix = mixer
    if not FileAccess.file_exists(PATH):
        return
    var file := FileAccess.open(PATH, FileAccess.READ)
    if not file or file.get_buffer(4).get_string_from_ascii() != "FFS1":
        return
    var length := file.get_32()
    if length <= 0 or length > 8192:
        return
    var header = JSON.parse_string(file.get_buffer(length).get_string_from_utf8())
    if not header is Dictionary or header.get("rate") != 24000 or not header.get("clips") is Array:
        return
    var bank := {}
    for entry in header.clips:
        if not entry is Array or entry.size() != 3 or not entry[0] is String or entry[1] not in [1.,2.]:
            return
        var size := 2 * int(entry[1]) * int(entry[2])
        if size <= 0 or size > 96000 or size > file.get_length() - file.get_position():
            return
        var clip := AudioStreamWAV.new()
        clip.format = AudioStreamWAV.FORMAT_16_BITS
        clip.stereo = entry[1] == 2
        clip.mix_rate = 24000
        clip.data = file.get_buffer(size)
        bank[entry[0]] = clip
    if bank.size() != COUNT or file.get_position() != file.get_length():
        return
    # Retain all original surface keys and the old bank as a complete
    # fallback for a checkout that has not generated the optional assets.
    _clips = bank
    for key in bank:
        if mixer.sounds.has(key):
            mixer.sounds[key] = bank[key]
    for i in SHOTS:
        var channel: AudioStreamPlayer3D = mixer._source(true,mixer.output)
        channel.panning_strength = 1.08
        _voices.append(channel)
    for i in RETURNS:
        _rooms.append(mixer._source(false,mixer.output))

func ready() -> bool:
    return not _clips.is_empty()

func clear() -> void:
    _pending.clear()

func paused(value: bool) -> void:
    # Godot queues 3D play() until the physics update. A pause in that
    # very tick mutes the bus but cannot freeze a yet-unregistered voice.
    # Hold just those starts. The mixer freezes all running cursors.
    if value:
        for voice in _voices:
            if voice.playing and not voice.stream_paused:
                _pending.append(voice)
                voice.stop()
    else:
        for voice in _pending:
            if _mix._master > .0 and voice.volume_linear >= .001:
                voice.play()
        clear()

func play(key: String, gain: float, pitch: float, point := Vector3.INF) -> AudioStreamPlayer3D:
    if gain < .001 or _mix._pause or _mix._master <= .0 or not _clips.has(key):
        return null
    var voice
    if point.is_finite():
        voice = _voices[_next]
        _next = (_next+1)%SHOTS
        voice.global_position = point
    else:
        voice = _rooms[_room]
        _room = (_room+1)%RETURNS
    voice.stop()
    voice.stream = _clips[key]
    voice.volume_linear = gain
    voice.pitch_scale = pitch
    voice.play()
    return voice if point.is_finite() else null
