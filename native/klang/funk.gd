extends Node
## Spoken dialogue and car radio. Only the build manifest can assign a voice recording.
const BASE := "res://content/funk/"
const STATION_NAMES := {"rap":"Mainhattan Rap", "schlager":"Bembel FM", "techno":"Main bei Nacht", "synth":"Skyline FM", "nadelsteg":"Nadelsteg · Mein Tape"}

var game
var dialogue: Dictionary = {}
var groups: Dictionary = {}
var stations: Array = []
var station := 0
var _studio := AudioStreamPlayer.new()
var _street: AudioStreamPlayer3D
# Both players expose the same playback clock to the subtitle and lip sync.
var _voice = _studio
var _caller: Node3D
var _pending_call := false
var _wall := PhysicsRayQueryParameters3D.new()
var _check_wall := .0
var _blocked := false
var _radio := AudioStreamPlayer.new()
var _effects := AudioStreamPlayer.new()
var _clips: Dictionary = {}
var _sounds: Dictionary = {}
var _queue: Array[Array] = []
var _priority := 0
var _current := ""
var _remaining := 0.0
var _lip_line:=""
var _lip_usec:=0
var _lip_seconds:=.0
var _in_car := false
var _broadcast := 0.0
var _jingle := 0

func setup(owner_node) -> void:
    game=owner_node
    add_child(_studio)
    if "klang" in game and game.klang and game.klang.mix and game.klang.mix._active:
        # A passing greeting belongs in the same acoustic space as the
        # footsteps. The city bus already supplies master volume and mute.
        _street=AudioStreamPlayer3D.new()
        _street.attenuation_model=AudioStreamPlayer3D.ATTENUATION_DISABLED
        _street.panning_strength=1.
        _street.bus=game.klang.mix.body
        add_child(_street)
        _wall.collision_mask=1
        if game.has_signal("departing"):
            game.departing.connect(_leave)
    add_child(_radio)
    add_child(_effects)
    var manifest: Variant=JSON.parse_string(FileAccess.get_file_as_string(BASE+"dialog.json"))
    if manifest is Dictionary:
        dialogue=manifest.get("dialogue",{})
        groups=manifest.get("groups",{})
        stations=manifest.get("radio",[])
    _effects.max_polyphony=4
    _sounds["hit"]=_effect(.13,115.,39.,.27)
    _sounds["down"]=_effect(.22,83.,29.,.29)
    _sounds["crash"]=_effect(.32,128.,28.,.48)
    _sounds["pistole"]=_percussion(false)
    _sounds["shotgun"]=_percussion(true)
    _sounds["wechsel"]=_effect(.096,192.,71.,.38)
    _sounds["cash"]=_effect(.31,720.,1260.,.015)
    _sounds["checkpoint"]=_effect(.18,430.,690.,.025)
    _sounds["hupe"]=_horn()
    sync()

func busy() -> bool:
    return _remaining>0.0 or not _queue.is_empty()

# Booking the dialogue channel and making space in the music are separate.
# A passer disappearing behind a door must not duck a whole record.
func ducking() -> float:
    if not busy():
        return .0
    return minf(.48,_street.volume_linear*.83) if _voice==_street else 1.

func _leave() -> void:
    if _voice==_street:
        stop_line(_current)

func _place(dt: float) -> void:
    var gain:=.0
    if is_instance_valid(_caller) and _caller.is_inside_tree():
        var source:=_caller.global_position+Vector3.UP*1.54
        var ear: Vector3=game.player.global_position+Vector3.UP*1.54
        # A recycled crowd member must not take the words across town.
        if dt>.0 and source.distance_squared_to(_street.global_position)>36.:
            _caller=null
        else:
            _street.global_position=source
            # Distance follows the avatar, stereo follows the camera. In
            # third person a change in boom length cannot pump the level.
            var d:=source.distance_to(ear)
            _check_wall-=dt
            if _check_wall<=.0 and Engine.is_in_physics_frame():
                _check_wall=.1
                _wall.from=ear
                _wall.to=source
                _blocked=d>1. and d<18. and not _caller.get_world_3d().direct_space_state.intersect_ray(_wall).is_empty()
            gain=.58*(1.-smoothstep(9.,18.,d))/sqrt(1.+.132*d*d)
            if _blocked:
                gain*=.28
    var blend:=1. if dt<=.0 else 1.-exp(-dt*15.)
    _street.volume_linear=maxf(.0001,lerpf(_street.volume_linear,gain,blend))
    # Lose consonant detail through masonry. Ease the existing 3D shelf
    # with the level instead of switching filters at a door frame.
    var cutoff:=1650. if _blocked else 5000.
    _street.attenuation_filter_cutoff_hz=lerpf(_street.attenuation_filter_cutoff_hz,cutoff,blend)

func recorded(id: String) -> bool:
    var row: Array=dialogue.get(id,[])
    return row.size()==3 and row[2]!="" and FileAccess.file_exists(BASE+row[2])

func text_for(id: String) -> String:
    return dialogue[id][1] if dialogue.has(id) else ""

func time_left(id: String) -> float:
    return _remaining if id==_current else .0

