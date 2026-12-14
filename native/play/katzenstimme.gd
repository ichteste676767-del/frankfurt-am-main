extends RefCounted
## Original CC0 field recordings from Kerzoven. See CREDITS.md.
const BASE:="res://content/katzenstimme/"
const CRIES:=["mewfood","mewpurr","mewpurr2","softmew"]
var mix
var clock:=.0
var count:=0
var _ready:=false
var _purr: AudioStreamPlayer3D

func _clip(id: String) -> AudioStreamWAV:
    var stream:=AudioStreamWAV.new()
    stream.mix_rate=24000
    stream.format=AudioStreamWAV.FORMAT_16_BITS
    stream.data=FileAccess.get_file_as_bytes(BASE+id+".pcm")
    return stream

func setup(bus) -> void:
    if not bus or not bus._active: return
    mix=bus
    _ready=true
    for id in CRIES: mix.sounds["bembel_"+id]=_clip(id)
    var loop:=_clip("purractive_loop")
    loop.loop_mode=AudioStreamWAV.LOOP_FORWARD
    loop.loop_end=loop.data.size()>>1
    mix.stream_layer("bembel",loop,true)
    _purr=mix.layers.bembel

func call_out(at: Vector3,distance: float,quiet:=false) -> void:
    if not _ready or clock>.0 or distance>23.: return
    var index: int=([1,3,2][count%3] if quiet else [0,3,0,2][count%4])
    var gain: float=[.48,.21,.23,.27][index]
    mix.play("bembel_"+CRIES[index],gain*(1.-smoothstep(3.,23.,distance)),.98+.016*(count%5),at)
    clock=3.0
    count+=1

func tick(dt: float,where: Vector3,purr: float) -> void:
    clock=maxf(.0,clock-dt)
    if _ready and (purr>.0 or _purr.playing):
        mix.fade("bembel",.197*purr,1.-exp(-dt*9.),1.,where)

func silence() -> void:
    if _ready and _purr.playing:
        _purr.stop()
        _purr.volume_db=-80.
