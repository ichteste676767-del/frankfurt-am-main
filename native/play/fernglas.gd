extends RefCounted
## The telescopes use live city geometry and the normal controller. Optical
## centre and guardrail clearance correspond to the roof model in metres.
const ORIGIN:=Vector3(-270.8,198.,-435.7)
const ANGLES:=[22.,112.,202.,297.]
var game
var engaged:=false
var _near:=-1
var _base:=.0
var _anchor:=Vector3.ZERO
var _return:=Vector3.ZERO
var _speed:=.0
var _zoom:=17.

func setup(owner_) -> void:
    game=owner_
    game.departing.connect(close)

func _axis(i: int) -> Vector3:
    return Vector3.BACK.rotated(Vector3.UP,deg_to_rad(ANGLES[i]))

func locate() -> void:
    _near=-1
    if engaged:
        game.prompt="Fernrohr verlassen"
        return
    var p: Vector3=game.player.global_position-ORIGIN
    if absf(p.y)>.49:
        return
    for i in ANGLES.size():
        if p.distance_to(_axis(i)*12.58)<1.76:
            _near=i
            game.prompt="Durch das Fernrohr schauen"
            return

func use() -> bool:
    if engaged:
        close()
        return true
    if _near<0:
        return false
    var yaw:float=[1.344,1.866,3.291,4.657][_near]
    var pitch:float=[-.215,-.311,-.123,-.09][_near]
    return look(ORIGIN+Vector3.UP*1.61+_axis(_near)*14.61,deg_to_rad(ANGLES[_near]),yaw,pitch)

func look(eye:Vector3,base:float,yaw:float,pitch:float) -> bool:
    if engaged: return false
    var c=game.camera
    _return=Vector3(c.yaw,c.pitch,c.fov)
    _speed=c.sensitivity
    _base=base
    _anchor=eye
    engaged=true
    _zoom=19.
    c.sensitivity=_speed*.321
    # Aim past the adjacent office roofs when the viewer steps up.
    c.yaw=yaw
    c.pitch=pitch
    c.fov=_zoom
    game.hud.notice("W / S   Zoom      ·      Maus   Schwenken",3.3)
    return true

func close() -> void:
    _near=-1
    if not engaged:
        return
    engaged=false
    var c=game.camera
    c.sensitivity=_speed
    c.yaw=_return.x
    c.pitch=_return.y
    c.fov=_return.z
    c.follow(.018)
    c.reset_physics_interpolation()

func turn(dt: float,move: Vector2) -> void:
    var c=game.camera
    c.yaw=_base+clampf(wrapf(c.yaw-_base-move.x*dt*.69,-PI,PI),-1.11,1.11)
    c.pitch=clampf(c.pitch,-.88,.43)
    _zoom=clampf(_zoom-15.*dt*move.y,8.4,29.3)
    c.fov=lerpf(c.fov,_zoom,1.-exp(-dt*12.3))
    c.sensitivity=_speed*c.fov/58.
    var ray:=Vector3(sin(c.yaw)*cos(c.pitch),sin(c.pitch),cos(c.yaw)*cos(c.pitch))
    c.look_at_from_position(_anchor,_anchor+ray,Vector3.UP)
    c.set_cull_mask_value(11,false)
    c.set_cull_mask_value(12,false)
