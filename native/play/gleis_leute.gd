extends Node3D
## On this stage local +Z is the exit. The middle of the room always stays
## open, even when a regular leaves the counter to play or comes back.
const Venue=preload("res://kneipe/kneipe.gd")
const Human=preload("res://humans/human.gd")
const Glass=preload("res://play/gleis_glas.gd")
const Badge=preload("res://play/gleis_abzeichen.gd")
const Style=preload("res://play/nachtleben_stil.gd")
const HOST:="Armin"
const LEFT:="Kalle"
const RIGHT:="Rita"
const DANCER:="Neda"
const PORTER:="Cem"
const TABLE:="Gitti"
const TABLE2:="Bülent"
const PEOPLE:={
    HOST:["bouncer",51,"Wirt","wirt","ebd9ce","628091"],
    LEFT:["rentner",66,"Rangierer a. D.","stammgast","9bc2c3","7a6b63"],
    RIGHT:["buero",43,"Hausmeisterin","gast","ef9057","46536b"],
    DANCER:["gruen",32,"Tontechnikerin","fenster","f6be98","806a75"],
    PORTER:["brille",45,"Nachtportier","freund","93c1d9","7c9264"],
    TABLE:["oma",63,"Taxifahrerin",0,"ddb2a7","918677"],
    TABLE2:["leder",48,"Koch",1,"a6b5db","626983"]
}
const REST:={
    HOST:["stand","think","stand","listen"],
    LEFT:["talk2","arms_crossed","shrug","stand","listen"],
    RIGHT:["hands_hips","talk","listen","think","talk2"],
    DANCER:["listen","talk2","laugh","stand","talk"],
    PORTER:["talk","nod","think","listen","stand"]
}
const MATE:={HOST:LEFT,LEFT:HOST,RIGHT:HOST,DANCER:PORTER,PORTER:DANCER,TABLE:TABLE2,TABLE2:TABLE}
const DOUBLE:="Doppel"
const LANE:=Vector2(3.14,-6.93)
const SECOND:=Vector2(1.94,-6.42)
const PATH_Z:=-6.38

class Guest extends "res://humans/human.gd":
    var first: String
    var seated:=false
    var home: Vector2
    var facing:=.0
    var phase:=.0
    var wish:=Vector2.INF
    var way:=Vector2.INF
    var walking:=.0
    var speech:=.0
    var interest:=.0
    var gesture:=""
    var action:=.0
    var gaze:=Vector3.INF
    var cup: Glass
    var block: StaticBody3D
    var sample_time:=.0
    var resting:=0
    var next_idle:=.0
    var idle_clip:="stand"
    var linger:=.0

    func spot() -> Vector2:
        return Vector2(position.x,position.z)

    func move_to(target: Vector2) -> void:
        if wish==target:
            return
        wish=target
        way=Vector2.INF
        # Both routes go in front of the projecting brass rail and stools.
        if first in [LEFT,RIGHT] and absf(spot().x-wish.x)>.67:
            way=Vector2(spot().x,PATH_Z) if position.z<PATH_Z-.24 else Vector2(wish.x,PATH_Z)
        linger=.0

    func raise_glass(ink: Color) -> void:
        if not cup:
            cup=Glass.new()
            add_child(cup)
        cup.kind("sauer" if first==LEFT else "limo")
        cup.serve(ink)

    func point(at: Vector3,duration: float) -> void:
        gaze=at
        interest=duration

    func react(what: String,duration: float,talk:=.0) -> void:
        gesture=what
        action=duration
        speech=talk

var folks: Dictionary={}
var present: Array=[]
var on:=false
var clock:=.0
var venue: Venue
var _near_bar:=false
var _panic:=false
var _pin:=Badge.new()

func _costume(h: Guest) -> void:
    if h.first==HOST:
        h.add_child(_pin)
    elif h.first in [DANCER,RIGHT]:
        # Shared ear landmarks for these two meshes. Custom metals, stones
        # and diameters. Keep the resident's own face and its shader.
        var neda:=h.first==DANCER
        var earring:=Style.new()
        var fit: Array=Style.FITS["Sina" if neda else "Mira"].duplicate()
        fit[2]=.023 if neda else .014
        fit[3]="f4cc79" if neda else "dbecfa"
        fit[4]="4ce1c3" if neda else "dc5749"
        earring.actor=h
        earring._applied=true
        h.add_child(earring)
        earring._build(fit)
        earring._process(.0)

