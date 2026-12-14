extends RefCounted
## A short stop on a longer walk. Nobody is spawned, attached to the tram,
## teleported through a door, assigned a new destination or marked busy.
## The usual avoidance, integration, locomotion and input all stay active.
const Person=preload("res://street/leben_person.gd")
const Everyday=preload("res://street/leben_alltag.gd")
const Avoid=preload("res://street/leben_abstand.gd")
const Tram=preload("res://world/tram.gd")
const Ways=preload("res://street/leben_wege.gd")

# Matching tram-kasten.mjs. Only one side opens. In the trailing car both
# the car frame and the door side are reversed. Distances below are measured
# from the track centre, never from the player or the camera.
const END_DOOR:=-2.094
const WIDTH:=1.20
const MIN_GAP:=2.04
const WAIT:=.31
const GATES:=[1,0,2]
# The walking field predates these street fixtures on the east platform.
# Measured bases from the Schindler forecourt, including half body width.
const POSTS:=[
    Vector2(-788.57,105.67),Vector2(-781.42,120.54),
    Vector2(-774.81,129.87),Vector2(-789.26,102.16)
]

class Gate:
    var center: Vector2
    var along: Vector2
    var out: Vector2

    func spot(x: float,z: float) -> Vector2:
        return center+out*x+along*z

class Visit:
    var walker: Person
    var gate: int
    var hand: float
    var greet: bool
    var started: float
    var reaction: float
    var seen:=.0
    var settled:=.0
    var best:=INF
    var stalled:=.0
    var closing:=false
    var waiting:=false
    var original_idle: String
    var original_rest: float
    var initial_stop: Ways.Stop
    var own_idle: String

var _line: Tram
var _gates: Array[Gate]=[]
var _visits: Dictionary={}
var _spent: Dictionary={}
var _look: Dictionary={}
var _timer:=.0
var _last_s:=-INF
var _used:=0
var _greeted:=false
var _watchers:=0

static func _xz(p: Vector3) -> Vector2:
    return Vector2(p.x,p.z)

func _stops() -> void:
    var a:=_line.point_at(_line.halt-2.68)
    var b:=_line.point_at(_line.halt+2.68)
    var middle:=(a+b)*.5
    var axis:=a.direction_to(b)
    for i in 3:
        var g:=Gate.new()
        if i==1:
            g.center=_xz(middle)
            g.along=_xz(axis)
        else:
            var direction:=1. if i==0 else -1.
            var joint:=middle+axis*(direction*Tram.HINGE)
            var outer:=_line.point_at(_line.halt+direction*Tram.OUTER_PIVOT)
            var head:=joint.direction_to(outer)
            g.center=_xz(joint+head*(Tram.END_CENTRE+END_DOOR))
            g.along=_xz(head)*direction
        g.out=Vector2(-g.along.y,g.along.x)
        _gates.append(g)

static func _free(p: Person) -> bool:
    return not (p.busy or p.down or p.eliminated or p.robbed or p.partner or p.follows or
        p.flee_time>.0 or p.joined>.0 or p.crossing>.0 or p.is_queued_for_deletion() or not p.visible)

static func _release(v: Visit,time: float) -> void:
    var p:=v.walker
    if not is_instance_valid(p) or p.is_queued_for_deletion():
        return
    if p.rest==WAIT:
        p.rest=maxf(.0,v.original_rest-(time-v.started)) if p.target==v.initial_stop else .0
    if p.idle==v.own_idle:
        p.idle=v.original_idle
    if not p.busy and not p.partner and p.flee_time<=.0:
        p.think_time=.0
        p.happy=.0
        p.talking=.0

func _reset(time: float) -> void:
    for v: Visit in _visits.values():
        _release(v,time)
    _line=null
    _visits.clear()
    _look.clear()
    _spent.clear()
    _gates.clear()
    _timer=.0
    _last_s=-INF
    _used=0
    _greeted=false
    _watchers=0

static func _walkable(a: Vector2,b: Vector2,life: Everyday) -> bool:
    if b.distance_squared_to(life.player)<1.50 or not life.ways.clear(a,b,7,false):
        return false
    for pole: Vector2 in POSTS:
        if pole.distance_squared_to(Geometry2D.get_closest_point_to_segment(pole,a,b))<.55:
            return false
    return true

