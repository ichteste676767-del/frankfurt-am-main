extends "res://humans/human.gd"
## A resident has one home and two independent hands. The lower body stays
## with the mark. The upper body can work, look up, acknowledge and recover
## without moving the feet or interrupting the other hand mid-gesture.
const Palm=preload("res://play/marktleute_hand.gd")
const Item=preload("res://play/marktleute_ware.gd")
# Local resting place of the prop on the actual furniture. +Z faces out.
const BENCH:={
    "grill":Vector3(-.16,.959,.575),
    "obst":Vector3(-.166,.992,.554),
    "cafe":Vector3(-.16,1.041,.74),
    "friseur":Vector3(.191,1.101,.603),
    "mode":Vector3(-.187,1.069,.624),
    "salon":Vector3(.152,1.119,.592),
    "vinyl":Vector3(.113,1.048,.796),
    "nacht":Vector3(.168,1.045,.678),
    "kiosk":Vector3(-.335,1.043,.732),
    "local":Vector3(-.212,1.109,.597)
}
var first: String
var age: int
var role: String
var customer: String
var tempo: float
var beat: float
var door:=Vector3.INF
var display:=Vector3.INF
var passer:=Vector3.INF
var passing:=Vector3.ZERO
var pass_time:=.0
var record_time:=-1.
var record_rate:=1.76
var release_cover: Texture2D
var _show_time:=99.
var _groove:=.0
var block: StaticBody3D
var delta:=.0
var interval:=.0
var sight:=.0
var sees:=false
var cued:=false
var conversation:=.0
var alarm:=.0
var item: Item
var bench:=Vector3.ZERO
var working: Palm
var free_hand: Palm
var _cycle:=.0
var _turns:=0
var _social:=.0
var _last_seen:=99.
var _greeting:=99.
var _reply:=99.
var _startle:=99.
var _memory:=Vector3.INF
var _glance:=.0
var _rest:=.0
var _lift:=.0
var _bend:=.0
var _reach:=.0
var _hand:=Vector3.ZERO
var _fingers:=Vector3.BACK
var _inward:=Vector3.DOWN
var _curl:=.0
var _offer:=.0
var _wave:=.0
var _panic:=.0
var _flourish:=.0
var _paid:=99.
var _nod:=.0
var _space:=.0
var _accent:=.0
var _shift:=.0
var _period:=.0
var _round:=0
var _curiosity:=.0
var _ankles: Array[Transform3D]=[]
var _toes: Array[Transform3D]=[]
var _legs: Array[Array]=[]
var _length:=PackedFloat32Array()

func place(id: String,profile: Array,mark: Dictionary,index: int) -> void:
    first=profile[0]
    name=first
    age=profile[2]
    role=profile[5]
    tempo=profile[6]
    customer=id.trim_suffix("_seller")+"_customer"
    if role=="flirt": customer="nacht_date"
    if role=="local": customer="kiosk_player"
    global_position=mark.point
    global_rotation=Vector3(0,mark.yaw,0)
    beat=fposmod(index*.618034+.22,1.)
    pass_time=beat
    _period=6.4+beat*1.67
    _cycle=fposmod(index*2.37+.91,5.2)
    setup(profile[1],3,beat*5.31)
    blend_arms(true)
    # Tailoring and palm landmarks are measured on frame zero.
    seek(.0)
    elapsed=beat*duration()
    for side: String in ["Left","Right"]:
        var hip: int=slots[side+"UpLeg"]
        var knee: int=slots[side+"Leg"]
        var foot: int=slots[side+"Foot"]
        var toe: int=slots[side+"ToeBase"]
        _legs.append([hip,knee,foot,[toe]])
        _length.append(matrices[hip].origin.distance_to(matrices[knee].origin)+matrices[knee].origin.distance_to(matrices[foot].origin))
        _ankles.append(matrices[foot].translated(Vector3.UP*.002))
        _toes.append(matrices[toe].translated(Vector3.UP*.002))
    var top:=Color(profile[3])
    var jeans:=Color(profile[4])
    variation(Vector3(top.r,top.g,top.b),Vector3(jeans.r,jeans.g,jeans.b))
    var left:=role in ["vinyl","nacht","friseur","salon"]
    working=Palm.new(self,not left)
    free_hand=Palm.new(self,left)
    if BENCH.has(role):
        bench=BENCH[role]
        item=Item.new()
        item.name=role
        item.setup(role)
        add_child(item)
        item.position=bench
    block=StaticBody3D.new()
    block.collision_layer=0
    block.collision_mask=0
    var shell:=CollisionShape3D.new()
    var capsule:=CapsuleShape3D.new()
    capsule.radius=.23
    capsule.height=height-.09
    shell.shape=capsule
    shell.position.y=capsule.height*.5
    block.add_child(shell)
    add_child(block)

