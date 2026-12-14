extends RefCounted
## Existing German takes, emitted from the speaker's moving mouth. Use
## the outdoor bus so pause, volume and underwater filtering are shared.
const Mixer=preload("res://klang/mischung.gd")
const Guest=preload("res://mainfunk/gast.gd")
const RATE:=16000
var line: AudioStreamPlayer3D
var horn: AudioStreamPlayer3D
var squeak: AudioStreamPlayer3D
var talking: Guest
var subtitle:=""
var left:=.0
var _spoken:=.0
var _clock:=.0
var _bank
var _cache:={}

func setup(mix: Mixer,bank) -> void:
    _bank=bank
    if not is_instance_valid(mix) or not mix._active:
        return
    line=_voice(mix,23.)
    horn=_voice(mix,10.)
    squeak=_voice(mix,14.)
    horn.stream=_reed(false)
    squeak.stream=_reed(true)

func _voice(mix: Mixer,radius: float) -> AudioStreamPlayer3D:
    var player:=AudioStreamPlayer3D.new()
    player.bus=mix.exterior
    player.unit_size=radius
    player.max_distance=81.
    player.panning_strength=.87
    player.max_db=.0
    mix.add_child(player)
    return player

# A little brass bulb horn and the rubber captain's much higher squeaker.
# Short changing harmonics follow the two pressure envelopes.
func _reed(toy: bool) -> AudioStreamWAV:
    var clip:=AudioStreamWAV.new()
    clip.mix_rate=RATE
    clip.format=AudioStreamWAV.FORMAT_16_BITS
    var pcm:=PackedByteArray()
    var total:=roundi((.51 if toy else .68)*RATE)
    pcm.resize(total*2)
    var phase:=.0
    for i in total:
        var time:=float(i)/RATE
        var second:=time>(.217 if toy else .292)
        var t:=time-(.217 if toy else .292) if second else time
        var length:=(.27 if second else .181) if toy else (.36 if second else .19)
        var air:=smoothstep(.0,.018,t)*(1.-smoothstep(.58*length,length,t))
        var hz:=lerpf(468.,874. if second else 1014.,air) if toy else 329.*(.958+.042*air)
        phase+=TAU*hz*(1.+.008*sin(t*82.))/RATE
        var tone:=sin(phase)+sin(phase*2.)*.45+sin(phase*3.07)*.18
        if not toy:
            tone+=.8*sin(phase*1.249)+.31*sin(phase*2.498)
        pcm.encode_s16(i*2,roundi(tanh(tone*1.1)*air*26400.))
    clip.data=pcm
    return clip

func _play(node: AudioStreamPlayer3D,at: Vector3,pitch: float,volume: float) -> void:
    if is_instance_valid(node) and node.stream and not node.stream_paused:
        node.global_position=at
        node.pitch_scale=pitch
        node.volume_linear=volume
        node.play()

func toot(at: Vector3,rude:=false) -> void:
    _play(horn,at,.772 if rude else 1.15,.42 if rude else .29)

func quack(at: Vector3,pitch:=1.) -> void:
    _play(squeak,at,pitch,.26)

func say(actor: Guest,id: String) -> void:
    if not _bank:
        return
    subtitle=_bank.text_for(id)
    if subtitle.is_empty():
        return
    talking=actor
    _clock=.0
    _spoken=1.44
    if is_instance_valid(line):
        line.stop()
        if not _bank.busy() and _bank.recorded(id):
            if not _cache.has(id):
                var clip:=AudioStreamMP3.new()
                clip.data=FileAccess.get_file_as_bytes(_bank.BASE+_bank.dialogue[id][2])
                _cache[id]=clip
            line.stream=_cache[id]
            _spoken=line.stream.get_length()
            _play(line,actor.eyes_world(),.982+float(hash(actor.call_name)%7)*.006,.94)
    left=maxf(clampf(1.+.041*subtitle.length(),2.32,3.98),_spoken+.17)

func tick(dt: float,at: Vector3) -> void:
    if is_instance_valid(horn) and horn.playing:
        horn.global_position=at
    if left<=.0:
        return
    _clock+=dt
    left=maxf(.0,left-dt)
    if left<=.0:
        talking=null
        subtitle=""
    elif is_instance_valid(line) and is_instance_valid(talking):
        line.global_position=talking.eyes_world()

func mouth(actor: Guest) -> float:
    if actor!=talking or _clock>=_spoken:
        return .0
    return (.53+.26*sin(_clock*35.)+.15*sin(_clock*17.))*smoothstep(.0,.09,_clock)*smoothstep(.0,.16,_spoken-_clock)

func quiet() -> void:
    left=.0
    subtitle=""
    talking=null
    for node in [horn,line,squeak]:
        if is_instance_valid(node):
            node.stop()
