extends "res://verkehr/wagen.gd"
## Runs in the traffic integrator, including its 30 Hz substeps. The driver
## can only lower the speed/clearance planned for this specific car. Red
## lights, walkers, queues, wheel spin and the loaded springs stay live.
var travel:=.0
var goal:=INF
var hold:=false
# Lateral path of one kerb stop. Follow the traffic route's longitudinal
# coordinate so lights, priority, headlights and tyre speed stay live.
var pull:=.0
var bay:=.0
var approach:=.0
const RETURN_SPAN:=21.
var stopped: bool:
    get: return speed<.045 and goal-travel<.07

func dispatch(line: Route,from: float) -> void:
    route=line
    pull=.0
    speed=.0
    acceleration=.0
    motion_time=.0
    clearance=.0
    desired=.0
    stalled=.0
    queue=false
    lean=.0
    dip=.0
    _spring_rate=Vector2.ZERO
    travel=.0
    goal=INF
    hold=true
    on_road(from,.0)
    braking=true
    hazard_start=-INF

func pull_over(distance: float,shift: float,ramp: float) -> void:
    bay=fposmod(s+distance,route.length)
    pull=shift
    approach=ramp

func cancel_bay() -> void:
    if pull>.0 and wrapf(s-bay,-route.length*.5,route.length*.5)<=-approach:
        pull=.0

func on_road(along: float,dt: float) -> void:
    super.on_road(along,dt)
    if pull<=.0:
        return
    var d:=wrapf(s-bay,-route.length*.5,route.length*.5)
    if d< -approach:
        return
    if d>RETURN_SPAN:
        pull=.0
        return
    # Zero velocity and curvature at both ends, including the standstill.
    var rate:=1./approach if d<.0 else -1./RETURN_SPAN
    var t:=clampf(1.+d*rate,.0,1.)
    var amount:=pull*t*t*t*(10.+t*(-15.+6.*t))
    var slope:=pull*30.*t*t*(1.-t)*(1.-t)*rate
    var curve:=pull*60.*t*(1.-t)*(1.-2.*t)*rate*rate
    position-=left*amount
    forward=(forward-left*slope).normalized()
    left=Vector3(forward.z,.0,-forward.x)
    yaw=atan2(forward.x,forward.z)
    pose=Transform3D(Basis(left,Vector3.UP,forward),position)
    steer=clampf(steer-atan(wheelbase*curve),-.57,.57)
    turn=-1. if d<.1 else 1.

func apply_motion(dt: float) -> void:
    var left_to_go:=maxf(.0,goal-travel)
    if hold or left_to_go<.025:
        desired=.0
        clearance=.0
        acceleration=.0
    elif goal<INF:
        desired=minf(desired,sqrt(4.96*left_to_go+.64)-.8)
        clearance=minf(clearance,left_to_go)
    super.apply_motion(dt)
    travel+=speed*dt
    if left_to_go<15. or hold:
        turn=-1.