func address(seconds: float) -> void:
    if alarm>.0:
        return
    if conversation<=.0 or _reply>1.15:
        _reply=.0
        _turns+=1
    cued=true
    conversation=maxf(conversation,seconds)

func thank() -> void:
    if alarm<=.0:
        _paid=.0
        address(1.85)

func sleep() -> void:
    set_detail(3)
    block.collision_layer=0
    delta=.0
    alarm=.0
    conversation=.0
    _social=.0
    _last_seen=99.
    _greeting=99.
    _reply=99.
    _startle=99.
    _paid=99.
    _memory=Vector3.INF
    passer=Vector3.INF
    pass_time=beat
    _space=.0
    _shift=.0
    _curiosity=.0
    _rest=.0
    _nod=.0
    if role=="vinyl":
        release_cover=null
        item.show_record(null)
        _show_time=99.
    _glance=.0
    _panic=.0
    _wave=.0
    _offer=.0
    _reach=.0
    _lift=.0
    _bend=.0
    cued=false
    sees=false
    attention=Vector3.INF
    _mood=Vector3.ZERO
    _look=Vector2.ZERO
    _turn=.0
    speak=.0
    smile=.0
    fear=.0
    anger=.0
    play("stand",.0,tempo)

static func _pulse(t: float,a: float,b: float,c: float,d: float) -> float:
    return smoothstep(a,b,t)*(1.-smoothstep(c,d,t))