static func _wait(g: Gate,hand: float,phase: float) -> Vector2:
    return g.spot(2.94+.23*sin(phase),hand*(1.71+.20*cos(phase)))

static func _closer(g: Gate,hand: float,phase: float) -> Vector2:
    # Leave the central 1.4 metres free even when both leaves have retracted.
    return g.spot(2.28+.11*cos(phase),hand*(1.26+.09*sin(phase)))

func _select(people: Array,life: Everyday,index: int) -> void:
    var g:=_gates[index]
    var best:=INF
    var chosen: Person
    var hand:=.0
    for p: Person in people:
        var diff:=p.pos-g.center
        if diff.length_squared()>91. or _spent.has(p.uid) or diff.dot(g.out)<MIN_GAP:
            continue
        if not _free(p) or p.distance<1.38 or p.style=="sport" or p.gait in ["phonewalk","textwalk"]:
            continue
        var station:=p.target!=null and p.target.kind=="station"
        if p.rest>.0 and not station or p.target==null or p.target.owner!=p.uid:
            continue
        var side:=1. if diff.dot(g.along)>.0 else -1.
        var wait:=_wait(g,side,p.phase)
        var closer:=_closer(g,side,p.phase)
        var delta:=wait-p.pos
        var d:=delta.length()
        var alignment:=p.motion.normalized().dot(delta.normalized())
        if d>5.3 or (alignment<-.64 and d>1.82 and not station):
            continue
        var score:=d-.94*alignment-(2.53 if station else .0)+absf(p.off_angle)
        if score>=best or not _walkable(p.pos,wait,life) or not _walkable(wait,closer,life):
            continue
        var clear:=true
        for other: Person in p.neighbours:
            if other.pos.distance_squared_to(wait)<.91 and (other.rest>.0 or other.down or other.busy):
                clear=false
                break
        if not clear:
            continue
        for other: Visit in _visits.values():
            if other.walker.person_id==p.person_id:
                clear=false
                break
        if clear:
            chosen=p
            hand=side
            best=score
    if not chosen:
        return
    var v:=Visit.new()
    v.walker=chosen
    v.gate=index
    v.hand=hand
    v.started=life.time
    v.reaction=.30+.81*fposmod(chosen.phase*.518,1.)
    v.greet=not _greeted
    _greeted=true
    v.original_idle=chosen.idle
    v.original_rest=chosen.rest
    v.initial_stop=chosen.target
    _visits[chosen.uid]=v
    _spent[chosen.uid]=true
    _used|=1<<index

func _watch(people: Array,life: Everyday) -> void:
    # A couple of walkers track the moving line display with their eyes.
    # Their normal decision always runs and still handles player glances.
    var nose:=_xz(_line.point_at(_line.s+14.76))
    for p: Person in people:
        if _watchers>=3:
            return
        var delta:=nose-p.pos
        if delta.length_squared()>118. or delta.length_squared()<7. or _spent.has(p.uid):
            continue
        if not _free(p) or p.avatar.clip in ["phone","text","phonewalk","textwalk","photo"]:
            continue
        if p.distance<2.1 or p.glance>.0 or p.interest>.0 or p.facing.dot(delta.normalized())<.19:
            continue
        if not life.ways.clear(p.pos,nose,2):
            continue
        _look[p.uid]=life.time+.84+.42*fposmod(p.phase*.72,1.)
        _watchers+=1
        _spent[p.uid]=true

func tick(dt: float,tram: Node3D,people: Array,life: Everyday) -> void:
    if not tram:
        if _line!=null:
            _reset(life.time)
        return
    var train:=tram as Tram
    if not train or train.phase==Tram.Phase.INTERVAL or train.s<train.halt-33. or train.s>train.halt+22. or life.player.distance_squared_to(_xz(train.point_at(train.halt)))>79.*79.:
        if _line!=null:
            _reset(life.time)
        return
    if train!=_line or train.s<_last_s-.75:
        _reset(life.time)
        _line=train
        _stops()
    _last_s=train.s
    _timer-=dt
    if _timer>.0:
        return
    _timer=.37
    for uid in _visits.keys():
        var v: Visit=_visits[uid]
        var p:=v.walker
        if not is_instance_valid(p) or not _free(p) or p not in people or p.target!=v.initial_stop:
            _release(v,life.time)
            _visits.erase(uid)
    if train.phase==Tram.Phase.INBOUND or train.phase==Tram.Phase.PLATFORM and train._timer<1.6:
        for index: int in GATES:
            if (_used&(1<<index))==0:
                _select(people,life,index)
    if train.phase!=Tram.Phase.PLATFORM and _watchers<3:
        _watch(people,life)

