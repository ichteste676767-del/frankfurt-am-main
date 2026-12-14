extends RefCounted
## State of one ride survives the camera leaving its neighbourhood. All
## longitudinal distances are in metres, all angles in radians.
const Path=preload("res://rad/stadt/weg.gd")
const Bike=preload("res://rad/masse.gd")
var uid:int
var route:Path
var s:float
var pace:float
var at:Vector2
var dir:Vector2
var speed:float
var lane:=.0
var slope:=.0
var want:=.0
var limit:=INF
var yaw:float
var lean:=.0
var steer:=.0
var phase:float
var wheel:=.0
var effort:=.5
var brake:=.0
var slow:=.0
var look:=.0
var glance:=.0
var look_time:=.0
var interval:=.0
var wait:=.0
var held:=.0
var chime:=.0
var heard:=.0
var clock:=.0
var cadence:float
var stop_next:bool
var lap:=0
var distance:=INF
var pose_time:=.0
var passing:=.0
var rest_time:=.0
var on_stage:=false
var last_motion:=.0
var wet:=.0

func _init(key:int,way:Path,start:float,cruise:float) -> void:
    uid=key
    route=way
    s=fposmod(start,route.length)
    at=route.position(s)
    dir=route.side_at(s).orthogonal()
    yaw=atan2(dir.x,dir.y)
    speed=minf(cruise,route.pace[int(s/route.spacing)])
    pace=cruise
    phase=fposmod(2.77*uid,TAU)
    clock=fposmod(11.62*uid,37.)
    cadence=1.18+.31*fposmod(.695*uid,1.)
    stop_next=(uid%3)!=0
    rest_time=4.83+fposmod(uid*3.791,9.)

func attention(where:Vector2,duration:float) -> void:
    var rel:=where-at
    glance=clampf(-dir.angle_to(rel),-1.11,1.11)
    look_time=duration

# Hold a narrow line through gates, leave room to pass on a straight.
# Begin tucking in several metres early so we never snap a wheel to a kerb.
func corridor() -> Vector2:
    var bounds:=Vector2(-Path.WIDTH,Path.WIDTH)
    var i:=int(s/route.spacing)
    var n:=route.points.size()-1
    for j in range(-2,17):
        var k:=(i+n+j)%n
        var span:=route.limits[k]
        bounds.x=maxf(bounds.x,span.x)
        bounds.y=minf(bounds.y,span.y)
        if bounds.is_zero_approx():
            break
    return bounds

func preference() -> float:
    return .27+.16*sin(.77*clock+uid)+.054*sin(clock*1.52+phase*.06)+(.94 if heard>.0 else .0)

func ride(dt:float) -> void:
    clock+=dt
    chime=maxf(.0,chime-dt)
    heard=maxf(.0,heard-dt)
    look_time=maxf(.0,look_time-dt)
    passing=maxf(.0,passing-dt)
    wait=maxf(.0,wait-dt)
    var u:=s/route.spacing
    var i:=mini(int(u),route.points.size()-2)
    var allowed:=lerpf(route.pace[i],route.pace[i+1],u-i)
    var target:=pace*(1.+.042*sin(clock*.71)+.04*sin(clock*.243))*(1.-.14*wet)
    if heard>.0:
        target*=.86
    var gap:=fposmod(route.goal-s,route.length)
    if stop_next and gap<15.:
        allowed=minf(allowed,sqrt(3.2*maxf(.0,gap-.075)))
        if gap<.19 and speed<.53:
            wait=rest_time
            stop_next=false
    if wait>.0:
        allowed=.0
        if look_time<=.0:
            glance=.73*sin(.68*clock)+.11
            look_time=.73
    if gap>route.length-1.5 and lap==0:
        lap=1
    if lap==1 and gap<route.length-18.:
        lap=0
        stop_next=fposmod(clock*.429+uid*.17,1.)<.56
    var coast:=sin(clock*.39+.73*sin(clock*.21))>.84
    target=minf(minf(allowed,limit),target*(.925 if coast else 1.))
    var old:=speed
    var braking:=clampf(2.17+(speed-target)*.98,2.4,6.45)
    speed=move_toward(speed,maxf(.0,target),dt*(braking if target<speed else 1.31+.25*cos(uid)))
    var accel:=(speed-old)/maxf(.00001,dt)
    var travel:=(speed+old)*.5*dt
    held=held+dt if speed<.13 and wait<=.0 else .0
    # In road coordinates the outside tyre travels farther on a bend.
    # Integrate slope per metre, not per second, including when stopped.
    var side:=route.side_at(s)
    var curve:=side.angle_to(route.side_at(s+.85))/.85
    var ahead:=travel/sqrt(pow(maxf(.68,1.-curve*lane),2)+slope*slope)
    var desired:=clampf((want-lane)*.54,-.48,.48)
    var last:=slope
    var turn:=clampf((desired-slope)*1.6,-.19,.19)
    slope+=turn*ahead
    lane+=(last+slope)*.5*ahead
    s=fposmod(s+ahead,route.length)
    at=route.position(s,lane)
    side=route.side_at(s)
    var cap:=maxf(.67,1.-curve*lane)
    dir=(side.orthogonal()*cap+side*slope).normalized()
    var next_yaw:=atan2(dir.x,dir.y)
    var curvature:=clampf(angle_difference(yaw,next_yaw)/maxf(.003,travel),-.58,.58)
    yaw=next_yaw
    var k:=1.-exp(-dt*8.)
    slow=move_toward(slow,1.-smoothstep(.1,.98,speed),dt*2.8)
    var angle:=atan(curvature*(Bike.FRONT.z-Bike.REAR.z))
    var bank:=clampf(atan(curvature*speed*speed/9.81),-.29,.29)
    steer=lerpf(steer,lerpf(angle,.09*sin(clock*.97),slow),k)
    lean=lerpf(lean,lerpf(bank,.052,slow)+.011*sin(phase)*effort,k)
    var gaze:=glance if look_time>.0 else clampf(-side.angle_to(route.side_at(s+3.46))*.67,-.56,.56)
    look=lerpf(look,gaze,k)
    wheel=fposmod(wheel+travel/Bike.RADIUS,TAU)
    brake=lerpf(brake,clampf(-accel*.37,.0,1.) if wait<=.0 else .54,k)
    # Freewheel under braking. Ease out of the stroke on a straight and
    # leave the right pedal forward and high for the next push-off.
    var push:=.0 if accel<-.41 or coast and accel<.25 else clampf(.48+accel*.29,.22,.93)
    effort=lerpf(effort,push*(1.-slow),1.-exp(-dt*5.7))
    var drive:=smoothstep(.04,.37,effort)
    phase=wrapf(phase+travel*cadence*drive,-PI,PI)
    if speed<.92:
        phase=rotate_toward(phase,-2.,dt*5.2*(1.-speed))
    last_motion=travel