func act(dt: float,eyes: Vector3,d2: float,pace: float,direct: bool,disturbance: bool) -> void:
    _last_seen+=dt
    _greeting+=dt
    _reply+=dt
    _startle+=dt
    _paid+=dt
    _glance=maxf(.0,_glance-dt)
    _rest=maxf(.0,_rest-dt)
    if disturbance:
        if alarm<=.0:
            _startle=.0
            conversation=.0
            _greeting=99.
            _reply=99.
        alarm=3.1+beat*2.6
        _memory=eyes
    else:
        alarm=maxf(.0,alarm-dt)
    var tense:=alarm>.0
    var serving:=not tense and (direct or conversation>.0) and d2<42.
    var near:=sees and d2<(17. if _last_seen<.45 else 12.4)
    if near or serving:
        if _last_seen>3.1 and not tense:
            _greeting=.0
        _last_seen=.0
        _memory=eyes
    elif sees and _rest<=.0 and not tense:
        # Catch a passing runner, wait before looking up at the next one.
        _glance=.64+.43*beat
        _rest=3.2+beat*3.
    if _glance>.0 and sees:
        _memory=eyes
    var attentive:=serving or _last_seen<.63 or _glance>.0
    var t:=clock+_phase
    var rise:=1.-exp(-dt*8.6)
    var hurried:=pace>3.6
    _social=lerpf(_social,1. if attentive else .0,rise)
    _panic=lerpf(_panic,1. if tense else .0,1.-exp(-dt*(13. if tense else 4.2)))
    _space=lerpf(_space,1.-smoothstep(.59,.96,sqrt(d2)) if near else .0,rise)
    _cycle+=dt*tempo*(.18 if tense else 1.)
    if _cycle>_period:
        _cycle-=_period
        _round+=1
        _period=7.68+1.23*sin(_round*2.39+_phase)+beat*.81
    var busy:=_pulse(_cycle,.14,.83,4.1,4.8)
    var inspect:=_pulse(_cycle,.88,1.76,3.01,4.02)
    var greet:=_pulse(_greeting,.08,.42,.72,1.33)
    var present:=_pulse(_reply,.28,.84,1.27,1.96) if serving else .0
    var wave:=greet*(.58 if hurried else 1.) if not serving else .0
    if role in ["local","mode","vinyl","nacht"]:
        wave*=.36
    var waiting:=serving and _reply>3.32
    var interest:=busy>.23
    if waiting:
        # While the customer browses, straighten the stock and glance
        # down. Do not keep pitching the product or stare for a minute.
        interest=busy>.58 and _round%3!=1
        inspect*=.44 if role in ["grill","salon","local"] else .0
    elif serving:
        interest=_reply<1.53 and _paid>2.25
        inspect=present
    if _space>.27:
        interest=false
    var exchange:=false
    if role=="vinyl":
        _show_time+=dt
        if item.jacket!=release_cover and _lift<=.0:
            item.show_record(release_cover)
            _show_time=.0 if release_cover else 99.
        exchange=item.jacket!=release_cover
        if exchange:
            inspect=.0
        elif _show_time<2.72 and _paid>2.25 and not tense:
            interest=true
            inspect=_pulse(_show_time,.21,.76,2.1,2.69)
    if not interest or tense:
        inspect=.0
    # Keep the grip closed all the way to touchdown, including when a
    # player interrupts the lift or changes their mind during a greeting.
    if _reach>=1.:
        _lift=move_toward(_lift,inspect,dt*(3.35 if tense else (2.54 if exchange else 1.88*tempo)))
    if _lift<=.0:
        _reach=move_toward(_reach,1. if interest and not tense else .0,dt*(4.8 if tense else 2.21*tempo))
    if role in ["vinyl","nacht","mode","obst","cafe"]:
        wave*=1.-smoothstep(.0,.32,_reach)
    _wave=lerpf(_wave,.0 if tense else wave,rise)
    _offer=lerpf(_offer,.0 if tense else maxf(present,_pulse(_paid,.14,.56,.81,1.33)),rise)
    _nod=.11*_pulse(_paid,.91,1.08,1.11,1.44)
    _flourish=sin(t*(2.45+beat*1.23)+cos(t*1.26))
    if role=="vinyl":
        _groove+=dt*(record_rate if record_time>=.0 else 1.76)
        if record_time>=.0:
            _groove+=wrapf(record_time-_groove,-1.,1.)*(1.-exp(-dt*9.))
        _groove=fposmod(_groove,2.)
        _accent=cos((_groove-.08)*TAU)
    _shift=lerpf(_shift,_pulse(_cycle,4.82,5.48,_period-.91,_period-.27) if not tense else .0,rise)
    _curiosity=lerpf(_curiosity,1. if serving or _last_seen<.85 else .0,rise)
    var glance_down:=_pulse(_reply,.34,.45,.58,.81)>.55 or ((waiting or not serving) and _greeting>2.9 and sin(t*1.14)>.62)
    if item:
        _task(t)
    var focus: Vector3=door
    if passer.is_finite() and pass_time>.54:
        passer+=passing*dt
        focus=passer
    elif display.is_finite() and _shift>.5:
        focus=display
    if item and (busy>.26 or glance_down):
        focus=to_global(item.position+Vector3.UP*.044)
    elif role=="flirt":
        focus=to_global(Vector3(.76*sin(t*.71),1.42+.18*sin(t*1.56),2.1))
    if (attentive and not glance_down) or tense:
        focus=_memory
    if _paid<.67 and not tense and item:
        focus=to_global(bench+Vector3(.0,.08,.23))
    attention=focus
    if focus.is_finite():
        var eye:=to_local(focus)
        look_yaw=clampf(atan2(eye.x,eye.z),-.79,.79)
        look_pitch=clampf(atan2(height*.92-eye.y,maxf(.53,Vector2(eye.x,eye.z).length())), -.39,.44)
    speak=.0
    if serving and conversation>.0 and _reply<2.8:
        speak=.78 if _reply<1.17 or _reply>1.49 else .0
    elif not tense and not direct and near and _greeting<.78 and not hurried:
        speak=.38
    fear=_panic*(.65+.25*beat)
    var warmth:=.26+.2*beat
    if waiting or role=="flirt":
        warmth=.15+.16*sin(.96*t)
    smile=(.09+.085*sin(t*1.68)+_social*warmth+.14*greet)*(1.-_panic)*(1.-_space)
    anger=_space*.27*(1.-_panic)
    lean=(.024+.016*beat)*sin(t*.98)*(1.-_panic)
    var take:="stand"
    if tense:
        take="startle" if _startle<.87 else ("hands_up" if beat>.39 else "crouch")
    elif role=="flirt":
        if serving:
            take="talk2" if speak>.0 and _turns%2 else ("talk" if speak>.0 else "listen")
        elif _greeting<1.15:
            take="nod"
        elif not near:
            take="hands_hips" if _cycle<3.6 else ("think" if _round%2==0 else "listen")
        else:
            take="listen"
    elif waiting and _cycle>4.84:
        take="listen" if _round%2==0 else "nod"
    elif _paid<1.68:
        take="nod"
    elif serving and _reply<1.45:
        take="talk2" if _turns%2 else "talk"
    elif _greeting<1.4:
        take="nod"
    elif not attentive and _cycle>5.02:
        take="hands_hips" if role in ["mode","salon","grill"] and _round%2 else "listen"
    play(take,.19 if tense else .37,tempo)
    advance(dt)
    conversation=maxf(.0,conversation-dt)
    cued=false

