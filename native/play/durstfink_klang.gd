extends Node
## A small foley set for the counter. Only allocate a voice on first use,
## and play through the game's own body bus (including mute and volume).
var bank: Dictionary={}
var voices: Array[AudioStreamPlayer]=[]
var index:=0
var bus:=&""

func _sample(what: String) -> AudioStreamWAV:
    var rate:=22050
    var frames:=int(rate*(.36 if what in ["glass","paper","bell"] else .13))
    var bytes:=PackedByteArray()
    bytes.resize(2*frames)
    var rng:=RandomNumberGenerator.new()
    rng.seed=60329
    var last:=.0
    for i in frames:
        var t:=float(i)/rate
        var phase:=TAU*t
        var noise:=rng.randf_range(-1.,1.)
        var bright:=(noise-last)*.5
        last=noise
        var sound:=.0
        match what:
            "paper":
                var fold:=sin(phase*2.9)
                sound=(.38*noise+.54*bright)*fold*fold*(.75+.25*sin(phase*33.))
            "glass","bell":
                var f:=1460. if what=="glass" else 945.
                sound=(.48*sin(f*phase)+.23*sin(f*2.66*phase)+.17*bright)*exp(-t*11.)
                if what=="bell" and t>.115:
                    sound+=sin(f*1.5*phase)*.36*exp(-(t-.115)*13.)
            "cap":
                sound=(.49*bright+.43*sin(phase*2137.)+.24*sin(phase*2913.))*exp(-t*41.)
            _:
                sound=(.47*sin(phase*267.)+.38*sin(phase*994.)+.41*noise)*exp(-t*88.)
                if t>.021: sound+=(.33*sin(phase*614.)+.37*bright)*exp(-(t-.021)*64.)
        sound*=minf(1.,t*3000.)*minf(1.,float(frames-i)/227.)
        bytes.encode_s16(i*2,roundi(clampf(sound,-1.,1.)*25500.))
    var stream:=AudioStreamWAV.new()
    stream.mix_rate=rate
    stream.format=AudioStreamWAV.FORMAT_16_BITS
    stream.data=bytes
    return stream

func play(id: String,pitch:=1.) -> void:
    if bus==&"": return
    if not bank.has(id): bank[id]=_sample(id)
    if voices.size()<3:
        var voice:=AudioStreamPlayer.new()
        voice.bus=bus
        add_child(voice)
        voices.append(voice)
    var v:=voices[index]
    v.stream=bank[id]
    v.volume_db=-13. if id!="paper" else -18.
    v.pitch_scale=pitch
    v.play()
    index=(index+1)%3

func hush() -> void:
    for v in voices: v.stop()
