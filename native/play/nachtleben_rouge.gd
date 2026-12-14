extends Node3D
## A date belongs to the hall, not the street crowd. Copy the wardrobe before
## a fast-travel despawn. The club still owns all ordering, controls and scores.
const Human=preload("res://humans/human.gd")
const Glass=preload("res://club/bar.gd")
const SPOT:=Vector3(-6.54,0.,4.67)
const NAMES:={"banker":"Falk","rentner":"Henni","leder":"Ralle","brille":"Erwin","bau":"Uwe","oma":"Hilde",
    "buero":"Katja","studentin":"Vivien","pulli":"Bianca","gruen":"Aylin","tuch":"Greta","jogger":"Naomi"}
var game
var actor: Human
var glass: Glass
var name_tag: String
var _id: String
var _subject: String
var _top: Vector3
var _jeans: Vector3
var _scale: Vector3
var _phase: float
var _last: float
var _until: float
var _line:=""
var _speaking:=.0
var _action:=.0
var _met:=false
var _ordered:=false
var _dancing:=false
var _won:=false
var _bluffed:=false
var _wait:=.0
var _called:=false
var _round:=0
var _owed:=0

func invite(app,person,bluff: bool,first_name: String="") -> void:
    game=app
    _id=person.person_id
    _subject=game.player.subject
    _top=person.avatar._tint
    _jeans=person.avatar._jeans
    _scale=person.avatar.scale
    _phase=person.phase
    _bluffed=bluff
    name_tag=first_name if first_name!="" else NAMES.get(_id,"Dein Flirt")
    _last=game.elapsed
    _until=_last+360.
    position=SPOT
    game.club.hall.add_child(self)
    game.club.dance_won.connect(_cheer)
    visibility_changed.connect(_visibility)

func _visibility() -> void:
    if is_queued_for_deletion() or not is_instance_valid(game):
        return
    if not game.club.in_club and actor:
        queue_free()
    elif game.club.in_club and not game.club.in_solo and not actor:
        _arrive()

func _arrive() -> void:
    if game.elapsed>_until or game.player.subject!=_subject:
        queue_free()
        return
    actor=Human.new()
    add_child(actor)
    actor.setup(_id,1,_phase)
    actor.scale=_scale
    actor.variation(_top,_jeans)
    preload("res://play/nachtleben_stil.gd").attach(actor,name_tag)
    actor.rotation.y=1.47
    actor.play("wave",.1,.97,true)
    actor.advance(.001)
    _action=1.8
    _wait=2.7
    glass=Glass.new()
    add_child(glass)
    var body:=StaticBody3D.new()
    body.collision_layer=4
    body.collision_mask=0
    var shell:=CollisionShape3D.new()
    var capsule:=CapsuleShape3D.new()
    capsule.radius=.26
    capsule.height=1.66
    shell.shape=capsule
    shell.position.y=.83
    body.add_child(shell)
    add_child(body)

func _cheer(_hits: int) -> void:
    if not actor or not _met or _won or game.player.subject!=_subject:
        return
    _won=true
    actor.play("cheer",.18,1.,true)
    _action=3.4
    _owed=_round
    _line="Okay, du hast gewonnen. Komm an die Bar, ich zahl deinen Drink." if _owed else "Scheiße, du kannst ja wirklich tanzen! Und ich dachte, du bluffst."
    _wait=1.4

func _toast() -> void:
    _ordered=true
    var ink: Color=game.club.bar.liquid.albedo_color
    var drink:=ink.to_html(false)
    _round={"d57d27":350,"e9ab57":600,"c70537":900,"f9d690":2500}.get(drink,0)
    _line={
        "d57d27":"Apfelschorle? Gut. Dann weißt du morgen noch, was du mir versprochen hast.",
        "e9ab57":"Sauer gespritzt. Endlich mal jemand mit Geschmack.",
        "c70537":"Die Rote Lola färbt ab. Willst du wissen, wie dir die Farbe steht?",
        "f9d690":"Champagner? Hast du etwa noch mehr Leute beim Pokern ausgenommen?"
    }.get(drink,"Auf die Taunusstraße. Und auf uns zwei.")
    if not _won:
        _line+=" Acht Treffer beim Tanzen und ich zahl!"
    actor.play("drink",.2,1.,true)
    _action=2.32
    glass.serve(ink)
    _wait=2.5

func _physics_process(_dt: float) -> void:
    if game.screen!="play" or is_queued_for_deletion():
        return
    # Elapsed is the game's clock, including manually stepped sessions.
    var dt:=clampf(game.elapsed-_last,0.,.25)
    _last=game.elapsed
    if game.player.subject!=_subject or (not actor and _last>_until):
        queue_free()
        return
    var club=game.club
    # During a direct trip out of a private room the hall was already hidden.
    # No visibility_changed signal fires for a second hide.
    if actor and not club.in_club:
        queue_free()
        return
    if not club.in_club or club.in_solo or not club.hall.visible:
        return
    if not actor:
        _arrive()
    if not actor or dt<=.0:
        return
    var offset: Vector3=game.player.global_position-global_position
    var near:=offset.length()<3.35
    _speaking-=dt
    _action-=dt
    _wait-=dt
    if not _met and near:
        _met=true
        _line="Die Nummer mit dem Buben vergess ich dir nicht. Was trinkst du?" if _bluffed else "Da biste ja. Ich zahl meinen selbst. Was trinkst du?"
        var roster: Dictionary=preload("res://play/nachtleben_flirt.gd").PEOPLE
        if roster.has(name_tag):
            _line=roster[name_tag].bar
        actor.play("laugh",.18,.97,true)
        _action=1.85
    if near and not _ordered and club.bar.sip>=.0 and club.bar.sip<.45:
        _toast()
    if _met and club._dance and not _dancing:
        _dancing=true
        _line=""
        _action=.0
        actor.play("dance2",.24,.96,true)
    elif _dancing and not club._dance:
        _dancing=false
        if not _won:
            _line="Ein bisschen aus dem Takt. Mir gefällt’s trotzdem."
    if _wait<=.0 and not _met and not _called:
        game.hud.notice(name_tag+" winkt dir zu  ·  Links an der Bar",3.7)
        _called=true
    if near and _owed>0:
        game.earn(_owed,name_tag+" übernimmt die Runde")
        _owed=0
        _line="Wettschulden sind Ehrenschulden. Dein Blick vorhin war aber besser als dein Hüftschwung."
    if _line!="" and _wait<=.0 and not club._dance and not club.programme.booking and club.programme.star<0 \
            and game.hud._caption_left<=.0 and not game.funk.busy() and (near or _won):
        _speaking=clampf(_line.length()*.049,1.8,3.8)
        game.hud.caption(name_tag,_line,_speaking+.49)
        _line=""
    if _action<=.0 and not _dancing:
        actor.play("talk2" if _speaking>.0 else "listen" if near else "stand",.28,.94)
    var yaw:=atan2(offset.x,offset.z) if near else 1.47
    actor.rotation.y=lerp_angle(actor.rotation.y,yaw,1.-exp(-dt*5.2))
    actor.attention=game.player.global_position+Vector3.UP*1.57 if near else Vector3.INF
    actor.speak=.58 if _speaking>.0 else .0
    actor.smile=.47 if near or _dancing else .17
    actor.set_detail(0 if near else 1)
    actor.advance(dt)
    glass.advance(dt,actor)
    if club._contacts:
        club._contacts.actor(actor,global_position)
        club._contacts.multimesh.visible_instance_count=club._contacts.count
