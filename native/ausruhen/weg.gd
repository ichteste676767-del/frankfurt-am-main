extends RefCounted
## A short, interruptible walk to each mark. The tub is between the player
## and the mixer, so the walk goes around the east end of the actual bath.
const Flat=preload("res://wohnung/wohnung.gd")
const Player=preload("res://play/player.gd")
const Shoes=preload("res://world/tram_schuhe.gd")
const Pose=preload("res://ausruhen/haltung.gd")
const LOWER:=1.38
const LIE:=2.17
const TAP:=.96
const WASH:=3.74
var pose:=Pose.new()
var spot:=""
var time:=.0
var walk:=.0
var duration:=.0
var leaving:=false
var settled:=false
var lean:=false
var seated:=false
var sleeping:=.0
var awake:=.0
var tap:=.0
var wash:=.0
var source:=Vector3.ZERO
var _path:=Curve3D.new()
var _length:=.0
var _facing:=.0
var _end_yaw:=.0
var _expression:=Vector3.ZERO
var _offset:=Vector3.ZERO
var _before:=Vector3.ZERO
var _rise:=false
var _rest:=.0
var _moving:=false

func _route() -> void:
    _path.clear_points()
    _path.bake_interval=.018
    _path.add_point(source)
    var end:=Vector3.ZERO
    match spot:
        "sofa":
            pose.seat=Vector3(.228,.016,10.016)
            end=pose.seat+Vector3(.0,.0,.55)
            _end_yaw=.0
            # Approach along the narrow gap between the table and couch.
            if source.z>11.26:
                _path.add_point(Vector3(source.x,.016,10.966))
        "bed":
            pose.seat=Vector3(-10.626,.0,-.353)
            end=pose.seat+Vector3(.492,.0,.0)
            _end_yaw=PI*.5
            if source.z<-.88:
                _path.add_point(Vector3(-9.855,.0,-.646))
        "bath":
            end=Vector3(-5.495,.023,-2.811)
            _end_yaw=-.312
            if source.x< -7.09 and source.z<-.919:
                _path.add_point(Vector3(-7.205,.023,-.813))
            if source.x< -4.837:
                _path.add_point(Vector3(-4.969,.026,-.927),Vector3(-.25,.0,.08),Vector3(.297,.0,-.100))
            # Use the curve of the real ceramic rim in the narrow gap
            # opposite the vanity, then turn clear of the planter.
            _path.add_point(Vector3(-4.446,.023,-1.375),Vector3(.0,.0,.185),Vector3(.0,.0,-.254))
            _path.add_point(Vector3(-4.446,.023,-2.217),Vector3(.0,.0,.212),Vector3(.0,.0,-.232))
            _path.add_point(Vector3(-4.828,.023,-2.619),Vector3(.232,.0,.044),Vector3(-.219,.0,-.041))
    _path.add_point(end)
    _length=_path.get_baked_length()
    var dir:=_path.sample_baked(maxf(_length-.161,.0)).direction_to(end)
    var turn:=absf(angle_difference(atan2(dir.x,dir.z),_end_yaw))
    _moving=_length>.26
    walk=clampf(_length/1.82,.145,3.8)+.235+.101*turn

func begin(p:Player,where:String) -> void:
    spot=where
    var h:=p.avatar
    source=p.global_position-Flat.ORIGIN
    _before=source
    _facing=p.yaw
    _expression=Vector3(h.look_yaw,h.look_pitch,h.smile)
    _offset=h.position
    time=.0
    tap=.0
    wash=.0
    sleeping=.0
    awake=.0
    leaving=false
    settled=false
    seated=false
    _rise=false
    _rest=.0
    lean=false
    _route()
    duration=walk+(LOWER if spot!="bath" else .0)+(LIE if spot=="bed" else .0)
    p.velocity=Vector3.ZERO
    p.view_yaw=INF
    p.state="ruhe"
    p.state_time=.0
    p.social_lock=.0
    p.pace=.0
    p.collider.disabled=true
    h.lean=.0
    h.lock_pose=false
    h.jump_weight=.0
    if h.hold: h.hold.reset()
    if h.stand: h.stand.clear()
    Shoes.prepare(h)
    pose.setup(h,spot)

func exit() -> void:
    if leaving: return
    _rise=seated
    leaving=true

