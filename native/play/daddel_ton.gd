extends Node
## Short original monophonic samples. Voices feed the existing indoor mix
## so that the game's volume and mute controls apply to every cabinet.
var motor: AudioStreamPlayer
var bank: Dictionary={}
var voices: Array[AudioStreamPlayer]=[]
var index:=0
var beat:=0
var next:=.0
const BASS:=[0,0,7,10,5,5,12,10,3,3,10,12,-2,-2,5,7]
const HOOK:=[12,19,22,17,15,12,10,7,12,19,24,22,19,17,10,7]

func setup(bus: StringName) -> void:
    if bus==&"" or not voices.is_empty(): return
    motor=AudioStreamPlayer.new()
    motor.bus=bus
    motor.stream=_motor_loop()
    add_child(motor)
    for i in 12:
        var voice:=AudioStreamPlayer.new()
        voice.bus=bus
        add_child(voice)
        voices.append(voice)
    for id in ["coin","pop","go","hit","click","end","flip","bass","hat","bell","kick"]:
        bank[id]=_synth(id)

# Harmonic engine loop, all partials wrap on the same boundary. A quiet
# detuned upper pair gives the full-charge turbo a slightly beating edge.
func _motor_loop() -> AudioStreamWAV:
    var stream:=AudioStreamWAV.new()
    stream.mix_rate=16000
    stream.format=AudioStreamWAV.FORMAT_16_BITS
    stream.loop_mode=AudioStreamWAV.LOOP_FORWARD
    stream.loop_end=4000
    var samples:=PackedByteArray()
    samples.resize(stream.loop_end*2)
    for i in stream.loop_end:
        var p:=TAU*i/stream.loop_end
        var sample:=.66*sin(p*17.)+.23*sin(p*34.)+.22*sin(p*51.)+.06*sin(p*101.)+.06*sin(p*103.)
        samples.encode_s16(i*2,roundi(sample*15000.))
    stream.data=samples
    return stream

func engine(speed: float,boost: bool,brake: float) -> void:
    if not motor: return
    motor.pitch_scale=.64+speed*.034
    motor.volume_db=(-23. if boost else -28.)-brake*4.
    if not motor.playing: motor.play()

func _synth(id: String) -> AudioStreamWAV:
    var rate:=16000
    var length:=.18
    match id:
        "end": length=.62
        "go","coin": length=.32
        "click","hat","flip": length=.054
        "bell": length=.28
    var data:=PackedByteArray()
    var count:=roundi(rate*length)
    data.resize(2*count)
    var noise:=RandomNumberGenerator.new()
    noise.seed=69
    var phase:=.0
    var f:=440.
    for i in count:
        var t:=float(i)/count
        var strength:=1.
        var hiss:=.0
        match id:
            "coin": f=987. if t<.24 else 1318.
            "pop": f=402.+t*950.
            "go": f=330.*[1.,1.5,2.][int(t*3.)]
            "hit": f=147.-t*93.; hiss=.45
            "click": f=721.-t*429.; hiss=.16
            "flip": f=259.-t*156.; hiss=.33
            "end": f=261.63*[1.,1.26,1.5,2.,2.,2.][int(t*6.)]
            "bass": f=82.407
            "hat": strength=.0; hiss=.67
            "bell": f=164.81
            "kick": f=48.+116.*exp(-t*14.)
        phase+=TAU*f/rate
        var voice:=sin(phase)+sin(phase*2.)*.23+sin(phase*3.01)*.15
        if id=="bass": voice=tanh(voice*2.)
        var env:=minf(t*64.,1.)*(1.-t)*(1.-t*.72)
        data.encode_s16(i*2,roundi((voice*strength+hiss*noise.randf_range(-1.,1.))*env*15400.))
    var stream:=AudioStreamWAV.new()
    stream.mix_rate=rate
    stream.format=AudioStreamWAV.FORMAT_16_BITS
    stream.data=data
    return stream

func play(id: String,pitch:=1.,db:=-14.) -> void:
    if voices.is_empty(): return
    var v:=voices[index]
    index=(index+1)%voices.size()
    v.stream=bank[id]
    v.pitch_scale=pitch
    v.volume_db=db
    v.play()

func rhythm(dt: float,tempo: float,root: float,melody: bool) -> void:
    next-=dt
    if next>.0: return
    next+=7.5/tempo
    var bar:=beat%16
    var i:=(beat/4)%16
    if bar%4==0:
        play("kick",1.,-17.)
    if bar%2==0:
        play("hat",1.36 if bar%4==0 else .91,-27.)
    if bar%4==0 or bar in [3,10,14]:
        play("bass",root*pow(2.,float(BASS[i])/12.),-20.)
    if melody and bar in [0,3,6,9,10,14]:
        play("bell",root*pow(2.,float(HOOK[(beat/2)%16])/12.),-22.)
    beat+=1

func stop() -> void:
    if motor: motor.stop()
    for v in voices: v.stop()
    next=.0
    beat=0