func _task(t: float) -> void:
    # Each reach starts above the near edge of a different counter. Lay
    # the item down before withdrawing. No re-parenting at grasp or release.
    var pose:=Transform3D(Basis.IDENTITY,bench)
    var grip:=Vector3(.0,.062,.0)
    var lift:=smoothstep(.0,1.,_lift)
    var roll:=_flourish
    _curl=.0
    _fingers=Vector3(.12*working.direction,.31,1.)
    _inward=Vector3.DOWN
    match role:
        "grill":
            var stroke:=sin(t*4.86+.44*sin(t*1.59))
            var sweep:=lift
            pose.origin+=Vector3(.016+.177*stroke,.0,.027*(1.+cos(t*4.86)))*sweep
            pose.basis=Basis(Vector3.UP,stroke*sweep*.34)
            grip=Vector3(.0,.056,-.017)
            _fingers=pose.basis*Vector3(.09,.17,1.)
            _curl=-.46
        "obst":
            pose.origin+=Vector3(.095+.039*roll+.107*_offer,.254+.039*roll,-.235+.112*_offer)*lift
            pose.basis=Basis(Vector3.UP,(1.+roll)*lift)
            var cup:=Basis(Vector3.BACK,1.62*lift)
            grip=Vector3.UP*.049+cup*Vector3(-.022,.066,-.009)
            _inward=cup*Vector3.DOWN
            _fingers=Vector3(.19,.12,1.)
            _curl=.14*lift
        "cafe":
            # Keep the saucer level during the pass from hand to hand.
            pose.origin+=Vector3(.09+.028*roll+.062*_offer,.21+.014*roll,-.29+.12*_offer)*lift
            pose.basis=Basis(Vector3.UP,.27*lift*roll)
            grip=pose.basis*Vector3(-.079,.048,-.033)
            _inward=pose.basis*Vector3.RIGHT
            _fingers=pose.basis*Vector3(.23,.18,1.)
            _curl=.19
        "friseur":
            pose.origin+=Vector3(.01*roll,.26+.052*roll,-.223+.08*_offer)*lift
            pose.basis=Basis(Vector3.UP,-.45*roll*lift)*Basis(Vector3.BACK,-lift*(.93+.26*roll))
            grip=pose.basis*Vector3(.063,.049,-.018)
            _inward=pose.basis*Vector3.DOWN
            _fingers=pose.basis*Vector3(.02,.23,1.)
            _curl=.21*lift
        "mode":
            pose.origin+=Vector3(.018*roll,.269+.028*roll,-.234+.09*_offer)*lift
            pose.basis=Basis(Vector3.UP,roll*lift*.52)*Basis(Vector3.RIGHT,-.58*lift)
            grip=pose.basis*Vector3(-.072,.068,-.031)
            _inward=pose.basis*Vector3.DOWN
            _curl=.12*lift
        "salon":
            pose.origin+=Vector3(.09*roll,.0,.04+.037*roll)*lift
            grip=Vector3(.029,.082,-.018)
            _curl=.05
        "vinyl":
            # Pivot around the near edge of a 12-inch record.
            pose.basis=Basis(Vector3.UP,.36*roll*lift)*Basis(Vector3.RIGHT,-1.47*lift)
            var rim:=Vector3(.071,.0,-.128)
            pose.origin+=Vector3(-.034*lift,.155*lift,-.276*lift)+rim-pose.basis*rim
            var contact:=(rim+Vector3(.026,.05,-.004)).lerp(Vector3(.151,-.016,-.048),lift)
            grip=pose.basis*contact
            _inward=pose.basis*Vector3.DOWN.lerp(Vector3.LEFT,lift)
            _fingers=pose.basis*Vector3(-.22,.41,.82).lerp(Vector3(-.32,-.69,.67),lift)
            _curl=lerpf(-.35,.04,lift)
        "nacht":
            pose.origin+=Vector3(-.111-.022*roll,.182+.028*roll,-.23+.085*_offer)*lift
            pose.basis=Basis(Vector3.UP,roll*.58*lift)
            grip=pose.basis*Vector3(.083,.068,-.012)
            _inward=pose.basis*Vector3.LEFT
            _fingers=pose.basis*Vector3(-.12,.1,1.)
            _curl=.13
        "kiosk":
            pose.origin+=Vector3(.043,.283,-.328+.088*_offer)*lift
            pose.basis=Basis(Vector3.UP,.33*roll*lift)*Basis(Vector3.RIGHT,-.74*lift)
            grip=pose.basis*Vector3(.036,.054,-.072)
            _inward=pose.basis*Vector3.DOWN
            _fingers=pose.basis*Vector3(.24,.41,.8)
            _curl=-.21
        "local":
            pose.origin+=Vector3(.036*roll,.142+.022*roll,-.175+.08*_offer)*lift
            pose.basis=Basis(Vector3.UP,1.44*roll*lift)
            grip=Vector3(-.027,.058,-.011)
            _curl=.1
    item.transform=pose
    _hand=pose.origin+grip
    _bend=clampf((_hand.z-.285)*(1.26 if role=="kiosk" else 1.13),.0,.49)*_reach
    if role=="local":
        _bend=maxf(_bend,.37*_reach)

