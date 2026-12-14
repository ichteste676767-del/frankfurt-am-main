extends AudioStreamPlayer3D
## Short physical cues on the existing exterior bus. The two-note answer
## comes from the person, even when they are just outside the picture.
enum {CLIP, ANSWER, PAPER, STAMP}
const RATE:=22050
const LENGTH:=[.32,.56,.67,.34]
const VOLUME:=[.28,.25,.19,.31]
static var _samples:Array[AudioStreamWAV]=[null,null,null,null]

static func _make(id:int) -> AudioStreamWAV:
    var wav:=AudioStreamWAV.new()
    var seed_local:=RandomNumberGenerator.new()
    seed_local.seed=1274+id
    var samples:=PackedByteArray()
    var n:=roundi(LENGTH[id]*RATE)
    samples.resize(n*2)
    var lo:=.0
    var mid:=.0
    var phase:=.0
    for j in n:
        var t:=j/float(RATE)
        var hiss:=seed_local.randf_range(-1.,1.)
        lo=lerpf(lo,hiss,.14)
        mid=lerpf(mid,hiss,.61)
        var grain:=mid-lo
        var sample:=.0
        match id:
            CLIP:
                # The rack latches close 115 ms apart.
                var u:=t if t<.115 else t-.115
                var ring:=sin(TAU*u*1637.)+.6*sin(TAU*u*2226.)
                sample=(grain*.85+ring*.24)*exp(-u*66.)+lo*.4*exp(-u*19.)
                sample+=sin(TAU*u*183.)*exp(-u*49.)*.38
            ANSWER:
                var u:=t if t<.21 else t-.21
                var pitch:=1190. if t<.21 else 904.
                var attack:=smoothstep(.0,.032,u)
                var envelope:=attack*(1.-smoothstep(.071,.173 if t<.21 else .31,u))
                phase+=TAU/RATE*(pitch+102.*attack-61.*u+12.*sin(t*39.)+lo*49.)
                sample=(sin(phase)*.52+sin(2.*phase)*.032+grain*.32)*envelope
            PAPER:
                var touch:=.12+.88*pow(absf(sin(29.*t+sin(16.*t))),1.8)
                sample=(grain*.59+hiss*.21)*touch
                sample+=.22*sin(1210.*t+.92*sin(99.*t))*lo
            STAMP:
                var u:=t if t<.137 else t-.137
                var hit:=sin(TAU*(119.*u+.45*(1.-exp(-u*105.))))
                var spring:=sin(TAU*802.*u)*.3+grain*.84
                sample=(hit*.69+lo)*exp(-u*26.)+spring*exp(-u*98.)
                if t>=.137: sample*=.41
        sample*=smoothstep(.0,.001,t)*(1.-smoothstep(LENGTH[id]-.08,LENGTH[id],t))
        samples.encode_s16(j*2,roundi(clampf(sample,-1.,1.)*29500.))
    wav.format=AudioStreamWAV.FORMAT_16_BITS
    wav.mix_rate=RATE
    wav.data=samples
    return wav

func cue(game,id:int,where:Vector3,pitch:=1.) -> void:
    var mix=game.klang.mix
    if not mix or not mix._active or mix._pause or mix._master<=.0: return
    if not _samples[id]: _samples[id]=_make(id)
    bus=mix.exterior
    global_position=where
    unit_size=12. if id==ANSWER else 4.
    max_distance=52.
    max_db=-5.
    volume_linear=VOLUME[id]
    pitch_scale=pitch
    stream=_samples[id]
    play()
