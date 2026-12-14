extends RefCounted
## Compact mono foley bank. Low-frequency cabin response is centred, the
## panel, road and glass voices are anchored to the point of contact.
const Strike=preload("res://verkehr/blech_kontakt.gd")
const Mixer=preload("res://klang/mischung.gd")
const RATE:=22050
var thud: AudioStreamPlayer
var buckle: AudioStreamPlayer3D
var shards: AudioStreamPlayer3D
var scrape: AudioStreamPlayer3D
var rattle: AudioStreamPlayer3D
var vent: AudioStreamPlayer3D
var _rng:=RandomNumberGenerator.new()
var _press:=.0
var _hold:=.0
var _rub:=.0
var _next:=.0
var _job:=-1
var _clips: Array[AudioStreamWAV]=[]

func _clip(samples: PackedFloat32Array,loop:=false) -> AudioStreamWAV:
    var wav:=AudioStreamWAV.new()
    wav.mix_rate=RATE
    wav.format=AudioStreamWAV.FORMAT_16_BITS
    var pcm:=PackedByteArray()
    var n:=samples.size()
    pcm.resize(n*2)
    if loop:
        wav.loop_mode=AudioStreamWAV.LOOP_FORWARD
        wav.loop_end=n
    var peak:=.001
    for v in samples:
        peak=maxf(peak,absf(v))
    for i in n:
        var cut:=minf(1.,minf(i/12.,(n-1-i)/85.))
        pcm.encode_s16(i*2,roundi(samples[i]*cut*(30300./peak)))
    wav.data=pcm
    return wav

# Each impact is a short series of resonant clicks; clustering their
# onsets yields a crunch. Small hard contacts retain only the first knock.
func _burst(buffer: PackedFloat32Array,start: float,freq: float,decay: float,gain: float,noise: float) -> void:
    var offset:=roundi(start*RATE)
    var phase:=.0
    var low:=.0
    var high:=.0
    var value:=gain
    var fall:=exp(-1./(RATE*decay))
    var step:=freq*TAU/RATE
    for i in mini(buffer.size()-offset,roundi(decay*RATE*5.)):
        var grain:=_rng.randf_range(-1.,1.)
        low+=.093*(grain-low)
        high+=.73*(grain-high)
        phase+=step*(1.+.55*exp(-i/(RATE*.016)))
        var ring:=sin(phase)+.36*sin(phase*1.573)
        buffer[i+offset]+=value*lerpf(ring,high-low,noise)
        value*=fall

func _body() -> AudioStreamWAV:
    var track:=PackedFloat32Array()
    track.resize(roundi(.42*RATE))
    _burst(track,.0,83.,.055,1.,.28)
    _burst(track,.007,52.,.076,.65,.06)
    _burst(track,.0,427.,.012,.72,.69)
    _burst(track,.018,209.,.033,.33,.41)
    _burst(track,.073,119.,.043,.18,.72)
    return _clip(track)

func _metal(loose: bool) -> AudioStreamWAV:
    var track:=PackedFloat32Array()
    track.resize(roundi((.24 if loose else .64)*RATE))
    for i in (6 if loose else 49):
        var t:=_rng.randf()
        var start:=(.15 if loose else .41)*t*t
        var gain:=(1.-t*.72)*_rng.randf_range(.47,1.)
        var hz:=_rng.randf_range(185.,922.)*(1.9 if loose else 1.)
        _burst(track,start,hz,_rng.randf_range(.006,.026),gain,.87)
    if not loose:
        _burst(track,.008,131.,.088,1.08,.65)
        _burst(track,.049,77.,.086,.86,.46)
        _burst(track,.117,307.,.046,.76,.73)
    return _clip(track)

func _glass() -> AudioStreamWAV:
    var track:=PackedFloat32Array()
    track.resize(roundi(.94*RATE))
    _burst(track,.025,1924.,.026,1.12,.94)
    for i in 65:
        var t:=_rng.randf()
        var start:=.036+.685*t*t
        var gain:=_rng.randf_range(.23,.82)*(1.-.67*t)
        var hz:=_rng.randf_range(1320.,4740.)
        _burst(track,start,hz,_rng.randf_range(.007,.032),gain,.54)
    return _clip(track)

func _rasp() -> AudioStreamWAV:
    var track:=PackedFloat32Array()
    track.resize(roundi(.61*RATE))
    var low:=.0
    var band:=.0
    var rough:=.0
    for i in track.size():
        var noise:=_rng.randf_range(-1.,1.)
        low+=.064*(noise-low)
        band+=.679*(noise-band)
        rough+=.007*(noise-rough)
        var t:=TAU*i/track.size()
        var bow:=sin(688.*t+3.1*sin(17.*t)+rough*3.)
        var rasp:=band-low+.14*bow+.36*sin(121.*t+.46*sin(47.*t))
        track[i]=rasp*(.52+.17*sin(23.*t)+.19*sin(t*7.+.34)+absf(rough)*3.)
    return _clip(track,true)

