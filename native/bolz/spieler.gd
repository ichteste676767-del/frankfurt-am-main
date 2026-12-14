extends "res://humans/human.gd"
## Motion stays in court coordinates. The two friends have their own route,
## focus, stance and reaction timing. They never claim an ambient pedestrian.
const Ball=preload("res://bolz/ball.gd")
const Kick=preload("res://bolz/tritt.gd")
var kick:=Kick.new()
var velocity:=Vector3.ZERO
var cue:=""
var cue_time:=.0
var keeper:=false
var focus:=Vector3.ZERO
var look_time:=.0
var step_left:=.0
var footstep:=false

func join(in_goal: bool,at: Vector3) -> void:
    keeper=in_goal
    position=at
    rotation.y=PI if in_goal else -2.35
    setup("fan" if keeper else "jogger",1,.292 if in_goal else .735)
    # The two kit colours echo the small scoreboard, also when the city
    # supplies another runner from the same underlying scan.
    variation(Vector3(.29,.83,1.02) if keeper else Vector3(1.39,4.44,.68),Vector3(.61,.69,.88) if keeper else Vector3.ONE)
    blend_arms(true)

func gesture(what: String,span: float) -> void:
    cue=what
    cue_time=span
    smile=.83 if what in ["wave","clap","laugh","cheer","nod"] else .14

func dash(dt: float,point: Vector3,look: Vector3,cap: float,avoid: Vector3,strafe:=false) -> void:
    var to:=Ball.flat(point-position)
    var away:=Ball.flat(position-avoid)
    var wish:=to*5.7
    if away.length_squared()<.86*.86 and away.length_squared()>.00001:
        wish+=away.normalized()*(.86-away.length())*13.
        if to.length()>.91:
            wish+=Vector3.UP.cross(away.normalized())*2.7
    wish=wish.limit_length(cap)
    var accel:=13.8 if strafe else 9.91
    velocity=velocity.move_toward(wish,dt*accel)
    var speed:=velocity.length()
    var face:=Ball.flat(look-position)
    if speed>1.17 and not strafe:
        face=velocity.normalized().lerp(face.normalized(),.18)
    var change:=.0
    if face.length()>.029:
        var diff:=wrapf(atan2(face.x,face.z)-rotation.y,-PI,PI)
        change=clampf(diff*(1.-exp(-dt*13.4)),-dt*9.4,dt*9.4)
        rotation.y+=change
    position+=velocity*dt
    lean=clampf(-change*speed*.013/maxf(.001,dt),-.12,.12)
    var local:=basis.inverse()*velocity
    locomotion(dt,local,change/maxf(.001,dt),basis.inverse()*wish,speed>.15 and kick.time>.18)
    step_left-=speed*dt
    footstep=step_left<=.0 and speed>1.17
    if footstep: step_left=.49+speed*.103

func perform(dt: float,ball: Vector3,viewer: Vector3,wet: float,ready: float) -> void:
    cue_time-=dt
    look_time-=dt
    var d:=position.distance_squared_to(viewer)
    set_detail(0 if d<68. else 1 if d<24.*24. else 2)
    if d>24.*24.: cue_time=.0
    attention=get_parent_node_3d().to_global(focus if look_time>.0 else ball)
    wetness=wet
    smile=move_toward(smile,.15,dt*.47)
    var speed:=velocity.length()
    if speed>.164 and (cue_time<=.0 or speed>.69):
        var motion:="walk" if speed<1.46 else "quickwalk" if speed<2.1 else "run2" if speed<3.49 else "run"
        play(motion,.149,clampf(speed/maxf(.1,natural_speed(motion)),.58,1.38))
    elif cue_time>.0:
        play(cue,.132)
    else:
        play("stand",.188)
    kick.guard=move_toward(kick.guard,ready if cue_time<=.0 else .0,dt*5.7)
    kick.block=move_toward(kick.block,.0,dt*2.27)
    kick.advance(dt)
    advance(dt,d<14.*14.)

func adjust_pose(_pose: Array[Transform3D]) -> void:
    kick.apply(self)
