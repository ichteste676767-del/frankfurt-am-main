extends "res://humans/human.gd"
## A passenger on the existing moving deck. Everything (including hand
## targets) stays in ship space through a bank, rebound or turn.
const Shoes=preload("res://world/tram_schuhe.gd")
const Yard=preload("res://mainfunk/werft.gd")
const Ship=preload("res://river/schifffahrt.gd").Ship

var ship: Ship
var call_name: String
var hello: String
var hit: String
var colour: Color
var female:=false
var _rest:=.0
var _hat: MeshInstance3D
var _fitting:=Transform3D.IDENTITY
var _arms: Array=[]
var _bin: MeshInstance3D
var _collar: MeshInstance3D
var _lamp: OmniLight3D
var _bulb:=Vector3.ZERO
var _chair:=false
var _stance:=Vector3.ZERO
var _t:=.0
var _shock:=.0
var _start:=.0
var _scold:=.0
var _wave:=.0
var _cheer:=.0
var _lean:=.0
var _throw:=.0
var _pour:=.0
var cradling:=.0
var catching:=.0
var _looked:=false
var _observer:=false
var _laugh:=.0
var _interval:=.0

func outfit(vessel: Ship,record: Array,cap: Mesh,pail: Mesh) -> void:
    ship=vessel
    call_name=record[0]
    name=call_name
    _stance=record[2]
    _rest=record[3]
    colour=Color(record[4])
    hello=record[5]
    hit=record[6]
    _chair=record.size()>7
    ship.model.add_child(self)
    position=_stance
    rotation.y=_rest
    _t=float(hash(call_name)%97)*.045
    setup(record[1],2,absf(sin(_t)))
    female=model.info.female
    blend_arms()
    Shoes.prepare(self)
    # Limit air draft without changing a single surveyed hull or collider.
    var fit:=minf(1.,(2.396-_stance.y)/height) if not _chair else 1.
    scale=Vector3.ONE*fit
    variation(Vector3(.56,.56,.56)+Vector3(colour.r,colour.g,colour.b)*.89,Vector3(.66,.77,.94))
    play("sit" if _chair else "idle",.0,.91,true)
    seek(fposmod(_t,duration()))
    advance(.001,true)
    for side: String in ["Left","Right"]:
        var fingers: Array[int]=[]
        for j in model.bones.size():
            if model.bones[j].begins_with(side+"Finger"):
                fingers.append(j)
        _arms.append([slots[side+"Arm"],slots[side+"ForeArm"],slots[side+"Hand"],fingers])
    if cap:
        _hat=MeshInstance3D.new()
        _hat.mesh=cap
        add_child(_hat)
        var head:=joint_local("Head")
        var up:=head.origin+Vector3(.0,height*.091,-.016)
        _fitting=head.affine_inverse()*Transform3D(Basis(Vector3.RIGHT,.064),up)
        _hat.transform=head*_fitting
    if not _chair:
        _collar=MeshInstance3D.new()
        _collar.mesh=Yard.new().collar(Color("ff4d13") if not female else Color("ffae1c"))
        add_child(_collar)
    # A small warm deck light inboard of the stern rail. No shadows or
    # volumetric contribution. These lights are culled with their actors.
    _lamp=OmniLight3D.new()
    _lamp.light_bake_mode=Light3D.BAKE_DISABLED
    _lamp.light_color=Color("ffdfb0")
    _lamp.light_specular=.28
    _lamp.light_volumetric_fog_energy=.0
    _lamp.omni_range=3.45
    _lamp.hide()
    _bulb=_stance+Vector3(-.69*signf(_stance.x),1.19,-1.47 if _stance.z<.0 else .87)
    add_child(_lamp)
    _bin=MeshInstance3D.new()
    _bin.mesh=pail
    _bin.visible=false
    add_child(_bin)
    reset_physics_interpolation()

func settle_down() -> void:
    _wave=.0
    _scold=.0
    _laugh=.0
    _cheer=.0
    _shock=.0
    _throw=.0
    _pour=.0
    _start=.0
    _looked=false
    speak=.0
    cradling=.0
    catching=.0
    _bin.hide()

