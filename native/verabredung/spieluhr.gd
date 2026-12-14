extends Node3D
## A short plucked tine, including a slightly detuned double and the tap
## of the comb. Keys and the answer phrase share the same dry sample.
const RATE:=24000
const SEMI:=[0,4,7]
const BASES:=[0,-5,-3,-5,0,-5,-3,0]
const PULSE:=.55
var _voices: Array[AudioStreamPlayer3D]=[]
var _index:=0
var _last:=-1
var _bell: AudioStreamWAV
var _warm: AudioStreamWAV

var _written:=0
var _data:=PackedByteArray()
var _wind:=RandomNumberGenerator.new()

# The first invitation should not have to synthesize four seconds of
# audio in one physics frame. Prepare short chunks while walking up.
func bake(limit:=3200) -> void:
    if _warm: return
    var pad:=_bell!=null
    var n:=int((2.3 if pad else 1.65)*RATE)
    if _written==0:
        _data.resize(2*n)
        _wind.seed=37
    var end:=mini(n,_written+limit)
    for i in range(_written,end):
        var t:=float(i)/RATE
        var a:=TAU*t*(220. if pad else 440.)
        var value: float
        if pad:
            value=(sin(a)+.72*sin(a*1.005)+.4*sin(a*2.002)+.24*sin(a*3.))*.39*exp(-1.39*t)*smoothstep(.0,.121,t)
        else:
            value=(.45*sin(a)+.28*sin(a*1.004))*exp(-3.7*t)
            value+=(.21*sin(2.003*a)+.125*sin(5.43*a))*exp(-11.*t)
            value+=(.08*sin(9.27*a)+_wind.randf_range(-.043,.043))*exp(-82.*t)
            value*=smoothstep(.0,.002,t)
        value*=1.-smoothstep(.89*n,n,i)
        _data.encode_s16(2*i,clampi(roundi(value*30200.),-32767,32767))
    _written=end
    if end<n: return
    _written=0
    var stream:=AudioStreamWAV.new()
    stream.format=AudioStreamWAV.FORMAT_16_BITS
    stream.mix_rate=RATE
    stream.data=_data
    _data=PackedByteArray()
    if pad: _warm=stream
    else: _bell=stream

func setup(bus: StringName) -> void:
    for i in 8:
        var a:=AudioStreamPlayer3D.new()
        a.bus=bus
        a.unit_size=4.
        a.max_distance=18.
        a.panning_strength=.72
        a.max_db=-5.
        add_child(a)
        _voices.append(a)

func restart() -> void:
    _last=-1
    for voice in _voices: voice.stop()

func _play(semitones: int,pad: bool,gain: float) -> void:
    if not _bell: bake(3*RATE)
    if pad and not _warm: bake(3*RATE)
    var voice:=_voices[_index]
    _index=(_index+1)%_voices.size()
    voice.stop()
    voice.pitch_scale=pow(2.,float(semitones)/12.)
    voice.volume_db=gain
    voice.stream=_warm if pad else _bell
    voice.play()

func strike(k: int) -> void:
    _play(SEMI[k],false,-9.)

func score(t: float,notes: Array) -> int:
    var beat:=floori(t/PULSE)
    if beat<=_last or beat>46: return -1
    _last=beat
    if beat>32:
        if beat in [35,36,39,40,44]:
            _play(12 if beat!=44 else 7,false,-13.)
            if beat%4==0: _play(-5,true,-12.)
            return 2
        if beat in [37,38,41,42,43]:
            _play(SEMI[notes[beat%3]],false,-15.)
            return notes[beat%3]
        return -1
    var bar:=mini(7,beat/4)
    var bass: int=BASES[bar]
    if beat%4==0:
        _play(bass,true,-12.)
        _play(bass+7,true,-17.)
    if beat%4==3:
        if bar%2==1: _play(12+bass,false,-18.)
        return -1
    var in_bar:=beat%4
    var k: int=notes[2-in_bar if bar%2 else in_bar]
    var pitch: int=SEMI[k]
    if bar in [2,3,6]: pitch+=[0,1,2][k]
    if beat==32: pitch=0
    _play(pitch,false,-11. if beat%4==0 else -14.)
    if bar>3 and bar<7: _play(12+pitch,false,-22.)
    return k
