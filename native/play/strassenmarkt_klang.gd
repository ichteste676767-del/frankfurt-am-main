extends RefCounted
## Short positional one-shots. No mixer changes, background players,
## files or timers survive a departure from the street.
const Bite=preload("res://play/schmaus_ton.gd")
const HZ:=22050
const DURATION:={"low":.273,"mid":.256,"high":.357,"sizzle":.794,"stamp":.201,"hit":.225,"miss":.178,"catch":.167,"lift":.13}
const NOTES:=["low","mid","high"]
var _audio: Dictionary={}
var _pool: Array[AudioStreamPlayer3D]=[]
var _slot:=0

static func sample(cue: String) -> AudioStreamWAV:
    if cue=="crunch": return Bite.sample(Bite.CRUNCH)
    var rng:=RandomNumberGenerator.new()
    rng.seed=1772+hash(cue)
    var data:=PackedByteArray()
    var duration: float=DURATION[cue]
    data.resize(2*roundi(HZ*duration))
    var lo:=.0
    var prev:=.0
    var tick:=.0
    var note:=NOTES.find(cue)
    var hz: float=[293.66,440.,659.26][maxi(0,note)]
    for j in data.size()/2:
        var t:=float(j)/HZ
        var n:=rng.randf_range(-1.,1.)
        var rim:=n-prev
        prev=n
        lo=lerpf(lo,n,.135)
        var s:=.0
        if note>=0:
            var u:=t if t<.043 else t-.043
            var strike:=TAU*hz*u
            s=(.42*sin(strike)+.18*sin(strike*2.013)+.097*sin(strike*3.93))*exp(-u*(20.-note*4.))
            s+=.23*rim*exp(-u*159.)+.22*sin(strike*5.58)*exp(-u*32.)
            if t>.043: s*=.73
        elif cue=="sizzle":
            if rng.randf()<.0064: tick=rng.randf_range(.27,.96)
            tick*=.971
            s=(.054+.184*tick)*(.74*rim+.395*n)+.109*lo
            s*=smoothstep(.0,.08,t)*(1.-smoothstep(.44,duration,t))
        elif cue=="lift":
            s=lo*.68*sin(t*PI/duration)
        elif cue=="stamp":
            var u:=t if t<.065 else t-.065
            s=(.24*n+.51*sin(u*(832.-335.*u)))*exp(-u*44.)
            if t>.065: s*=.54
        elif cue=="catch":
            s=(.45*sin(t*1034.-t*t*3242.)+.89*lo+.106*n)*exp(-t*28.)
        else:
            var f:=TAU*(587. if cue=="hit" else 191.)
            s=.37*(sin(t*f)+.36*sin(t*f*1.516))*exp(-t*18.)
        s*=smoothstep(.0,.0013,t)*(1.-smoothstep(duration-.032,duration,t))
        data.encode_s16(2*j,roundi(clampf(s,-.98,.98)*32767.))
    var stream:=AudioStreamWAV.new()
    stream.mix_rate=HZ
    stream.format=AudioStreamWAV.FORMAT_16_BITS
    stream.data=data
    return stream

func play(parent: Node3D,at: Vector3,cue: String,volume: float,ambient:=false) -> void:
    if DisplayServer.get_name()=="headless" or volume<.001: return
    if not _audio.has(cue): _audio[cue]=sample(cue)
    if _pool.size()<=_slot:
        var voice:=AudioStreamPlayer3D.new()
        parent.add_child(voice)
        voice.max_distance=14.
        voice.panning_strength=.72
        _pool.append(voice)
    var channel:=_pool[_slot]
    _slot=(_slot+1)%4
    channel.stop()
    channel.unit_size=2.28 if ambient else 3.8
    channel.volume_db=linear_to_db(volume)-(11.5 if ambient else 6.7)
    channel.stream=_audio[cue]
    channel.global_position=at
    channel.play()

func stop() -> void:
    for v in _pool: v.stop()
