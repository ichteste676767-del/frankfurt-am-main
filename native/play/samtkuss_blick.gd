extends RefCounted
## Local coordinates in the actual boutique, relative to its surveyed door.
## The player capsule stays on the walkable side of the privacy screen. For
## the shot only, the live dressed avatar stands on the conversation mark.
const Actor=preload("res://humans/human.gd")
const Camera=preload("res://play/camera.gd")
const Soles=preload("res://world/tram_schuhe.gd")
const Note=preload("res://play/samtkuss_karte.gd")
const Evening=preload("res://play/samtkuss_nische.gd")
const FRONT:=[
    [Vector3(4.884,1.076,-4.324),Vector3(5.092,.676,-5.24),31.],
    [Vector3(5.483,1.343,-1.899),Vector3(6.347,.935,-1.715),30.],
    [Vector3(5.492,1.429,-2.323),Vector3(6.368,1.095,-2.341),33.],
    [Vector3(5.331,1.384,-3.827),Vector3(6.356,.982,-3.738),32.],
    [Vector3(2.223,2.273,-4.435),Vector3(2.262,2.077,-5.335),37.]
]
const TINT:=[Color("ffb55e"),Color("93befa"),Color("ff5276")]
var staged:=false
var view:=0
var _camera: Camera
var _prior_cam:=Transform3D.IDENTITY
var _prior_mask:=0
var _prior_fov:=.0
var _prior_mode:=0
var _prior_attributes: CameraAttributes
var _lens: CameraAttributesPractical
var _light: OmniLight3D
var _note: Note
var _actor: Actor
var _prior_pose:=Transform3D.IDENTITY
var _prior_face:=Vector4.ZERO
var _prior_gaze:=Vector3.INF
var _prior_speech:=.0
var _prior_locked:=false
var _prior_clip:=""
var _prior_clock:=.0
var _prior_speed:=1.
var _shoe:=.0
var _motion:=.0
var _base:=Transform3D.IDENTITY
var _mark:=Transform3D.IDENTITY
var _last:=""
var _offset:=Vector2.ZERO
var _move_ready:=false
var _actor_eyes:=Vector3.ZERO
var _partner_eyes:=Vector3.ZERO
var _time:=.0
var _position:=Vector3.ZERO
var _zoom:=.0
var _target:=Vector3.ZERO
var _my_turn:=.0
var _my_duration:=.0

func take(shop) -> void:
    var app=shop.game
    var venue=shop.venue
    var door: Dictionary=venue.spots.nacht_door
    var point: Dictionary=venue.spots[shop.site]
    _base=Transform3D(Basis(Vector3.UP,door.yaw-PI),door.point)
    _mark=Transform3D(Basis(Vector3.UP,point.yaw),point.point)
    _camera=app.camera
    _prior_cam=_camera.global_transform
    _prior_mask=_camera.cull_mask
    _prior_fov=_camera.fov
    _prior_mode=_camera.mode
    _prior_attributes=_camera.attributes
    _motion=_camera.movement_amount
    _camera.mode=0
    if app.quality>0 and _motion>.0:
        _lens=CameraAttributesPractical.new()
        _lens.dof_blur_far_enabled=true
        _camera.attributes=_lens
    if shop.date and not shop.writing:
        _light=OmniLight3D.new()
        _light.light_bake_mode=Light3D.BAKE_DISABLED
        _light.light_cull_mask=(1<<15)|(1<<10)|(1<<11)
        _light.light_energy=.0
        _light.light_specular=.22
        _light.light_size=.31
        _light.omni_range=2.86
        _light.omni_attenuation=1.19
        _light.light_volumetric_fog_energy=.0
        shop.add_child(_light)
        _light.global_position=_base*Vector3(-4.814,2.038,-3.438)
    var player=app.player
    _actor=player.avatar
    _prior_pose=_actor.transform
    _prior_face=Vector4(_actor.smile,_actor.look_yaw,_actor.look_pitch,_actor.lean)
    _prior_gaze=_actor.attention
    _prior_speech=_actor.speak
    _prior_locked=_actor.lock_pose
    _prior_clip=_actor.clip
    _prior_clock=_actor.elapsed
    _prior_speed=_actor.rate
    _shoe=.008+(.014 if player.subject=="jessi" else .0)
    player.velocity=Vector3.ZERO
    player.pace=.0
    _actor.lock_pose=false
    _actor.lean=.0
    _actor.look_yaw=.0
    _actor.look_pitch=.0
    _actor.global_transform=_mark
    Soles.prepare(_actor)
    if _actor.hold: _actor.hold.reset()
    if _actor.stand: _actor.stand.clear()
    _actor.body_motion.prepare(.0,Vector3.ZERO,.0,Vector3.ZERO,false,false)
    _actor.body_motion.jump.prepare(false,false,.0,.0)
    _actor.play("stand",.0,.90,true)
    _actor.elapsed=.43
    _actor.advance(.001)
    _actor.reset_physics_interpolation()
    if shop.date and not shop.writing:
        _note=Note.new()
        shop.add_child(_note)
        _note.setup(_actor)
    staged=true

