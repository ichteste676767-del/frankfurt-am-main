extends Node3D
## Short, dry close-miked transients. The park and distance are supplied by
## the normal exterior bus. No mixer registrations, music or global volumes.
const RATE:=22050
const DURATIONS:=[.214,.182,.519,.219,.156,.501]
enum { BOOT, STONE, PIPE, CORD, STEP, CLAP }
var _bank: Array[AudioStreamWAV]=[]
var _voices: Array[AudioStreamPlayer3D]=[]
var _cursor:=0
var _pitch:=.0
var ear:=Vector3.ZERO
var _data: Array[PackedByteArray]=[]
var _job:=-1

static func _synth(data: Array[PackedByteArray]) -> void:
    var rng:=RandomNumberGenerator.new()
    rng.seed=6974
    for kind in DURATIONS.size():
        var count:=int(RATE*DURATIONS[kind])
        var bytes:=PackedByteArray()
        bytes.resize(count*2)
        var low:=.0
        var mid:=.0
        for i in count:
            var t:=float(i)/RATE
            var noise:=rng.randf_range(-1.,1.)
            low=lerpf(low,noise,.104)
            mid=lerpf(mid,noise,.68)
            var value:=.0
            match kind:
                BOOT:
                    var ring:=TAU*(106.*t+.63*(1.-exp(-t*82.)))
                    value=(.51*sin(ring)+.26*sin(ring*1.721)+.57*low)*exp(-t*26.)
                    value+=(noise-mid)*.95*exp(-t*179.)+.45*mid*exp(-t*85.)
                STONE:
                    var k:=TAU*(144.*t+.34*(1.-exp(-t*106.)))
                    value=(.41*sin(k)+.21*sin(k*2.39)+.24*sin(k*.65)+.39*low)*exp(-t*33.)
                    value+=(noise*.42+mid*.28)*exp(-t*137.)
                PIPE:
                    value=.25*sin(609.*t*TAU)*exp(-t*9.7)+.21*sin(979.*t*TAU)*exp(-t*13.8)
                    value+=.13*sin(2251.*t*TAU)*exp(-t*17.4)+mid*.84*exp(-t*95.)
                CORD:
                    var rasp:=.45+.49*pow(sin(113.*t+sin(43.*t)),6.)
                    value=(.46*mid+low*.94)*rasp*exp(-t*12.)
                    value+=.43*sin(TAU*(68.*t+.6*(1.-exp(-t*65.))))*exp(-t*17.)
                STEP:
                    value=.53*low*exp(-t*36.)+mid*.42*exp(-t*43.)
                    value+=.28*sin(TAU*(413.*t+.38*sin(37.*t)))*exp(-t*42.)
                CLAP:
                    for delay: float in [.012,.068,.186,.235,.312,.388]:
                        var u:=t-delay
                        if u>.0 and u<.078:
                            value+=(mid*.74+.28*sin(TAU*u*937.)+low*.67)*exp(-u*53.)
            value*=minf(1.,t*1980.)*minf(1.,(count-i)*.007)
            bytes.encode_s16(i*2,roundi(clampf(value,-.973,.973)*32767.))
        data.append(bytes)

func setup(bus: StringName) -> void:
    for i in 5:
        var voice:=AudioStreamPlayer3D.new()
        voice.attenuation_model=AudioStreamPlayer3D.ATTENUATION_DISABLED
        voice.max_db=.0
        voice.bus=bus
        voice.max_distance=42.
        voice.panning_strength=.87
        add_child(voice)
        _voices.append(voice)
    _job=WorkerThreadPool.add_task(_synth.bind(_data),false,"Ball, Netz und Pflaster")

func ready_sounds() -> bool:
    if _job<0: return not _bank.is_empty()
    if not WorkerThreadPool.is_task_completed(_job): return false
    _finish()
    for data in _data:
        var stream:=AudioStreamWAV.new()
        stream.format=AudioStreamWAV.FORMAT_16_BITS
        stream.mix_rate=RATE
        stream.data=data
        _bank.append(stream)
    _data.clear()
    return true

func _finish() -> void:
    if _job>=0:
        WorkerThreadPool.wait_for_task_completion(_job)
        _job=-1

func play(kind: int,at: Vector3,gain: float,pitch:=1.) -> void:
    if not ready_sounds(): return
    var d:=at.distance_to(ear)
    var level:=gain*(1.-smoothstep(17.,31.,d))/sqrt(1.+d*d*.057)
    if level<.002: return
    var voice:=_voices[_cursor]
    _cursor=(_cursor+1)%_voices.size()
    voice.stop()
    voice.stream=_bank[kind]
    voice.position=at
    voice.volume_linear=level
    _pitch=fposmod(_pitch+.618,1.)
    voice.pitch_scale=pitch*(.943+.113*_pitch)
    voice.play()

func quiet() -> void:
    for voice in _voices: voice.stop()

func _exit_tree() -> void:
    _finish()
