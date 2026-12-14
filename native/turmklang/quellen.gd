extends RefCounted
## All sources belong to one Stadt mixer. Its pause, mute, travel reset
## and final limiter therefore also apply to a chime already ringing.
const Mixer = preload("res://klang/mischung.gd")
const FILE := "res://content/turmklang/raum.bin"
const VOICES := 9
enum Zone { NEAR, CAR, DOOR, SPEAKER, HOME, DISTANT }

class Strike:
    var voice: AudioStreamPlayer3D
    var key := ""
    var zone := Zone.NEAR
    var at := Vector3.ZERO
    var gain := .0
    var reach := .0
    var left := .0

var mixer: Mixer
var clips := {}
var beds := {}
var strikes: Array[Strike] = []
var zones := PackedFloat32Array([1., 0., 0., 0., 0., 0.])
var frame := Transform3D.IDENTITY
var ears := Vector3.ZERO
var offset := Vector3.ZERO
var rng := RandomNumberGenerator.new()

func _read() -> bool:
    var file := FileAccess.open(FILE, FileAccess.READ)
    if not file or file.get_length() < 4:
        return false
    var size := file.get_32()
    if size < 2 or size > 8192:
        return false
    var rows = JSON.parse_string(file.get_buffer(size).get_string_from_utf8())
    if not rows is Array or rows.size() != 49:
        return false
    for row in rows:
        if not row is Array or row.size() != 5:
            return false
        var count := int(row[3])
        var length := 2 * int(row[2]) * count
        if length <= 0 or length > file.get_length() - file.get_position():
            return false
        var clip := AudioStreamWAV.new()
        clip.format = AudioStreamWAV.FORMAT_16_BITS
        clip.stereo = row[2] == 2
        clip.mix_rate = int(row[1])
        clip.data = file.get_buffer(length)
        if row[4]:
            clip.loop_end = count
            clip.loop_mode = AudioStreamWAV.LOOP_FORWARD
        clips[row[0]] = clip
    return file.get_position() == file.get_length() and clips.size() == rows.size()

func _player(label: String, spatial: bool):
    # Early reflections are already in the material. Do not send the
    # apartment through the city's exterior low-pass a second time.
    var player = mixer._source(spatial, mixer.output)
    player.name = "Turm_" + label
    if spatial:
        player.panning_strength = .73
    return player

func attach(host: Mixer) -> bool:
    if clips.is_empty() and not _read():
        clips.clear()
        push_warning("Main Tower · Klangdaten fehlen oder sind unvollständig.")
        return false
    rng.seed = 45050
    mixer = host
    for key in clips:
        var clip: AudioStreamWAV = clips[key]
        if clip.loop_mode != AudioStreamWAV.LOOP_DISABLED:
            var source = _player(key, not clip.stereo)
            source.stream = clip
            beds[key] = source
    for i in VOICES:
        var s := Strike.new()
        s.voice = _player(str(i), true)
        strikes.append(s)
    return true

func bed(key: String, dt: float, gain: float, rate: float, pitch := 1., source := Vector3.INF) -> void:
    var node = beds[key]
    if gain <= .00051 and not node.playing:
        return
    var a := lerpf(node.volume_linear, gain, 1.-exp(-dt*rate))
    if a <= .00051 and gain <= .00051:
        node.stop()
        node.volume_db = -80.
        return
    if source.is_finite():
        node.global_position = source + offset
    node.volume_linear = maxf(a,.0001)
    if absf(node.pitch_scale-pitch) > .0002:
        node.pitch_scale = pitch
    if not node.playing:
        node.play(rng.randf()*node.stream.get_length()*.96)

static func range_gain(d: float, reach: float) -> float:
    var x := maxf(.0, d-1.42)/reach
    return (1.-smoothstep(.59,1.,d/reach))/(1.+3.45*x+4.1*x*x)

static func partition(a: Vector3, b: Vector3) -> float:
    # The wardrobe wall separates the suite from the salon. Leave the
    # acoustic opening at the west pocket door.
    var side := (1.-smoothstep(-4.1,-3.,a.x)) * (1.-smoothstep(2.1,4.2,a.z))
    var other := (1.-smoothstep(-4.1,-3.,b.x)) * (1.-smoothstep(2.1,4.2,b.z))
    return 1.-.73*absf(side-other)

func _follow(s: Strike) -> void:
    var p := s.at
    var gain := s.gain*zones[s.zone]
    if s.zone in [Zone.CAR, Zone.DOOR, Zone.SPEAKER]:
        if s.key == "begegnung":
            # The counterweight has equal and opposite vertical velocity.
            p.y += 2.64*tanh((99.-frame.origin.y)*.71)
        p = frame * p
    elif s.zone == Zone.HOME:
        var centre := Vector3(-270.8,179.1,-435.7)
        gain *= partition(ears-centre,p-centre)
    elif s.key == "ferne":
        p.x += (4.68-s.left)*15.8
    if s.reach > .0:
        gain *= range_gain(ears.distance_to(p),s.reach)
    # The camera may be behind a wall or on the opposite side of the
    # nearest object. Keep its viewing direction but listen at head height.
    s.voice.global_position = p + offset
    s.voice.volume_linear = maxf(.0001,gain)

func strike(key: String, zone: Zone, at: Vector3, gain: float, reach := 12., pitch := 1.) -> void:
    if mixer._pause or mixer._master <= .0 or gain < .0005:
        return
    var slot: Strike
    var least := INF
    for item in strikes:
        if item.left <= .0:
            slot = item
            break
        # Preserve the last syllable of a floor announcement. A nearly
        # finished or distant sound can yield to a new foreground action.
        var score := item.voice.volume_linear * minf(item.left, .45)
        if item.zone != Zone.SPEAKER and score < least:
            least = score
            slot = item
    if not slot:
        return
    slot.voice.stop()
    slot.key = key
    slot.zone = zone
    slot.at = at
    slot.gain = gain
    slot.reach = reach
    slot.voice.stream = clips[key]
    slot.voice.pitch_scale = pitch
    slot.left = slot.voice.stream.get_length()/pitch
    _follow(slot)
    slot.voice.play()

func tick(dt: float) -> void:
    for s in strikes:
        if s.left <= .0:
            continue
        s.left -= dt
        if s.left <= .0:
            s.voice.stop()
        else:
            _follow(s)

func stop() -> void:
    if not is_instance_valid(mixer):
        return
    for node in beds.values():
        node.stop()
        node.volume_db = -80.
    for s in strikes:
        s.voice.stop()
        s.left = .0
    zones.fill(.0)
    zones[Zone.NEAR] = 1.

func release() -> void:
    if is_instance_valid(mixer):
        stop()
        for node in beds.values():
            node.queue_free()
        for s in strikes:
            s.voice.queue_free()
    beds.clear()
    strikes.clear()
    clips.clear()
    mixer = null
