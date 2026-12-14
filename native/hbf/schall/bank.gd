extends RefCounted
## Voices are direct children of klang/mischung.gd. Its limiter, master,
## pause, warp and teardown therefore cover even an announcement tail.
## The station has its own baked acoustics. Do not send it through the
## street low pass or change global effects for this one interior.
const FILE := "res://content/hbf/schall/bahnhof.bin"
const Mixer = preload("res://klang/mischung.gd")
const SPATIAL := ["schiene", "umrichter", "bremse", "luefter", "schieber"]
const BEDS := ["lauf", "menge", "dach", "scheibe"]
const POLYPHONY := 9

class Event:
    var player: AudioStreamPlayer3D
    var clip := ""
    var point := Vector3.ZERO
    var motion := Vector3.ZERO
    var level := .0
    var reach := .0
    var left := .0
    var station := false
    var actor: Node3D
    var wheels := false
    var pressure := 1.
    var offset := Vector3.ZERO

var mixer: Mixer
var clips := {}
var loops := {}
var shots: Array[Event] = []
var board: AudioStreamPlayer
var horn: AudioStreamPlayer3D
var tail: AudioStreamPlayer
var _voices: Array[Node] = []
var _rng := RandomNumberGenerator.new()
var _dt := .0
var _frame := Transform3D.IDENTITY
var _ears := Vector3.ZERO
var _spill := .0
var _outside := .0

func _read() -> bool:
    if not FileAccess.file_exists(FILE):
        return false
    var file := FileAccess.open(FILE, FileAccess.READ)
    if not file or file.get_length() < 4:
        return false
    var length := file.get_32()
    if length <= 0 or length > 16384:
        return false
    var index = JSON.parse_string(file.get_buffer(length).get_string_from_utf8())
    if not index is Array:
        return false
    for row in index:
        if not row is Array or row.size() != 5:
            return false
        var size := 2 * int(row[2]) * int(row[3])
        if size <= 0 or size > file.get_length() - file.get_position():
            return false
        var wave := AudioStreamWAV.new()
        wave.mix_rate = int(row[1])
        wave.stereo = row[2] == 2
        wave.format = AudioStreamWAV.FORMAT_16_BITS
        wave.data = file.get_buffer(size)
        if row[4]:
            wave.loop_mode = AudioStreamWAV.LOOP_FORWARD
            wave.loop_end = int(row[3])
        clips[row[0]] = wave
    return file.get_position() == file.get_length() and clips.size() == 60

func _source(label: String, spatial: bool):
    var voice = mixer._source(spatial, mixer.output)
    voice.name = "Hbf_" + label
    if spatial:
        # Keep some of the near channel in the far ear. In third person
        # the camera boom can swing through the nearest point of a source.
        voice.panning_strength = .74
    _voices.append(voice)
    return voice

func setup(host: Mixer) -> bool:
    if not _read():
        push_warning("Hauptbahnhof: Klangdaten fehlen oder sind unvollständig.")
        clips.clear()
        return false
    mixer = host
    _rng.seed = 71368
    for key in SPATIAL + BEDS:
        var channel = _source(key, key in SPATIAL)
        channel.stream = clips[key]
        loops[key] = channel
    board = _source("Wagen", false)
    horn = _source("Lautsprecher", true)
    horn.panning_strength = .43
    tail = _source("Gewoelbe", false)
    for i in POLYPHONY:
        var e := Event.new()
        e.player = _source("Ort%d" % i, true)
        shots.append(e)
    return true

func begin(dt: float, frame: Transform3D, p: Vector3, spill: float, outside: float) -> void:
    _dt = dt
    _frame = frame
    _ears = p + Vector3.UP*1.41
    _spill = spill
    _outside = outside
    for e in shots:
        if e.left <= .0:
            continue
        e.left -= dt
        if e.left <= .0:
            # Stream ends on the audio clock. Do not truncate a natural
            # decay at a simulation frame boundary.
            continue
        if is_instance_valid(e.actor):
            e.point = e.actor.position + e.offset
            if e.wheels:
                var velocity: Vector3 = e.actor.get("velocity")
                var pace := velocity.length()
                e.point -= velocity.limit_length(1.)*.37
                e.pressure = lerpf(e.pressure,smoothstep(.04,.91,pace),1.-exp(-dt*13.))
                e.player.pitch_scale = .775+.19*minf(1.98,pace)
            e.player.global_position = frame*e.point
        elif e.motion != Vector3.ZERO:
            e.point += e.motion*dt
            e.player.global_position = frame*e.point
        e.player.volume_linear = maxf(.0001, _level(e)*e.pressure)

func loop(key: String, gain: float, pitch := 1., source := Vector3.INF, rate := 8.) -> void:
    var player = loops[key]
    var amplitude := lerpf(player.volume_linear, gain, 1.-exp(-_dt*rate))
    if gain <= .00051 and amplitude <= .00051:
        if player.playing:
            player.stop()
            player.volume_db = -80.
        return
    if source.is_finite():
        player.global_position = _frame * source
    if absf(player.volume_linear - amplitude) > .000006:
        player.volume_linear = maxf(.0001, amplitude)
    if absf(player.pitch_scale - pitch) > .0001:
        player.pitch_scale = pitch
    if not player.playing:
        player.play(_rng.randf() * player.stream.get_length() * .93)

func _level(e: Event) -> float:
    var d := _ears.distance_to(e.point)
    var cover := _outside if e.station else _spill
    return e.level * cover * (1.-smoothstep(.59*e.reach,e.reach,d)) / (1. + 5.2*maxf(.0,d-1.6)/e.reach)

func hit(key: String, source: Vector3, gain: float, reach: float, pitch := 1.,
        motion := Vector3.ZERO, station := false, actor: Node3D = null, wheels := false) -> void:
    if gain < .001 or _ears.distance_squared_to(source) > reach*reach:
        return
    # Prefer idle channels, then the quietest tail. No contention with
    # the game's footsteps, speech or the station PA.
    var e := shots[0]
    for slot in shots:
        if slot.left <= .0:
            e = slot
            break
        if slot.player.volume_linear*minf(slot.left,1.) < e.player.volume_linear*minf(e.left,1.):
            e = slot
    e.clip = key
    e.level = gain
    e.reach = reach
    e.motion = motion
    e.station = station
    e.point = source
    e.actor = actor
    e.offset = source-actor.position if actor else Vector3.ZERO
    e.wheels = wheels
    e.pressure = 1.
    var player := e.player
    player.stop()
    player.stream = clips[key]
    player.global_position = _frame * source
    player.pitch_scale = pitch
    player.volume_linear = maxf(.0001, _level(e))
    e.left = player.stream.get_length()/pitch
    player.play()

func call_pa(key: String, point: Vector3) -> float:
    board.stop()
    horn.stop()
    tail.stop()
    if key == "bord":
        board.stream = clips[key]
        board.play()
        return board.stream.get_length()
    horn.stream = clips[key]
    horn.global_position = _frame * point
    tail.stream = clips[key+"_hall"]
    horn.play()
    tail.play()
    return tail.stream.get_length()

func stop() -> void:
    for voice in _voices:
        if is_instance_valid(voice):
            voice.stop()
            voice.volume_db = -80.
    for e in shots:
        e.left = .0
        e.actor = null

func release() -> void:
    stop()
    for voice in _voices:
        if is_instance_valid(voice) and not voice.is_queued_for_deletion():
            voice.queue_free()
    _voices.clear()
    clips.clear()
    loops.clear()
    shots.clear()
    mixer = null
