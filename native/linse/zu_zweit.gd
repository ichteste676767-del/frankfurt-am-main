extends RefCounted

## A companion at the bridge can join a portrait. Use the guest already in
## the world, keep their collision body, and leave the dialogue state intact.
const Guest=preload("res://verabredung/gast.gd")
const GAP:=.584
var guest: Guest
var enabled:=true
var weight:=.0
var _sign:=.0
var _axis:=Vector3.ZERO
var _next:=.0
var _spot:=Vector3.INF
var _near:=false

func release() -> void:
    if is_instance_valid(guest): guest.finish_picture()
    guest=null
    weight=.0
    _sign=.0
    _axis=Vector3.ZERO
    _spot=Vector3.INF
    _next=.0
    _near=false

func available() -> bool:
    return is_instance_valid(guest) and not guest.is_queued_for_deletion()

func ready() -> bool:
    return available() and _near and weight>.88

func _place(game,at: Vector3,right: Vector3,behind: Vector3) -> Vector3:
    var direction:=right*_sign
    var goal:=at+direction*GAP+behind*.085
    var start:=guest.global_position
    var space:=guest.get_world_3d().direct_space_state
    var floor_test:=PhysicsRayQueryParameters3D.create(goal+Vector3.UP*.19,goal-Vector3.UP*.2,1)
    var floor_hit:=space.intersect_ray(floor_test)
    if floor_hit.is_empty() or floor_hit.normal.y<.85: return Vector3.INF
    goal.y=floor_hit.position.y
    # Stay on this side of the player and of the bridge rail. A rapid turn
    # should never send a companion through the person holding the phone.
    var closest:=Geometry3D.get_closest_point_to_segment(at,start,goal)
    if at.distance_squared_to(closest)<.449*.449: return Vector3.INF
    var test:=PhysicsShapeQueryParameters3D.new()
    var capsule:=CapsuleShape3D.new()
    capsule.radius=.231
    capsule.height=1.42
    test.shape=capsule
    test.transform=Transform3D(Basis.IDENTITY,start+Vector3.UP*.92)
    test.motion=goal-start
    test.collision_mask=1|4
    test.exclude=[guest._block.get_rid(),game.player.get_rid()]
    var free:=space.cast_motion(test)
    if not free.is_empty() and free[0]<.999: return Vector3.INF
    return goal

func tick(game,dt: float,axis: Basis,pose: int) -> void:
    var post=game.post
    if not is_instance_valid(post.actor) or post.stage or post.phase not in [post.MAIL,post.WAIT] or post.actor.global_position.distance_squared_to(game.player.global_position)>7.84:
        if guest!=null or weight>.0: release()
        return
    if guest!=post.actor:
        release()
        guest=post.actor
    var at: Vector3=game.player.global_position
    if _sign==.0:
        _sign=1. if axis.x.dot(guest.global_position-at)>=.0 else -1.
    _next-=dt
    if enabled and _next<=.0 and (_axis==Vector3.ZERO or _axis.dot(axis.x)<.998):
        _spot=_place(game,at,axis.x,-axis.z)
        _next=.0625
        _axis=axis.x
        if not _spot.is_finite(): _axis=Vector3.ZERO
    if enabled and _spot.is_finite():
        guest.picture(_spot,pose)
        var gap:=guest.global_position.distance_to(_spot)
        _near=gap<.16
        weight=lerpf(weight,1.-smoothstep(.055,.65,gap),1.-exp(-dt*11.))
    else:
        _near=false
        weight=lerpf(weight,.0,1.-exp(-dt*12.))
        if not enabled: guest.finish_picture()
    if weight<.0002: weight=.0

func eyes() -> Vector3:
    return guest.avatar.eyes_world() if available() else Vector3.INF

func name_for_print(cam: Camera3D,bounds: Rect2) -> String:
    if not ready() or cam.is_position_behind(eyes()): return ""
    if not bounds.grow(-.085*bounds.size.x).has_point(cam.unproject_position(eyes())): return ""
    return guest.given_name

