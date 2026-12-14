extends RefCounted
## When a pair of regulars catch each other's eye, they can step out for a
## few bars themselves. They make room immediately if somebody walks in.
const Guest=preload("res://club/parkett_gast.gd")
const Pair=preload("res://club/parkett_paar.gd")
var first: Guest
var second: Guest
var meetings:=0
var _pair:=Pair.new()
var _wait:=1.52
var _elapsed:=.0
var _start:=INF
var _anchor:=Vector3.ZERO
var _other:=Vector3.ZERO
var _yaw:=.0
var _linked:=false

func release(delay: float) -> void:
    if first:
        for actor: Guest in [first,second]:
            if _linked:
                Pair.release_pose(actor)
            actor.take_place()
            actor.attention=Vector3.INF
            actor.speak=.0
            actor.reaction=1.27 if _linked else .0
            actor.play("laugh" if _linked else "listen",.32,.93,true)
        first=null
        second=null
    _wait=delay
    _linked=false

func involved(person: Guest) -> bool:
    return person!=null and (person==first or person==second)

func _find(room,viewer: Vector3,picked: Guest,dancing: Guest) -> void:
    var best:=4.75
    for a: Guest in room.people:
        if a==picked or a==dancing or a.step_aside>.0 or a.aside>.0 or a.rest>.0 or a.position.distance_squared_to(viewer)<2.1:
            continue
        for b: Guest in room.people:
            if b.number<=a.number or b==picked or b==dancing or b.step_aside>.0 or b.aside>.0 or b.rest>.0 or b.position.distance_squared_to(viewer)<2.1:
                continue
            if signf(a.position.x)!=signf(b.position.x):
                continue
            var cost:=a.position.distance_to(b.position)+.28*absf(a.position.z-3.1)
            if (a.number+meetings)%2==1:
                cost-=.73
            if cost>=best or not room._clear_path(a.position,b.position,.32):
                continue
            var axis:=a.position.direction_to(b.position)
            var middle:=a.position.lerp(b.position,.5)
            if middle.distance_squared_to(viewer)<2.94 or absf(middle.x)<1.17:
                continue
            if dancing and middle.distance_squared_to(dancing.position)<2.9:
                continue
            best=cost
            first=a
            second=b
            _anchor=middle-axis*.407
            _other=middle+axis*.407
            _yaw=atan2(axis.x,axis.z)
    if first:
        meetings+=1
        _elapsed=.0
        _start=INF
        first.play("nod",.27)
        second.play("talk2",.28)
    else:
        _wait=.84

func tick(room,dt: float,beat: float,viewer: Vector3,picked: Guest,dancing: Guest,pulse: float,busy: bool) -> void:
    if busy or room.ripple>=.0 or involved(dancing):
        release(2.2)
        return
    if not first:
        _wait-=dt
        if _wait<=.0:
            _find(room,viewer,picked,dancing)
        return
    if minf(viewer.distance_to(_anchor),viewer.distance_to(_other))<1.02 or (dancing and minf(dancing.position.distance_to(_anchor),dancing.position.distance_to(_other))<.97):
        release(2.5)
        return
    _elapsed+=dt
    if not _linked:
        if _elapsed>3.7:
            release(2.1)
            return
        first.walk_to(dt,_anchor,_other,true)
        second.walk_to(dt,_other,_anchor,true)
        if _elapsed>.43 and first.position.distance_to(_anchor)<.055 and second.position.distance_to(_other)<.055:
            for g: Guest in [first,second]:
                g.take_place()
                g.play("dance2",.33,.975 if g==first else .934,true)
            _linked=true
            _start=beat
    var ticks:=beat-_start if _linked else .0
    if ticks>16.:
        release(3.21+fposmod(meetings*2.39,3.8))
        return
    var turn:=Pair.turn(clampf((ticks-3.)/4.,.0,1.))
    var follow:=Pair.turn(clampf((ticks-10.)/4.,.0,1.))
    if _linked:
        var w:=smoothstep(.0,.9,ticks)
        first.rotation.y=lerp_angle(first.rotation.y,_yaw-follow,maxf(.19,w))
        second.rotation.y=lerp_angle(second.rotation.y,_yaw+PI+turn,maxf(.19,w))
    for g: Guest in [first,second]:
        var friend:=second if g==first else first
        g.set_detail(0 if g.global_position.distance_squared_to(room.club.game.camera.global_position)<29. else 1)
        g.attention=friend.eyes_world()
        g.smile=.58+.24*cos(beat*.89+g.number)
        g.speak=.0 if _linked or g==first else .64
        g.advance(dt,true)
    if _linked:
        var move:=Pair.TURN if ticks<8. else Pair.FOLLOW
        var now:=clampf((ticks-(3. if move==Pair.TURN else 10.))/4.,.0,1.)
        _pair.pose(first,second,beat,Pair.envelope(ticks,.0,1.,15.,16.),move,now)
    first.bracelet(pulse,first==picked)
    second.bracelet(pulse,second==picked)

