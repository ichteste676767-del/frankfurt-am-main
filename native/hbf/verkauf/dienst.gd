extends "res://humans/human.gd"
## Employee space always faces +Z. The customer is 2.10 m away, the near
## lip of the stone slab 548 mm away. Motions start from those measurements.
const Palm=preload("res://play/marktleute_hand.gd")
const Cloth=preload("res://hbf/verkauf/kleidung.gd")
const Prop=preload("res://hbf/verkauf/gegenstand.gd")
const Visit=preload("res://hbf/verkauf/runde.gd")
const SILL:=1.0715
const PLACE:=[Vector3(-18,0,-13.15),Vector3(-18,0,13.15),Vector3(-36,0,-13.15),Vector3(-36,0,13.15)]
const ROLE:=[["tuch","cafe","fee3b2","443732"],["brille","local","b18362","494038"],["buero","nacht","33497b","253760"],["tourist","grill","e9b56b","343431"]]
const KIT:=[["kanne","becher","kaffee","strahl"],["kiosk"],["plan","stempel","marke"],["matte","leder","würfel","würfel"]]
const SERVE:=[["brezel","weck","kranz","stück","becher"],[],[],["stöffche","stöffche","handkäs","soss","mandeln"]]
const ROLL:=Vector3(.117,SILL+.011,.716)
# The standing mark is the surveyed neutral position. Each employee steps
# up to their own equipment; the worktop and its fixtures never move.
const STEP_UP:=[.137,.192,.127,.212]
var shop:=0
var visit: Visit
var right: Palm
var left: Palm
var kit: Array[Prop]=[]
var light
var active:=false
var serving: Prop
var greet:=99.
var speech:=99.
var gesture:=""
var lifting:=.0
var _head_turn:=.0
var _period:=.0
var _idle:=.0
var _work:=.0
var _wave:=.0
var _reach:=.0
var _question:=.0
var _nodding:=.0
var _since:=99.
var _near:=false
var _phrase:=""
var _length:=.0
var _rate:=1.
var _stamp:=99.
var _reading:=.0
var _serve:=99.
var _glance:=.0
var _look_hand:=Vector3.INF
var _dice:=.0
var _raise:=.0
var _last_quality:=-1
var _palm:=Vector3.ZERO
var _tilt:=Quaternion.IDENTITY
var _motions:=.0
var _reaction:=0
var _rests: Dictionary={}
var _printed:=false
var _shift:=.0

func open(i: int,round_: Visit,finish) -> void:
    shop=i
    visit=round_
    light=finish
    position=PLACE[i]
    rotation.y=PI if i%2 else .0
    var style: Array=ROLE[i]
    name=Visit.Book.PEOPLE[i]
    setup(style[0],3,1.914+i*1.68)
    blend_arms(true)
    seek(.0)
    right=Palm.new(self,true)
    left=Palm.new(self,false)
    Cloth.new().sew(self,style[1])
    parts.workwear.material_override=light.finish(.81,.0,.87) if shop%3==0 else light.finish(.37,.16,.0)
    var top:=Color(style[2])
    var jeans:=Color(style[3])
    variation(Vector3(top.r,top.g,top.b),Vector3(jeans.r,jeans.g,jeans.b))
    # Keep feet in the neutral stance while the upper body works; the
    # counter completely hides legs from normal viewpoints.
    for j in range(slots.LeftUpLeg,slots.RightToeBase+1): _rests[j]=matrices[j]
    elapsed=duration()*(.08+i*.206)
    _rate=[1.11,.92,.968,.851][i]
    rate=_rate
    _period=[7.3,9.1,10.6,8.94][i]
    _idle=.48+i*1.6
    for part in KIT[i]:
        kit.append(make(part))

func make(piece: String) -> Prop:
    var item:=Prop.new()
    add_child(item)
    item.name=piece.capitalize()
    if piece=="kiosk":
        item.setup("kiosk")
        item.material_override=item.newsprint()
    else:
        item.build(piece)
        var polished:=piece in ["kanne","stempel","kaffee","strahl","stöffche","würfel"]
        item.material_override=light.finish(.22 if polished else .68,.12 if polished else .0,.35 if piece=="matte" else .0)
    item.visibility_range_end=14.
    item.visibility_range_end_margin=1.
    return item

