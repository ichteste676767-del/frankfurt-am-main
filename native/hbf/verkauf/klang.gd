extends RefCounted
## Short local sounds. No shared random state, no changes to the mixer.
const F=preload("res://play/schmaus_ton.gd")
const ALIAS:={"click":F.SHORT,"paper":F.PAPER,"clink":F.CHINA,"win":F.CASH}
const HZ:=22050
var cache:={}
var voice: AudioStreamPlayer3D
var last:=-1.

func play(owner: Node,at: Vector3,what: String,gain: float,now: float) -> void:
    if DisplayServer.get_name()=="headless" or gain<.001 or what=="": return
    if what=="stop":
        if voice: voice.stop()
        return
    if what=="click" and now-last<.065: return
    if not voice:
        voice=AudioStreamPlayer3D.new()
        voice.unit_size=1.84
        voice.max_distance=12.
        voice.panning_strength=.47
        owner.add_child(voice)
    if not cache.has(what): cache[what]=F.sample(ALIAS[what]) if ALIAS.has(what) else sample(what)
    voice.global_position=at
    voice.stream=cache[what]
    voice.volume_db=linear_to_db(gain)-(11. if what in ["paper","click"] else 5.8)
    voice.pitch_scale=1.+.041*sin(now*5.7)
    voice.play()
    last=now

func stop() -> void:
    if voice: voice.stop()

static func sample(what: String) -> AudioStreamWAV:
    var rng:=RandomNumberGenerator.new()
    rng.seed=hash(what)
    var pour:=what=="pour"
    var dice:=what=="dice"
    var delay:=.48 if pour else (.34 if what=="stamp" else .0)
    var length:=.87 if dice else (.71 if pour else .24)
    var pcm:=PackedByteArray()
    pcm.resize(roundi((delay+length)*HZ)*2)
    var hit:=.0
    var frequency:=.0
    var low:=.0
    var phase:=.0
    for i in pcm.size()/2:
        var t:=float(i)/HZ-delay
        if t<.0: continue
        var n:=rng.randf_range(-1.,1.)
        low=lerpf(low,n,.19)
        var s:=.0
        if pour:
            if rng.randf()<.003:
                frequency=rng.randf_range(540.,1470.)
                hit=rng.randf_range(.15,.43)
            hit*=.989
            phase+=TAU*frequency/HZ
            s=(low*.54+hit*sin(phase)*.36)*(.86+.14*cos(t*34.))
        else:
            if t<.00005 or (dice and t>.095 and t<.79 and rng.randf()<.003 and hit<.15):
                frequency=rng.randf_range(511.,1091.) if dice else (248. if what=="stamp" else 971.)
                hit=rng.randf_range(.64,.99)
                phase=.0
            phase+=TAU*frequency/HZ
            hit*=.993 if dice else .996
            s=hit*(.29*n+.22*sin(phase)+.27*sin(phase*.44)+.12*sin(phase*2.83))
            if what=="stamp": s+=.46*sin(539.*t)*exp(-t*48.)
            if what=="type" and t>.063: s+=.16*sin((t-.063)*16930.)*exp(-(t-.063)*32.)
        s*=smoothstep(.0,.002,t)*(1.-smoothstep(length-.01,length,t))
        pcm.encode_s16(i*2,roundi(clampf(s,-.95,.95)*32767.))
    var wav:=AudioStreamWAV.new()
    wav.mix_rate=HZ
    wav.format=AudioStreamWAV.FORMAT_16_BITS
    wav.data=pcm
    if pour:
        wav.loop_mode=AudioStreamWAV.LOOP_FORWARD
        wav.loop_begin=roundi(delay*HZ)
        wav.loop_end=pcm.size()/2
    return wav
