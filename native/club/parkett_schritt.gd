extends RefCounted
## Near-field foley. Short, original one-shots, only allocated on the first
## invitation. They follow the real shoes and hands in the listener's space.
var _voices: Array[AudioStreamPlayer3D]=[]
var _level:=[.106,.084,.093]
var _last:=-1
var _turn:=false
var _silk:=false
var _serial:=0
var _volume:=-1.

func _take(kind: int) -> AudioStreamWAV:
    var wav:=AudioStreamWAV.new()
    wav.mix_rate=24000
    wav.format=AudioStreamWAV.FORMAT_16_BITS
    var raw:=PackedByteArray()
    var n: int=[3400,4630,2740][kind]
    raw.resize(2*n)
    var rng:=RandomNumberGenerator.new()
    rng.seed=4347+175*kind
    var low:=.0
    var mid:=.0
    var last:=.0
    for i in n:
        var t:=float(i)/24000.
        var white:=rng.randf_range(-1.,1.)
        low+=.057*(white-low)
        mid+=.38*(white-mid)
        var sample:=.0
        match kind:
            0: # Heel with a softer second impact on the parquet.
                var knock:=exp(-t*79.)+.48*exp(-absf(t-.034)*118.)
                sample=knock*(.57*sin(TAU*178.*t)+.19*sin(TAU*542.*t)+.71*mid)
            1: # Shoe brushing the floor as the foot pivots.
                sample=(mid-low)*sin(PI*float(i)/n)*(.66+.17*cos(t*153.))
            2: # A quick dry finger snap with a short resonant tail.
                var tick:=exp(-t*131.)+.23*exp(-absf(t-.027)*237.)
                sample=(white-last)*tick*.38+.29*sin(TAU*(1460.-790.*t)*t)*exp(-t*88.)
        last=white
        raw.encode_s16(2*i,clampi(roundi(31200.*sample),-32767,32767))
    wav.data=raw
    return wav

func begin(room) -> void:
    if _voices.is_empty():
        for i in 3:
            var sound:=AudioStreamPlayer3D.new()
            sound.stream=_take(i)
            sound.max_distance=9.
            sound.unit_size=2.1
            sound.max_db=-9.
            sound.attenuation_filter_cutoff_hz=13500.
            sound.panning_strength=.87
            room.hall.add_child(sound)
            _voices.append(sound)
    _last=-1
    _turn=false
    _silk=false
    sync(room.game.volume,false)

func sync(volume: float,paused: bool) -> void:
    if _voices.is_empty():
        return
    for i in _voices.size():
        var sound:=_voices[i]
        if _volume!=volume:
            sound.volume_db=linear_to_db(maxf(.00001,volume*_level[i]))
        if sound.stream_paused!=paused:
            sound.stream_paused=paused
    _volume=volume

func stop() -> void:
    for s in _voices:
        s.stop()

func _at(i: int,where: Vector3,pitch: float) -> void:
    var voice:=_voices[i]
    _serial+=1
    voice.global_position=where
    voice.pitch_scale=pitch+.073*sin(_serial*9.36)
    voice.play()

func move(a,b,beat: float,action: int,t: float) -> void:
    var count:=floori(beat)
    if _last!=count:
        if action!=5 and ((count%4==0 and action!=0) or (count%8==6)):
            _at(0,b.joint("LeftFoot") if count%4==0 else a.joint("RightFoot"),.96)
        _last=count
    var sliding:=action in [1,2] and t>.24 and t<.69
    if sliding and not _silk:
        _at(1,b.joint("RightFoot") if action==1 else a.joint("LeftFoot"),.94)
    _silk=sliding
    var snap:=(action in [1,2] and t>.81) or (action==3 and t>.275) or (action==5 and t>.09)
    if snap and not _turn:
        if action==3:
            _at(2,b.joint("RightHand"),1.08)
        else:
            _at(0,a.joint("RightFoot") if action==2 else b.joint("LeftFoot"),.81 if action==5 else 1.17)
    _turn=snap

