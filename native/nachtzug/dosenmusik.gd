extends RefCounted
## Four short, original instruments. No new audio bus, mixer setting,
## recording or import. The city owns mute, pause and room acoustics.
const RATE:=16000
enum {TIN,REED,BASS,STRUM}
const NOTES:=[0,2,4,7,9,12]
const NAMES:=["C","D","E","G","A","C’"]
const DEFAULT:=[3,2,1]
const HARMONY:=[
    [0,4,7],[0,4,9],[5,5,9],[7,2,11],
    [9,4,9],[5,5,9],[7,2,11],[0,4,7]
]
const LENGTH:=24
static var _samples: Array[AudioStreamWAV]=[]
var _voices: Array[AudioStreamPlayer3D]=[]
var _cursor:=0
var motif: Array[int]=[]
var performed: Array[int]=[]
var _run:=false
var _loud:=false
var _beat:=-1
var beat:=.0
var notes:=0

static func sample(kind: int) -> AudioStreamWAV:
    var wav:=AudioStreamWAV.new()
    wav.mix_rate=RATE
    wav.format=AudioStreamWAV.FORMAT_16_BITS
    var pcm:=PackedByteArray()
    var duration: float=[.48,.745,.44,.255][kind]
    var count:=roundi(RATE*duration)
    pcm.resize(count*2)
    var rng:=RandomNumberGenerator.new()
    rng.seed=69013+kind
    var freq: float=[523.251,261.626,130.813,261.626][kind]
    for i in count:
        var t:=float(i)/RATE
        var p:=t*TAU*freq
        var v:=.0
        match kind:
            TIN:
                # A hollow can, a short rim strike, and a lighter ring.
                v=.45*sin(p)*exp(-9.*t)+.24*sin(2.69*p)*exp(-19.*t)
                v+=.16*sin(p*4.09)*exp(-32.*t)+.17*rng.randf_range(-1.,1.)*exp(-116.*t)
            REED:
                # Two reeds slightly apart, with the breath coming in
                # after the attack and a little pitch movement.
                p+=.045*sin(t*TAU*4.76)
                v=.36*sin(p)+.21*sin(p*1.006)+.13*sin(2.*p)+.089*sin(3.*p)+.036*sin(5.*p)
                v*=smoothstep(.0,.038,t)*exp(-1.3*t)*(1.-smoothstep(.38,duration,t))
            BASS:
                p+=.55*(1.-exp(-35.*t))
                v=(.71*sin(p)+.2*sin(2.*p)+.078*sin(3.*p))*exp(-7.3*t)
            STRUM:
                v=(.49*sin(p)+.19*sin(2.008*p)+.14*sin(3.*p)+.076*sin(4.1*p))*exp(-15.*t)
                v+=.126*rng.randf_range(-1.,1.)*exp(-123.*t)
        v*=smoothstep(.0,.0016,t)*(1.-smoothstep(duration-.032,duration,t))
        pcm.encode_s16(i*2,roundi(v*31000.))
    wav.data=pcm
    return wav

func warm(mix) -> void:
    if _samples.size()<4:
        _samples.append(sample(_samples.size()))
    if _voices.is_empty() and mix and mix._active:
        for i in 12:
            var v: AudioStreamPlayer3D=mix._source(true,mix.body)
            v.panning_strength=.72
            _voices.append(v)

func close() -> void:
    for v in _voices:
        if is_instance_valid(v):
            v.stop()
            v.queue_free()
    _voices.clear()

func _play(kind: int,where: Vector3,pitch: float,volume: float) -> void:
    if kind>=_samples.size() or _voices.is_empty(): return
    var v:=_voices[_cursor]
    _cursor=(_cursor+1)%_voices.size()
    v.stop()
    v.stream=_samples[kind]
    v.global_position=where
    v.pitch_scale=pow(2.,pitch/12.)
    v.volume_linear=volume
    v.play()
    notes+=1

func hit(point: Vector3,tone: int,gain:=.23) -> void:
    _play(TIN,point,NOTES[tone],gain)

func add(point: Vector3,tone: int) -> void:
    if motif.size()==3: motif.pop_front()
    motif.append(tone)
    hit(point,tone,.37)
    _play(REED,point,NOTES[tone],.109)

func phrase() -> String:
    var parts:=PackedStringArray()
    for note in motif: parts.append(NAMES[note])
    return " · ".join(parts)

func start(loud: bool) -> void:
    _beat=-1
    beat=.0
    _loud=loud
    _run=true
    performed.clear()

func turn(where: Vector3,direction: int,step: int) -> void:
    var k: int=motif[step] if step<motif.size() else DEFAULT[step]
    hit(where,k,.34)
    _play(STRUM,where,NOTES[k]+(12 if direction>0 else .0),.21)

func tick(dt: float,point: Vector3,level: float,direction: int) -> void:
    if not _run: return
    var current:=floori(beat)
    beat+=dt*(114. if _loud else 94.)/60.
    if current==_beat: return
    _beat=current
    if current>=LENGTH:
        _run=false
        return
    var bar:=current/3
    var k:=current%3
    var chord: Array=HARMONY[bar]
    var slot:=k if bar%2==0 else 2-k
    var tone: int=motif[slot] if slot<motif.size() else DEFAULT[slot]
    var melody: int=NOTES[tone]
    # Let the player's three-note call ring out verbatim. Answer it in
    # reverse, take it up a fourth and return to the tonic at the bow.
    if bar in [2,5]: melody+=5
    if bar==3: melody=[7,5,2][k]
    if bar==6: melody=[2,5,11][k] if direction>0 else [11,5,2][k]
    if bar==7: melody=[12,7,0][k]
    performed.append(melody)
    if level<.001: return
    if k==0:
        _play(BASS,point,float(chord[0])-8.+(-4. if bar%2==0 else 3.),.268*level)
    else:
        _play(STRUM,point,chord[1],.197*level)
        _play(STRUM,point,chord[2],.176*level)
    _play(REED,point,melody,.216*level)
    if _loud or k==0:
        _play(TIN,point,melody,.127*level if k==0 else .057*level)
    if _loud and k>0:
        _play(REED,point,melody+12,.072*level)