func restore(p:Player) -> void:
    var h:=p.avatar
    h.position=_offset
    h.lock_pose=false
    h.look_yaw=_expression.x
    h.look_pitch=_expression.y
    h.smile=_expression.z
    if p.state=="ruhe":
        p.global_position=source+Flat.ORIGIN
        p.state="foot"
        p.velocity=Vector3.ZERO
        p.state_time=.0
        p.collider.disabled=false
        p.yaw=_facing
        h.rotation.y=p.yaw
        h.play("stand",.0,1.,true)
        h.advance(.001)
        p.reset_physics_interpolation()
    pose.clear()

func _stride(p:Player,dt:float,t:float) -> void:
    var h:=p.avatar
    var ratio:=clampf(time/walk,.0,1.)
    var distance:=_length*smoothstep(.0,1.,ratio) if not _moving else _length*minf(1.,ratio*1.117)
    var point:=_path.sample_baked(distance,true)
    var prev:=_path.sample_baked(maxf(.0,distance-.124))
    var next:=_path.sample_baked(minf(_length,distance+.172))
    var heading:=prev.direction_to(next)
    var direction:=atan2(heading.x,heading.z)
    if leaving: direction+=PI
    var yaw:=lerp_angle(_facing,direction,smoothstep(.0,minf(.34,walk*.34),time))
    if not _moving: yaw=_facing
    var turn:=smoothstep(maxf(.0,walk-minf(.576,walk*.73)),walk,time)
    yaw=lerp_angle(yaw,_end_yaw,turn)
    if t>.0:
        var lower:=smoothstep(.056,.86,t)
        point=point.lerp(pose.seat,lower)
        if spot=="bed":
            # The heels clear the bound edge before the pelvis travels
            # across the quilt. The shoulders initiate the quarter turn.
            var slide:=smoothstep(.177,.81,pose.lie)
            point=point.lerp(Vector3(-11.698,.0,-.433 if pose.jessi else -.377),slide)
            yaw=lerp_angle(_end_yaw,.0,smoothstep(.084,.764,pose.lie))
    p.yaw=lerp_angle(p.yaw,yaw,1.-exp(-dt*20.))
    if t>.0 or ratio>=1.: p.yaw=yaw
    p.global_position=Flat.ORIGIN+point
    h.rotation.y=p.yaw
    var velocity:Vector3=h.basis.transposed()*(point-_before)/maxf(dt,.001)
    _before=point
    h.position=Vector3.ZERO
    h.lean=.0
    h.look_pitch=.0
    h.look_yaw=.0
    h.smile=_expression.z+.136*(_rest if spot=="sofa" else maxf(awake,pose.wash_face))
    h.lock_pose=false
    if t>.0:
        if t>=1. and not leaving:
            h.play("sit",.232,.68)
        elif t<1.:
            # Jessi looks to one side and waits before lowering. Retain
            # the look but skip the idle preroll on her longer take.
            if _rise:
                h.play("stand_up",.124,.0)
                h.elapsed=h.duration()*(1.-t)*(.791 if pose.jessi else .694)
            else:
                h.play("sit_down",.167,.0)
                h.elapsed=h.duration()*(lerpf(.206,.908,t) if pose.jessi else t*.791)
    elif _moving and ratio<.9 and (not leaving or time>.164):
        h.play("stroll",.152,clampf(velocity.length()*.72,.68,1.58))
    else:
        h.play("stand",.182,.71)
    if h.body_motion:
        h.body_motion.prepare(dt,velocity,.0,Vector3.ZERO,false,false)
    h.locomotion(dt,velocity,.0,Vector3.ZERO,false)
    # Swimmer's pose hook runs after the motion layers and before skin,
    # hair dynamics and facial expression. Borrow it only for this sample.
    var prop=h.stage_prop
    h.stage_prop=pose
    h.advance(dt,true)
    h.stage_prop=prop
    pose.eyes(h,sleeping)

func tick(p:Player,dt:float) -> bool:
    time=clampf(time+dt*(-1. if leaving else 1.),.0,duration)
    p.state_time+=dt
    settled=time>=duration-.00001
    seated=time>=walk+LOWER-.00001
    if leaving and time<=.00001: return true
    var lower:=clampf((time-walk)/LOWER,.0,1.) if spot!="bath" else .0
    pose.down=lower
    pose.lie=clampf((time-walk-LOWER)/LIE,.0,1.) if spot=="bed" else .0
    _rest=move_toward(_rest,1. if lean and seated and not leaving else .0,dt*1.04)
    pose.rest=smoothstep(.0,1.,_rest)
    pose.wake=awake
    pose.sleep=sleeping
    pose.tap=tap
    pose.wash=wash
    pose.bath=smoothstep(walk-.23,walk,time)
    _stride(p,dt,lower)
    return false
