extends RefCounted
## Lens positions measured inside the apartment. A deliberate cut avoids
## tracing a camera through a wall (or the character) on a change of side.
const Flat=preload("res://wohnung/wohnung.gd")
const SOFA:=[
    [Vector3(2.375,1.52,9.125),Vector3(-.282,1.003,10.708),44.],
    [Vector3(-1.178,1.086,11.666),Vector3(.228,.941,9.925),37.],
    [Vector3(-.616,1.469,8.782),Vector3(.848,.998,13.411),45.2],
]
const BED:=[
    [Vector3(-9.361,1.558,.877),Vector3(-11.556,.968,-.54),40.],
    [Vector3(-10.073,1.469,-.598),Vector3(-11.53,.968,-1.074),32.],
    [Vector3(-11.396,3.349,1.907),Vector3(-11.577,.762,-.541),39.7],
]
const BATH:=[
    [Vector3(-6.831,1.317,-.281),Vector3(-5.644,.931,-2.433),43.],
    [Vector3(-6.96,1.402,-1.821),Vector3(-5.644,1.107,-2.564),42.],
    [Vector3(-5.447,2.822,-1.113),Vector3(-5.711,.811,-2.33),46.],
]
var current:=0
var window:=false
var _angle:=.0
var _towards:=.0
var _pitch:=-.109
var _height:=-.109
var _source:=Transform3D.IDENTITY
var _mask:=0
var _angles:=Vector2.ZERO
var _fov:=.0
var _previous:=-1
var _far:=.0
var _age:=.0

func start(cam) -> void:
    _source=cam.global_transform
    _mask=cam.cull_mask
    _angles=Vector2(cam.yaw,cam.pitch)
    _fov=cam.fov
    _far=cam.far
    current=0
    _previous=-1
    window=false
    _age=.0

func restore(cam,walk:bool) -> void:
    if walk:
        cam.cull_mask=_mask
        cam.yaw=_angles.x
        cam.pitch=_angles.y
        cam.fov=_fov
        cam.far=_far
        cam.global_transform=_source
        cam.reset_physics_interpolation()

func cycle() -> void:
    if window:
        window=false
    else:
        current=(current+1)%3

func toggle_view(bed:bool) -> void:
    window=not window
    _towards=-1.38 if bed else -.548
    _angle=_towards
    _pitch=.034 if bed else -.109
    _height=_pitch

func look(k:Key,bed:bool) -> void:
    var direction:=.0
    match k:
        KEY_LEFT,KEY_A: direction=1.
        KEY_RIGHT,KEY_D: direction=-1.
        KEY_UP,KEY_W: _height=minf(_height+.091,.166)
        KEY_DOWN,KEY_S: _height=maxf(_height-.091,-.298)
        KEY_ENTER,KEY_KP_ENTER: window=false
    var delta:=.257 if bed else .411
    _towards=clampf(_towards+direction*delta,-1.92 if bed else -1.29,-.737 if bed else 1.33)

func tick(cam,actor,dt:float,sky:float,hour:float) -> void:
    _age+=dt
    var which:=current if actor.settled else 0
    var shot:Array
    match actor.spot:
        "bed": shot=BED[which]
        "bath": shot=BATH[which]
        _: shot=SOFA[which]
    var eye:Vector3=shot[0]
    var at:Vector3=shot[1]
    var lens:float=shot[2]
    var h=cam.target.avatar
    var hips:Vector3=h.joint("Hips")-Flat.ORIGIN
    var head:Vector3=h.joint("Head")-Flat.ORIGIN
    var walk:float=smoothstep(.0,actor.walk+.866,actor.time)
    if sky>=.0:
        # Past the curved facade, sweeping from the Main to the old town.
        # Let the river catch the dawn on the way out of the night.
        which=3
        var east:=hour>=3. and hour<15.25
        var s:=smoothstep(.0,1.,sky)
        var yaw:=lerpf(1.233,1.481,s) if east else lerpf(-1.102,-1.547,s)
        eye=Vector3((16.03+1.754*s)*(1. if east else -1.),1.421+.843*s,4.223-3.83*s)
        at=eye+Vector3(sin(yaw),lerpf(-.286,-.147,s),cos(yaw))
        lens=lerpf(51.5,42.4,s)
    elif window and actor.settled:
        which=4
        _angle=lerp_angle(_angle,_towards,1.-exp(-dt*5.2))
        _pitch=lerpf(_pitch,_height,1.-exp(-dt*5.2))
        eye=h.eyes_world()-Flat.ORIGIN
        var forward:=Vector3(sin(_angle),.0,cos(_angle))
        eye+=forward*.051
        at=eye+forward+Vector3.UP*tan(_pitch)
        lens=54.
    elif actor.spot=="bath":
        var at_tap:=smoothstep(.447,1.,walk)
        at=at.lerp(hips.lerp(head,.303),1.-at_tap)
        eye+=Vector3(-.367,.298,1.18)*(1.-at_tap)
        if which==1:
            at.y=lerpf(at.y-.201*actor.pose.water.cup,head.y-.093,actor.pose.water.splash)
    elif actor.spot=="sofa":
        if which==0:
            var stand:Vector3=hips.lerp(head,.37)
            at=stand.lerp(at,walk)
            eye+=Vector3(.0,.285,.755)*(1.-walk)
        elif which==1:
            at=at.lerp(head,.271)
    elif actor.spot=="bed" and which==0:
        var balance:Vector3=hips.lerp(head,.279)
        var low:=smoothstep(.184,.932,actor.pose.lie)
        at=balance.lerp(at,low)
        eye+=Vector3(-.278,.206,1.478)*(1.-low)
        lens=lerpf(52.,lens,low)
    if actor.settled and which==0:
        eye.y+=.014*sin(_age*.522)
    var target:=Transform3D(Basis.looking_at(at-eye),Flat.ORIGIN+eye)
    var jump:bool=_previous!=which
    _previous=which
    cam.global_transform=target
    cam.fov=lens
    cam.far=maxf(7800.,_far)
    var direction:Vector3=-target.basis.z
    cam.yaw=atan2(direction.x,direction.z)
    cam.pitch=asin(clampf(direction.y,-1.,1.))
    cam.set_cull_mask_value(11,which!=4)
    cam.set_cull_mask_value(12,which!=4)
    if jump: cam.reset_physics_interpolation()
