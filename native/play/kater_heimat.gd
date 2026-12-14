extends Node3D
## Photographer at her front step. She keeps an eye on the square.
const Human=preload("res://humans/human.gd")
const DOOR:=Vector2(10.95,13.50)
const SHOWCASE:=Vector2(8.14,14.35)
const REST:=Vector2(10.08,13.18)
var nadja:=Human.new()
var _block:=StaticBody3D.new()
var _talk:=.0
var _clock:=.0
var _home:=false
var _reply:=.0
var _active:=false
var _sleep:=.0
var note: Label3D
var card: MeshInstance3D

func setup() -> void:
    add_child(nadja)
    nadja.name="Nadja"
    nadja.position=Vector3(DOOR.x,.003,DOOR.y)
    nadja.rotation.y=PI-.33
    nadja.setup("pulli",3,3.54)
    nadja.blend_arms(true)
    nadja.variation(Vector3(.97,.64,.24),Vector3(.32,.43,.48))
    nadja.visible=false
    nadja.add_child(_block)
    _block.collision_layer=0
    _block.collision_mask=0
    var wall:=CollisionShape3D.new()
    var hull:=CapsuleShape3D.new()
    hull.height=nadja.height-.07
    hull.radius=.223
    wall.shape=hull
    wall.position.y=hull.height*.5
    _block.add_child(wall)
    _card()

func _card() -> void:
    card=MeshInstance3D.new()
    var q:=QuadMesh.new()
    q.size=Vector2(.419,.539)
    var m:=StandardMaterial3D.new()
    m.albedo_color=Color("f6dc97")
    m.roughness=.8
    q.material=m
    card.mesh=q
    card.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    card.position=Vector3(14.357,1.486,-3.154)+Basis(Vector3.UP,-.49).z*.613
    card.rotation.y=-.49
    card.visibility_range_end=23.
    card.visible=false
    add_child(card)
    note=Label3D.new()
    note.font_size=42
    note.pixel_size=.00152
    note.modulate=Color("60271a")
    note.outline_size=0
    note.position.z=.006
    note.text="BEMBEL\nIST WIEDER\nDA!\n\nDanke ♡"
    note.visibility_range_end=19.
    note.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    card.add_child(note)

func speak(game,line: String,gesture: String,duration:=3.7) -> void:
    _talk=duration
    _reply=duration
    nadja.play(gesture,.26,1.,true)
    game.hud.caption("Nadja  ·  Foto am Bahnhof",line,duration)

func found() -> void:
    _home=true
    card.visible=true

func away() -> void:
    nadja.visible=false
    _block.collision_layer=0
    _talk=.0
    _active=false

func tick(game,dt: float,cat,look: bool) -> void:
    var player=game.player
    var d:=nadja.global_position.distance_squared_to(player.global_position)
    if d>42.*42.:
        if _active: away()
        return
    _active=true
    nadja.visible=true
    _block.collision_layer=4 if d<14.*14. else 0
    _clock+=dt
    _sleep+=dt
    _talk=maxf(.0,_talk-dt)
    if d>15.*15. and _sleep<.092: return
    dt=_sleep
    _sleep=.0
    var detail:=0 if d<7.*7. else (1 if d<13.*13. else 2)
    nadja.set_detail(detail)
    nadja.wetness=player.wet*.29
    var watch_cat:=_home and _talk<=.0 and (d>9. or sin(_clock*.77)>.28)
    var face: Vector3=cat.head_position() if watch_cat else player.global_position+Vector3.UP*1.52
    var engaged:=look or _talk>.0 or watch_cat or d<7.
    nadja.attention=face if engaged else Vector3.INF
    var heading:=PI-.33
    if engaged:
        var offset:=to_local(face)-nadja.position
        var y:=atan2(offset.x,offset.z)
        heading+=clampf(wrapf(y-heading,-PI,PI),-.693,.693)
    nadja.rotation.y=lerp_angle(nadja.rotation.y,heading,1.-exp(-dt*5.7))
    if _talk>.0:
        nadja.speak=.23+.54*absf(sin(_talk*10.4))
        if _reply-_talk>1.41: nadja.play("talk2",.31,.91)
    else:
        nadja.speak=.0
        var phase:=fposmod(_clock,24.)
        var clip:="listen" if engaged else ("think" if phase<4.2 else ("arms_crossed" if phase>13. else "stand"))
        if watch_cat: clip="hands_hips"
        nadja.play(clip,.34,.82)
    nadja.advance(dt)
