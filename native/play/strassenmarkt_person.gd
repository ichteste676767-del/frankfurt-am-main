extends "res://humans/human.gd"
## These two work *in* the narrow slots between the front crates / hotplate
## and the back shelf. No additional colliders, crowd slots or paths.
const Palm=preload("res://play/marktleute_hand.gd")
const Cloth=preload("res://play/strassenmarkt_schuerze.gd")
const Prop=preload("res://play/strassenmarkt_ware.gd")
const COUNTER:=[Vector3(-.39,.061,-.018),Vector3(-.44,.362,-.173)]
const DEAL:=.63
const FLIGHT:=.611
const END:=1.78
var grill:=false
var right: Palm
var left: Palm
var goods: Array[Prop]=[]
var toss_age:=10.
var beat_age:=10.
var serve_age:=10.
var fruit:=0
var note:=0
var greeting:=10.
var passenger:=Vector3.INF
var pass_velocity:=Vector3.ZERO
var pass_time:=.0
var reacting:=.0
var proud:=false
var _offer: float
var _hello: float
var _dip: float
var _nod: float
var _twist: float
var _startle:=.0
var _tongs:=Vector3(-.262,1.172,.384)
var _say:=.0
var _idle:=.0
var _phrase:=0
var _clock:=.0
var _look_at:=Vector3.INF
var _working:=false
var _age:=.0
var _social:=.0
var _step:=.0
var _motion_dt:=.0
var _previous:=Vector3.INF
var _support:=Vector3.INF
var _roll:=.0
var _pending:=-1
var _steel:=Basis.IDENTITY
var _hold_angle:=Quaternion.IDENTITY

func open(i: int,light) -> void:
    grill=i==1
    name="Rita" if grill else "Lotte"
    position=COUNTER[i]
    setup("buero" if grill else "gruen",3,1.835+i*.49)
    seek(.0)
    right=Palm.new(self,true)
    left=Palm.new(self,false)
    Cloth.new().sew(self,"grill" if grill else "obst")
    parts.workwear.material_override=light.finish(.85,.0,.94)
    variation(Vector3(1.,.88,.75) if grill else Vector3(.82,.93,.58),Vector3(.34,.32,.27))
    for kind in (["zange","probe","senf","scharf","grie"] if grill else ["apfel","birne","orange"]):
        var prop:=Prop.new()
        add_child(prop)
        prop.setup(kind)
        prop.visible=false
        prop.material_override=light.finish(.25,.55,.0) if kind=="zange" else light.finish(.42,.0,.0)
        goods.append(prop)
    _age=i*4.2
    _idle=.48+i*.81
    rate=.93+i*.16
    elapsed=duration()*(.32+.41*i)

func off() -> void:
    set_detail(3)
    toss_age=10.
    beat_age=10.
    serve_age=10.
    greeting=10.
    reacting=.0
    _say=.0
    _startle=.0
    _social=.0
    _previous=Vector3.INF
    _support=Vector3.INF
    _hold_angle=Quaternion.IDENTITY
    _pending=-1
    _roll=.0
    _look_at=Vector3.INF
    passenger=Vector3.INF
    pass_time=.0

func speak_for(length: float,win:=false) -> void:
    _say=length
    reacting=1.48
    proud=win

func wave() -> void:
    greeting=.0
    _say=1.86

func serve(which: int) -> void:
    # Let the previous item come down before reaching for a different one.
    if serve_age<2.48 or (not grill and toss_age<DEAL+FLIGHT+.27):
        serve_age=maxf(serve_age,1.86)
        _pending=which
        return
    _pending=-1
    serve_age=.0
    toss_age=10.
    fruit=which

func toss(which: int) -> void:
    _pending=-1
    fruit=which
    toss_age=.0
    serve_age=10.

func strike(which: int) -> void:
    note=which
    beat_age=.0

func _observe(street) -> void:
    pass_time=1.15
    passenger=Vector3.INF
    if not street: return
    var access:=global_position+global_basis.z*2.35
    for p in street.nearby(access,3.8):
        if p.down or p.velocity.length_squared()<.05: continue
        var here:=to_local(p.global_position)
        if here.z>1.1 and absf(here.x)<here.z*1.35:
            passenger=p.avatar.eyes_world()
            pass_velocity=p.velocity
            break

