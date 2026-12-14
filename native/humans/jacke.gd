extends RefCounted

## One damped panel attached to the animated waist. Momentum is stored in
## world space, including through a reversal. Neither camera movement nor
## the lens distance is an input. No second mesh or skeleton is needed.
var _previous:=Vector3.INF
var _speed:=Vector3.ZERO
var _drift:=Vector3.ZERO
var _velocity:=Vector3.ZERO
var _twist:=.0
var _spin:=.0
var _across:=Vector3.ZERO
var _awake:=false
var motion:=Vector4.ZERO

func rest(item: MeshInstance3D) -> void:
    if _awake:
        _awake=false
        _previous=Vector3.INF
        motion=Vector4.ZERO
        item.set_instance_shader_parameter("hem_anchor",Vector4.ZERO)

func advance(actor,dt: float) -> void:
    var pose:Array[Transform3D]=actor.matrices
    var slots:Dictionary=actor.slots
    var item:MeshInstance3D=actor.parts.body
    var world:Transform3D=actor.global_transform
    var hip:=pose[0].origin
    var torso:=hip.lerp(pose[slots.Spine].origin,.37)
    var waist:=world*torso
    var line:=pose[slots.LeftUpLeg].origin-pose[slots.RightUpLeg].origin
    var collar:=pose[slots.LeftArm].origin-pose[slots.RightArm].origin
    var across:Vector3=world.basis*line.lerp(collar,.29).normalized()
    var travel:=waist-_previous
    var fresh:=not _awake or dt<.001 or dt>.062 or travel.length_squared()>.35*.35
    var damp:float=actor.wetness
    var fit:=.69 if actor.person_id=="jessi" else 1.
    if fresh:
        _speed=Vector3.ZERO
        _velocity=Vector3.ZERO
        _drift=Vector3.ZERO
        _spin=.0
        _twist=.0
    else:
        var velocity:=travel/dt
        var momentum:=(velocity-_speed).limit_length(2.4)
        _speed+=momentum*(1.-exp(-dt*16.))
        var rate:=_across.cross(across).y/dt
        var bias:=clampf(line.normalized().cross(collar.normalized()).y,-.56,.56)
        # A wet jacket settles faster. The two cuts differ in slack.
        var slack:=fit*(1.-.33*damp)
        var tow:=(_speed*-.00144-momentum*.013).limit_length(.018)*slack
        var angle:=clampf(-rate*.009+.057*bias,-.068,.068)*slack
        var damping:=22.+6.*damp
        var count:=maxi(1,ceili(120.*dt-.0001))
        var h:=dt/count
        for i in count:
            _velocity+=((tow-_drift)*339.-_velocity*damping)*h
            _drift+=_velocity*h
            _spin+=((angle-_twist)*265.-_spin*damping)*h
            _twist+=_spin*h
    _previous=waist
    _across=across
    _awake=true
    var lag:=world.basis.inverse()*_drift
    motion=Vector4(lag.x,lag.y,lag.z,_twist)
    item.set_instance_shader_parameter("hem_anchor",Vector4(torso.x,hip.y,torso.z,fit))
    item.set_instance_shader_parameter("hem_motion",motion)