func respond(words: String) -> void:
    _my_duration=clampf(words.length()*.041,.44,1.54)
    _my_turn=_my_duration

func _act(dt: float,shop) -> void:
    var book: Evening=shop.book
    var partner: Actor=shop.partner
    _my_turn=maxf(.0,_my_turn-dt)
    var resting: bool=shop.date and (book.node in ["busy","chat","sound","end"] or book.private_visit)
    var close: bool=shop.date and book.node in ["silence","ask","kiss","offer","door"]
    var flirty: bool=shop.date and not resting
    var point:=partner.eyes_world() if is_instance_valid(partner) else _mark*Vector3(.0,1.57,1.6)
    if not shop.date:
        point=point.lerp(_base*Vector3(.73,1.158,-3.67),.81 if shop.paid else .22)
    if shop.date and book.node=="light":
        point.y-=.34
    if close: point.y-=.035
    if book.node in ["deck","card"]:
        var glance:=sin(PI*smoothstep(.03,1.62,book.age))
        point=point.lerp(_mark*Vector3(.137,1.293,.53),.78*glance)
    _actor.attention=point
    _actor.smile=clampf((.21 if flirty else .07)+(.19 if close else .0)+.07*sin(_time*1.7),.0,.48)
    if book.node in ["reply","chat"] and shop.date and book.age<1.6:
        _actor.smile+=.22
    _actor.speak=.74 if _my_turn>.0 else .0
    var clip:="listen" if shop.date else "stand"
    if book.node=="silence" and book.gesture>=0 and book.gesture_age<1.35:
        if book.gesture==0: _actor.smile=.85
        else: clip="nod"
    elif _my_turn>.0:
        clip="talk2" if _my_duration>1.17 else "nod"
    elif flirty and book.node=="reply" and book.card==2 and book.age<1.9:
        clip="laugh"
    _actor.play(clip,.33,.89)
    _actor.advance(dt)
    if _actor.hold:
        var low:=minf(_actor.hold.sole_y(_actor.matrices,0),_actor.hold.sole_y(_actor.matrices,1))
        _actor.global_position.y=_mark.origin.y+_shoe-low
        Soles.ground(_actor,low)
    else:
        _actor.global_position.y=_mark.origin.y+_shoe
    if _note:
        var visible_card:=book.node in ["deck","card","note","second"]
        _note.raise(_actor,visible_card,book.node=="note",dt,_time)
    var gain:=1. if _last=="" else (.0 if _motion<=.0 else 1.-exp(-dt*5.2))
    var inv:=_base.affine_inverse()
    var mine:=inv*_actor.eyes_world()
    var theirs:=inv*point
    if is_instance_valid(partner): theirs=inv*partner.eyes_world()
    _actor_eyes=_actor_eyes.lerp(mine,gain)
    _partner_eyes=_partner_eyes.lerp(theirs,gain)

func _dial(dt: float,shop) -> void:
    var book: Evening=shop.book
    var cue: int=shop.pick if book.node=="light" else book.light
    var color: Color=Color("ffbfad") if cue<0 else TINT[cue]
    var energy: float=.15 if cue<0 else [.64,.86,.75][cue]
    var gain:=1.-exp(-dt*6.2)
    _light.light_color=_light.light_color.lerp(color,gain)
    _light.light_energy=lerpf(_light.light_energy,energy,gain)

func _shot(id: String,pos: Vector3,target: Vector3,zoom: float,show: bool,dt: float) -> void:
    var cut:=_last!=id
    _last=id
    var gain:=1. if cut or _motion==.0 else 1.-exp(-dt*6.8)
    _position=_position.lerp(pos,gain)
    _target=_target.lerp(target,gain)
    _zoom=lerpf(_zoom,zoom,gain)
    _camera.set_cull_mask_value(11,show)
    _camera.set_cull_mask_value(12,show)
    _camera.fov=_zoom
    _camera.look_at_from_position(_base*_position,_base*_target)
    if _lens:
        _lens.dof_blur_far_distance=_position.distance_to(_target)+(.3 if show else .131)
        _lens.dof_blur_far_transition=2.3 if show else 1.5
        _lens.dof_blur_amount=.012 if show else .023
    if cut: _camera.reset_physics_interpolation()

