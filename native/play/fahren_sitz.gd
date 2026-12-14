extends RefCounted
## Keep the live Kaan/Jessi skeleton. Motion capture supplies the sit and
## stand, then the existing two-bone solver reaches for this car's controls.
const Player=preload("res://play/player.gd")
const Wagen=preload("res://verkehr/wagen.gd")

var car: Wagen
var player: Player
var hip:=Vector3.ZERO
var rim:=Vector3.ZERO

func setup(actor: Player,w: Wagen) -> void:
    player=actor
    car=w
    hip=car.seat+Vector3(.0,-.026 if player.subject=="kaan" else .0,.078)
    if car.type=="coupe":
        hip.y-=.034
    elif car.type=="roadster":
        hip.y=car.seat.y+.04
    var centre: Array=car.meta.wheel_in
    rim=Vector3(centre[0],centre[1],centre[2])-hip
    var avatar:=player.avatar
    if avatar._arms.is_empty():
        avatar._indices()
    if avatar.hold:
        avatar.hold.reset()
    avatar.lean=.0
    avatar.jump_weight=.0
    avatar.look_pitch=.0
    avatar.look_yaw=.0

func _controls(weight: float) -> void:
    _grip(weight,-clampf(car.steer*3.1,-1.08,1.08),.164 if car.type=="roadster" else .18,car.braking)

func _grip(weight: float,turn: float,radius: float,braking: bool,boat:=false) -> void:
    var h:=player.avatar
    var pose:=h.matrices
    var pelvis:=pose[0].origin
    var tilt:=Basis(Vector3.RIGHT,weight*.187)
    for i in range(1,int(h.slots.LeftUpLeg)):
        pose[i].origin=pelvis+tilt*(pose[i].origin-pelvis)
        pose[i].basis=tilt*pose[i].basis
    pose[h.slots.Head].basis=tilt.inverse()*pose[h.slots.Head].basis
    var wheel:=Basis(Vector3.RIGHT,.41888)*Basis(Vector3.BACK,turn)
    for i in 2:
        var sign_x:=1. if i==0 else -1.
        var grip:=pelvis+rim+wheel*Vector3(sign_x*(radius+.022),.0,-.077)
        var pedal:=pelvis+Vector3(sign_x*.118,maxf(.19-hip.y,-.32),.646)
        if boat:
            pedal=pelvis+Vector3(sign_x*.136,.243-hip.y,.417)
        if i==1 and braking:
            pedal+=Vector3(.094,.0,.028)
        var arm: Array=h._arms[i]
        var leg: Array=h._legs[i]
        h._chain(arm,pose[arm[2]].origin.lerp(grip,weight),Vector3(sign_x*.62,-1.,-.24))
        h._chain(leg,pose[leg[2]].origin.lerp(pedal,weight),Vector3(sign_x*.18,1.,.2))
    if h.stage_prop and h.stage_prop.seated:
        h.stage_prop.seated_pose(h,boat)
    for j in pose.size():
        RenderingServer.skeleton_bone_set_transform(h.skeleton,j,pose[j]*h.model.inverse[j])

func helm(dt: float,frame: Transform3D,seat_at: Vector3,wheel_at: Vector3,turn: float) -> void:
    var h:=player.avatar
    if h._arms.is_empty():
        h._indices()
    hip=seat_at+Vector3.UP*(.121 if player.subject=="kaan" else .108)
    rim=wheel_at-hip
    h.look_yaw=turn*.26
    h.play("sit",.0,.84)
    h.locomotion(dt,Vector3.ZERO,.0,Vector3.ZERO,false)
    h.advance(dt)
    h.global_transform=frame*Transform3D(Basis.IDENTITY,hip-h.matrices[0].origin)
    _grip(1.,-turn*.79,.158,false,true)

# t is a normalised door cycle, increasing on entry and decreasing on exit.
# Align the pelvis rather than the clip origin (the two actors have
# different root paths and lengths). Turn the knees in after sitting.
func pose(dt: float,t: float,exiting: bool,outside: Vector3,heading: float,right:=false) -> void:
    var h:=player.avatar
    var sitting:=smoothstep(.19,.71,t)
    var pivot:=smoothstep(.44,.77,t)
    var buckle:=smoothstep(.56,.82,t)
    var angle:=lerp_angle(heading,car.yaw+(-1.32 if right else 1.32),smoothstep(.04,.31,t))
    angle=lerp_angle(angle,car.yaw,pivot)
    player.yaw=angle
    player.global_position=outside.lerp(car.position,sitting)
    h.look_yaw=car.steer*.57*buckle
    h.look_pitch=.24*sin(PI*sitting)
    h.lock_pose=t<.86
    if h.lock_pose:
        h.play("stand_up" if exiting else "sit_down",.16,1.)
        var sample:=smoothstep(.14,.83,t)
        h.elapsed=(1.-sample if exiting else sample)*h.duration()
    else:
        h.play("sit",.24,.82)
    h.locomotion(dt,Vector3.ZERO,.0,Vector3.ZERO,false)
    h.advance(dt)
    var base:=h.matrices[0].origin
    var stand:=outside+Vector3.UP*base.y
    var sprung:=Basis(Vector3.RIGHT,car.dip)*Basis(Vector3.BACK,car.lean)
    var axle:=Vector3.UP*car.radius
    var seat:=car.pose*(axle+sprung*(hip-axle))
    # On a passenger-side entry duck into the cabin first, then slide
    # across beneath the roof, with hands free until reaching the wheel.
    var hips:=stand.lerp(seat,sitting)
    if right and t<.83:
        var passenger:=seat-car.left*(hip.x*2.)
        hips=stand.lerp(passenger,smoothstep(.15,.55,t)).lerp(seat,smoothstep(.51,.81,t))
        buckle=smoothstep(.69,.86,t)
    var basis:=Basis(Vector3.UP,angle).slerp(car.pose.basis*sprung,pivot)
    h.global_transform=Transform3D(basis,hips-basis*base)
    if buckle>.0:
        _controls(buckle)

func release() -> void:
    player.avatar.transform=Transform3D(Basis(Vector3.UP,player.yaw),Vector3.ZERO)
    player.avatar.look_pitch=.0
    player.avatar.look_yaw=.0
    player.avatar.lock_pose=false