# Different standing takes have different feet. Keep both shoes on their
# first marks, absorbing a change of weight through the knees. Release the
# anchors for a full-body recoil or duck, then settle back into the stance.
func _ground() -> void:
    var planted:=1.-smoothstep(.0,.68,_panic)
    if planted<.001:
        return
    var lower:=.0
    for i in 2:
        var d:=matrices[_legs[i][0]].origin-_ankles[i].origin
        var reach:=_length[i]-.004
        lower=maxf(lower,d.y-sqrt(maxf(.0,reach*reach-d.x*d.x-d.z*d.z)))
    if lower>.0:
        for j in matrices.size():
            matrices[j].origin.y-=lower*planted
    for i in 2:
        var leg:=_legs[i]
        var hip:=matrices[leg[0]].origin
        var knee:=matrices[leg[1]].origin
        var shoe:=matrices[leg[2]]
        var toe:=matrices[leg[3][0]]
        var pole:=(knee-hip).slide(hip.direction_to(shoe.origin)).normalized()
        var axis:=Vector3(.19 if i==0 else -.19,.0,1.)
        _chain(leg,shoe.origin.lerp(_ankles[i].origin,planted),pole.lerp(axis,.48*planted))
        matrices[leg[2]].basis=shoe.basis.slerp(_ankles[i].basis,planted)
        matrices[leg[3][0]]=toe.interpolate_with(_toes[i],planted)

func _orient(gaze: Vector2,dt: float) -> void:
    if working:
        if _quality==0: _ground()
        # Bend at the waist first. Let Human orient the head afterwards,
        # so the eyes keep their world-space fixation throughout the lift.
        var pivot:=matrices[0].origin
        var twist: float=working.direction*.18*_reach if item else .0
        var peek:=.0
        if role=="kiosk" or role=="mode":
            peek=(.17+.025*sin(clock*1.86))*maxf(_social,_reach)*(1.-_panic)
        var dip:=_bend-.19*_space*(1.-_reach if item else 1.)
        if role=="local": twist*=.34
        var sway:=.048*working.direction*_reach+peek
        if role=="vinyl":
            dip+=.034*_accent*(1.-_panic)
            sway+=.054*sin(_groove*PI)*(1.-_panic)
        if role=="flirt":
            var listen:=_curiosity*(1.-_panic)
            sway-=.089*listen
            twist-=.146*listen
            dip+=.058*listen
        var tilt:=Basis.from_euler(Vector3(dip,twist,sway))
        var shift:=Transform3D(tilt,pivot-tilt*pivot)
        for j in range(1,slots.LeftUpLeg):
            matrices[j]=shift*matrices[j]
    if role=="vinyl": gaze.y+=.051*_accent*(1.-_panic)
    if role=="flirt": gaze.y+=.087*_shift*(1.-_curiosity)
    super._orient(gaze+Vector2(.0,_nod),dt)

