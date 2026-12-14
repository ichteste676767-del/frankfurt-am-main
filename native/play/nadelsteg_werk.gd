extends RefCounted
## Two alternating sources give the old cut a short release as the needle
## lands. All four stems on one platter share a single audio sample clock.
const ROOT:="res://content/nadelsteg/"
const FADE:=.102
var source: AudioStreamPlayer
var _old: AudioStreamPlayer
var _effects: AudioStreamPlayer
var _slip: AudioStreamPlayer
var _swing:=.0
var selected:=-1
var ended:=false
var playing:=false
var _fade:=.0
var _tail:=.0
var _time:=.0
var _gain:=.0
var _old_gain:=.0
var _gates:=[.0,.0,.0,.0]
var _cache: Dictionary={}
var _sounds: Dictionary={}

func setup(parent: Node) -> void:
    source=AudioStreamPlayer.new()
    _old=AudioStreamPlayer.new()
    _effects=AudioStreamPlayer.new()
    _slip=AudioStreamPlayer.new()
    for voice: AudioStreamPlayer in [source,_old,_effects,_slip]:
        parent.add_child(voice)
    for deck: AudioStreamPlayer in [source,_old]:
        deck.finished.connect(_done.bind(deck))

func _done(deck: AudioStreamPlayer) -> void:
    if deck==source:
        ended=true

static func soundfile(file: String) -> AudioStreamOggVorbis:
    return AudioStreamOggVorbis.load_from_buffer(FileAccess.get_file_as_bytes(ROOT+file+".sound"))

func noise(id: String,master: float,pitch:=1.) -> void:
    if master<=.0:
        return
    if not _sounds.has(id):
        _sounds[id]=soundfile(id)
    _effects.stream=_sounds[id]
    _effects.volume_linear=.29*master
    _effects.pitch_scale=pitch
    _effects.play()

func record(id: int) -> AudioStreamSynchronized:
    var result:=AudioStreamSynchronized.new()
    result.stream_count=4
    if not _cache.has(id):
        var parts: Array[AudioStreamOggVorbis]=[]
        for n in 4:
            parts.append(soundfile("%02d%d"%[id+1,n]))
        if _cache.size()>=3:
            _cache.erase(_cache.keys()[0])
        _cache[id]=parts
    for n in 4:
        result.set_sync_stream(n,_cache[id][n])
    return result

func start(id: int,mask: int,pitch: float,offset:=.0) -> void:
    release()
    var next:=record(id)
    for n in 4:
        _gates[n]=1. if mask&(1<<n) else .0
        next.set_sync_stream_volume(n,.0 if _gates[n]>.0 else -80.)
    _old.stop()
    var swap:=source
    source=_old
    _old=swap
    _old_gain=_gain*_fade
    _tail=1. if _old.playing and not _old.stream_paused else .0
    if _tail==.0:
        _old.stop()
        _old.stream=null
    source.stream=next
    source.volume_linear=.0
    source.pitch_scale=pitch
    source.stream_paused=false
    source.play(offset)
    _time=offset
    _fade=.0
    ended=false
    playing=true
    selected=id

# Slip cue. Sample the *current* four-channel mix on its own playback
# cursor, drag the stylus across a short arc and let it back. The main
# clock stays on the beat underneath, including during rapid alternating
# strokes. No microphone, continuous generator or idle audio callback.
const STROKE:=.318
const WIDTH:=.384

func scratch(direction: int,master: float) -> void:
    if not playing or source.stream_paused or not source.stream:
        return
    var playback:=source.stream.instantiate_playback()
    var start:=_time-WIDTH if direction<0 else _time
    var rate:=int(AudioServer.get_mix_rate())
    playback.start(clampf(start,.0,source.stream.get_length()-WIDTH-.01))
    var raw:=playback.mix_audio(1.,roundi(rate*WIDTH))
    playback.stop()
    if raw.size()<8:
        return
    if direction<0:
        raw.reverse()
    var frames:=roundi(STROKE*rate)
    var bytes:=PackedByteArray()
    bytes.resize(4*frames)
    var last:=raw.size()-2
    for i in frames:
        var t:=i/float(frames-1)
        var curve:=sin(t*PI)
        var at:=curve*last
        var left:=floori(at)
        # A cartridge is quietest at the turnaround, loudest on the
        # push. The short taper also makes consecutive attacks click-free.
        var volume:=minf(1.,curve*19.)*(1.-.91*pow(curve,19.))*29880.
        var pair: Vector2=raw[left].lerp(raw[left+1],at-left)*volume
        bytes.encode_s16(i*4,clampi(roundi(pair.x),-32767,32767))
        bytes.encode_s16(i*4+2,clampi(roundi(pair.y),-32767,32767))
    var wave:=AudioStreamWAV.new()
    wave.format=AudioStreamWAV.FORMAT_16_BITS
    wave.mix_rate=rate
    wave.stereo=true
    wave.data=bytes
    _slip.stream=wave
    _slip.volume_linear=_gain*master
    _swing=direction*WIDTH
    _slip.play()

func slip() -> float:
    return _swing*sin(PI*clampf(_slip.get_playback_position()/STROKE,.0,1.)) if _slip.playing else .0

func release() -> void:
    if _slip.stream:
        _slip.stop()
        _slip.stream=null
        _swing=.0

func position() -> float:
    return _time

func sample() -> void:
    if not playing or source.stream_paused or ended:
        return
    # The first buffer after play(offset) can still report zero.
    var cursor:=source.get_playback_position()
    if cursor>.0:
        _time=cursor

func pause(hold: bool) -> void:
    for voice: AudioStreamPlayer in [source,_old,_effects,_slip]:
        if voice.stream and voice.stream_paused!=hold:
            voice.stream_paused=hold

func tick(dt: float,mask: int,pitch: float,gain: float,hold: bool,master: float) -> void:
    if _effects.stream:
        _effects.volume_linear=.29*master
    if not playing:
        return
    var record_=source.stream as AudioStreamSynchronized
    if source.stream_paused!=hold:
        source.stream_paused=hold
    if absf(source.pitch_scale-pitch)>.001:
        source.pitch_scale=pitch
    # Short ramps protect the attacks when a channel is punched in.
    for n in 4:
        var value:=move_toward(_gates[n],1. if mask&(1<<n) else .0,dt*22.)
        if value!=_gates[n]:
            _gates[n]=value
            record_.set_sync_stream_volume(n,linear_to_db(maxf(.0001,value)))
    _gain=lerpf(_gain,gain,1.-exp(-dt*(9. if gain>_gain else 19.)))
    _fade=move_toward(_fade,1. if gain>0. else .0,dt/FADE)
    var carriage:=_gain*master
    if _slip.playing:
        _slip.volume_linear=carriage
        carriage*=.073
    source.volume_linear=carriage*_fade
    if _tail>.0:
        _tail=move_toward(_tail,.0,dt/FADE)
        _old.volume_linear=_old_gain*master*_tail
        if _tail<=.0:
            _old.stop()
            _old.stream=null
    if gain<=.0 and _fade<=.0:
        stop()

func stop() -> void:
    release()
    for deck: AudioStreamPlayer in [source,_old]:
        deck.stop()
        deck.stream=null
    _cache.clear()
    selected=-1
    playing=false
    ended=false
    _gain=.0
    _tail=.0
    _time=.0
