extends SpotLight3D
## A compact walking light. Aim from the shoulder so an obstacle at the
## player's back cannot cast a camera-sized shadow over the whole view.
var enabled:=false
var output:=.0
var _direction:=Vector3.ZERO
var _last:=Vector3.INF

func _ready() -> void:
    visible=false
    name="Handlicht"
    spot_angle=29.2
    spot_angle_attenuation=1.81
    spot_range=18.4
    spot_attenuation=1.59
    light_energy=0.
    light_color=Color(1.,.959,.887)
    light_specular=.49
    light_bake_mode=Light3D.BAKE_DISABLED
    light_volumetric_fog_energy=.86
    shadow_bias=.046
    shadow_normal_bias=.535
    shadow_blur=1.14
    light_size=.038

func update(dt: float,app) -> void:
    var lit: bool=enabled and app.player.state in ["foot","seat"] and not app.club.in_club
    if not lit and not visible:
        return
    var c: Camera3D=app.camera
    var forward: Vector3=-c.global_basis.z
    var right: Vector3=c.global_basis.x
    var base: Vector3=app.player.avatar.joint("Head")-Vector3.UP*.19
    var source:=base+right*.179+forward*.267
    if app.camera.mode==2:
        source=c.global_position-Vector3.UP*.146+forward*.122+right*.129
    var aim:=(c.global_position+forward*(5.8+c.global_position.distance_to(base))-source).normalized()
    if not visible or _last.distance_squared_to(source)>4.:
        _direction=aim
    _last=source
    _direction=_direction.lerp(aim,1.-exp(-dt*17.96)).normalized()
    look_at_from_position(source,source+_direction,Vector3.UP)
    output=move_toward(output,1. if lit else 0.,dt*7.7)
    visible=output>.01
    shadow_enabled=app.quality>=1
    light_energy=14.1*output
