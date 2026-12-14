extends RefCounted
## The lit keys correspond to the numbers printed on the machine. Position
## and master / pause behaviour belong to the existing Frankfurt mix.
const SIDES:=["01  Taunusnächte","09  069","13  Tanz mit mir","20  Feierabend","06  Blauer Main"]
const FILES:=["taunus","nullsechs","tanz","feierabend","blauer"]
const BPM:=[96.,120.,108.,80.,100.]
const BASE:="res://content/gleisgame/"
var music: AudioStreamPlayer3D
var noise: AudioStreamPlayer3D
var venue
var selected:=-1
var seconds:=.0
var remaining:=.0
var _pool: Dictionary={}
var _gain:=.0

func setup(room,mix) -> void:
    venue=room
    if not mix or not mix._active:
        return
    music=mix._source(true,mix.body)
    noise=mix._source(true,mix.body)
    music.global_position=room.spots.jukebox+Vector3.UP*1.25
    music.panning_strength=.47
    noise.panning_strength=.67
    noise.max_polyphony=3

func record(id: String) -> AudioStreamOggVorbis:
    if not _pool.has(id):
        _pool[id]=AudioStreamOggVorbis.load_from_buffer(FileAccess.get_file_as_bytes(BASE+id+".sound"))
    return _pool[id]

func sound(id: String,where: Vector3,pitch:=1.) -> void:
    if not noise:
        return
    noise.stream=record(id)
    noise.global_position=where
    noise.pitch_scale=pitch
    noise.volume_linear=.29 if id=="prost" else .42
    noise.play()

func start(index: int,requested:=true) -> void:
    selected=index
    seconds=.0
    remaining=64.*60./BPM[index]
    venue.music(true)
    if music:
        music.stream=record(FILES[index])
        music.volume_linear=.0001
        _gain=.0
        music.play()
        if requested:
            sound("taste",music.global_position)

func stop() -> void:
    if music:
        music.stop()
    selected=-1
    remaining=.0
    venue.music(false)

func tick(dt: float,eye: Vector3,depth: float,chat: bool) -> void:
    if selected<0:
        return
    seconds+=dt
    remaining-=dt
    if remaining<=.0:
        stop()
        return
    if music:
        var d:=eye.distance_to(music.global_position)
        var range_gain:=lerpf(.39,.17,smoothstep(1.8,11.,d))
        var volume:=range_gain*depth*(.51 if chat else 1.)*smoothstep(.0,.9,remaining)
        _gain=lerpf(_gain,volume,1.-exp(-dt*9.))
        music.volume_linear=maxf(.0001,_gain)

func beat() -> float:
    return seconds*BPM[selected]/60. if selected>=0 else .0

## Eight two-beat calls. Hitting a call alters the next step, missing one
## never changes the partner's consent or the length of the record.
const STEPS:=[[1,1,2,1,2,1,2,2],[1,2,2,1,1,2,1,2],[2,1,1,2,1,2,2,1],[2,1,2,1,1,2,1,2],[1,1,2,2,1,2,2,1]]
const WINDOW:=.41
var first:=.0
var count:=0
var hits:=0
var next:=.0
var move:=1
var feedback:=""
var pulse:=.0

func dance() -> void:
    if selected<0:
        start(2)
    elif remaining*BPM[selected]/60.<22.:
        start(selected)
    count=0
    hits=0
    first=ceilf(beat())+3.
    next=first
    move=1
    feedback="Im Takt mitgehen"
    pulse=.0

func step(which: int) -> bool:
    if selected<0 or count>=8 or absf(next-beat())>WINDOW:
        return false
    var right: bool=which==STEPS[selected][count]
    pulse=.44
    feedback="Eins!" if which==1 else "Zwei!"
    if right:
        hits+=1
        move=which
    else:
        feedback="Andere Seite"
    count+=1
    next+=2.
    return right

func dance_tick(dt: float) -> bool:
    pulse=maxf(.0,pulse-dt)
    while count<8 and beat()>next+WINDOW:
        count+=1
        next+=2.
        feedback="Wieder rein"
        pulse=.25
    return selected<0 or beat()>first+15.2