func work(dt: float,dist: float,eyes: Vector3,direct: bool,playing: bool,alarm: bool,street) -> void:
    if dist>41.:
        if visible: off()
        return
    set_detail(0 if dist<12. else (1 if dist<22. else 2))
    _step+=dt
    if not _force_pose and dist>12. and _step<(.09 if dist>=22. else .049): return
    dt=minf(.12,_step)
    _step=.0
    _age+=dt
    _motion_dt=dt
    toss_age+=dt
    beat_age+=dt
    serve_age+=dt
    greeting+=dt
    if _pending>=0 and serve_age>=2.48 and toss_age>=DEAL+FLIGHT+.27:
        serve(_pending)
    reacting=maxf(.0,reacting-dt)
    _say=maxf(.0,_say-dt)
    _clock+=dt
    _idle-=dt
    pass_time-=dt
    _startle=move_toward(_startle,1. if alarm else .0,dt*(4.4 if alarm else 1.37))
    _social=lerpf(_social,1. if direct else .0,1.-exp(-dt*5.7))
    if _idle<.0 and not playing and not alarm and serve_age>2.7:
        _phrase+=1
        if grill:
            strike([0,2,1,1,0,1,2][_phrase%7])
            _idle=1.6+.94*sin(_phrase*2.41)
        else:
            toss([0,1,0,2,1][_phrase%5])
            _idle=4.2+1.26*cos(_phrase*1.38)
    _offer=smoothstep(.0,.52,serve_age)*(1.-smoothstep(1.86,2.52,serve_age))*(1.-_startle)
    _hello=smoothstep(.0,.37,greeting)*(1.-smoothstep(1.5,1.97,greeting))*(1.-_offer)*(1.-_startle)
    _working=(toss_age<END if not grill else beat_age<.56)
    if playing:
        _say=.0
        if serve_age<1.86: serve_age=1.86
    var local_eyes:=to_local(eyes)
    var engage:=direct and local_eyes.z>.3 and not (_working and not grill and toss_age>.43 and toss_age<1.35)
    if not direct and dist<16. and pass_time<=.0:
        _observe(street)
    if passenger.is_finite(): passenger+=pass_velocity*dt
    if engage or alarm or _hello>.1:
        attention=eyes
    elif _working and not grill:
        # The gaze leads the fruit into flight and back toward the palm.
        attention=to_global(_fruit_pos(.127))
    elif not _working and passenger.is_finite() and to_local(passenger).z>.4 and pass_time>.0:
        attention=passenger
    elif grill:
        attention=to_global(_tongs+Vector3(0.,-.16,.19))
    else:
        attention=to_global(Vector3(-.14+.51*sin(_clock*1.46),.94,.671))
    if not _look_at.is_finite(): _look_at=attention
    var tracking:=not grill and toss_age>.43 and toss_age<DEAL+FLIGHT+.1
    _look_at=_look_at.lerp(attention,1.-exp(-dt*(24. if tracking else 12.)))
    attention=_look_at
    var bearing:=to_local(attention)
    var body:=clampf(atan2(bearing.x,maxf(.23,bearing.z)),-1.,1.)
    _twist=lerpf(_twist,body*.34,1.-exp(-dt*4.5))
    var bend:=.068+.038*sin(_age*1.79)+.035*sin(_age*3.48)+.09*_offer-.125*_startle
    if not engage: bend+=.065
    if _working and grill: bend+=.07
    _dip=lerpf(_dip,bend,1.-exp(-dt*6.))
    lean=.033*sin(_age*1.63)-.031*_twist+.042*_hello
    _nod=sin(reacting*8.46)*.107*sin(PI*reacting/1.48)
    fear=.78*_startle
    speak=smoothstep(.0,.19,_say)*(.65+.2*sin(_age*19.)+.11*sin(_age*32.))
    smile=(.14+_social*.34+.21*_hello+(.46 if proud else .06)*minf(1.,reacting*1.6))*(1.-_startle)
    advance(dt)

func _orient(gaze: Vector2,dt: float) -> void:
    if right:
        var pivot:=matrices[0].origin
        var twist:=Basis.from_euler(Vector3(_dip,_twist,.016*sin(_age*2.16)))
        var shift:=Transform3D(twist,pivot-twist*pivot)
        for j in range(1,slots.LeftUpLeg):
            matrices[j]=shift*matrices[j]
    super._orient(gaze+Vector2(.0,_nod),dt)

func _fruit_pos(lead:=.0) -> Vector3:
    var t:=toss_age+lead
    var launch:=Vector3(-.282,1.367,.441)
    var crate:=Vector3(-.215,.934,.36)
    if t<DEAL:
        var up:=smoothstep(.0,.361,t)
        var dip:=smoothstep(.346,.51,t)
        var spring:=clampf((t-.495)/(DEAL-.495),.0,1.)
        return crate.lerp(launch,up)+Vector3.UP*(-.204*dip+.204*spring*spring)
    var air:=t-DEAL
    if air<FLIGHT:
        # A vertical toss, with an apex below the hanging canopy lamps.
        return launch+Vector3(.16*air,4.905*air*(FLIGHT-air),-.066*air)
    var catch_at:=launch+Vector3(.16*FLIGHT,.0,-.066*FLIGHT)
    var land:=air-FLIGHT
    var drop:=minf(.144,land)
    var cushion:=-2.24*drop+7.78*drop*drop
    return (catch_at+Vector3.UP*cushion).lerp(crate,smoothstep(.22,.48,land))

