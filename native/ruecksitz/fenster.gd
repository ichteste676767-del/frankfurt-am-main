extends RefCounted
const Follow=preload("res://play/camera.gd")
const Car=preload("res://ruecksitz/wagen17.gd")
const Mirror=preload("res://ruecksitz/innenspiegel.gd")
enum {BENCH,GLASS,MIRROR,STREET}
var ride
var car: Car
var cam: Follow
var view:=BENCH
var gaze:=.0
var film:=false
var _shot:=0
var _elapsed:=.0
var _pitch:=.0
var _yaw:=.0
var _old_pitch:=.0
var _before:=0
var _near:=.05
var _mask:=0
var _drift:=.0
var _turn:=.0
var _last:=.0
var _snap:=false
var _check:=PhysicsShapeQueryParameters3D.new()

func begin(service) -> void:
    ride=service
    car=ride.car
    cam=ride.game.camera
    _before=cam.mode
    _mask=cam.cull_mask
    _near=cam.near
    cam._panorama=false
    cam._turn_input=.0
    cam.conversation(Vector3.INF)
    var shape:=SphereShape3D.new()
    shape.radius=.15
    _check.shape=shape
    _check.collision_mask=1
    _check.exclude=[car.collider.get_rid()] if car.collider else []
    door()

func inside() -> bool:
    return ride.phase==ride.RIDE and view in [BENCH,GLASS]

func cinema() -> void:
    film=not film
    _elapsed=.0
    _shot=0
    _to(STREET if film else BENCH)

func door() -> void:
    film=false
    view=STREET
    gaze=.0
    cam.cull_mask=_mask
    cam.set_cull_mask_value(11,true)
    cam.set_cull_mask_value(12,true)
    _snap=true

func seat() -> void:
    _to(BENCH)

func cycle(key: Key) -> void:
    film=false
    if key==KEY_V: _to(BENCH if view==GLASS else GLASS)
    else: _to((view+1)%4)

func _to(which: int) -> void:
    view=which
    gaze=[-.04,-1.32,PI+.035,.58][view]
    _pitch=[.02,.089,.016,-.175][view]
    _yaw=cam.yaw
    _old_pitch=cam.pitch
    _last=car.yaw
    _turn=.0
    _drift=.0
    _snap=true
    cam.set_cull_mask_value(11,not inside())
    cam.set_cull_mask_value(12,not inside())

func _outside(target: Vector3,requested: Vector3) -> Vector3:
    var delta:=requested-target
    _check.transform=Transform3D(Basis.IDENTITY,target)
    _check.motion=delta
    var contacts:=cam.get_world_3d().direct_space_state.cast_motion(_check)
    var allowed:=contacts[0] if contacts.size()>0 else 1.
    return target+delta*clampf(allowed,.32,1.)

# The Stadtfilm stays tied to the same physics pose as every other view.
# An unprompted look releases the shot immediately, without moving the eye.
func _reel(dt: float) -> void:
    _elapsed+=dt
    var duration: float=[9.,7.,6.,8.5,6.6,8.][ _shot ]
    if _elapsed>=duration:
        _shot=(_shot+1)%6
        _elapsed=.0
        _to([STREET,GLASS,MIRROR,STREET,BENCH,STREET][_shot])
    var progress:=smoothstep(.0,duration,_elapsed)*cam.movement_amount
    match _shot:
        0:
            gaze=.56+.69*progress
            _pitch=-.218+.145*progress
        1:
            gaze=-1.24-.40*progress
            _pitch=.084+.07*progress
        2:
            gaze=PI+.17-.27*progress
            _pitch=.012
        3:
            gaze=-2.83+.56*progress
            _pitch=-.071-.096*progress
        4:
            gaze=.047+.14*progress
            _pitch=-.06
        5:
            gaze=-.5+.64*progress
            _pitch=-.21-.13*progress

func frame(dt: float,move: Vector2,t: float) -> void:
    var body: Transform3D=ride.cast.frame
    var look:=Vector3.ZERO
    var eye:=Vector3.ZERO
    var fov:=55.
    cam.near=.038
    if ride.phase!=ride.RIDE:
        var target:=body*Vector3(-.72,.84,-.58)
        var sweep:=smoothstep(.0,1.,t)*cam.movement_amount
        eye=_outside(target,body*Vector3(-4.42,1.42+.39*sweep,-3.15-1.42*sweep))
        look=target-eye
        fov=42.
    else:
        var dx:=wrapf(cam.yaw-_yaw,-PI,PI)-move.x*dt*1.53
        gaze=wrapf(gaze+dx,-PI,PI)
        _pitch=clampf(_pitch+cam.pitch-_old_pitch+move.y*dt*1.2,-.68,.74)
        if absf(dx)>.0009 or absf(move.y)>.01 or absf(cam.pitch-_old_pitch)>.0009:
            film=false
        if film: _reel(dt)
        if inside():
            gaze=clampf(gaze,-2.36,2.4)
            _pitch=clampf(_pitch,-.43,.57)
        elif view==MIRROR:
            gaze=PI+clampf(wrapf(gaze-PI,-PI,PI),-.74,.74)
            _pitch=clampf(_pitch,-.31,.27)
        else:
            _pitch=clampf(_pitch,-1.03,.044)
        var axis:=Basis(Vector3.UP,car.yaw+gaze)*Basis(Vector3.RIGHT,-_pitch)
        look=axis.z
        match view:
            BENCH,GLASS:
                var side:=smoothstep(.25,1.26,-gaze)
                # Lean between the two headrests for the windscreen, then
                # settle back to the actual right-hand seat for the window.
                var lean:=Mirror.BENCH+Vector3(-.36,-.018,-.113)*side
                # The passenger settles slightly later than the car springs.
                # Leave aim and manual panning entirely with the player.
                var weight: Vector2=ride.cast.load_shift
                var breath:=sin(ride.time*1.63)*.0019
                lean+=Vector3(-weight.x*.42,breath,weight.y*.65)*cam.movement_amount
                eye=body*lean
                fov=54.5 if view==BENCH else 60.
            MIRROR:
                # The passenger's eyes must clear the front headrest on
                # the left of frame, with Nuri's glasses on the right.
                eye=body*Vector3(.23,1.154,.654)
                fov=60.
            STREET:
                _turn=lerpf(_turn,wrapf(car.yaw-_last,-PI,PI)/maxf(dt,.001),1.-exp(-dt*5.5))
                _last=car.yaw
                _drift=lerpf(_drift,clampf(_turn*.24,-.24,.24),1.-exp(-dt*4.4))
                look=Basis(Vector3.UP,-_drift*cam.movement_amount)*look
                var target:=car.position+Vector3.UP*.85
                var reach:=6.37
                if film:
                    reach=6.9+1.41*sin(_elapsed*.39)*cam.movement_amount
                    if _shot==3: reach=5.86
                eye=_outside(target,target-look*reach)
                fov=43.5 if film else 48.
    cam.global_transform=Transform3D(Basis.looking_at(look.normalized(),Vector3.UP),eye)
    cam.fov=fov
    cam.yaw=atan2(look.x,look.z)
    cam.pitch=asin(clampf(look.normalized().y,-1.,1.))
    _yaw=cam.yaw
    _old_pitch=cam.pitch
    if _snap:
        _snap=false
        cam.reset_physics_interpolation()
    ride.cast.room.mirror.sync(self)

func release() -> void:
    cam.cull_mask=_mask
    cam.near=_near
    cam.mode=_before
    cam._turn_input=.0
