extends Node
## A polyphonic stereo action. Each key has its own three hammer recordings
## synthesised offline. Only the attacks the player uses are decoded by Godot.
const FILE := "res://content/klavier/saiten.bin"
const VOICES := 36
var held: Dictionary = {}
var sustain := false
var strikes := 0
var max_voices := 0
var steals := 0
var _source: FileAccess
var _offset := PackedInt64Array()
var _cache: Dictionary = {}
var _voices: Array[Voice] = []
var _pedal: AudioStreamPlayer
var _bus: StringName
var _rng:=RandomNumberGenerator.new()

class Voice:
    var player := AudioStreamPlayer.new()
    var note := -1
    var age := .0
    var level := .0
    var release_rate := .0
    var lifted := false

func setup(bus: StringName) -> void:
    if _source: return
    _bus=bus
    _source=FileAccess.open(FILE,FileAccess.READ)
    # Read the header even in release exports, where assertions are stripped.
    var signature:=_source.get_buffer(4).get_string_from_ascii()
    assert(signature=="KLV1")
    for i in 266:
        _offset.append(_source.get_position())
        var bytes:=_source.get_32()
        _source.seek(_source.get_position()+bytes)
    assert(_source.get_position()==_source.get_length())
    _rng.seed=179100
    for i in VOICES:
        var v:=Voice.new()
        _voices.append(v)
        v.player.bus=_bus
        add_child(v.player)
    _pedal=AudioStreamPlayer.new()
    _pedal.bus=_bus
    _pedal.volume_db=-27.
    add_child(_pedal)

func _sample(index: int) -> AudioStreamOggVorbis:
    if not _cache.has(index):
        _source.seek(_offset[index])
        var stream:=AudioStreamOggVorbis.load_from_buffer(_source.get_buffer(_source.get_32()))
        _cache[index]=stream
    return _cache[index]

func _available() -> Voice:
    # Prefer the quietest tail. Reserve enough voices to restrike through
    # a long pedal point without truncating the latest chord.
    var best: Voice
    var score:=INF
    for v in _voices:
        if v.note<0: return v
        var gain:=v.level*exp(-v.age*(.76+maxf(.0,v.note-60)*.035))
        if v.release_rate>.0: gain*=.1
        if gain<score:
            best=v
            score=gain
    steals+=1
    best.player.stop()
    return best

func strike(n: int, velocity: float) -> void:
    assert(n>=21 and n<=108)
    strikes+=1
    held[n]=int(held.get(n,0))+1
    # A new strike recaptures vibrating strings, even under a raised damper.
    for v in _voices:
        if v.note==n and v.release_rate==.0: v.release_rate=14.
    var voice:=_available()
    voice.note=n
    voice.age=.0
    voice.lifted=false
    voice.release_rate=.0
    var layer:=0 if velocity<.49 else 2 if velocity>.81 else 1
    voice.player.stream=_sample(3*(n-21)+layer)
    voice.level=(.036+.393*pow(velocity,1.34))*_rng.randf_range(.976,1.023)
    voice.player.volume_linear=voice.level
    voice.player.pitch_scale=_rng.randf_range(.99979,1.00021)
    voice.player.play()

func lift(n: int) -> void:
    if not held.has(n): return
    held[n]-=1
    if held[n]>0: return
    held.erase(n)
    for v in _voices:
        if v.note==n: v.lifted=true

func dampers(open: bool) -> void:
    if open==sustain: return
    sustain=open
    _pedal.stream=_sample(265 if open else 264)
    _pedal.play()

func tick(dt: float) -> void:
    var live:=0
    for v in _voices:
        if v.note<0: continue
        v.age+=dt
        # The top octave and a half has no dampers. Short taps still have a
        # felt attack. Lower strings take slightly longer to come to rest.
        if v.lifted and not sustain and v.note<90 and v.age>=.074 and v.release_rate==.0:
            v.release_rate=13.+clampf((v.note-30)/40.,.0,1.)*12.
        if v.release_rate>.0:
            v.level*=exp(-dt*v.release_rate)
            v.player.volume_linear=v.level
        if v.level<.00047 or not v.player.playing or v.age>v.player.stream.get_length()+.05:
            v.player.stop()
            v.note=-1
        else:
            live+=1
    max_voices=maxi(max_voices,live)

func silence(hard:=false) -> void:
    sustain=false
    held.clear()
    if _pedal: _pedal.stop()
    for v in _voices:
        if hard:
            v.player.stop()
            v.note=-1
        elif v.note>=0:
            v.release_rate=11.
            v.lifted=true
