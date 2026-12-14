extends Node3D
## Both living actors share the car's axle-centred sprung frame. The
## passenger uses the current player rig, not a second copy of the skin.
const Human=preload("res://humans/swimmer.gd")
const Door=preload("res://ruecksitz/tuer.gd")
const Cabin=preload("res://ruecksitz/ausstattung.gd")
const Car=preload("res://ruecksitz/wagen17.gd")
const Gaze=preload("res://ruecksitz/blick.gd")
const Belt=preload("res://ruecksitz/gurt.gd")
const Hand=preload("res://play/handgriff_arm.gd")
const Curl=preload("res://play/tramgriff.gd")
var _hands: Array[Hand]
var _curl:=Curl.new()
var _front: Belt
var _rear: Belt
var ride
var car: Car
var actor: Human
var room: Cabin
var door:=Door.new()
var frame:=Transform3D.IDENTITY
var seat:=Vector3.ZERO
var load_shift:=Vector2.ZERO
var _driver:=Vector3.ZERO
var gaze: Gaze
var _back:=.0
var _passenger: Human
var _mood:=Vector2.ZERO

func start(service) -> void:
    ride=service
    car=ride.car
    show()
    if not actor:
        actor=Human.new()
        add_child(actor)
        actor.setup("brille",0,1.77)
        actor._indices()
        _hands=[Hand.new(actor,false),Hand.new(actor,true)]
        actor.variation(Vector3(.61,.74,.83),Vector3(.58,.52,.53))
        actor.play("sit",.0,.76,true)
        _driver=Vector3(.40,clampf(.558-(actor.height-1.74)*.52,.484,.56),.102)
        room=Cabin.new()
        add_child(room)
        room.build(ride.game,actor)
        _front=Belt.new()
        add_child(_front)
        _front.fit(actor,_driver,true)
        _rear=Belt.new()
        add_child(_rear)
    _passenger=ride.game.player.avatar
    _mood=Vector2(_passenger.smile,_passenger.speak)
    if _passenger._arms.is_empty(): _passenger._indices()
    seat=Vector3(-.382,.53 if ride.game.player.subject=="kaan" else .571,-.82)
    _rear.fit(_passenger,seat,false)
    _rear.hide()
    _back=.0
    gaze=Gaze.new()
    load_shift=Vector2.ZERO

func _lean(h: Human,angle: float) -> void:
    var hip:=h.matrices[0].origin
    var upper:=Basis(Vector3.RIGHT,angle)
    for j in range(1,int(h.slots.LeftUpLeg)):
        h.matrices[j].origin=hip+upper*(h.matrices[j].origin-hip)
        h.matrices[j].basis=upper*h.matrices[j].basis
    h.matrices[h.slots.Head].basis=Basis(Vector3.RIGHT,-angle*.75)*h.matrices[h.slots.Head].basis

func _apply(h: Human) -> void:
    for j in h.matrices.size():
        RenderingServer.skeleton_bone_set_transform(h.skeleton,j,h.matrices[j]*h.model.inverse[j])

func pilot(dt: float) -> void:
    if car.person: car.person.hide()
    var tilt:=Basis(Vector3.RIGHT,car.dip)*Basis(Vector3.BACK,car.lean)
    var axle:=Vector3.UP*car.radius
    frame=car.pose*Transform3D(tilt,axle-tilt*axle)
    global_transform=frame
    load_shift=load_shift.lerp(Vector2(car.lean,car.dip),1.-exp(-dt*7.4))
    gaze.advance(ride,dt)
    gaze.driver(actor,car.steer)
    actor.advance(dt)
    var hip:=actor.matrices[0].origin
    actor.position=_driver-hip
    _lean(actor,.072-.035*gaze.glance+.82*load_shift.y)
    gaze.road(actor,car.steer)
    # Match the column tilt and steering ratio in lack.gdshader. In
    # tight turns the wheel can slip through the hands beyond 50 degrees.
    var wheel:=Basis(Vector3.RIGHT,.41888)*Basis(Vector3.BACK,-clampf(car.steer*6.8,-.88,.88))
    var centre:=hip+Vector3(.4,.88,.58)-_driver
    for i in 2:
        var side:=1. if i==0 else -1.
        var radial:=wheel*Vector3(side*cos(.53),sin(.53),.0)
        var tangent:=wheel*Vector3(-side*sin(.53),cos(.53),.0)
        var grip:=centre+radial*.18
        var pedal:=hip+Vector3(side*.118+(.085 if i==1 and car.braking else .0),.239-_driver.y,.62)
        var hand:=_hands[i]
        var fingers:=wheel.z+radial*.27+tangent*(.28 if i==0 else .58)
        hand.grasp(actor,grip+radial*.03+wheel.z*.004,fingers,-radial,1.,.0)
        var axes:=Basis(radial,-wheel.z,wheel.z.cross(radial))
        _curl._grasp(actor.matrices,hand.chain[3],axes,grip,1.)
        actor._chain(actor._legs[i],pedal,Vector3(side*.17,1.,.2))
    _apply(actor)
    _front.follow(actor,actor.transform)
    room.tick(ride,dt)