func _fruit_hand() -> void:
    var flying:=toss_age>DEAL and toss_age<DEAL+FLIGHT
    var f:=_fruit_pos()
    var holding:=serve_age<2.58
    if holding:
        f=Vector3(-.233,1.009,.423).lerp(Vector3(-.196,1.379,.584),_offer)
        flying=false
    elif toss_age>END:
        var rest:=Vector3(-.26+.101*sin(_age*1.73),1.119+.047*sin(_age*3.5),.421)
        f=f.lerp(rest,smoothstep(END,END+.49,toss_age))
    var target:=f-Vector3(0.,.062,.026)
    if flying:
        var u:=(toss_age-DEAL)/FLIGHT
        target.y=1.305-.127*sin(u*PI)
    _previous=_previous.move_toward(target,_motion_dt*3.1) if _previous.is_finite() else target
    right.reach(self,_previous,Vector3(.32,.08,.91),Vector3.UP,1.,.38 if not flying else .074)
    for i in goods.size():
        var piece:=goods[i]
        piece.visible=i==fruit and ((toss_age>.044 and toss_age<END-.036) or _offer>.044)
        if piece.visible:
            piece.position=f if flying else right.palm+Vector3(.0,.062,.026)
            piece.rotation=Vector3(.0,.31,TAU*smoothstep(DEAL,DEAL+FLIGHT,toss_age))

func _grill_hand() -> void:
    var hit:=smoothstep(.0,.126,beat_age)*(1.-smoothstep(.14,.41,beat_age))
    var work:=smoothstep(.0,.073,beat_age)*(1.-smoothstep(.31,.59,beat_age))
    var idle:=Vector3(-.305+.1*sin(_age*1.83),1.182+.037*sin(_age*4.6),.351+.041*cos(_age*2.414))
    var x: float=[-.437,-.22,.034][note]
    var reach:=Vector3(x,1.278-.117*hit,.405)
    _tongs=idle.lerp(reach,work)
    _tongs.y+=.078*_hello-.092*_offer
    var rot:=Basis.from_euler(Vector3(.335+.315*hit+.055*sin(_age*3.2),-.32+.121*sin(_age*3.9)+.436*work*(note-1),.124))
    _previous=_previous.move_toward(_tongs,_motion_dt*2.35) if _previous.is_finite() else _tongs
    _steel=_steel.slerp(rot,1.-exp(-_motion_dt*37.))
    right.reach(self,_previous,Vector3(.52,-.184,.81),Vector3.DOWN,1.,.68+.21*hit)
    goods[0].visible=true
    var jaws:=_steel.scaled_local(Vector3(1.-.54*hit,1.,1.))
    goods[0].transform=Transform3D(jaws,right.palm+Vector3(.015,-.03,.024))
    for i in range(1,goods.size()):
        goods[i].visible=i==fruit+1 and _offer>.044

func adjust_pose(_pose: Array[Transform3D]) -> void:
    if not right: return
    if grill: _grill_hand()
    else: _fruit_hand()
    var palm:=Vector3(.262+.09*sin(_age*1.971),1.083+.045*sin(_age*3.04),.381)
    var fingers:=Vector3(-.34,-.16,.91)
    var normal:=Vector3.DOWN
    var roundness:=.15
    if grill:
        palm+=Vector3(.014,.064,.017)
        palm=palm.lerp(Vector3(.18,1.193,.61),_offer)
        _roll=move_toward(_roll,smoothstep(.0,.46,_offer),_motion_dt*3.81)
        normal=Basis(Vector3.BACK,-1.15-(PI-1.15)*_roll)*Vector3.DOWN
        fingers=Vector3(-.45,.086,.76)
    elif toss_age<END:
        palm.y+=.08*sin(smoothstep(.0,END,toss_age)*PI)
    var weight:=maxf(_hello,_startle)
    if weight>.0:
        var wave:=Vector3(.338+.086*sin(_age*13.),height*.914,.221+.032*cos(_age*12.))
        palm=palm.lerp(wave,weight)
        fingers=fingers.lerp(Vector3(.41*sin(_age*13.+.4),1.,.0),weight)
        normal=normal.lerp(Vector3.BACK,weight)
        roundness*=1.-weight
    # The palm can roll from a wave into a tray lift while the wrist is
    # already moving. Bound its rotation in the scan's finger frame. Two
    # independently blended vectors alone can cross and flip the thumb.
    var z:=fingers.normalized()
    var x:=z.cross(normal)
    if x.length_squared()>.001:
        x=x.normalized()
        var goal:=Basis(x,z.cross(x),z).get_rotation_quaternion()
        var turn:=_hold_angle.angle_to(goal)
        if _support.is_finite() and turn>.0001:
            _hold_angle=_hold_angle.slerp(goal,minf(1.,_motion_dt*10.4/turn)).normalized()
        else:
            _hold_angle=goal
    var hand:=Basis(_hold_angle)
    _support=_support.move_toward(palm,_motion_dt*2.6) if _support.is_finite() else palm
    left.reach(self,_support,hand.z,-hand.y,1.,roundness)
    if grill:
        goods[fruit+1].position=left.palm+Vector3(.0,.026,.027)
        goods[fruit+1].rotation=Vector3(.156,-.25,.04)
