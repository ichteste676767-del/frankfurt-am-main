extends RefCounted
## Low oblique across the side of the grand, then over the hands and back
## into the room. Keep the player's chosen walking camera intact on exit.
const SHOTS := [
    [Vector3(2.157,1.529,-1.12),Vector3(-.002,1.031,.235),47.3],
    [Vector3(-.023,1.508,-.263),Vector3(-.023,.801,-.047),54.],
    [Vector3(-1.345,1.344,.311),Vector3(.037,.961,-.327),44.],
    [Vector3(-1.487,1.493,-1.711),Vector3(.019,1.061,.214),47.3],
]
var current:=0
var _source:=Transform3D.IDENTITY
var _mask:=0
var _angles:=Vector2.ZERO
var _fov:=.0
var _follow:=.0

func start(cam) -> void:
    _source=cam.global_transform
    _mask=cam.cull_mask
    _angles=Vector2(cam.yaw,cam.pitch)
    _fov=cam.fov
    current=0
    _follow=.0

func cycle(cam) -> void:
    # Cut between the piano and the overhead view. A straight camera
    # interpolation would pass through the brass frame or the player's face.
    current=(current+1)%SHOTS.size()
    cam.reset_physics_interpolation()

func restore(cam,walk: bool) -> void:
    cam.cull_mask=_mask
    if walk:
        cam.yaw=_angles.x
        cam.pitch=_angles.y
        cam.fov=_fov
        cam.global_transform=_source
        cam.reset_physics_interpolation()

func tick(cam,actor,anchor: Vector3,dt: float) -> void:
    if actor.leaving: current=0
    var shot: Array=SHOTS[current]
    var travel: float=actor.travel+actor.LOWER
    var u:=smoothstep(.0,travel*.94,actor.elapsed)
    var eye: Vector3=shot[0]
    var aim: Vector3=shot[1]
    if current==1:
        var centre: float=(actor.left.wrist.x+actor.right.wrist.x)*.5
        _follow=lerpf(_follow,clampf(centre,-.302,.302),1.-exp(-dt*3.4))
        aim.x+=_follow*.61
        eye.x+=_follow*.61
    var to:=Transform3D(Basis.looking_at(aim-eye),anchor+eye)
    var target:=_source.interpolate_with(to,u)
    # A distant walking camera can be in the bedroom, looking out through
    # the pocket doorway. Keep its easing arc inside that opening.
    var offset:=target.origin-anchor
    if _source.origin.z<anchor.z-2.46 and absf(_source.origin.x-anchor.x)<1.9:
        var gate:=smoothstep(-3.55,-2.61,offset.z)*(1.-smoothstep(-2.127,-1.34,offset.z))
        gate*=smoothstep(.0,.16,u)
        target.origin.x=lerpf(target.origin.x,anchor.x+.65,gate)
    var lens:=lerpf(_fov,shot[2],u)
    cam.global_transform=target
    cam.fov=lens
    var dir: Vector3=-target.basis.z
    cam.yaw=atan2(dir.x,dir.z)
    cam.pitch=asin(clampf(dir.y,-1.,1.))
    var head: Vector3=cam.target.avatar.joint("Head")
    cam.set_cull_mask_value(11,target.origin.distance_to(head)>.464)
    cam.set_cull_mask_value(12,true)
