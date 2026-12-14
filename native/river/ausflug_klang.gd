extends RefCounted
## Separate motor, bow wave and double bell. All three are native exterior
## voices, so the regular pause, master and underwater mix still apply.
const Line=preload("res://river/ausflug.gd")
const Mixer=preload("res://klang/mischung.gd")
const DRIVE:="pauline_antrieb"
const SURF:="pauline_bug"
const BELL:="pauline_glocke"
var _mix: Mixer
var _load:=.0
var _rpm:=.72
var _running:=false

static func _sample(name: String,loop: bool) -> AudioStreamWAV:
    var wav:=AudioStreamWAV.new()
    wav.format=AudioStreamWAV.FORMAT_16_BITS
    wav.mix_rate=24000
    wav.data=FileAccess.get_file_as_bytes(Line.DIR+name+".pcm")
    if loop:
        wav.loop_mode=AudioStreamWAV.LOOP_FORWARD
        wav.loop_end=wav.data.size()>>1
    return wav

func bind(mix: Mixer) -> void:
    if not mix or not mix.layers.has("gischt"):
        return
    _mix=mix
    if not mix.layers.has(DRIVE):
        mix.stream_layer(DRIVE,_sample("schrauben",true),true)
        mix.stream_layer(SURF,mix.layers.gischt.stream,true)
        mix.stream_layer(BELL,_sample("glocke",false),true)

func chime(line: Line,sailing: bool) -> void:
    if not _mix or _mix._pause or _mix._master<=.0:
        return
    var voice:=_mix.layers[BELL] as AudioStreamPlayer3D
    voice.global_position=line.ship.to_global(Vector3(.0,1.96,-4.62))
    voice.volume_linear=.271 if sailing else .174
    voice.pitch_scale=1. if sailing else .924
    voice.play(.0 if sailing else .342)

func tick(line: Line,cam: Vector3,dt: float) -> void:
    if not _mix:
        return
    var bell:=_mix.layers[BELL] as AudioStreamPlayer3D
    if bell.playing:
        bell.global_position=line.ship.to_global(Vector3(.0,1.96,-4.62))
    var wash:=smoothstep(.42,6.6,line.speed)
    var load:=.776*wash+.212*absf(line._accel)+.113*absf(line._swing)
    _load=lerpf(_load,load,1.-exp(-dt*3.4))
    var bridge:=1.-smoothstep(4.,14.,absf(line.hull.position.x-427.25-.228*line.hull.position.z))
    _rpm=lerpf(_rpm,.72+.536*_load,1.-exp(-dt*5.7))
    var stern:=line.ship.to_global(Vector3(.0,.56,-6.84))
    var bow:=line.ship.to_global(Vector3(.0,.32,6.29))
    var engine:=(.013+.091*_load)*(1.+bridge*.26)/(1.+.037*cam.distance_to(stern))
    var wave:=(.135+.037*bridge)*wash/(1.+.029*cam.distance_to(bow))
    _mix.fade(DRIVE,engine,1.-exp(-dt*5.16),_rpm,stern)
    _mix.fade(SURF,wave,1.-exp(-dt*4.227),.732+.214*wash,bow)
    _running=true

func clear() -> void:
    if _running and is_instance_valid(_mix) and _mix.layers.has(DRIVE):
        _mix.fade(DRIVE,.0,1.)
        _mix.fade(SURF,.0,1.)
        _mix.layers[BELL].stop()
    _running=false
    _rpm=.72
    _load=.0
