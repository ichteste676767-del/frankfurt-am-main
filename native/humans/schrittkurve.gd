extends RefCounted

## Inertia of the player's body relative to the moving capsule.
## Both springs act on the pose only. No input or camera smoothing.
const Hold=preload("res://humans/hold.gd")
const Stand=preload("res://humans/standfuss.gd")
var transfer:=.012
var load:=.0
var _hips:=Spring.new()
var _neck:=Spring.new()
var _height:=Vector2.ZERO
var _pace:=.0
var _brake:=.0

# Closed-form critically damped spring. Follow a part of the current
# momentum to avoid delaying the bottom of the compression stroke.
class Spring:
    var center:=Vector3.INF
    var velocity:=Vector3.ZERO
    var previous:=Vector3.ZERO

    func reset(at:=Vector3.INF) -> void:
        center=at
        previous=at
        velocity=Vector3.ZERO

    func shift(at: Vector3,bias: Vector3,dt: float,omega: float,lead: float) -> Vector3:
        if not center.is_finite() or dt<.001 or dt>.072:
            reset(at)
            return Vector3.ZERO
        var aim:=at+((at-previous)*(.009/dt)).limit_length(lead)+bias
        previous=at
        var error:=center-aim
        var slope:=(velocity+error*omega)*dt
        var decay:=exp(-omega*dt)
        center=aim+(error+slope)*decay
        velocity=(velocity-slope*omega)*decay
        return center-at

func clear() -> void:
    _hips.reset()
    _neck.reset()
    load=.0
    _pace=.0
    _brake=.0

# Lean changes sometimes finish in a single frame when two running
# takes overlap. Turn the whole spine without shortening its axis.
func balance(axis: Vector3,dt: float) -> Basis:
    var line:=Vector3(axis.x,.0,axis.z)
    var next:=line+_neck.shift(line,Vector3.ZERO,dt,40.,.021).limit_length(.048)
    next.y=sqrt(maxf(.0,axis.length_squared()-next.length_squared()))
    return Basis(Quaternion(axis.normalized(),next.normalized()))

func release_neck() -> void:
    _neck.reset()

func follow(h: Hold,pose: Array[Transform3D],change: Vector3,dt: float) -> void:
    var hip:=pose[0].origin
    if not _hips.center.is_finite() or h.weight<=.0 or dt<.001 or dt>.072 or not h._ground:
        _hips.reset(hip)
        load=.0
        _pace=.0
        _brake=.0
        return
    var speed:=Vector2(change.x,change.z).length()/dt
    var weight:=smoothstep(.0,.32,h.weight)
    var sole:=Vector2(h.sole_y(pose,0),h.sole_y(pose,1))
    # A slow turn can borrow frames from an airborne running stride.
    # Let the nearer foot take the load before raising the other one.
    var ground:=(1.-smoothstep(1.87,2.71,speed))*weight
    var lowest:=minf(sole.x,sole.y)
    var drop:=clampf(lowest-.003,.0,.074)*ground
    for i in 2:
        _height[i]=-drop*(1.-smoothstep(.0,.023,sole[i]-lowest))

    # Flex before the last heel comes down on a hard stop, then let
    # the hips recover as the weight transfers onto the trailing leg.
    var braking:=smoothstep(5.,15.,(_pace-speed)/dt)*smoothstep(1.63,3.84,_pace)
    _pace=speed
    _brake=maxf(braking,_brake-dt*3.8)
    var flex:=smoothstep(.71,3.91,speed)*.013+.025*_brake
    # Shift towards the supporting hip. On a run the feet land closer
    # to the centre line and less lateral transfer is needed.
    var settle:=smoothstep(.18,1.3,speed)*(1.-.77*smoothstep(1.68,3.19,speed))
    load=lerpf(load,(h.contacts.x-h.contacts.y)*settle*weight,1.-exp(-dt*21.))
    var bias:=Vector3(load*transfer,-flex,.0)
    var shift:=_hips.shift(hip,bias,dt,34.,.014).limit_length(.045)*weight
    # Check both legs before moving the spine. At full extension a free
    # foot may follow the hip, but a planted sole must not slide inwards.
    var ceiling:=INF
    for i in 2:
        var j:=h._ids[14+i*4]
        var thigh:=pose[j].origin
        var knee:=pose[j+1].origin
        var ankle:=pose[j+2].origin
        var span:=ankle-thigh-shift
        var reach:=thigh.distance_to(knee)+knee.distance_to(ankle)-.0018
        var limit:=ankle.y-thigh.y+sqrt(maxf(.0,reach*reach-span.x*span.x-span.z*span.z))
        var support:=maxf(smoothstep(.26,.76,h.contacts[i]),ground*(1.-smoothstep(.0,.013,sole[i]-lowest)))
        var follow:=1.-(1.-smoothstep(.019,.065,sole[i]))*support
        _height[i]+=follow*maxf(.0,shift.y-limit-_height[i])
        ceiling=minf(ceiling,limit+_height[i])
    if shift.y>ceiling:
        shift.y=maxf(-.065,ceiling)
        _hips.velocity.y=minf(.0,_hips.velocity.y)
    _hips.center=hip+shift
    for k in pose.size():
        pose[k].origin+=shift
    for i in 2:
        Stand._place(pose,h._ids[14+i*4],Vector3.UP*_height[i]-shift,.0017)
