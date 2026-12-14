extends "res://play/stand.gd"
## One fitting at a time, on the character who walked into the shop.
## The wardrobe owns the available looks, the money and the saved choice.
const Sitting=preload("res://play/atelier_pose.gd")
const CameraRig=preload("res://play/atelier_blick.gd")
const Ticket=preload("res://play/atelier_karte.gd")
const Foley=preload("res://play/atelier_klang.gd")
const PAD_BUTTONS:=[
    JOY_BUTTON_A,JOY_BUTTON_X,JOY_BUTTON_Y,JOY_BUTTON_RIGHT_SHOULDER,JOY_BUTTON_RIGHT_STICK,
    JOY_BUTTON_DPAD_UP,JOY_BUTTON_DPAD_DOWN,JOY_BUTTON_DPAD_LEFT,JOY_BUTTON_DPAD_RIGHT,
]
const Stations={
    "friseur_customer":["Bei Welle 069 Platz nehmen",1.58],
    "friseur_approach":["Frisuren ausprobieren",1.34],
    "friseur_stylist":["Auf den Friseurstuhl setzen",1.49],
    "friseur_chair":["Frisuren ausprobieren",1.42],
    # The till and mirror flank the aisle by just over two metres.
    # Overlap inside the shop so walking straight in reaches the offer.
    "mode_customer":["Bei Nachtfalter anprobieren",2.26],
    "mode_mirror":["Vor dem Spiegel anprobieren",2.18],
    "mode_fitting":["In der Kabine anprobieren",1.29],
    "mode_rack":["Vintage anprobieren",1.36],
    "mode_shoes":["Kollektion anprobieren",1.24],
}
var shop:=""
var names:=PackedStringArray()
var chosen:=0
var comparing:=false
var message:=""
var error:=false
var message_left:=.0
var time:=.0
var changed:=.0
var booked:=.0
var camera_rig: CameraRig
var pose: Sitting
var _actor
var _origin:=Vector3.ZERO
var _move_ready:=false
var _sound:=Foley.new()
var pad:=false

func _pad_down() -> bool:
    for device in Input.get_connected_joypads():
        for button in PAD_BUTTONS:
            if Input.is_joy_button_pressed(device,button):
                return true
    return false

func stations() -> Dictionary:
    return Stations

func begin(at: String) -> void:
    if active or not Stations.has(at) or not venue.spots.has(at):
        return
    shop="friseur" if at.begins_with("friseur_") else "mode"
    var mark: String="friseur_chair" if shop=="friseur" else ("mode_fitting" if at=="mode_fitting" else "mode_mirror")
    if not venue.spots.has(mark) or game.player.state!="foot":
        return
    _actor=game.player.avatar
    names=game.outfit.names(shop)
    chosen=game.outfit.current(shop)
    if chosen<0 or chosen>=names.size():
        return
    super.begin(at)
    _origin=game.player.global_position
    comparing=false
    message=""
    message_left=.0
    error=false
    time=.0
    changed=10.
    booked=10.
    _move_ready=false
    pad=_pad_down()
    pose=Sitting.new()
    camera_rig=CameraRig.new()
    pose.locate(venue.spots[mark],shop=="friseur",mark=="mode_fitting")

func _valid() -> bool:
    return (is_instance_valid(_actor) and _actor==game.player.avatar
        and game.player.state=="foot" and _origin.distance_squared_to(game.player.global_position)<1.)

func _say(what: String,bad:=false) -> void:
    error=bad
    message=what
    message_left=2.2

func _select(index: int,compare:=false) -> void:
    index=wrapi(index,0,names.size())
    if index==chosen and compare==comparing:
        return
    var target: int=game.outfit.current(shop) if compare else index
    if not game.outfit.preview(shop,target):
        _say("Zurzeit nicht verfügbar",true)
        return
    var different:=chosen!=index
    chosen=index
    comparing=compare
    message_left=.0
    if different:
        changed=.0
        booked=10.
        camera_rig.reveal(shop=="friseur",game.player.subject)
        if shop=="mode":
            _sound.play(self,game,pose.stage*Vector3(.32,1.39,.0),Foley.Cue.HANGER,time)

func _accept() -> void:
    if camera_rig.clean:
        camera_rig.clean=false
        return
    if comparing:
        _select(chosen)
        return
    if chosen==game.outfit.current(shop):
        finish()
        return
    var cost: int=game.outfit.price(shop,chosen)
    if cost>game.cash:
        _say("Die Vorschau ist kostenlos",true)
    elif not game.outfit.confirm(shop,chosen):
        _say("Zurzeit nicht verfügbar",true)
    else:
        booked=.0
        if shop=="friseur":
            _sound.play(self,game,pose.stage*Vector3(.184,.87,.0),Foley.Cue.SCISSORS,time)
        else:
            _sound.play(self,game,pose.stage*Vector3(.0,1.22,.19),Foley.Cue.FABRIC,time)
        _say("Frisch geschnitten" if shop=="friseur" else ("Gekauft und angezogen" if cost>0 else "Angezogen"))

func key(k: Key) -> void:
    if not active:
        return
    pad=_pad_down()
    if not _valid() or k in [KEY_ESCAPE,KEY_P]:
        finish()
    elif k>=KEY_1 and k<KEY_1+names.size():
        _select(k-KEY_1)
    elif k in [KEY_LEFT,KEY_RIGHT,KEY_UP,KEY_DOWN]:
        _select(chosen+(1 if k in [KEY_RIGHT,KEY_DOWN] else -1))
    elif k in [KEY_C,KEY_V]:
        camera_rig.next(-1 if k==KEY_V else 1,shop=="friseur")
    elif k in [KEY_H,KEY_F]:
        camera_rig.clean=not camera_rig.clean
    elif k==KEY_Q and chosen!=game.outfit.current(shop):
        _select(chosen,not comparing)
    elif k in [KEY_ENTER,KEY_KP_ENTER,KEY_SPACE,KEY_E]:
        _accept()

func drive(dt: float,move: Vector2) -> bool:
    if not active:
        return false
    if not _valid():
        finish()
        return false
    # E can arrive halfway through Player.advance. Let that step finish
    # before fitting the camera and sampling the first pose together.
    if not pose.staged:
        pose.take(game.player)
        camera_rig.take(self,game,pose)
        if chosen!=game.outfit.current(shop):
            camera_rig.reveal(shop=="friseur",game.player.subject)
    time+=dt
    changed+=dt
    booked+=dt
    message_left=maxf(.0,message_left-dt)
    # Walking up to the counter with W held must not zoom straight in.
    _move_ready=_move_ready or move.length_squared()<.04 or time>.56
    camera_rig.input(dt,move if _move_ready else Vector2.ZERO)
    pose.animate(dt,time,changed,booked,camera_rig.angle,camera_rig.zoom,camera_rig.turn(pose))
    camera_rig.frame(dt,time,changed,booked,pose)
    return true

func draw(display) -> void:
    if active and pose.staged:
        Ticket.draw(display,self)

func finish() -> void:
    if not active:
        return
    _sound.stop()
    if pose.staged:
        camera_rig.restore()
        if is_instance_valid(_actor) and _actor==game.player.avatar:
            pose.release(game.player)
    if is_instance_valid(game.player.avatar):
        game.outfit.restore()
    camera_rig=null
    pose=null
    _actor=null
    super.finish()
