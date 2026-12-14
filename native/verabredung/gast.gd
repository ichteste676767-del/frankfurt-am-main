extends Node3D
## A rendezvous uses the same rig and the same street tailoring as the person
## who exchanged numbers, independent of the crowd streamer and its LOD.
const Human=preload("res://verabredung/spielerin.gd")
const Cloth=preload("res://humans/vielfalt.gd")
const Contact=preload("res://fx/kontakt.gd")
var avatar:=Human.new()
var person_id: String
var given_name: String
var quality:=0
var _feet:=Contact.new()
var _time:=.0
var _talk:=.0
var _gesture:=.0
var _mood:=.0
var _phone:=preload("res://street/leben_handy.gd").new()
var _wave:=-1.
var _distance:=.0
var _step:=Vector3.ZERO
var _end:=Vector3.ZERO
var _exit:=false
var _ready_to_wave:=true
var _block:=StaticBody3D.new()
var _picture:=Vector3.INF
var _snapshot:=-1
var _pose:=-1
var _return:=PackedVector3Array()

func picture(spot: Vector3,pose: int) -> void:
    if _exit or _distance>.01: return
    if not _picture.is_finite() and _return.is_empty(): _return.append(global_position)
    _picture=spot
    _snapshot=pose

func finish_picture() -> void:
    if not _picture.is_finite(): return
    _picture=Vector3.INF
    _gesture=.0
    _pose=-1
    _wave=_time
    _ready_to_wave=false

func _take_place(dt: float,point: Vector3,look: Vector3) -> Vector3:
    var direction:=point-global_position
    var d:=direction.length()
    if d>.012:
        var w:=1.-smoothstep(.085,.35,d)
        var toward:=Vector3(sin(avatar.rotation.y),.0,cos(avatar.rotation.y))
        var stride:=clampf(avatar.natural_speed("walk"),1.1,1.43)
        var speed:=lerpf(smoothstep(-.28,.94,toward.dot(direction.normalized())),.62,w)
        if speed>.05:
            avatar.play("walk",.18)
            global_position=global_position.move_toward(point,dt*stride*speed)
        else:
            avatar.play("stand",.16)
        # Keep a short breadcrumb trail around the player for the return.
        if _picture.is_finite() and global_position.distance_squared_to(_return[-1])>.13:
            if _return.size()>1 and global_position.distance_squared_to(_return[-2])<.126:
                _return.resize(_return.size()-1)
            elif _return.size()<32: _return.append(global_position)
        _pose=-1
        return direction.normalized().lerp(global_position.direction_to(look),w)
    if _picture.is_finite():
        if _pose!=_snapshot:
            _pose=_snapshot
            var clip: String=["listen","laugh","wave","nod","laugh","wave"][_pose]
            gesture(clip,2.1,.94)
        elif _gesture<=.0 or avatar.done:
            avatar.play("stand",.32)
    else:
        _return.resize(_return.size()-1)
        if _return.is_empty(): avatar.play("stand",.23)
    return look-global_position

func setup(t: Dictionary,place: Vector3,face: Vector3,step: Vector3) -> void:
    given_name=t.name
    name=given_name
    person_id=t.body
    global_position=place+step
    _end=place
    _step=step
    _distance=step.length()
    add_child(avatar)
    avatar.setup(person_id,0,t.individuality)
    avatar.blend_arms(true)
    avatar.add_child(_phone)
    _phone.hide()
    avatar.variation(t.top,t.pants)
    avatar.scale=t.get("size",Vector3.ONE)
    if t.has("outfit"):
        set_meta(Cloth.KEY,t.outfit.duplicate())
        Cloth.detail(self)
    var aim: Vector3=face-global_position
    avatar.rotation.y=atan2(aim.x,aim.z)
    add_child(_feet)
    _block.collision_layer=4
    _block.collision_mask=0
    add_child(_block)
    var body:=CollisionShape3D.new()
    var capsule:=CapsuleShape3D.new()
    capsule.height=avatar.height-.08
    capsule.radius=.25
    body.shape=capsule
    body.position.y=capsule.height*.5
    _block.add_child(body)
    reset_physics_interpolation()

func turn_off() -> void:
    _block.collision_layer=0

func go_home() -> void:
    turn_off()
    _exit=true
    _gesture=.0
    _talk=.0

func gesture(clip: String,seconds: float,smile:=.6) -> void:
    _gesture=seconds
    _mood=smile
    avatar.play(clip,.23,1.,true)

func say(line: String,clip: String) -> void:
    _talk=clampf(line.length()*.045+.28,1.35,3.8)
    gesture(clip,minf(avatar.duration(clip),_talk),.52)

func advance(dt: float,game,look: Vector3,dance: bool,wait: bool) -> void:
    _time+=dt
    _gesture=maxf(.0,_gesture-dt)
    _talk=maxf(.0,_talk-dt)
    var at: Vector3=game.player.global_position
    var d:=at.distance_to(global_position)
    var player_eyes: Vector3=at+Vector3.UP*(game.player.avatar.height-.136)
    if game.handy.active: _ready_to_wave=true
    var posing:=_picture.is_finite()
    if wait and not posing and _return.is_empty() and d<10. and not game.handy.active and (_ready_to_wave or _wave<.0 or (_time-_wave>7.5 and d>3.4)):
        _ready_to_wave=false
        _wave=_time
        gesture("wave",2.3,.82)
    if not look.is_finite(): look=player_eyes
    var heading:=look-global_position
    if _exit:
        # The west footway continues north, parallel to the handrail.
        heading=Vector3.FORWARD
        var forward:=Vector3(sin(avatar.rotation.y),.0,cos(avatar.rotation.y))
        var weight:=smoothstep(.41,.98,forward.dot(heading))
        if weight>.03:
            avatar.play("walk",.29)
            global_position+=heading*dt*weight*clampf(avatar.natural_speed("walk"),1.18,1.52)
        else:
            avatar.play("stand",.18)
        look=global_position+heading*3.4+Vector3.UP*1.55
    elif posing:
        look=game.camera.global_position
        heading=_take_place(dt,_picture,look)
    elif not _return.is_empty():
        heading=_take_place(dt,_return[-1],look)
    elif _distance>.01:
        _distance=move_toward(_distance,.0,dt*1.27)
        global_position=_end+_step.normalized()*_distance
        heading=-_step
        avatar.play("walk",.18)
        if _distance<=.01:
            _gesture=.0
            _wave=-1.
    elif dance:
        avatar.play("dance2",.21,.97)
        if avatar.done: avatar.play("dance2",.19,1.,true)
    elif _gesture<=.0 or avatar.done:
        avatar.play("listen" if d<3. and wait else "stand",.36)
    var yaw:=atan2(heading.x,heading.z)
    avatar.rotation.y=rotate_toward(avatar.rotation.y,yaw,dt*(4.88 if posing or not _return.is_empty() else (3.92 if dance else 2.91)))
    if avatar.clip=="text":
        look=avatar.to_global(Vector3(.0,1.08,.38))
    avatar.attention=look
    avatar.smile=lerpf(avatar.smile,(.84 if posing else (_mood if _gesture>.0 else (.81 if dance else .32))),1.-exp(-dt*5.2))
    avatar.speak=.58 if _talk>.0 else .0
    avatar.wetness=game.city.weather.rain
    avatar.advance(dt)
    _phone.sync(avatar)
    _feet.count=0
    _feet.eye=game.camera.global_position
    _feet.sight=-game.camera.global_basis.z
    _feet.actor(avatar,global_position)
    _feet.multimesh.visible_instance_count=_feet.count
