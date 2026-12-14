extends Node
## Little contact sounds and the showroom motor. Keep them on the existing
## indoor bus so the game's pause, volume and mute controls remain in force.
var _mix
var _voices: Array[AudioStreamPlayer]=[]
var _bank: Dictionary={}
var _next:=0

func setup(game) -> void:
    if game.klang and game.klang.mix and game.klang.mix.body!=&"":
        _mix=game.klang.mix
        for i in 3:
            var voice:=AudioStreamPlayer.new()
            voice.bus=_mix.body
            add_child(voice)
            _voices.append(voice)

func stop() -> void:
    for voice in _voices: voice.stop()

func street(id: String,gain: float,pitch:=1.) -> void:
    if is_instance_valid(_mix):
        _mix.play(id,gain,pitch)

func play(id: String,pitch:=1.) -> void:
    if _voices.is_empty(): return
    if not _bank.has(id):
        _bank[id]=_synth(id)
    var voice:=_voices[_next]
    _next=(_next+1)%_voices.size()
    voice.stream=_bank[id]
    voice.volume_db=-18. if id!="pulse" else -14.
    voice.pitch_scale=pitch
    voice.play()

static func motor(mode: int,t: float) -> float:
    var env:=smoothstep(.0,.11,t)*(1.-smoothstep(1.63,1.92,t))
    if mode==1:
        var time:=fposmod(t,.63)
        env*=smoothstep(.0,.042,time)*(1.-smoothstep(.122,.182,time))+smoothstep(.199,.242,time)*(1.-smoothstep(.32,.391,time))
    elif mode==2:
        env*=.61-.39*cos(t*TAU*1.12)
    return env

static func _synth(id: String) -> AudioStreamWAV:
    var rate:=12000
    var duration: float={"switch":.092,"paper":.226,"pulse":.52,"beat":.172,"tram":1.78,"motor0":1.93,"motor1":1.93,"motor2":1.93}[id]
    var count:=ceili(rate*duration)
    var data:=PackedByteArray()
    data.resize(2*count)
    var noise:=RandomNumberGenerator.new()
    noise.seed=1829
    var phase:=.0
    var previous:=.0
    var mode:=int(id.right(1)) if id.begins_with("motor") else 0
    for i in count:
        var t:=float(i)/rate
        var sample:=.0
        match id:
            "paper":
                var amp:=sin(PI*t/duration)
                var n:=noise.randf_range(-1.,1.)
                sample=(n-previous)*amp*(.34+.20*sin(42.*t)+.17*sin(118.*t))
                previous=n
            "switch":
                var dt:=t if t<.029 else t-.029
                sample=(sin(dt*TAU*517.)+.37*noise.randf_range(-1.,1.))*exp(-dt*109.)
            "tram":
                # A distant two-stroke bell over the trailing rail hum.
                var bell_time:=t if t<.24 else t-.24
                var bell:=(sin(TAU*841.*bell_time)+.35*sin(TAU*1318.*bell_time))*exp(-bell_time*6.3)
                var hum:=sin(TAU*t*(128.+4.*t))*.13+noise.randf_range(-.062,.062)
                sample=.31*bell+.78*hum*sin(PI*t/duration)
            "beat":
                var rise:=smoothstep(.0,.034,t)*(1.-smoothstep(.102,.17,t))
                phase+=TAU*(106.+17.*rise)/rate
                sample=(sin(phase)+.32*sin(2.*phase))*.57*rise
            "pulse":
                var dt:=t if t<.211 else t-.211
                sample=(.92 if t<.211 else .57)*sin(TAU*dt*(62.+19.*exp(-dt*38.)))*exp(-dt*18.)
            _:
                var amp:=motor(mode,t)
                phase+=TAU*(81.+amp*[22.,47.,79.][mode])/rate
                sample=(.58*sin(phase)+.18*sin(2.*phase)+.09*sin(3.*phase))*.61*amp
        data.encode_s16(i*2,roundi(clampf(sample,-1.,1.)*28000.))
    var stream:=AudioStreamWAV.new()
    stream.mix_rate=rate
    stream.format=AudioStreamWAV.FORMAT_16_BITS
    stream.data=data
    return stream
