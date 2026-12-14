extends RefCounted

## Short spatial one-shots. Like the diesel, all three voices are children
## of the game mixer so its master, pause, exterior filter and reset apply.
const Mixer=preload("res://klang/mischung.gd")
const RATE:=16000
var horn: AudioStreamPlayer3D
var strike: AudioStreamPlayer3D
var rail: AudioStreamPlayer3D

func _init(mix: Mixer) -> void:
    horn=_voice(mix,_signal(),18.)
    strike=_voice(mix,_rub(false),11.)
    rail=_voice(mix,_rub(true),11.)

func _voice(mix: Mixer,sound: AudioStreamWAV,near: float) -> AudioStreamPlayer3D:
    var player:=AudioStreamPlayer3D.new()
    player.stream=sound
    player.bus=mix.exterior
    player.unit_size=near
    player.max_distance=86.
    player.max_db=.0
    player.panning_strength=.87
    mix.add_child(player)
    return player

func _clip(pcm: PackedByteArray) -> AudioStreamWAV:
    var sound:=AudioStreamWAV.new()
    sound.mix_rate=RATE
    sound.format=AudioStreamWAV.FORMAT_16_BITS
    sound.data=pcm
    return sound

# Short double blast. Two slightly detuned reeds, rising pressure and a
# darker tail as the valves close. Smaller vessels play the higher register.
func _signal() -> AudioStreamWAV:
    var pcm:=PackedByteArray()
    pcm.resize(2*RATE)
    var phase:=.0
    for i in RATE:
        var t:=float(i)/RATE
        var age:=t if t<.466 else t-.466
        var end:=.40 if t<.466 else .53
        var air:=smoothstep(.0,.041,age)*(1.-smoothstep(end-.144,end,age))
        phase+=TAU*(.968+.032*air+.0017*sin(37.*t))/RATE
        var low:=sin(157.*phase)+.61*sin(314.*phase)+.32*sin(471.*phase)
        var high:=sin(186.7*phase)+.63*sin(373.4*phase)+.29*sin(746.8*phase)
        pcm.encode_s16(2*i,roundi((low+.71*high)*air*9400.))
    return _clip(pcm)

# A low resonant hull thump and metal rattle can be mixed independently of
# the rubber strake rubbing along the rail. No file I/O in a collision.
func _rub(scrape: bool) -> AudioStreamWAV:
    var rng:=RandomNumberGenerator.new()
    rng.seed=60311
    var pcm:=PackedByteArray()
    pcm.resize(RATE*3/2)
    var air:=.0
    var body:=.0
    var grit:=.0
    for i in (pcm.size()>>1):
        var t:=float(i)/RATE
        var noise:=rng.randf_range(-1.,1.)
        air=lerpf(air,noise,.61)
        body=lerpf(body,air,.08)
        grit=lerpf(grit,body,.026)
        var sample: float
        if scrape:
            var stick:=.53+.25*sin(71.*t+grit*16.)+.16*sin(209.*t)
            var squeak:=sin(TAU*(224.*t+34.*t*t)+grit*4.)
            sample=(.56*(air-body)+1.4*body+.21*squeak)*stick
            sample*=smoothstep(.0,.024,t)*(1.-smoothstep(.19,.73,t))
        else:
            var phase:=TAU*(57.*t+.85*(1.-exp(-t*48.)))
            var thump:=sin(phase)+.58*sin(2.17*phase)+.23*sin(4.36*phase)
            var ring:=.17*sin(1184.*t)+.096*sin(3073.*t)
            var knock:=exp(-t*18.)+.31*exp(-absf(t-.107)*64.)
            sample=(.42*thump+1.6*body)*knock+.45*air*exp(-t*35.)+ring*exp(-t*7.)
            sample*=smoothstep(.0,.002,t)*(1.-smoothstep(.54,.74,t))
        pcm.encode_s16(i*2,roundi(tanh(sample*1.52)*30800.))
    return _clip(pcm)

func _play(voice: AudioStreamPlayer3D,where: Vector3,pitch: float,volume: float) -> void:
    if not is_instance_valid(voice) or voice.stream_paused or volume<.008:
        return
    voice.global_position=where
    voice.volume_linear=volume
    voice.pitch_scale=pitch
    voice.play()

func warn(where: Vector3,length: float) -> void:
    _play(horn,where,lerpf(1.48,.94,smoothstep(8.,18.,length)),.36)

func impact(where: Vector3,closing: float,slip: float) -> void:
    var force:=smoothstep(.0,17.,closing)
    _play(strike,where,1.22-.39*force,.14+.72*sqrt(force))
    _play(rail,where,.76+.54*smoothstep(2.,21.,slip),.47*smoothstep(.7,12.,slip))

func release() -> void:
    for voice in [horn,strike,rail]:
        if is_instance_valid(voice):
            voice.stop()
            voice.queue_free()