func pose(dt: float,t: float) -> void:
    pilot(dt)
    door.set_angle(car,1.15*smoothstep(.0,.22,t)*(1.-smoothstep(.77,1.,t)),ride.glass)
    var p=ride.game.player
    var h:=_passenger
    _rear.visible=t>.965 and not ride.lens.inside()
    var stand:=1.-smoothstep(.23,.66,t)
    var turn:=smoothstep(.44,.77,t)
    var feet:=smoothstep(.56,.82,t)
    var entering: bool=ride.phase==ride.BOARD
    var yaw:=lerp_angle(car.yaw+(1.12 if entering else -1.32),car.yaw-1.32,smoothstep(.01,.18,t))
    yaw=lerp_angle(yaw,car.yaw,turn)
    p.yaw=yaw
    p.global_position=ride.outside.lerp(car.pose*Vector3(0.,0.,-.82),1.-stand)
    p.velocity=car.forward*car.speed
    h.lock_pose=t<.84
    if h.lock_pose:
        h.play("sit_down" if entering else "stand_up",.15)
        var sample:=smoothstep(.17,.79,t)
        h.elapsed=(sample if entering else 1.-sample)*h.duration()
    else: h.play("sit",.24,.82)
    var look:=clampf(ride.lens.gaze,-.96,.96) if ride.lens.inside() else .0
    h.speak=gaze.reply*.77
    h.smile=.07+.18*gaze.listening+.29*gaze.reply
    h.lean=(load_shift.x*.84-.034*gaze.listening)*turn
    _back=lerpf(_back,look,1.-exp(-dt*4.8))
    h.look_yaw=_back*turn
    h.look_pitch=.26*sin(stand*PI)
    h.locomotion(dt,Vector3.ZERO,.0,Vector3.ZERO,false)
    h.advance(dt)
    var hip:=h.matrices[0].origin
    var root: Vector3=(ride.outside+Vector3.UP*hip.y).lerp(frame*seat,1.-stand)
    var rotation_at:=Basis(Vector3.UP,yaw).slerp(frame.basis,turn)
    h.global_transform=Transform3D(rotation_at,root-rotation_at*hip)
    if t<.18: return
    _lean(h,(.092+1.23*load_shift.y+.042*gaze.listening)*turn+.37*sin(stand*PI))
    if not ride.lens.inside() and t>.78:
        gaze.passenger(h,frame,smoothstep(.78,.97,t))
    for i in 2:
        var side:=1. if i==0 else -1.
        var leg: Array=h._legs[i]
        var ankle:=h.matrices[leg[2]].origin
        var toe:=h.matrices[leg[3][0]].origin
        var lift:=maxf(ride.outside.y+.089-(h.global_transform*ankle).y,
            ride.outside.y+.034-(h.global_transform*toe).y)
        # Keep the original shoe on top of the pavement until it clears
        # the sill. The chair clip assumes a taller, fixed seat.
        var start:=ankle+Vector3.UP*maxf(.0,lift)
        var foot:=hip+Vector3(side*.124,.25-seat.y,.48+side*.04)
        h._chain(leg,start.lerp(foot,feet),Vector3(side*.12,1.,.13))
    _apply(h)
    if _rear.visible: _rear.follow(h,frame.affine_inverse()*h.global_transform)

func stand() -> void:
    _rear.hide()
    room.mirror.sleep()
    door.close(car)
    _passenger.lock_pose=false
    _passenger.look_yaw=.0
    _passenger.look_pitch=.0
    _passenger.smile=_mood.x
    _passenger.speak=_mood.y
    _passenger.lean=.0
    _passenger.transform=Transform3D(Basis(Vector3.UP,ride.game.player.yaw),Vector3.ZERO)
    _passenger=null