func setup(room) -> void:
    venue=room
    global_transform=room.global_transform
    for id: String in PEOPLE:
        var row: Array=PEOPLE[id]
        var h:=Guest.new()
        h.first=id
        h.name=id
        h.phase=folks.size()*1.637
        h.next_idle=h.phase*.47+1.
        folks[id]=h
        add_child(h)
        h.setup(row[0],3,h.phase)
        h.blend_arms(true)
        h.variation(_tint(row[4]),_tint(row[5]))
        _costume(h)
        h.seated=row[3] is int
        if h.seated:
            var seat: Dictionary=venue.booths[row[3]]
            h.global_position=seat.point+Vector3.UP*(seat.seat-.46)
            h.rotation.y=seat.yaw-venue.rotation.y
            h.idle_clip="sit"
            if id==TABLE2:
                h.position.y-=.051
                h.rotation.y-=.13
                h.position.x+=.094
        else:
            h.global_position=venue.spots[row[3]]
            var angle: float={HOST:.0,LEFT:2.55,RIGHT:-2.47,DANCER:2.21,PORTER:-.78}[id]
            h.rotation.y=angle
            if id!=HOST:
                h.block=StaticBody3D.new()
                h.block.collision_layer=0
                h.block.collision_mask=0
                var capsule:=CollisionShape3D.new()
                var shape:=CapsuleShape3D.new()
                shape.radius=.237
                shape.height=h.height-.09
                capsule.shape=shape
                capsule.position.y=shape.height*.5
                h.block.add_child(capsule)
                h.add_child(h.block)
        h.facing=h.rotation.y
        h.home=h.spot()
        h.move_to(h.home)
        h.play(h.idle_clip,.0,.884,true)
        h.elapsed=fposmod(h.phase,h.duration())

func _tint(rgb: String) -> Vector3:
    var c:=Color(rgb)
    return Vector3(c.r,c.g,c.b)

func guest(id: String) -> Guest:
    return folks[id]

func focus(id: String) -> Vector3:
    var h:=guest(id)
    return h.joint("Head")+Vector3.UP*.067

func speak(id: String,words: String,pose: String,player: Vector3) -> void:
    var h:=guest(id)
    var length:=clampf(.27+words.length()*.048,.85,3.8)
    h.react(pose,minf(4.1,length+.47),length)
    h.point(player,length+1.15)
    for name_: String in folks:
        var other:=guest(name_)
        if other!=h and other.speech<=.0 and h.position.distance_squared_to(other.position)<9.:
            other.point(focus(id),minf(length+.53,2.7))

func toast() -> void:
    for id: String in [LEFT,RIGHT]:
        var h:=guest(id)
        h.react("drink",2.32)
        h.raise_glass(Color("d5842c") if id==LEFT else Color("f5c549"))

func panic() -> void:
    for h: Guest in folks.values():
        h.react("startle",.99+h.phase*.038)
        h.interest=.0
        if h.cup: h.cup.reset()

func sleep() -> void:
    if not on:
        return
    present.clear()
    _pin.hide()
    on=false
    for h: Guest in folks.values():
        h.set_detail(3)
        if h.block:
            h.block.collision_layer=0
        if h.cup:
            h.cup.reset()
        h.position=Vector3(h.home.x,h.position.y,h.home.y)
        h.rotation.y=h.facing
        h.wish=h.home
        h.way=Vector2.INF
        h.walking=.0
        h.action=.0
        h.speech=.0
        h.interest=.0
        h.attention=Vector3.INF
        h.play(h.idle_clip,.0,.9,true)