func cue() -> void:
    gesture=visit.gesture
    if not visit.line.is_empty():
        _phrase=visit.line
        _length=clampf(.27+_phrase.length()/(19.*_rate),.88,5.6)
        _reaction=visit.mood
        speech=.0
    if gesture=="serve":
        if serving: serving.queue_free()
        var key: String=SERVE[shop][visit.product] if visit.mode=="receipt" else "tüte"
        serving=make(key)
        serving.visible=false
        _serve=.0
    if gesture=="show" or visit.sound=="stamp":
        _stamp=.0
        _printed=false

func respond(noise: String) -> void:
    if noise=="stamp" or noise=="type":
        _stamp=.0
        _printed=false
    if noise=="dice":
        _dice=.91

func close() -> void:
    speech=99.
    active=false
    _phrase=""
    _serve=99.
    _reaction=0
    if serving:
        serving.queue_free()
        serving=null
    _wave=.0
    _dice=.0
    gesture=""

func quality(level: int) -> void:
    if _last_quality==level: return
    _last_quality=level
    set_detail(level)
    for p in kit: p.visible=level<2
    parts.workwear.visible=level<2
    if level>=2: _palm=Vector3.ZERO

func update(dt: float,viewer: Vector3,distance2: float,busy: bool) -> void:
    var detail:=0 if busy or distance2<45. else (1 if distance2<168. else (2 if distance2<1521. else 3))
    quality(detail)
    if detail>=3: return
    active=busy
    _idle=fposmod(_idle+dt*_rate,_period)
    if detail==2:
        attention=Vector3.INF
        speak=.0
        advance(dt)
        return
    _motions=dt
    var g:=visit.challenge
    var playing:=busy and visit.mode=="play"
    var talking:=busy and speech<_length
    _stamp+=dt
    speech+=dt
    greet+=dt
    _since+=dt
    _serve+=dt
    _dice=maxf(.0,_dice-dt)
    var near:=distance2<19. and to_local(viewer).z>1.3
    if near and not _near and _since>8. and not active:
        greet=.0
        _since=.0
    if active: _since=.0
    _near=near
    var exposing:=playing and shop==3 and g.stage=="player" and g.shaking<=.0
    if active and visit.mode=="result": exposing=true
    var welcome:=_arc(greet,.0,.35,1.02,1.48)
    if busy: welcome=0.
    var answer:=_arc(speech,.0,.33,.51,.93) if talking else .0
    var dip:=_arc(_idle,1.6,2.4,3.55,4.52)
    var flick:=_arc(_stamp,.0,.32,.49,.8)
    var pouring:=playing and shop==0 and g.pouring
    if playing and shop==3 and g.stage=="next": exposing=true
    _raise=move_toward(_raise,1. if exposing else .0,dt*3.1)
    _wave=lerpf(_wave,maxf(welcome,answer if gesture=="hello" else .0),1.-exp(-dt*13.))
    _reach=_arc(_serve,.03,.43,1.06,1.45)
    _question=lerpf(_question,answer if gesture in ["ask","thanks","point"] else .0,1.-exp(-dt*11.))
    var action:=dip if not busy else (.65 if gesture=="show" else .0)
    if shop==1: action=maxf(action,flick*.73 if playing else .0)
    if shop==2: action=maxf(action,flick)
    _work=lerpf(_work,action*(1.-_wave),1.-exp(-dt*6.))
    _reading=lerpf(_reading,1. if shop==1 and busy and visit.mode in ["menu","read","paper","play"] else .0,1.-exp(-dt*5.2))
    lifting=move_toward(lifting,1. if pouring else .0,dt*(2.55 if pouring else 2.1))
    _head_turn=.21*sin(_idle*1.54+shop*2.)*dip
    var looking_away:=playing and shop==3 and g.stage=="willi" and g.tell>0 and g.shaking<=.0
    var effort:=maxf(_reach,maxf(_work,flick))
    var drowse:=maxf(effort,maxf(lifting,smoothstep(.0,.32,_dice)))
    _glance=lerpf(_glance,drowse,1.-exp(-dt*10.4))
    if looking_away and speech<1.38:
        attention=to_global(Vector3(1.48,1.55,1.68))
    elif _glance>.52 and _look_hand.is_finite() and (not talking or pouring or _stamp<.8):
        attention=to_global(_look_hand)
    elif busy or near or welcome>.0:
        attention=viewer
    else:
        attention=to_global(Vector3(sin(clock*.59+shop*2.)*2.7,1.49,4.8))
    # A short pause on consonants and punctuation keeps a long line from
    # reading like a continuous loop. Silent lines do not borrow other voices.
    speak=.0
    if talking and _phrase.length()>0:
        var k:=clampi(floori(speech/_length*_phrase.length()),0,_phrase.length()-1)
        var ch:=_phrase[k].to_lower()
        speak=.08 if ch in " .?!…,–" else (.94 if ch in "aeiouäöüy" else .58)
    var feeling:=_reaction if talking else 0
    smile=.09+welcome*.51+(.23 if active else .0)+(.52 if feeling>0 else .0)+(.24 if looking_away else .0)
    anger=.27 if feeling<0 else .0
    _nodding=.068*answer*sin(speech*8.6)+.047*welcome*sin(greet*8.1)
    _shift=lerpf(_shift,.049*float(shop%2*2-1)*answer,1.-exp(-dt*5.))
    lean=.016*sin(clock*1.6+shop)+_shift
    advance(dt)

