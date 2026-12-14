extends RefCounted
## Restrained, local Foley. All variation is deterministic and independent
## of city simulation. A rapid card change never stacks paper voices.
enum { PAPER, CASH, SHORT, CRUNCH, BITE, SIP, CHINA }
const HZ:=24000
var _clips: Dictionary={}
var _voice: AudioStreamPlayer3D
var _last:=-1.

static func sample(cue: int) -> AudioStreamWAV:
    var rng:=RandomNumberGenerator.new()
    rng.seed=1957+cue
    var data:=PackedByteArray()
    var length: float=[.154,.33,.15,.371,.248,.412,.398][cue]
    data.resize(2*roundi(HZ*length))
    var low:=.0
    var prev:=.0
    var tick:=.0
    var phase:=.0
    for i in data.size()/2:
        var t:=float(i)/HZ
        var n:=rng.randf_range(-1.,1.)
        var high:=n-prev
        prev=n
        low=lerpf(low,n,.146)
        var s:=.0
        match cue:
            PAPER:
                s=(.23*high+.63*low)*sin(PI*t/length)*(.4+.3*sin(t*92.)+.21*sin(t*227.))
            CASH,CHINA:
                var b:=t-.077 if t>.077 and cue==CASH else t
                var f:=1181. if cue==CHINA else (1324. if t>.077 else 994.)
                s=.31*n*exp(-b*214.)+.18*sin(TAU*f*b)*exp(-b*19.)+.089*sin(TAU*f*2.7*b)*exp(-b*29.)
                s+=.247*sin(b*1100.)*exp(-b*55.)
            SHORT:
                s=.19*sin(t*1142.)*exp(-23.*t)
            CRUNCH,BITE:
                if rng.randf()<.009:
                    tick=rng.randf_range(.27,.98)
                tick*=.961
                s=(.41*high*tick+.39*low)*(.59+.41*cos(t*48.))*exp(-t*4.)
                if cue==BITE:
                    s=low*.43*exp(-t*7.)+.39*s
            SIP:
                phase+=TAU*(370.+245.*sin(t*16.)+50.*low)/HZ
                s=(low*.44+.061*sin(phase)+.084*sin(phase*.47))*(.49+.51*sin(27.*t))*sin(PI*t/length)
        s*=smoothstep(.0,.0013,t)*(1.-smoothstep(length-.025,length,t))
        data.encode_s16(i*2,roundi(clampf(s,-.96,.96)*32767.))
    var wav:=AudioStreamWAV.new()
    wav.mix_rate=HZ
    wav.format=AudioStreamWAV.FORMAT_16_BITS
    wav.data=data
    return wav

func play(owner: Node,game,at: Vector3,cue: int,now: float) -> void:
    if DisplayServer.get_name()=="headless" or game.volume<.001 or (cue==PAPER and now-_last<.096):
        return
    if not _voice:
        _voice=AudioStreamPlayer3D.new()
        _voice.unit_size=1.5
        _voice.panning_strength=.39
        owner.add_child(_voice)
    if not _clips.has(cue):
        _clips[cue]=sample(cue)
    _voice.global_position=at
    _voice.volume_db=linear_to_db(game.volume)-(12. if cue==PAPER else 7.)
    _voice.pitch_scale=1.+.037*sin(now*5.7)
    _voice.stream=_clips[cue]
    _voice.play()
    _last=now

func stop() -> void:
    if _voice:
        _voice.stop()
        _voice.queue_free()
        _voice=null
    _last=-1.