func _route(h: Guest,player: Vector2,dt: float) -> float:
    var p:=h.spot()
    var dest:=h.way if h.way.is_finite() else h.wish
    var to:=dest-p
    var d:=to.length()
    if d<.087 and h.way.is_finite():
        h.way=Vector2(h.wish.x,PATH_Z) if absf(h.way.x-h.wish.x)>.16 else Vector2.INF
    var aim:=atan2(to.x,to.y)
    var error:=absf(angle_difference(h.rotation.y,aim))
    var pace: float=1.27 if h.first in [HOST,DANCER,RIGHT] else 1.106
    var speed:=minf(pace,d*4.4) if d>.035 else .0
    if error>1.3: speed*=.23
    var offset:=player-p
    if h.first!=HOST and offset.length_squared()<.91 and offset.dot(to)>.0:
        speed*=smoothstep(.59,.87,offset.length())
        h.linger+=dt
    else:
        h.linger=.0
    h.walking=move_toward(h.walking,speed,dt*4.7)
    if d>.013 and h.walking>.008:
        var step:=to.normalized()*minf(h.walking*dt,d)
        if h.first==HOST or step.dot(offset)<=.0 or (offset-step).length()>.57:
            h.position+=Vector3(step.x,.0,step.y)
    return aim if d>.037 else INF

func _act(h: Guest,dt: float,player: Vector3,eye: Vector3,talking: String,rival: String,dancing: bool,beat: float) -> void:
    h.action=maxf(.0,h.action-dt)
    h.speech=maxf(.0,h.speech-dt)
    h.interest=maxf(.0,h.interest-dt)
    var id:=h.first
    var dist:=player.distance_squared_to(h.global_position)
    var guest_pos:=to_local(player)
    var at:=Vector2(guest_pos.x,guest_pos.z)
    var chosen:=talking==id
    var live:=id==DANCER and dancing
    var match_play:=id==rival or (rival==DOUBLE and id in [LEFT,RIGHT])
    if not h.seated:
        if id==HOST:
            var shift:=fposmod(clock,27.5)
            var counter:=.0
            if not _near_bar and not chosen:
                if shift>7.5 and shift<14.: counter=-1.52
                elif shift>19.5: counter=1.63
            elif chosen:
                counter=-2.59 if at.x< -2.31 else .0
            else:
                counter=clampf(at.x,-2.59,1.67)
            h.move_to(Vector2(counter,h.home.y+(.234 if chosen else .0)))
        elif live:
            var near:=Vector2(clampf(at.x-1.42,.84,2.37),clampf(at.y,-5.17,-3.39))
            if h.wish==h.home or near.distance_squared_to(h.wish)>.19:
                h.move_to(near)
        elif match_play:
            h.move_to(SECOND if rival==DOUBLE and id==LEFT else LANE)
        elif not (id==DANCER and chosen and on_floor()):
            # Stay with the partner for the answer at the end of the record.
            h.move_to(h.home)

    var looking: Vector3=focus(MATE[id])
    var watching:=chosen or (not match_play and dist<3.12 and sin(clock*.88+h.phase)>.22)
    if watching or _panic or live:
        looking=eye
    elif match_play or (id==HOST and rival!=""):
        looking=venue.to_global(venue.DART_CENTER)
    elif h.interest>.0:
        looking=h.gaze
    elif h.seated:
        looking=focus(MATE[id])
    elif id==HOST and _near_bar:
        looking=eye
    elif not chosen and sin(clock*.52+h.phase)>.72:
        looking=room_target(id)
    h.attention=looking
    if clock>=h.next_idle:
        h.next_idle=clock+2.6+1.76*(1.+cos(clock*1.43+h.phase))
        h.resting+=1
        if not h.seated:
            var pool: Array=REST[id]
            h.idle_clip=pool[h.resting%pool.size()]
    var clip:=h.idle_clip
    var tempo:=.9+.068*cos(h.phase)
    var direction:=INF
    var old_yaw:=h.rotation.y
    if not h.seated:
        if not _panic:
            direction=_route(h,at,dt)
        else:
            h.walking=.0
        var target:=h.facing
        var gaze:=to_local(looking)-h.position
        var to_face:=atan2(gaze.x,gaze.z)
        if direction!=INF:
            target=direction
        elif id==HOST:
            target=clampf(wrapf(to_face,-PI,PI),-1.18,1.18)
        elif live or chosen or match_play or watching or _panic or h.interest>.0:
            target=to_face
        elif not h.seated:
            target=h.facing+clampf(angle_difference(h.facing,to_face),-.49,.49)
        h.rotation.y=rotate_toward(old_yaw,target,dt*(5.6 if h.walking>.2 else 3.65))
        if h.walking>.126:
            clip="walk" if id!=LEFT else "oldwalk"
            tempo=clampf(h.walking/maxf(.53,h.natural_speed(clip)),.45,1.33)
        elif h.action>.0:
            clip=h.gesture
            tempo=1.
        elif _panic:
            clip="hands_up" if id in [PORTER,LEFT] else "crouch"
        elif live or (beat>=.0 and id==DANCER and not chosen and h.wish==h.home):
            clip="dance2" if int(beat/8.)%2==0 else "dance"
            tempo=1.03 if live else .84
        elif chosen or match_play:
            clip="listen" if not match_play else "think"
        elif dancing and id in [PORTER,RIGHT] and fposmod(beat+h.phase,9.)<3.:
            clip="clap"
        elif beat>.0 and id==PORTER and not watching and fposmod(beat,24.)>13.:
            clip="dance"
        if h.walking>.14 or h.hold:
            var stride:=Vector3(.0,.0,h.walking)
            h.locomotion(dt,stride,angle_difference(old_yaw,h.rotation.y)/maxf(.001,dt),stride,h.walking>.14)
    h.speak=.75 if h.speech>.0 else (.51 if (clip in ["talk","talk2"] or (h.seated and ((sin(clock*1.09)>0.)==(id==TABLE)))) and not _panic and not chosen else .0)
    h.smile=.0 if _panic else (.55 if live or h.gesture=="laugh" and h.action>.0 else .13+.108*sin(clock*1.2+h.phase))
    h.fear=.86 if _panic else .0
    var next_take:=h.clip!=clip
    h.play(clip,.31 if h.walking<.1 else .185,tempo)
    if next_take and clip.begins_with("dance"):
        h.elapsed=(2.18 if int(beat)%3==0 else 8.82) if clip=="dance" else 7.47

