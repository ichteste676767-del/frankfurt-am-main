extends AudioStreamPlayer
## A short two-curtain shutter and a quieter two-note timer. No global RNG.
var _shutter: AudioStreamWAV
var _timer: AudioStreamWAV

static func sound(timer: bool) -> AudioStreamWAV:
    var rng:=RandomNumberGenerator.new()
    rng.seed=690069
    var length:=3360
    var data:=PackedByteArray()
    data.resize(length*2)
    var prior:=.0
    for i in length:
        var t:=float(i)/24000.
        var value:=.0
        if timer:
            value=.25*(sin(6701.*t)+.21*sin(10053.*t))*smoothstep(.0,.004,t)*exp(-t*42.)
        else:
            var noise:=rng.randf_range(-1.,1.)
            var high:=noise-prior
            prior=noise
            var second:=t>.052
            var beat:=t-.052 if second else t
            var tick:=sin(beat*(7620. if second else 4910.))
            value=(tick*.34+high*.26+noise*.32)*exp(-beat*114.)*(.65 if second else 1.)
            value+=.21*sin(beat*1880.)*exp(-beat*73.)
        data.encode_s16(i*2,roundi(clampf(value,-1.,1.)*28000.))
    var wave:=AudioStreamWAV.new()
    wave.mix_rate=24000
    wave.format=AudioStreamWAV.FORMAT_16_BITS
    wave.data=data
    return wave

func cue(timer:=false) -> void:
    if timer and not _timer: _timer=sound(true)
    if not timer and not _shutter: _shutter=sound(false)
    stream=_timer if timer else _shutter
    volume_db=-10.
    play()
