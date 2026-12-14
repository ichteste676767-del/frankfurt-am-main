extends RefCounted
## Optional. The host mix owns the three sources, pause, exterior filter
## and master level. No private bus or global sample-bank entries.
const Pack = preload("res://packed.gd")
const PATH := "res://content/tram/klang.pack"
var _mix: Node
var _clips: Dictionary
var _cooldown := .0
var _rolling := false
var _prior := .0
var _cabin: Dictionary
var _aboard := false
var _announced := -1

func passenger_clips(data) -> void:
    for row in data.header.voices:
        var pcm: PackedInt32Array = data.next()
        var clip := AudioStreamWAV.new()
        clip.format = AudioStreamWAV.FORMAT_16_BITS
        clip.mix_rate = data.header.rate
        clip.data = pcm.to_byte_array()
        if row[1]:
            clip.loop_mode = AudioStreamWAV.LOOP_FORWARD
            clip.loop_end = pcm.size()*2
        _cabin[row[0]] = clip

func on_board(active: bool) -> void:
    _announced = -1
    _aboard = false
    if not is_instance_valid(_mix) or _cabin.is_empty() or not "body" in _mix:
        return
    if active:
        if not _mix.layers.has("tram_innen"):
            _mix.stream_layer("tram_innen",_cabin.raum,false,true)
            _mix.stream_layer("tram_ton",_cabin.ankunft,false,true)
        _aboard = true
    elif _mix.layers.has("tram_innen"):
        for key in ["tram_innen","tram_ton"]:
            _mix.layers[key].stop()
            _mix.layers[key].volume_db = -80.

func chime(which: String) -> void:
    if not _aboard or not is_instance_valid(_mix):
        return
    var voice: AudioStreamPlayer = _mix.layers.tram_ton
    voice.stream = _cabin[which]
    voice.volume_linear = .155 if which=="ankunft" else .13
    voice.play()

func setup(mixer: Node) -> void:
    if mixer==null or mixer==_mix:
        return
    # An incomplete city sound bank leaves the exterior bus uninitialised.
    # Do not let the three tram sources bypass master volume in that case.
    if "exterior" in mixer and mixer.exterior==&"":
        return
    _mix = mixer
    var data := Pack.new(PATH)
    for row in data.header.clips:
        var pcm: PackedInt32Array = data.next()
        var clip := AudioStreamWAV.new()
        clip.format = AudioStreamWAV.FORMAT_16_BITS
        clip.mix_rate = data.header.rate
        clip.data = pcm.to_byte_array()
        if row[1]:
            clip.loop_mode = AudioStreamWAV.LOOP_FORWARD
            clip.loop_end = pcm.size()*2
        _clips[row[0]] = clip
    assert(data.done())
    mixer.stream_layer("tram_lauf",_clips.lauf,true)
    mixer.stream_layer("tram_motor",_clips.motor,true)
    mixer.stream_layer("tram_signal",_clips.auf,true)

func stop() -> void:
    if not _rolling or not is_instance_valid(_mix):
        return
    _rolling = false
    _prior = .0
    for key in ["tram_lauf","tram_motor","tram_signal"]:
        var voice: AudioStreamPlayer3D = _mix.layers[key]
        voice.stop()
        voice.volume_db = -80.

func _play(key: String,position: Vector3,gain: float) -> void:
    if gain<.001:
        return
    var voice: AudioStreamPlayer3D = _mix.layers.tram_signal
    voice.stream = _clips[key]
    voice.global_position = position
    voice.volume_linear = gain
    voice.play()

func tick(dt: float,cam: Vector3,tram,gap: float) -> void:
    if not is_instance_valid(_mix) or dt<=.0:
        return
    _cooldown = maxf(.0,_cooldown-dt)
    var rel: Vector3 = cam-tram._car[1].position
    var along: float = clampf(rel.dot(tram._car[1].basis.z),-11.2,11.2)
    var spot: Vector3 = tram.point_at(tram.s+along)+Vector3.UP*.48
    var distance := cam.distance_to(spot)
    if distance>55.:
        stop()
        _prior = tram._timer
        return
    _rolling = true
    var fade: float = tram._fade*(1.-smoothstep(17.,55.,distance))/(1.+distance*.12)
    var response := 1.-exp(-dt*11.)
    var speed: float = tram.speed/tram.MAX_SPEED
    var load_factor: float = clampf(absf(tram._acceleration),.0,1.)
    if _aboard:
        _mix.fade("tram_innen",(.038+.109*speed)*(1.-.6*tram.doors),response,.812+.239*speed)
        var next := 0 if tram.s<=tram.halt else 1
        var remaining: float = (tram.halt if next==0 else tram._terminus)-tram.s
        if next!=_announced and remaining<51. and remaining>2. and speed>.17:
            _announced = next
            chime("ankunft")
    _mix.fade("tram_lauf",fade*.261*sqrt(speed),response,.684+.386*speed,spot)
    _mix.fade("tram_motor",fade*(.065+.127*load_factor)*smoothstep(.0,.109,speed),response,.369+.689*speed,spot)
    if tram.phase==tram.Phase.PLATFORM:
        var d := 0 if along>4. else (2 if along< -4. else 1)
        var door: Vector3 = tram._car[d].transform*Vector3(1.2 if d==2 else -1.2,1.53,.0 if d==1 else -2.094)
        if _prior<.61 and tram._timer>=.61:
            _play("auf",door,.304*fade)
        if _prior<9.44 and tram._timer>=9.44:
            _play("zu",door,.327*fade)
        _prior = tram._timer
    else:
        _prior = .0
        if _cooldown<=.0 and gap<minf(13.,tram.speed*1.72+2.6) and speed>.18:
            var nose: Vector3 = tram._car[0].transform*Vector3(.0,1.1,4.7)
            _play("glocke",nose,.251*fade)
            _cooldown = 12.