func on_floor() -> bool:
    var h:=guest(DANCER)
    return h.wish!=h.home and h.position.z< -3.

func room_target(id: String) -> Vector3:
    var mark: Vector3=venue.spots["bar" if id in [PORTER,DANCER] else "jukebox"]
    return mark+Vector3.UP*1.28

func tick(dt: float,game,talking: String,rival: String,dancing: bool,beat: float,alert: bool) -> void:
    present.clear()
    var player: Vector3=game.player.global_position
    var camera: Camera3D=game.camera
    var p:=venue.to_local(player)
    var eye: Vector3=game.player.avatar.joint("Head")+Vector3.UP*.057
    _near_bar=p.z< -6.21 and absf(p.x)<2.9
    _panic=alert
    clock+=dt
    on=true
    for id: String in folks:
        var h:=guest(id)
        var sq:=camera.global_position.distance_squared_to(h.global_position)
        var full:=sq<20. or (id==talking or id==rival) or h.action>.0 or dancing and id==DANCER
        var detail:=0 if sq<152. or full else 2
        var was:=h._quality
        h.set_detail(detail)
        if h.block and h.block.collision_layer==0 and h.global_position.distance_squared_to(player)>.343:
            h.block.collision_layer=4
        if sq<182.:
            present.append(h)
        h.sample_time+=dt
        var delay:=.0 if full else (1./30. if sq<82. else .079)
        if camera.is_position_behind(h.global_position) and not full: delay=.11
        if h.sample_time+.0001<delay and was==detail:
            continue
        _act(h,h.sample_time,player,eye,talking,rival,dancing,beat)
        h.advance(h.sample_time)
        if id==HOST: _pin.fit(h)
        if h.cup and h.cup.sip>=.0:
            h.cup.advance(h.sample_time,h)
        h.sample_time=.0