func adjust_pose(_pose: Array[Transform3D]) -> void:
    if not working:
        return
    if not item:
        if role=="flirt":
            # Selin checks the back of her earring, withdrawing the hand
            # when someone speaks. Keep the point in the moving head frame.
            var weight:=_shift*(1.-_panic)*(1.-_curiosity)
            if weight>.001:
                var axis: Basis=(matrices[slots.Head].basis*model.inverse[slots.Head].basis).orthonormalized()
                var at:=matrices[slots.Head].origin+axis*Vector3(.12,-.004,.037)
                free_hand.reach(self,at,axis*Vector3(-.32,.93,-.33),-axis.x,weight)
        return
    var hold_weight:=smoothstep(.0,1.,_reach)
    working.reach(self,_hand,_fingers,_inward,hold_weight,_curl)
    var s:=working.direction
    var support:=smoothstep(.13,.78,_lift)
    if role=="vinyl" and _shift>.001:
        var target:=matrices[slots.Spine].origin+Vector3(-.16,.086,.213)
        var adjust:=_shift*(1.-_curiosity)*(1.-hold_weight)
        free_hand.reach(self,target,Vector3(.39,.92,-.22),Vector3.RIGHT,adjust,.12)
    if _wave>.001:
        var target:=Vector3(s*(.339+.047*sin(clock*14.)),height*.838,.256)
        var fingers:=Vector3(.28*s,.96,.08)
        var inward:=Vector3.BACK
        match role:
            "grill":
                target=Vector3(.289,height*.76+.036*_flourish,.411)
                fingers=Vector3(-.29,.34,.84)
                inward=Vector3.UP
            "friseur":
                target=Vector3(-.334,height*.782,.351)
                fingers=Vector3(-.72,.41,.48)
                inward=Vector3.UP
            "kiosk":
                target=Vector3(.231,height*.868,.204)
                fingers=Vector3(-.46,.69,.32)
        free_hand.reach(self,target,fingers,inward,_wave)
    if _offer>.001 and role not in ["vinyl","nacht","local"]:
        var target:=Vector3(s*.138,height*.676+.024*_flourish,.482)
        free_hand.reach(self,target,Vector3(-s*.37,.32,1.),Vector3(-s*.76,.81,.0),_offer)
    if support>.001 and role=="vinyl":
        var target:=item.transform*Vector3(-.156,-.012,-.002)
        free_hand.reach(self,target,item.basis*Vector3(.37,-.78,.44),item.basis.x,support,.12)
    elif support>.001 and role=="nacht":
        var target:=item.transform*Vector3(-.082,.041,-.014)
        free_hand.reach(self,target,Vector3(.23,.18,1.),Vector3.RIGHT,support,.12)
    elif support>.001 and role=="cafe":
        var target:=item.transform*Vector3(.067,-.023,-.026)
        free_hand.reach(self,target,Vector3(-.46,.06,1.),Vector3.UP,support,.09)
    elif support>.001 and role=="obst":
        var target:=item.position+Vector3(.062,.025,-.017)
        free_hand.reach(self,target,Vector3(-.27,.06,1.),Vector3.LEFT,support,.14)
    elif support>.001 and role=="mode":
        var target:=item.transform*Vector3(.113,.036,-.018)
        free_hand.reach(self,target,Vector3(-.74,.22,.62),Vector3.LEFT,support)
    elif role=="local" and _reach>.01:
        # Horst braces his other hand on the edge while weighing a tile.
        var touch:=Vector3(.178,bench.y+.038,.562)
        free_hand.reach(self,touch,Vector3(-.33,.16,1.),Vector3.DOWN,hold_weight,-.38)