func stop_line(id: String) -> void:
    if id=="" or id!=_current or _priority>2:
        return
    _voice.stop()
    _caller=null
    _pending_call=false
    _remaining=.0
    _current=""
    _priority=0
    if game.hud._words==text_for(id):
        game.hud.caption("","",.0)

# Only cancel lines belonging to the departing cast. Preserve messages
# from jobs and other speakers in the same queue.
func end_speech(voices: Dictionary) -> void:
    for i in range(_queue.size()-1,-1,-1):
        if voices.has(_queue[i][0]):
            _queue.remove_at(i)
    if voices.has(_current):
        _priority=0
        stop_line(_current)
        if not _queue.is_empty():
            var next: Array=_queue.pop_front()
            _speak(next[0],next[1])

func _voice_seconds(latency: float) -> float:
    if not game.manual and _voice.playing:
        return _voice.get_playback_position()+AudioServer.get_time_since_last_mix()-latency
    return _voice.stream.get_length()+.19-_remaining

func line_position(id: String,latency: float) -> float:
    if _remaining<=.0 or not _voice.stream or _current!=id:
        return -1.
    # Short exclamations keep their caption longer than their recording.
    if game.manual:
        return maxf(1.25,_voice.stream.get_length()+.19)-_remaining
    # Playback can finish while the subtitle timer is still running.
    # Do not jump back into a previous syllable if simulation time lagged.
    if not _voice.playing:
        return -1.
    # The stream position and the mix timer can come from adjacent audio
    # buffers. Follow small clock errors gradually, keeping a vowel moving
    # forward. A seek or a new take must acquire its own position at once.
    var now:=Time.get_ticks_usec()
    var elapsed:=(now-_lip_usec)*.000001
    var heard:=maxf(.0,_voice_seconds(latency))
    var predicted:=_lip_seconds+elapsed
    if id==_lip_line and elapsed<.15 and absf(heard-predicted)<.151:
        var correction:=(heard-predicted)*(1.-exp(-elapsed*15.))
        heard=predicted+clampf(correction,-elapsed*.57,elapsed*.72)
    _lip_usec=now
    _lip_line=id
    _lip_seconds=heard
    return heard

func mouth_sample(voices: Dictionary,latency: float) -> float:
    if _remaining<=.0 or not _voice.stream or not voices.has(_current):
        return .0
    var line: Array=voices[_current]
    var sec:=_voice_seconds(latency)
    var f:=clampf(30.*(sec+.038),.0,line.size()-1.)
    var i:=floori(f)
    return lerpf(line[i],line[mini(i+1,line.size()-1)],f-i)/255.

func speaker() -> String:
    return dialogue[_current][0] if _remaining>.0 and dialogue.has(_current) else ""

func can_start(priority: int) -> bool:
    return _remaining<=0.0 or priority>_priority

func say(id: String, priority: int, caller: Node3D=null) -> bool:
    if not dialogue.has(id):
        return false
    if can_start(priority):
        if priority>_priority:
            _queue.clear()
        _speak(id,priority,caller)
    elif priority>=3 and _queue.size()<6:
        _queue.append([id,priority])
    else:
        return false
    return true

func _speak(id: String, priority: int, caller: Node3D=null) -> void:
    var row: Array=dialogue[id]
    var duration:=clampf(1.+row[1].length()*.042,1.55,7.5)
    _voice.stop()
    _voice=_studio
    _caller=null
    _pending_call=false
    if row[2]!="":
        if not _clips.has(id):
            if _clips.size()>=26:
                _clips.erase(_clips.keys()[0])
            _clips[id]=_load(row[2])
        var stream: AudioStreamMP3=_clips[id]
        if stream and stream.get_length()>0.:
            duration=maxf(1.25,stream.get_length()+.19)
            if priority==1 and _street and is_instance_valid(caller):
                _voice=_street
                _caller=caller
                _check_wall=.0
                _blocked=false
                _place(.0)
            _voice.stream=stream
            _voice.play()
    _lip_line=""
    _current=id
    _priority=priority
    _remaining=duration
    game.hud.caption(row[0],row[1],duration)

func _load(file: String) -> AudioStreamMP3:
    var data:=FileAccess.get_file_as_bytes(BASE+file)
    if data.is_empty():
        return null
    var clip:=AudioStreamMP3.new()
    clip.data=data
    return clip

func _effect(duration: float, start_hz: float, end_hz: float, noise: float) -> AudioStreamWAV:
    var stream:=AudioStreamWAV.new()
    stream.format=AudioStreamWAV.FORMAT_16_BITS
    stream.mix_rate=22050
    var bytes:=PackedByteArray()
    var samples:=roundi(duration*stream.mix_rate)
    bytes.resize(samples*2)
    var rng:=RandomNumberGenerator.new()
    rng.seed=83
    var phase:=0.
    for i in samples:
        var t:=float(i)/samples
        phase+=TAU*lerpf(start_hz,end_hz,t)/stream.mix_rate
        var gain:=minf(t*75.,1.)*pow(1.-t,2.4)
        var sample:=(sin(phase)*.36+sin(phase*1.52)*.10+rng.randf_range(-noise,noise))*gain
        bytes.encode_s16(i*2,roundi(sample*32700.))
    stream.data=bytes
    return stream

