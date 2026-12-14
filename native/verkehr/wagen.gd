extends RefCounted
## Stable vehicle handle. World-space poses are at ground level, +Z forward.
## Only controlled cars accept drive(). Parked cars stay at their last pose.
const Route=preload("res://verkehr/route.gd")
const Blech=preload("res://verkehr/blech.gd")
var blech: Blech
var shown_damage:=-1
var jolt:=Vector2.ZERO
var hazard_start:=-INF
var id: int
var type: String
var meta: Dictionary
var paint: Color
var plate: int
var registration: String
var original_parking: Transform3D
var route: Route
var s:=.0
var speed:=.0
var limit:=.0
var temperament:=1.
var acceleration:=.0
var desired:=.0
var clearance:=INF
var yaw:=.0
var steer:=.0
var spin:=.0
# Rotation in excess of the centre-line spin. The rear-right wheel always
# has the opposite correction to rear-left. Angles survive parking and LODs.
var differential:=Vector3.ZERO
var _axle_fraction: float
var _spring_rate:=Vector2.ZERO
var lean:=.0
var dip:=.0
var braking:=false
var turn:=.0
var doors:=Vector2.ZERO
var position:=Vector3.ZERO
var forward:=Vector3.BACK
var left:=Vector3.RIGHT
var pose:=Transform3D.IDENTITY
var controlled:=false
var relocated:=false
var wheelbase: float
var radius: float
var half_width: float
var half_length: float
var height: float
var side: Vector3
var seat: Vector3
var driver: int
var driver_position: Vector3
var level: int=-1
# Exact values submitted to the current mesh by Fleet.show().
var shown_lights:=Vector4.INF
var shown_reverse:=false
var shown_motion:=Vector4.INF
var shown_rolling:=Vector4.INF
var shown_driver:=Vector2.INF
var shown_suspension:=Vector2.INF
var shown_fade:=INF
var body: MeshInstance3D
var foot: MeshInstance3D
var person: MeshInstance3D
var collider: AnimatableBody3D
var distance:=INF
var motion_time:=.0
var stalled:=.0
var queue:=false

func _init(number: int,key: String,info: Dictionary) -> void:
    id=number
    type=key
    meta=info
    wheelbase=float(meta.wheels[2][2])-float(meta.wheels[0][2])
    _axle_fraction=float(meta.wheels[1][0])/wheelbase
    radius=meta.r
    half_width=.46*meta.width
    half_length=.5*meta.length+.064
    height=meta.height
    side=Vector3(meta.doors.l[0],.0,meta.doors.l[2])
    seat=Vector3(meta.seat[0],meta.seat[1],meta.seat[2])

func driver_seat() -> Transform3D:
    return pose*Transform3D(Basis.IDENTITY,seat)

func door_hinge(right:=false) -> Vector3:
    return pose*(side*Vector3(-1.,1.,1.) if right else side)

func entry_point(right:=false) -> Vector3:
    return pose*Vector3((-1. if right else 1.)*(half_width+.57),.0,seat.z+.10)

func set_door(right: bool,angle: float) -> void:
    doors[int(right)]=clampf(angle,0.,1.16)

func wheel_angle(right: bool) -> float:
    # Front wheels have different radii in a turn (Ackermann geometry).
    var slope:=tan(steer)
    return atan(slope/(1.+(1. if right else -1.)*_axle_fraction*slope))

func _roll(distance: float) -> void:
    var angle:=distance/radius
    spin=fposmod(spin+angle,TAU)
    if angle==.0 or absf(steer)<.0001 or (not controlled and (level<0 or level>1)):
        return
    # Track widths change both rear paths. Each steered wheel also covers
    # the lateral component of its arc. Signed travel makes reversing exact.
    var lateral:=tan(steer)
    var width:=lateral*_axle_fraction
    var inside:=1.-width
    var outside:=1.+width
    differential.x=fmod(differential.x+angle*(sqrt(inside*inside+lateral*lateral)-1.),TAU)
    differential.y=fmod(differential.y+angle*(sqrt(outside*outside+lateral*lateral)-1.),TAU)
    differential.z=fmod(differential.z-angle*width,TAU)

func drive(transform: Transform3D,metres_per_second: float,steering_radians: float,dt: float,brake:=false,indicator:=.0) -> void:
    if not controlled or dt<.0 or not transform.is_finite() or transform.basis.determinant()<=.00001:
        return
    if not is_finite(metres_per_second) or not is_finite(steering_radians) or not is_finite(dt):
        return
    pose=transform.orthonormalized()
    position=pose.origin
    forward=pose.basis.z
    left=pose.basis.x
    yaw=atan2(forward.x,forward.z)
    speed=metres_per_second
    steer=clampf(steering_radians,-.62,.62)
    _roll(speed*dt)
    braking=brake
    turn=signf(indicator)

func place(at: Vector3,heading: float) -> void:
    position=at
    yaw=heading
    pose=Transform3D(Basis(Vector3.UP,yaw),at)
    forward=pose.basis.z
    left=pose.basis.x

func on_road(along: float,dt: float) -> void:
    s=fposmod(along,route.length)
    # Position, speed limit and indicators share the same segment.
    # The distance above is already wrapped, including on the last span.
    var u:=s/route.spacing
    var n:=route.points.size()
    var i:=int(u)%n
    position=route.points[i].lerp(route.points[(i+1)%n],u-floorf(u))
    var direction:=route.direction_at(s)
    forward=Vector3(direction.x,.0,direction.z).normalized()
    left=Vector3(forward.z,0.,-forward.x)
    yaw=atan2(forward.x,forward.z)
    pose=Transform3D(Basis(left,Vector3.UP,forward),position)
    limit=route.speeds[i]*temperament
    turn=route.directions[i]
    var curve:=direction.y
    var weight:=1.-exp(-dt*12.) if dt>0. else 1.
    steer=lerpf(steer,clampf(atan(wheelbase*curve),-.57,.57),weight)
    var pitch:=clampf(-acceleration*.0036,-.012,.025)
    # +X is the left side. A left turn unloads the inside springs and
    # raises that sill, the same sign as the player-controlled chassis.
    var bank:=clampf(curve*speed*speed*.0048,-.037,.037)
    if level==0 and dt>.0 and dt<=.05:
        # Traffic updates in steps of at most 1/30 s. Slightly underdamped
        # recovery keeps the last pitch of a stop after speed reaches zero.
        _spring_rate+=(Vector2(pitch-dip,bank-lean)*132.-_spring_rate*13.8)*dt
        dip+=_spring_rate.x*dt
        lean+=_spring_rate.y*dt
    else:
        _spring_rate=Vector2.ZERO
        dip=lerpf(dip,pitch,weight*.58)
        lean=lerpf(lean,bank,weight*.57)

func apply_motion(dt: float) -> void:
    var target:=clampf((desired-speed)*2.65,-7.,2.34)
    acceleration=move_toward(acceleration,target,dt*(18. if target<0. else 5.2))
    var v:=clampf(speed+acceleration*dt,0.,maxf(.0,limit+.83))
    if clearance<INF:
        v=minf(v,maxf(.0,clearance/dt))
        clearance-=v*dt
    braking=acceleration<-.64 or v<.4 or v<speed-.05
    stalled=stalled+dt if v<.18 else .0
    speed=v
    _roll(speed*dt)
    on_road(s+speed*dt,dt)