func _perform(p: Person,v: Visit,life: Everyday,dt: float) -> bool:
    var g:=_gates[v.gate]
    var age:=life.time-v.started
    if not _free(p) or p.target!=v.initial_stop or age>21. or p.distance<1.05 or v.stalled>2.65:
        return false
    var at_stop:=_line.phase==Tram.Phase.PLATFORM
    if _line.phase==Tram.Phase.OUTBOUND or (at_stop and _line._timer>=9.67):
        return false
    var off:=(p.pos-g.center).dot(g.out)
    if off<1.81 or off>9.:
        return false
    # The driver is still braking, or somebody is getting off. Stay beside
    # the opening, reduce the stride first, turn the gaze before the torso.
    if at_stop and _line.doors>.96 and _line._timer>1.94+v.reaction and not v.closing:
        if not v.waiting and _line._timer>4.44:
            return false
        v.closing=true
        v.best=INF
        v.stalled=.0
    var where:=_closer(g,v.hand,p.phase) if v.closing else _wait(g,v.hand,p.phase)
    var shift:=where-p.pos
    var gap:=shift.length()
    if gap<v.best-.13 or gap<.47:
        v.best=gap
        v.stalled=.0
    else:
        v.stalled+=dt
    if gap>.44 and not _walkable(p.pos,where,life):
        return false
    var stopped:=gap<.25 or (gap<.46 and p.motion.length_squared()<.04)
    if not v.closing and stopped:
        v.waiting=true
    if v.closing and stopped:
        v.settled+=dt
    if v.settled>minf(4.95,p.avatar.duration("wave")+.78) or age>15. and not at_stop:
        return false

    p.wish=Vector2.ZERO
    p.rest=WAIT
    var eye:=g.center
    if not at_stop:
        eye=_xz(_line.point_at(minf(_line.s+14.2,_line.halt+8.1)))
    elif not v.closing:
        eye=g.spot(WIDTH,.45*v.hand)
    var face:=p.pos.direction_to(eye)
    if not stopped:
        var speed:=minf(1.43,p.speed)*(1.+sin(life.time+p.phase)*.045)
        if v.closing:
            speed=minf(speed,.86)
        p.wish=shift.normalized()*minf(speed,sqrt(maxf(.0,(gap-.18)*3.9)))
        if gap>1.14:
            face=p.wish.normalized()
    p.facing=face
    p.course=Avoid.choose(p,life.ways,life.player,life.player_speed)
    if off<MIN_GAP+.16:
        p.course+=g.out*maxf(.0,(MIN_GAP-off)*2.-p.course.dot(g.out))
    life._clearance(p)
    var gaze:=eye-p.pos
    var turn:=angle_difference(p.rotation.y,atan2(gaze.x,gaze.y))
    var pitch:=-.085 if not at_stop else .035
    var yaw:=clampf(turn,-.71,.71)*.81
    var idle:="stand"
    var warm:=.0
    if stopped:
        if v.closing:
            if v.greet:
                idle="nod" if life.rain>.3 else "wave"
                warm=.69
            else:
                idle="think"
        elif not at_stop and v.waiting:
            idle="arms_crossed" if v.greet else "text" if life.rain<.2 else "stand"
    v.own_idle=idle
    p.idle=idle
    p.gaze=p.gaze.move_toward(Vector2(yaw,pitch)+Vector2(.046*sin(age+p.phase),.016*cos(age)),dt*1.78)
    p.happy=move_toward(p.happy,warm,dt*1.24)
    p.talking=.0
    return true

func guide(p: Person,life: Everyday,dt: float) -> bool:
    if _line==null:
        return false
    var v: Visit=_visits.get(p.uid)
    if v!=null:
        if _perform(p,v,life,dt):
            return true
        _release(v,life.time)
        _visits.erase(p.uid)
    if _look.has(p.uid):
        var left: float=_look[p.uid]-life.time
        if left<=.0 or not _free(p) or p.glance>.0:
            _look.erase(p.uid)
        else:
            p.interest_at=_xz(_line.point_at(_line.s+14.76))
            p.interest=left+dt
            p.next_look=maxf(p.next_look,p.interest+.34)
    return false