func _talk(dt: float,shop) -> void:
    var book: Evening=shop.book
    _dial(dt,shop)
    var eyes:=_partner_eyes
    var drift:=_motion*sin(.56*_time)
    var detail:=view
    # Stay on the same side of the axis across cuts, including the
    # reverse portrait. View 0 lets a few lines stage their own cut-in.
    if view==0 and _motion>.0:
        if book.node in ["card","reply","look","offer","door","busy","sound"]: detail=1
        if book.node in ["silence","ask"]: detail=2
        if book.node=="silence" and book.gesture>=0 and book.gesture_age<1.25: detail=3
    if book.node=="kiss" and _motion>.0 and view==0:
        # Cut on a blink. Stop well short of either mesh.
        var pulse:=smoothstep(.0,.85,book.age)*(1.-smoothstep(1.42,2.32,book.age))*_motion
        _shot("eyes",eyes+Vector3(.99-.35*pulse,.03,.127),eyes-Vector3.UP*.105,34.-pulse*5.,false,dt)
    elif detail==1:
        var eye:=Vector3(-4.117-.093*_offset.y,eyes.y+.047,-3.481+.132*_offset.x+.022*drift)
        _shot("selin",eye,eyes+Vector3(.124,-.151,.034),34.7-4.*_offset.y,true,dt)
    elif detail==2:
        var eye:=eyes.lerp(_actor_eyes,.8)+Vector3(-.132*_offset.y,.0,.112*_offset.x+.019*drift)
        _shot("eyes",eye,eyes-Vector3.UP*.108,34.-4.*_offset.y,false,dt)
    elif detail==3:
        var eye:=Vector3(-5.537+.109*_offset.y,_actor_eyes.y+.047,-3.45+.112*_offset.x+.019*drift)
        _shot("reverse",eye,_actor_eyes+Vector3(-.092,-.152,.019),36.4-3.*_offset.y,true,dt)
    else:
        var centre:=eyes.lerp(_actor_eyes,.5)
        var size:=_camera.get_viewport().get_visible_rect().size
        var aspect:=size.x/maxf(1.,size.y)
        var wide:=clampf(1.65/maxf(aspect,.83),1.,1.61)
        var pos:=Vector3(-4.795+.33*_offset.x+.038*drift,centre.y+.064,-2.285-.106*_offset.y)
        _shot("duet",pos,centre+Vector3(.042,-.193*wide,.0),(44.5-2.7*_offset.y)*wide,true,dt)

func drive(dt: float,move: Vector2,shop) -> void:
    if not staged: take(shop)
    _time+=dt
    _move_ready=_move_ready or move.length_squared()<.04 or _time>.63
    if _move_ready:
        _offset=(_offset+move*dt*1.67).clampf(-1.,1.)
    _act(dt,shop)
    if shop.writing:
        var eye:=Vector3(-1.631-.122*_offset.y,1.574,-2.631-.176*_offset.x)
        _shot("note",eye,Vector3(-2.919,1.363,-2.58),51.,false,dt)
    elif shop.date:
        _talk(dt,shop)
    elif shop.browse or shop.studying:
        var display: Array=FRONT[shop.product]
        var pos: Vector3=display[0]
        var aim: Vector3=display[1]
        var side:=pos.direction_to(aim).cross(Vector3.UP).normalized()
        pos+=side*(.138*_offset.x+.009*_motion*sin(_time))-.112*_offset.y*aim.direction_to(pos)
        _shot("display"+str(shop.product),pos,aim,display[2]-_offset.y*5.,false,dt)
    else:
        var pos:=Vector3(.27+.269*_offset.x,1.554,-2.69-.205*_offset.y)
        var aim:=Vector3(.583,_partner_eyes.y-.241,-4.475)
        _shot("vera",pos,aim,39.6-3.1*_offset.y,false,dt)

func restore(player) -> void:
    if not staged: return
    if is_instance_valid(_note):
        _note.visible=false
        _note.queue_free()
    if is_instance_valid(_light):
        _light.visible=false
        _light.queue_free()
    if is_instance_valid(_camera):
        _camera.mode=_prior_mode
        _camera.attributes=_prior_attributes
        _camera.cull_mask=_prior_mask
        _camera.fov=_prior_fov
        _camera.global_transform=_prior_cam
        _camera.reset_physics_interpolation()
    if is_instance_valid(_actor) and _actor==player.avatar:
        _actor.transform=_prior_pose
        _actor.attention=_prior_gaze
        _actor.smile=_prior_face.x
        _actor.look_yaw=_prior_face.y
        _actor.look_pitch=_prior_face.z
        _actor.lean=_prior_face.w
        _actor.speak=_prior_speech
        _actor.lock_pose=_prior_locked
        if _actor.stand: _actor.stand.clear()
        if player.social_lock>.0 or _prior_locked:
            _actor.play(_prior_clip,.0,_prior_speed,true)
            _actor.elapsed=_prior_clock
        else:
            _actor.play("stand",.0,1.,true)
        _actor.advance(.001)
        _actor.reset_physics_interpolation()
    staged=false
