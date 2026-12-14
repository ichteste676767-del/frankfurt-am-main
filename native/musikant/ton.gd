extends Node3D
## A single synchronized pair of streams. City gain, filtering, mute and
## pause belong to the existing exterior bus. No mixer or listener changes.
const Score=preload("res://musikant/partitur.gd")
var stems:=AudioStreamSynchronized.new()
var source: AudioStreamPlayer3D
var glasses: Array[AudioStreamWAV]=[]
var voices: Array[AudioStreamPlayer3D]=[]
var _bus: StringName
var _cursor:=0
var _time:=.0
var _gain:=.0
var _melody:=1.
var _manual:=false
var latency:=.0
var _started:=false
var _paused:=false
var _fresh:=.0

func _voice(at: Vector3) -> AudioStreamPlayer3D:
    var voice:=AudioStreamPlayer3D.new()
    voice.position=at
    voice.attenuation_model=AudioStreamPlayer3D.ATTENUATION_DISABLED
    voice.panning_strength=.72
    voice.doppler_tracking=AudioStreamPlayer3D.DOPPLER_TRACKING_DISABLED
    voice.bus=_bus
    voice.max_db=.0
    voice.volume_db=-80.
    add_child(voice)
    return voice

func setup(bus: StringName,manual: bool) -> void:
    _manual=manual
    _bus=bus
    stems.stream_count=2
    for i in 2:
        var file:=Score.DIR+("koffer.sound" if i==0 else "flaschen.sound")
        var stem:=AudioStreamOggVorbis.load_from_buffer(FileAccess.get_file_as_bytes(file))
        stem.loop=true
        stems.set_sync_stream(i,stem)
    source=_voice(Vector3(.0,.97,.56))
    source.stream=stems
    if not manual:
        latency=clampf(AudioServer.get_output_latency(),.0,.2)

func start(at: float) -> void:
    _time=at
    _started=true
    _fresh=.0
    _gain=.0
    _melody=1.
    stems.set_sync_stream_volume(1,.0)
    source.volume_db=-80.
    source.play(fposmod(at,Score.LENGTH))

func pause(value: bool) -> void:
    if _paused==value: return
    _paused=value
    source.stream_paused=value
    for voice in voices:
        if voice.playing: voice.stream_paused=value
    _fresh=.0

func stop() -> void:
    pause(false)
    _started=false
    source.stop()
    for voice in voices:
        voice.stop()

func advance(dt: float,distance: float,master: float,quiet: bool) -> float:
    if not _started:
        start(_time)
    var target:=master*.482*(1.-smoothstep(16.,30.,distance))/pow(1.+.054*distance*distance,.66)
    _gain=lerpf(_gain,target,1.-exp(-dt*13.))
    source.volume_linear=maxf(.0001,_gain)
    var level:=move_toward(_melody,.0 if quiet else 1.,dt*18.)
    if level!=_melody:
        _melody=level
        stems.set_sync_stream_volume(1,linear_to_db(maxf(.0001,level)))
    _time+=dt
    _fresh+=dt
    if not _manual:
        var pos:=source.get_playback_position()
        # The mix thread reports the last buffer boundary, ahead of the DAC.
        # Lift the wrapped position onto the current lap. Never rewind across
        # a strike when a new buffer is a couple of milliseconds late.
        if pos>.0:
            # Before the first mix of a freshly started stream the elapsed
            # time can belong to the previous buffer, especially on resume.
            var audible:=pos+minf(_fresh,AudioServer.get_time_since_last_mix())-latency
            var error:=wrapf(audible-_time,-Score.LENGTH*.5,Score.LENGTH*.5)
            var correction:=clampf(error*.39,-.27*dt,.27*dt)
            # A stalled mix can deliver a whole extra buffer at once. Catch
            # up over a few frames so a short spike cannot skip a stroke.
            if absf(error)>.091:
                correction=clampf(error,-dt,dt) if error<.24 else error
            _time+=correction
    return _time

func prepare_keys() -> void:
    if not glasses.is_empty():
        return
    for i in 4:
        var clip:=AudioStreamWAV.new()
        clip.format=AudioStreamWAV.FORMAT_16_BITS
        clip.mix_rate=32000
        clip.data=FileAccess.get_file_as_bytes(Score.DIR+"glas%d.pcm"%i)
        glasses.append(clip)
    for i in 10:
        voices.append(_voice(Vector3.ZERO))

func tap(number: int,guest: bool,accent: float) -> void:
    prepare_keys()
    var voice:=voices[_cursor]
    _cursor=(_cursor+1)%voices.size()
    voice.stop()
    voice.position=Vector3(.891+(number-1.5)*.123,.63,.465) if guest else Vector3((number-1.5)*.099,1.04,.59)
    voice.stream=glasses[number]
    voice.pitch_scale=1.003 if guest else 1.
    voice.volume_linear=_gain*accent*(1.16 if guest else .966)
    voice.play()