func _arc(t: float,a: float,b: float,c: float,d: float) -> float:
    return smoothstep(a,b,t)*(1.-smoothstep(c,d,t))

func _orient(gaze: Vector2,dt: float) -> void:
    if right:
        if _quality<2:
            for j in _rests: matrices[j]=_rests[j]
        for j in matrices.size(): matrices[j].origin.z+=STEP_UP[shop]
    if right and _quality<2:
        var pivot:=matrices[0].origin
        var dip:=.094+.087*_glance+.114*_reach+.015*sin(clock*1.8)
        var turn:=_head_turn*.42+.061*_question-.089*_reach
        if shop==3: dip+=.042
        var axis:=Basis.from_euler(Vector3(dip,turn,.02*cos(_idle*2.2)))
        var transform_:=Transform3D(axis,pivot-axis*pivot)
        for j in range(1,slots.LeftUpLeg): matrices[j]=transform_*matrices[j]
    super._orient(gaze+Vector2(_head_turn,_nodding),dt)

func adjust_pose(_pose: Array[Transform3D]) -> void:
    if not right or kit.is_empty() or _quality>=2: return
    var support:=Vector3(.237,SILL+.028,.59)
    var palm:=Vector3(-.171,SILL+.034,.608)
    var fingers:=Vector3(.34,-.16,.93)
    var inward:=Vector3.DOWN
    var curl:=.14
    match shop:
        0:
            var mug:=Vector3(.086,SILL,.682)
            var pot:=kit[0]
            var tilt:=smoothstep(.0,1.,lifting)
            var rot:=Basis(Vector3.BACK,-1.01*tilt)
            var toward:=mug+Vector3.UP*.248-rot*Prop.SPOUT
            pot.basis=rot
            pot.position=Vector3(-.131,SILL,.674).lerp(toward,tilt)
            pot.position.y+=.025*sin(PI*tilt)
            palm=pot.transform*(Prop.GRIP+Vector3(-.012,.003,-.012))
            fingers=rot*Vector3(.45,.0,.9)
            inward=rot*Vector3(.8,.0,-.3)
            curl=.65
            kit[1].position=mug
            var g:=visit.challenge
            var volume:=g.volume if active and visit.mode in ["play","result"] else .0
            var top:=mug+Vector3.UP*(.012+.104*volume/250.)
            kit[2].visible=volume>0.
            kit[2].position=top
            kit[2].scale=Vector3(lerpf(.79,.99,volume/250.),1.,lerpf(.79,.99,volume/250.))
            kit[3].visible=tilt>.88 and active and g.pouring and g.timer>g.WAIT-.04
            if kit[3].visible:
                var from:=pot.transform*Prop.SPOUT
                kit[3].position=from.lerp(top,.5)
                kit[3].basis=Basis(Quaternion(Vector3.UP,top.direction_to(from))).scaled_local(Vector3(1.,from.distance_to(top),1.))
            support=mug+Vector3(.081,.061,-.03)
            _look_hand=top
        1:
            var lift:=maxf(.83*_work,_reading)*(1.-_reach)
            var fold:=kit[0]
            fold.position=Vector3(-.02,SILL+.002,.641).lerp(Vector3(-.065,height*.729,.595),lift)
            fold.rotation=Vector3(-1.06*lift,.062+.19*lift*sin(clock*1.8),.13*lift*sin(clock*2.03))
            palm=fold.transform*Vector3(-.106,.013,-.012)
            support=fold.transform*Vector3(.109,.015,-.004)
            fingers=fold.basis*Vector3(.61,.0,.71)
            inward=fold.basis*Vector3.DOWN
            curl=.37
            _look_hand=fold.position
        2:
            var form:=Vector3(.082,SILL,.681)
            kit[0].position=form
            var seal:=kit[1]
            var strike:=_arc(_stamp,.0,.42,.61,.97)
            var resting:=Vector3(-.181,SILL,.655)
            var imprint:=form+Vector3(-.029,.023,.001)
            seal.position=resting.lerp(imprint,strike)+Vector3.UP*(.132*sin(PI*strike)+.036*_work*(1.-strike))
            seal.rotation.z=-.106*sin(PI*strike)
            if _stamp>.39 and _stamp<.73: _printed=true
            kit[2].visible=_printed
            kit[2].position=imprint-Vector3.UP*.003
            palm=seal.transform*Vector3(-.029,.088,.002)
            fingers=Vector3(.36,-.16,.85)
            inward=Vector3(1.,-.24,.0)
            curl=.82
            support=form+Vector3(.122,.069,-.051)
            _look_hand=seal.position
        3:
            kit[0].position=ROLL-Vector3.UP*.011
            var lid:=kit[1]
            var shaking:=_arc(.91-_dice,.0,.21,.65,.91)
            var angle:=clock*33.
            var lift:=smoothstep(.0,1.,_raise)*(1.-shaking)
            var wave:=Vector3(.047*sin(angle),.22+.041*cos(angle),-.123+.033*sin(angle*.5))
            lid.position=ROLL+wave*shaking+Vector3(-.181,.194,-.127)*lift
            lid.rotation=Vector3(.61*shaking,.0,.34*shaking*sin(angle)-.27*lift)
            var g:=visit.challenge
            for i in 2:
                var die:=kit[i+2]
                var side:=i*2.-1.
                var value: int=g.dice[i]
                die.visible=lift>.13 and active and visit.mode in ["play","result"] and g.shaking<=.0
                if die.visible:
                    var flight:=1.-smoothstep(.14,.97,lift)
                    var spin:=Basis(Vector3(1.,.51,side*.6).normalized(),flight*side*PI)
                    die.basis=spin*Basis(Vector3.UP,.23+side*.41)*Basis.from_euler(Prop.FACES[value-1]).transposed()
                    # The supporting corner of a rolling cube changes from
                    # face to edge. Keep its lowest point on or above the mat.
                    var foot:=.015*(absf(die.basis.x.y)+absf(die.basis.y.y)+absf(die.basis.z.y))
                    var bounce:=.015*absf(sin(flight*TAU))*flight
                    die.position=ROLL+Vector3((.025+.016*flight)*side,foot+bounce,.014*side-.043*flight)
            palm=lid.transform*Vector3(-.058,.092,-.005)
            fingers=lid.basis*Vector3(.22,-.19,.96)
            inward=lid.basis.x
            curl=.57
            support=Vector3(.301,SILL+.067,.617)
            _look_hand=lid.position
    right.reach(self,palm,fingers,inward,1.,curl)
    var direction:=Vector3(-.23,-.16,.91)
    var normal:=Vector3.DOWN
    var grip:=.11
    if shop==0 and _reach<.01:
        normal=Vector3.LEFT
        grip=.45
    if shop==1:
        direction=kit[0].basis*Vector3(-.61,.0,.71)
        normal=-kit[0].basis.y
        grip=.31
    if _wave>.001:
        var target:=Vector3(.343+.066*sin(clock*13.),height*.84,.32)
        var fingers_up:=Vector3(.32*sin(clock*12.),1.,.04)
        var facing:=Vector3.BACK
        match shop:
            1:
                # Eddi nudges the frame with his knuckle before looking up.
                var axis: Basis=(matrices[5].basis*model.inverse[5].basis).orthonormalized()
                target=matrices[5]*model.eye_center+axis*Vector3(.112,-.039,.044)
                fingers_up=axis*Vector3(-.25,.84,-.32)
                facing=-axis.x
            2:
                target=Vector3(.271,height*.723,.472)
                fingers_up=Vector3(-.032,.33,.84)
                facing=Vector3.UP
            3:
                target=Vector3(.39,height*.81+.024*sin(clock*9.),.367)
                fingers_up=Vector3(.39,.89,.16)
        support=support.lerp(target,_wave)
        direction=direction.lerp(fingers_up,_wave)
        normal=normal.lerp(facing,_wave)
        grip*=1.-_wave
    if _question>.001:
        var point:=gesture=="point"
        var place:=Vector3(.38 if point else .21,height*.74,.43)
        var cue:=Vector3(.91,.17,.1) if point else Vector3(-.45,.31,.81)
        if point and shop==2 and visit.mode=="info":
            if visit.product==0:
                place=Vector3(-.08,height*.743,.521)
                cue=Vector3(-.94,.09,.13)
            elif visit.product>=2:
                place=Vector3(.14,height*.727,.586)
                cue=Vector3(.0,.13,.98)
        support=support.lerp(place,_question)
        direction=direction.lerp(cue,_question)
        normal=normal.lerp(Vector3(.3,.87,.0),_question)
        grip*=1.-_question
    if serving:
        if _serve>3.9:
            serving.queue_free()
            serving=null
        else:
            var rise:=smoothstep(.0,.48,_serve)
            var send:=smoothstep(.48,1.17,_serve)
            var slide:=1.-pow(1.-smoothstep(.68,1.41,_serve),1.61)
            var x:=.336 if shop!=3 else .357
            var z:=.36+.212*send+.636*slide
            var y:=SILL-.22*(1.-rise)+.127*rise*(1.-send)
            serving.position=Vector3(x,y,z)
            serving.visible=_serve>.1
            _look_hand=serving.position
            support=support.lerp(Vector3(x,y-.021+.044*send,minf(.741,z-.035)),_reach)
            normal=normal.lerp(Vector3(.0,1.,.2),_reach)
            direction=direction.lerp(Vector3(-.26,.15,.86),_reach)
    # Limit rotation on the way from a cup grip into an open-palm greeting.
    # This avoids flips when the interpolated finger and palm normals align.
    var zdir:=direction.normalized()
    var xdir:=zdir.cross(normal)
    if xdir.length_squared()>.0001:
        xdir=xdir.normalized()
        var goal:=Basis(xdir,zdir.cross(xdir),zdir).get_rotation_quaternion()
        var length:=_tilt.angle_to(goal)
        _tilt=goal if _palm==Vector3.ZERO or length<.001 else _tilt.slerp(goal,minf(1.,_motions*11.3/length)).normalized()
    _palm=_palm.move_toward(support,_motions*3.1) if _palm!=Vector3.ZERO else support
    left.reach(self,_palm,Basis(_tilt).z,-Basis(_tilt).y,1.,grip)