# Soft pressure loss after a crushed nose. Slow amplitude wander, no
# metal resonances. This stays with the open-air source after the exit.
func _hiss() -> AudioStreamWAV:
    var track:=PackedFloat32Array()
    track.resize(roundi(1.13*RATE))
    var low:=.0
    var mid:=.0
    for i in track.size():
        var noise:=_rng.randf_range(-1.,1.)
        low+=.35*(noise-low)
        mid+=.74*(noise-mid)
        var t:=TAU*i/track.size()
        track[i]=(mid-low)*(.83+.12*sin(2.*t)+.048*sin(13.*t))
    return _clip(track,true)

func _outside(mix: Mixer,wav: AudioStreamWAV) -> AudioStreamPlayer3D:
    var voice:=AudioStreamPlayer3D.new()
    voice.bus=mix.exterior
    voice.stream=wav
    voice.unit_size=8.6
    voice.max_distance=42.
    voice.max_db=.0
    voice.panning_strength=1.48
    voice.volume_db=-80.
    mix.add_child(voice)
    return voice

func _prepare() -> void:
    _rng.seed=698023
    _clips=[_body(),_metal(false),_glass(),_rasp(),_metal(true),_hiss()]

# No scene nodes or mixer access on the worker. Synthesis finishes while
# the scene is loading or the character is approaching the driver's door.
func warm() -> void:
    _job=WorkerThreadPool.add_task(_prepare,false,"Frankfurt Blech")

func prepared() -> bool:
    return _job>=0 and WorkerThreadPool.is_task_completed(_job)

func join() -> void:
    if _job<0: return
    WorkerThreadPool.wait_for_task_completion(_job)
    _job=-1

func setup(mix: Mixer) -> void:
    join()
    if not mix or mix.exterior==&"": return
    thud=AudioStreamPlayer.new()
    thud.bus=mix.body
    thud.stream=_clips[0]
    mix.add_child(thud)
    buckle=_outside(mix,_clips[1])
    shards=_outside(mix,_clips[2])
    scrape=_outside(mix,_clips[3])
    rattle=_outside(mix,_clips[4])
    vent=_outside(mix,_clips[5])
    vent.unit_size=3.1
    vent.max_distance=18.
    _clips.clear()

func reset() -> void:
    if not thud: return
    for voice in [thud,buckle,shards,scrape,rattle,vent]:
        voice.stop()
        voice.volume_db=-80.
    _hold=.0
    _press=.0
    _next=.0

func _play(voice: AudioStreamPlayer3D,at: Vector3,gain: float,pitch: float) -> void:
    voice.global_position=at
    voice.volume_linear=gain
    voice.pitch_scale=pitch
    voice.play()

func cool(at: Vector3,strength: float) -> void:
    if not vent: return
    if strength<.005:
        vent.stop()
        return
    vent.global_position=at
    vent.volume_linear=.083*strength
    vent.pitch_scale=.73+.24*strength
    if not vent.playing: vent.play()

func touch(k: Strike) -> void:
    if not thud: return
    var hard:=smoothstep(.48,16.,k.speed)
    if k.first:
        var mass:=1./sqrt(float(Strike.MASS.get(k.source.type,1.)))
        var pitch:=clampf(mass*_rng.randf_range(.96,1.05),.86,1.14)
        thud.volume_linear=.071+.26*smoothstep(.23,3.8,k.speed)+.39*hard
        thud.pitch_scale=pitch*(1.31-.52*hard)
        thud.play()
        if k.speed>2.25:
            _play(buckle,k.point,.15+.79*sqrt(hard),pitch*(1.16-.33*hard))
        if k.glass:
            _play(shards,k.point,.25+.48*hard,_rng.randf_range(.90,1.16))
        _next=.49
    if k.slide:
        _hold=.097
        _rub=smoothstep(.44,16.,k.rub)
        _press=maxf(_press,.09+.4*sqrt(_rub)+.16*hard)
        scrape.global_position=k.point
        if not scrape.playing:
            scrape.play(_rng.randf_range(.0,.32))

func tick(dt: float,vehicle) -> void:
    if not thud: return
    _next-=dt
    if _press>.0 or scrape.playing:
        _hold-=dt
        if _hold<=.0:
            _press*=exp(-dt*13.)
        scrape.volume_linear=maxf(.0001,_press)
        scrape.pitch_scale=.62+.62*_rub+.23*_press
        if _press<.002:
            scrape.stop()
            _press=.0
    # A loose panel answers a change in load on the same damaged vehicle.
    if _next>.0 or not vehicle or not vehicle.blech or absf(vehicle.speed)<3.: return
    var load_change:=maxf(absf(vehicle.acceleration)*.093,absf(vehicle.lean)*15.)
    if load_change<.52: return
    for mark: Vector4 in vehicle.blech.marks:
        if mark.w<.61: continue
        var pos: Vector3=vehicle.pose*Vector3(mark.x,mark.y,mark.z)
        _play(rattle,pos,.056*mark.w*minf(1.,load_change),_rng.randf_range(.71,1.04))
        _next=_rng.randf_range(1.46,2.52)
        break