func jolt(scale_: float,lead:=true) -> void:
    _observer=not lead
    _laugh=.0
    _shock=1.
    _start=scale_
    _scold=3.08
    _cheer=.0
    _wave=.0
    _throw=.0
    if not _chair:
        play("startle" if lead else "hands_up",.065,1.52 if lead else 1.17,true)

func answer(angry: bool,joy:=false) -> void:
    _observer=false
    _scold=2.61 if angry else .0
    _wave=.0 if angry else 2.67
    _cheer=1.86 if joy else .0

func laugh() -> void:
    _scold=.0
    _observer=false
    _cheer=.0
    _wave=.0
    _laugh=2.46
    if not _chair:
        play("laugh",.18,1.,true)

func hold_pail(time: float) -> void:
    _pour=time

func release_duck(time: float) -> void:
    _throw=time

func _arms_up(id: int,goal: Vector3,amount: float) -> void:
    if amount<.002:
        return
    var a: Array=_arms[id]
    var elbow:=Vector3(.52 if id==0 else -.52,-.72,-.44)
    _chain(a,matrices[a[2]].origin.lerp(goal,amount),elbow)

# Make hands meet at the two sides of the float. Keep both elbows
# articulated, even during the underarm swing and the follow-through.
func adjust_pose(_pose: Array[Transform3D]) -> void:
    if _arms.is_empty():
        return
    var shoulder: Vector3=matrices[slots.RightArm].origin
    var left: Vector3=matrices[slots.LeftArm].origin
    var swing:=sin(_t*11.4)
    var aggro:=smoothstep(.0,.48,_scold)*(1.-smoothstep(.51,.91,_shock))
    var greeting:=smoothstep(.0,.4,_wave)*(1.-smoothstep(2.25,2.7,_wave))
    var point:=.5+.5*sin(_t*9.)
    var big:=clampf(aggro+greeting,.0,1.)
    var palm:=shoulder+Vector3(-.2+swing*.19,.316+.036*swing,.204)
    var fist:=shoulder+Vector3(-.078,.084+.156*point,.481-.22*point)
    if _observer:
        # The witness covers their mouth instead of copying the skipper.
        _arms_up(1,joint_local("Head").origin+Vector3(-.052,-.026,.117),aggro)
    else:
        _arms_up(1,palm.lerp(fist,aggro),big)
    _arms_up(0,left+Vector3(.227,.196+.102*point,.245),smoothstep(.0,.3,_cheer))
    var tuck:=maxf(cradling,catching)
    if tuck>.001:
        var rise:=smoothstep(.05,.95,_throw)
        var reach:=maxf(catching,rise)
        var aim:=(left+shoulder)*.5+Vector3(.0,lerpf(-.335,.021,reach)-.092*sin(_throw*PI),.358+.136*reach)
        for i in 2:
            _arms_up(i,aim+Vector3(.232 if i==0 else -.232,.0,.0),tuck if i==0 else maxf(tuck-greeting,.0))
    if _pour>.0:
        var tip:=smoothstep(.12,.95,_pour)
        var target:=shoulder+Vector3(-.124,-.408+.564*tip,.119+.392*tip)
        _arms_up(1,target,smoothstep(.0,.18,_pour))
    # Preserve the low fairway air draft even at the crest of a wave.
    # The fingers continue beyond the wrist, so leave a full palm clear.
    var ceiling:=(2.336-position.y)/scale.y
    for i in 2:
        var wrist:=matrices[_arms[i][2]].origin
        if wrist.y>ceiling:
            wrist.y=ceiling
            _arms_up(i,wrist,1.)

func socket() -> Vector3:
    var palm:=(joint_local("LeftHand").origin+joint_local("RightHand").origin)*.5
    # During a wave the left arm supports the little captain on its own.
    var one:=smoothstep(.0,.4,_wave)*(1.-smoothstep(2.25,2.7,_wave))
    one=maxf(one,smoothstep(.0,.17,_pour))
    palm=palm.lerp(joint_local("LeftHand").origin-Vector3(.083,.013,.0),one*(1.-maxf(_throw,catching)))
    return to_global(palm+Vector3(.0,-.116,.061))

