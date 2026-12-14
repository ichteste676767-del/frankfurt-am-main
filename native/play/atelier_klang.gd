extends RefCounted
## Quiet near-field sounds for the cut and the clothes rail. Build a
## short mono sample once per sound, never touch global random state.
const HZ:=24000
enum Cue { HANGER, FABRIC, SCISSORS }
var _clips: Dictionary={}
var _source: AudioStreamPlayer3D
var _last:=-1.

static func clip(cue: Cue) -> AudioStreamWAV:
    var rng:=RandomNumberGenerator.new()
    rng.seed=6903+cue
    var samples:=PackedByteArray()
    var count:=roundi(HZ*(.411 if cue==Cue.SCISSORS else .29))
    samples.resize(2*count)
    var old:=.0
    var low:=.0
    var soft:=.0
    for i in count:
        var t:=float(i)/HZ
        var noise:=rng.randf_range(-1.,1.)
        var high:=noise-old
        old=noise
        low=lerpf(low,noise,.57)
        soft=lerpf(soft,low,.11)
        var rub:=(low-soft)*smoothstep(.0,.042,t)*(1.-smoothstep(.053,.277,t))
        var value:=.0
        match cue:
            Cue.HANGER:
                # The hook drags, then two pieces of wood knock together.
                value=.26*rub
                var b:=t-.065 if t<.131 else t-.131
                if b>.0:
                    var strike:=.57 if t>.131 else 1.
                    value+=strike*(.29*sin(2430.*b)+.16*sin(4382.*b)+.18*noise)*exp(-119.*b)
                    value+=strike*.073*sin(16317.*b)*exp(-57.*b)
            Cue.FABRIC:
                value=.48*rub*(.72+.28*sin(51.*t))+.125*soft*sin(PI*t/.29)
            Cue.SCISSORS:
                # Slide of the blades, short stop, quieter second snip.
                var b:=t if t<.174 else t-.174
                var travel:=.079 if t<.174 else .068
                var press:=b-travel
                value=high*.22*smoothstep(.0,travel,b)*(1.-smoothstep(.0,.014,press))
                if press>.0:
                    value+=exp(-163.*press)*(.32*sin(19295.*press)+.18*sin(30735.*press)+.17*noise)
                    value+=.082*exp(-49.*press)*sin(15217.*press)
                if t>=.174:
                    value*=.76
        samples.encode_s16(i*2,roundi(clampf(value,-.98,.98)*32767.))
    var wave:=AudioStreamWAV.new()
    wave.format=AudioStreamWAV.FORMAT_16_BITS
    wave.mix_rate=HZ
    wave.data=samples
    return wave

func play(owner: Node,game,position: Vector3,cue: Cue,now: float) -> void:
    if DisplayServer.get_name()=="headless" or game.volume<.001:
        return
    if cue==Cue.HANGER and now-_last<.13:
        return
    if not _source:
        _source=AudioStreamPlayer3D.new()
        _source.unit_size=1.6
        _source.panning_strength=.47
        owner.add_child(_source)
    if not _clips.has(cue):
        _clips[cue]=clip(cue)
    _source.global_position=position
    _source.volume_db=linear_to_db(game.volume)-7.
    _source.pitch_scale=1.+.037*sin(now*5.7)
    _source.stream=_clips[cue]
    _source.play()
    _last=now

func stop() -> void:
    if _source:
        _source.stop()
        _source.queue_free()
        _source=null
    _last=-1.