# Two original percussive game cues with short stereo street reflections.
func _percussion(heavy: bool) -> AudioStreamWAV:
    var stream:=AudioStreamWAV.new()
    stream.format=AudioStreamWAV.FORMAT_16_BITS
    stream.mix_rate=44100
    stream.stereo=true
    var samples:=roundi((.83 if heavy else .54)*stream.mix_rate)
    var dry:=PackedFloat32Array()
    dry.resize(samples)
    var bytes:=PackedByteArray()
    bytes.resize(samples*4)
    var rng:=RandomNumberGenerator.new()
    rng.seed=813 if heavy else 43
    var low:=.0
    var mid:=.0
    var phase:=.0
    for i in samples:
        var t:=float(i)/stream.mix_rate
        var noise:=rng.randf_range(-1.,1.)
        low=lerpf(low,noise,.039)
        mid=lerpf(mid,noise,.29)
        phase+=TAU*((69. if heavy else 116.)+175.*exp(-t*82.))/stream.mix_rate
        var thud:=sin(phase)*.72*exp(-t*(23. if heavy else 43.))
        var rumble:=low*(6.4 if heavy else 3.2)*exp(-t*(9. if heavy else 16.))
        var crack:=noise*exp(-t*91.)+2.7*mid*exp(-t*(24. if heavy else 52.))
        dry[i]=tanh(thud+crack+rumble)*smoothstep(.0,.0007,t)
        for channel in 2:
            var a:=1759+channel*402
            var b:=5283-channel*891
            var signal_:=(dry[i]+(.23*dry[i-a] if i>=a else .0)+(.13*dry[i-b] if i>=b else .0))*.66
            bytes.encode_s16(i*4+channel*2,roundi(signal_*32700.))
    stream.data=bytes
    return stream

func _horn() -> AudioStreamWAV:
    var stream:=AudioStreamWAV.new()
    stream.format=AudioStreamWAV.FORMAT_16_BITS
    stream.mix_rate=24000
    var raw:=PackedByteArray()
    raw.resize(2*8400)
    for i in 8400:
        var t:=float(i)/24000.
        var envelope:=smoothstep(.0,.012,t)*(1.-smoothstep(.24,.35,t))
        var phase:=TAU*(t+.00034*(1.-exp(-t*79.)))
        var tone:=sin(401.*phase)+.85*sin(503.*phase)+.35*sin(802.*phase)+.29*sin(1509.*phase)
        raw.encode_s16(2*i,roundi(tone*envelope*5870.))
    stream.data=raw
    return stream

func sound(key: String) -> void:
    if _sounds.has(key):
        _effects.stream=_sounds[key]
        _effects.play()

func sync() -> void:
    if not game:
        return
    var paused: bool=game.screen!="play"
    _voice.stream_paused=paused
    if _voice==_street:
        # A 3D start is queued until the physics update. A pause in
        # that same tick cannot freeze a cursor that does not exist yet.
        if paused and _street.playing and not _street.stream_paused:
            _street.stop()
            _pending_call=true
        elif not paused and _pending_call:
            _pending_call=false
            _street.play()
    _radio.stream_paused=paused or not _in_car
    _effects.stream_paused=paused
    var gain:=linear_to_db(maxf(.0001,game.volume))
    _studio.volume_db=gain-1.6
    _effects.volume_db=gain-4.
    _radio.volume_db=gain-12.-12.*ducking()
    if "kaiser" in game and game.kaiser.vinyl:
        game.kaiser.vinyl.sync()

func tune() -> void:
    if stations.is_empty() or not game.fahren.active:
        return
    station=(station+1)%(stations.size()+1)
    _switch()
    game.hud.notice(station_name(),2.)

func station_name() -> String:
    if stations.is_empty() or station==stations.size():
        return "Radio aus"
    return STATION_NAMES.get(stations[station],stations[station])

func _switch() -> void:
    _radio.stop()
    if station>=stations.size() or stations[station]=="nadelsteg":
        sync()
        return
    var clip:=_load("radio-"+str(stations[station])+".mp3")
    if clip:
        clip.loop=true
        _radio.stream=clip
        _radio.play()
        sync()

func tick(dt: float) -> void:
    if game.screen!="play":
        return
    if _remaining>0.:
        _remaining=maxf(0.,_remaining-dt)
        if _voice==_street:
            _place(dt)
        if _remaining==0. and not _queue.is_empty():
            var next: Array=_queue.pop_front()
            _speak(next[0],next[1])
    var drive: bool=game.fahren.active and not game.club.in_club
    if drive!=_in_car:
        _in_car=drive
        if not drive and _current.begins_with("radio_"):
            stop_line(_current)
        if drive and not _radio.playing:
            _switch()
        _broadcast=4.
    if drive and station<stations.size() and stations[station]!="nadelsteg":
        _broadcast-=dt
        if _broadcast<=0. and not busy():
            say("radio_%d"%(_jingle%4+1),1)
            _jingle+=1
            _broadcast=32.
    sync()