func lip() -> Vector3:
    return _bin.to_global(Vector3(.0,-.12,.154))

func perform(dt: float,eyes: Vector3,range2: float,voice: float,rain: float,daylight: float) -> void:
    _interval+=dt
    if range2>36.*36. and _interval<.084 and visible:
        return
    dt=minf(_interval,.11)
    _interval=.0
    _t+=dt
    _wave=maxf(.0,_wave-dt)
    _laugh=maxf(.0,_laugh-dt)
    _shock=maxf(.0,_shock-dt*1.41)
    _scold=maxf(.0,_scold-dt)
    _cheer=maxf(.0,_cheer-dt)
    if not _looked and range2<32.*32. and cradling>.0:
        _looked=true
        if _scold<=.0:
            _wave=2.65
    if range2>52.*52.:
        _looked=false
    var interesting:=range2<39.*39. or _scold>0. or _wave>0. or voice>.0
    var local:=ship.model.to_local(eyes)-position
    var heading:=atan2(local.x,local.z)
    var aim:=heading if interesting else _rest+.16*sin(.7*_t)
    if _chair:
        aim=_rest+clampf(wrapf(aim-_rest,-PI,PI),-.56,.56)
    rotation.y=lerp_angle(rotation.y,aim,1.-exp(-dt*(6.1 if interesting else 1.21)))
    var detail:=0 if range2<21.*21. else (1 if range2<29.*29. else 2)
    if detail!=_quality:
        set_detail(detail)
    visible=true
    var push:=.108*_shock*_start*sin(_shock*6.)
    _lean=lerpf(_lean,ship.model.rotation.z*1.94+push,.31)
    lean=_lean+.022*sin(_t*2.85)+.03*sin(_t*9.)*float(_scold>.0)
    attention=eyes if interesting else Vector3.INF
    look_yaw=clampf(wrapf(heading-rotation.y,-PI,PI),-.91,.91) if interesting else .44*sin(_t*.69)
    look_pitch=-.19*_shock
    wetness=maxf(rain*.82,_shock*_start)
    fear=_shock*.88
    anger=smoothstep(.0,.57,_scold)*(1.-_shock)
    smile=.09+.78*smoothstep(.0,.6,maxf(_laugh,maxf(_wave,_cheer)))
    speak=voice
    if not _chair and _shock<.39:
        var action:="idle"
        if _scold>.0:
            action="shrug" if _observer else "angry"
        elif _laugh>.0:
            action="laugh"
        elif _cheer>.0:
            action="cheer"
        elif _wave>.0:
            action="wave"
        elif interesting:
            action="listen"
        play(action,.26,1.05)
    advance(dt,range2<24.*24. or _pour>.0 or cradling>.0 or catching>.0)
    if _chair:
        position=_stance-basis*matrices[0].origin
        Shoes.ground(self,.21-position.y)
    else:
        Shoes.ground(self,.0,.84)
    if _hat:
        _hat.transform=joint_local("Head")*_fitting
    if _collar:
        var l:=joint_local("LeftArm").origin
        var r:=joint_local("RightArm").origin
        var x:=(l-r).normalized()
        var y:=(joint_local("neck").origin-joint_local("Spine02").origin).normalized()
        var z:=x.cross(y).normalized()
        var width:=clampf(l.distance_to(r)/.347,.86,1.12)
        _collar.transform=Transform3D(Basis(x*width,z.cross(x),z*width),(l+r)*.5)
    var evening:=1.-smoothstep(.08,.92,daylight)
    _lamp.visible=range2<39.*39. and evening>.04
    if _lamp.visible:
        _lamp.position=transform.affine_inverse()*_bulb
        _lamp.light_energy=evening*1.52*(1.-smoothstep(29.*29.,39.*39.,range2))
    _bin.visible=_pour>.04
    if _bin.visible:
        _bin.transform=Transform3D(Basis(Vector3.RIGHT,-1.78*smoothstep(.54,.97,_pour)),joint_local("RightHand").origin+Vector3(.0,-.028,.048))
