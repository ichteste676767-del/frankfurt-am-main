extends Node3D
## Owned and clocked by the dwelling. No input callback, scene processing,
## independent time source, global bus changes or persistent player data.
const ORIGIN:=Vector3(-270.8,179.1,-435.7)+Vector3(-9.45,0.,7.53)
const Board=preload("res://klavier/instrument.gd")
const Sound=preload("res://klavier/resonanz.gd")
const Score=preload("res://klavier/partitur.gd")
const Pianist=preload("res://klavier/pianist.gd")
const Camera=preload("res://klavier/blick.gd")
var panel:=preload("res://klavier/noten.gd").new()
var active:=false
var game
var board: Board
var sound: Sound
var music:=Score.new()
var actor:=Pianist.new()
var lens:=Camera.new()
var minimal:=false
var room

func setup(owner_) -> void:
    game=owner_
    name="Flügel"
    top_level=true
    global_position=ORIGIN
    visible=false

func prepare() -> void:
    if board: return
    board=Board.new()
    add_child(board)
    board.build()
    board.body.collision_layer=0

func _open() -> void:
    if visible and board: return
    prepare()
    board.body.collision_layer=1
    visible=true

func begin() -> bool:
    if active or game.player.state!="foot": return false
    _open()
    if not sound:
        sound=Sound.new()
        add_child(sound)
        var audio=game.get("klang")
        var mixer=audio.mix if audio else null
        sound.setup(mixer.body if mixer and mixer._active else &"Master")
        music.sound=sound
    actor.start(game.player,ORIGIN)
    lens.start(game.camera)
    active=true
    minimal=false
    return true

func key(k: Key) -> bool:
    if not active or k in [KEY_F3,KEY_F11]: return false
    if actor.leaving: return true
    match k:
        KEY_ESCAPE,KEY_ENTER,KEY_KP_ENTER:
            actor.leaving=true
            music._cancel()
        KEY_C:
            lens.cycle(game.camera)
        KEY_TAB:
            minimal=not minimal
        _:
            music.press(k)
    return true

func _close() -> void:
    if not active: return
    var restoring: bool=game.player.state=="klavier"
    actor.restore(game.player)
    lens.restore(game.camera,restoring)
    music.reset()
    board.action(1.,{},false,-1)
    board.fingers(null)
    active=false

func reset() -> void:
    _close()
    if board: board.body.collision_layer=0
    visible=false

func tick(dt: float) -> void:
    _open()
    var city=game.get("city")
    var day: float=city.weather.daylight if city else .68
    var lit:=true
    if room: lit=room.lights_on
    board.lighting(day,lit,dt)
    if not active: return
    music.tick(dt)
    var pressed:=music.pressed()
    board.action(dt,pressed,sound.sustain,music.target())
    if actor.tick(game.player,dt,board,pressed,music.target(),music.prepare_bass()):
        _close()
        return
    board.fingers(actor,game.player.avatar.global_position-ORIGIN)
    lens.tick(game.camera,actor,ORIGIN,dt)

func draw(d) -> void:
    if active and not minimal and not actor.leaving:
        panel.draw(d,music)
