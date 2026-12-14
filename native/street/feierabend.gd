extends RefCounted

## A shared interruption to two existing journeys. No actor, camera or
## player action is spawned, locked or teleported. A single clock governs
## both sides. Locomotion, avoidance and free passage always run as usual.
const Person=preload("res://street/leben_person.gd")
const Ways=preload("res://street/leben_wege.gd")
enum { HELLO, POINT, WINDOW, PICTURE, MAP, ERRAND, FAREWELL }
enum { APPROACH, ACTION, REVIEW }
const LABELS:=["Wiedersehen","Zeigen","Schaufenster","Porträt","Wegsuche","Auslage","Abschied"]
const PLATFORM:=Vector2(-789.,111.)
var a: Person
var b: Person
var kind: int
var phase:=APPROACH
var start: float
var since: float
var spot_a: Vector2
var spot_b: Vector2
var sight: Vector3
var source: Ways.Stop
var length:=.0
var invitation:=false
var _idle_a: String
var _idle_b: String
var _rest_a:=.0
var _rest_b:=.0
var _activity: String

func label() -> String:
    return "Foto zeigen" if phase==REVIEW else LABELS[kind]

static func _free(p: Person,life) -> bool:
    # The actual tram has its own conductor. Leave the boarding points to
    # it, even if a service is currently between two station calls.
    return not (p.absicht or p.busy or p.eliminated or p.robbed or p.flee_time>.0 or
        p.crossing>.0 or p.joined>.0 or p.style=="sport" or (p._bag and not p._bag is Person.Roller) or p.avatar.lock_pose or
        life.rain>.46 and not p.sheltered or
        p.room.target.is_finite() or p.room.settled>.0 or p.gait in ["phonewalk","textwalk"] or
        p.avatar.clip in Person.Phone.HOLD or p.avatar.carrying>.1 or p.is_queued_for_deletion() or
        not p.visible or p.pos.distance_squared_to(PLATFORM)<14.*14.) and (life.ways.cell(p.pos)&192)==0

static func _gap(p: Person,q: Person,to: Vector2,life) -> bool:
    if to.distance_squared_to(life.player)<1.17 or not life.ways.clear(p.pos,to,8,false):
        return false
    for other: Person in p.neighbours:
        if other!=q and (other.rest>.0 or other.busy) and other.pos.distance_squared_to(to)<1.28:
            return false
    return true

static func _together(p: Person,q: Person,x: Vector2,y: Vector2,life) -> bool:
    var d:=p.pos-q.pos
    var e:=x-y
    # Reject exchanging sides through one another or through street furniture.
    if d.distance_squared_to(e)>.001 and Geometry2D.get_closest_point_to_segment(Vector2.ZERO,d,e).length_squared()<.76:
        return false
    return _gap(p,q,x,life) and _gap(q,p,y,life) and life.ways.clear(x,y,7,false)

# A partner on the outside of a corner can see a real shopfront before
# the companion can. Prefer an upcoming facade on this pavement. The bins
# include windows, river views, station exits and the Kaiserpassage shops.
static func _ahead(p: Person,q: Person,life) -> Ways.Stop:
    var ways: Ways=life.ways
    var cell:=Vector2i((p.pos/48.).floor())
    var best:=INF
    var choice: Ways.Stop
    for i in range(-1,2):
        for j in range(-1,2):
            var items: Variant=ways.local_stops.get(cell+Vector2i(i,j))
            if items==null:
                continue
            for s: Ways.Stop in items:
                var d:=s.at-p.pos
                var along:=d.dot(p.facing)
                if along<1.6 or along>14. or d.length_squared()>225.:
                    continue
                var toward:=s.look-p.pos
                if q and (toward.dot(p.facing)<3. or absf(toward.cross(p.facing))<1.57):
                    continue
                if not q and (s.owner!=0 or s==p.last_stop or d.length_squared()>57. or s.kind not in ["shop","cafe","night"]):
                    continue
                var score:=absf(along-5.3)+absf(d.cross(p.facing))*.85
                if score>=best or not ways.clear(p.pos,s.at,5,false) or q and not ways.clear(q.pos,s.at,4,false):
                    continue
                best=score
                choice=s
    return choice

# Do not sample the city's spawning random generator. A failed look at a
# window must not change the faces and clothes arriving at the next block.
static func consider(p: Person,life) -> void:
    var time: float=life.time
    if p.follows or p.absicht or time<p.next_outing:
        return
    var choice:=fposmod(p.phase*.73+time*.127,1.)
    p.next_outing=time+1.12+choice*1.13
    if not p.target or not _free(p,life):
        return
    var q: Person=p.partner
    if q==null:
        var arcade:=Ways.CORRIDOR.has_point(p.pos)
        if not p._bag and choice<(.66 if arcade else .18 if p.style!="office" else .067):
            var errand:=new()
            if errand._browse(p,life):
                return
        # A waiter is easier to recognise. Two walkers need eye contact
        # while there is still room to shorten a stride and acknowledge it.
        if p.neighbours.is_empty() or p.rest<=.0 and choice>.42:
            return
        for other: Person in p.neighbours:
            if other.partner or other.rest>.0 or not other.target or p.person_id==other.person_id:
                continue
            var delta:=other.pos-p.pos
            var dist:=delta.length()
            if dist<3.36 or dist>5.85 or delta.dot(other.motion)>-dist*.51:
                continue
            if p.rest<=.0 and delta.dot(p.motion)<dist*.39:
                continue
            if other.next_meet>21. or p.next_meet>21. or not _free(other,life):
                continue
            if not life.ways.clear(p.pos,other.pos,12,false):
                continue
            var along:=delta/dist
            var first:=p.pos if p.rest>.0 else p.pos+along*(dist-1.57)*.37
            var second:=first+along*1.57
            if not _together(p,other,first,second,life):
                continue
            var stop:=new()
            stop.invitation=p.rest>.0 and p.style!="office" or (p.style=="visit" and choice<.22)
            stop._start(p,other,HELLO,first,second,life)
            life.encounters+=1
            return
        return
    if p._bag or q._bag or not q.follows or not _free(q,life) or q.falling_back>.15 or p.pos.distance_squared_to(q.pos)>4.47:
        return
    if not life.ways.clear(p.pos,q.pos,7,false):
        return
    var waiting:=p.rest>.0
    var stop:=new()
    if waiting:
        if p.pos.distance_squared_to(p.target.at)>2. or p.rest<2.6:
            return
        stop.source=p.target
    else:
        if p.motion.length_squared()<.54 or q.motion.length_squared()<.4 or p.cursor>=p.route.size():
            return
        if p.route[p.cursor].distance_squared_to(p.pos)<19.:
            return
        p.next_outing=time+3.1+choice*3.6
        stop.source=_ahead(p,q,life)
    var s:=stop.source
    if s:
        var height:=1.52 if s.kind in ["cafe","shop"] else 2.8
        stop.sight=Vector3(s.look.x,height,s.look.y)
        var near:=s.at.distance_squared_to(p.pos)<44. and (s.owner==0 or s.owner==p.uid)
        if near and (waiting or choice<.47):
            if s.kind in ["view","river","meet","station"] or p.style=="visit" and s.kind=="night":
                if stop._portrait(p,q,s,life):
                    return
            elif stop._window(p,q,s,life):
                return
        if not waiting:
            # The near member points with the outside hand. Do not reach
            # across a companion, or make a pair walking in file turn round.
            var outside:=p if p.pos.distance_squared_to(s.look)<q.pos.distance_squared_to(s.look) else q
            var inside:=q if outside==p else p
            if (s.look-outside.pos).dot(p.facing)>3. and (s.look-inside.pos).dot(p.facing)>3.:
                stop._start(outside,inside,POINT,outside.pos,inside.pos,life)
                return
    if not waiting and choice>.24:
        return
    # Check the directions together, then point to the actual next turn.
    var next:=p.target.at if waiting else p.route[p.cursor]
    if waiting:
        next=p.target.look
    var center:=p.pos.lerp(q.pos,.5)+p.facing*(.0 if waiting else 1.42)
    if (life.ways.cell(center)&63)<18 or next.distance_squared_to(center)<6.:
        return
    stop.sight=Vector3(next.x,1.43,next.y)
    stop._shoulders(p,q,center,MAP,life)

# Only actual arrivals count. Walking someone to the station or joining
# them on one errand is a finite commitment, unlike a permanent companion.
static func arrive(p: Person,q: Person,s: Ways.Stop,life) -> void:
    if p.absicht and p.absicht.kind==POINT:
        p.absicht.cancel()
    if not q.follows or p.pos.distance_squared_to(q.pos)>10.:
        return
    if not p.escort and s.kind!="station" and not (s.kind in ["night","cafe"] and cos(p.phase+q.phase)>.73):
        return
    if not _free(p,life) or not _free(q,life):
        return
    var gap:=p.pos.direction_to(q.pos)
    if gap.is_zero_approx():
        return
    var where:=p.pos+gap*1.48
    if not _together(p,q,p.pos,where,life):
        return
    var plan:=new()
    plan.source=s
    plan._start(p,q,FAREWELL,p.pos,where,life)

# A window along an existing trip can briefly win someone's attention.
# Keep the reserved destination, and only peel off if we can rejoin the
# current leg without walking back, crossing a road or cutting a corner.
func _browse(p: Person,life) -> bool:
    if p.rest>.0:
        if p.target.kind not in ["shop","night","cafe"] or p.rest<3. or p.pos.distance_squared_to(p.target.at)>1.21:
            return false
        source=p.target
    else:
        if p.motion.length_squared()<.45 or p.cursor>=p.route.size() or p.route[p.cursor].distance_squared_to(p.pos)<19.:
            return false
        source=_ahead(p,null,life)
    if not source or source.kind=="night" and not life.night:
        return false
    var window:=source.at.direction_to(source.look)
    var first:=p.pos if p.rest>.0 else source.at+window*.27
    if not _gap(p,null,first,life):
        return false
    if p.rest<=.0:
        var join:=p.route[p.cursor]
        if (join-first).dot(p.facing)<.5 or not life.ways.clear(first,join,6,false):
            return false
        if p.pos.distance_to(first)+first.distance_to(join)>p.pos.distance_to(join)+3.6:
            return false
    # A second item, along the same pane, catches the eye first. There
    # is no sideways step if that would claim the next doorway or aisle.
    var edge:=window.orthogonal()
    if edge.dot(p.facing)<.0:
        edge=-edge
    var second:=first+edge*.72
    if not life.ways.clear(first,second,8,false) or not _gap(p,null,second,life) or \
        p.rest<=.0 and not life.ways.clear(second,p.route[p.cursor],6,false):
        second=first
    var r:=fposmod(p.phase*.92+first.x*.031,1.)
    _activity="think"
    if source.kind=="night" or source.kind=="cafe" and r<.46:
        _activity="phone"
    elif source.kind=="shop" and (r<.31 or p.style=="visit") and (life.rain<.13 or p.sheltered):
        _activity="photo"
    elif r>.65:
        _activity="arms_crossed"
    sight=Vector3(source.look.x,1.35+.32*sin(p.phase),source.look.y)
    _start(p,null,ERRAND,first,second,life)
    source.owner=a.uid
    length=4.4+1.57*r
    if _activity=="photo":
        length=p.avatar.duration("photo")/p.relax+2.6
    return true

func _browse_step(life) -> bool:
    var now: float=life.time
    var t:=now-since
    if a.busy or a.flee_time>.0 or a.crossing>.0 or a.room.target.is_finite() or life.rain>.5 and not a.sheltered or now-start>21.:
        cancel()
        return false
    var focus:=source.look
    var along:=spot_a.direction_to(spot_b)
    var d:=a.pos.distance_to(spot_a)
    a.happy=.12
    a.talking=.0
    if phase==APPROACH and d>.26:
        if t>7.5 or not life.ways.clear(a.pos,spot_a,5,false):
            cancel()
            return false
        var speed:=minf(a.speed,sqrt(maxf(.04,(d-.18)*3.36)))
        a.wish=a.pos.direction_to(spot_a)*speed
        a.facing=a.wish.normalized()
        a.rest=.0
        _aim(a,sight)
        return true
    if phase==APPROACH:
        since=now
        t=.0
        phase=ACTION
    if t>=length:
        cancel()
        a.rest=.0
        a.idle="stand"
        a.last_stop=source
        if _activity=="phone":
            a.ongoing_call(now)
        return false
    a.rest=.74
    var reveal:=smoothstep(.68,1.47,t)
    var turn:=sight+Vector3(along.x,.0,along.y)*(1.56*reveal-.71)
    _aim(a,turn)
    _direction(a,focus+along*(reveal-.25))
    var delta:=spot_b-a.pos
    if t>1.17 and t<2.45 and delta.length_squared()>.043 and life.ways.clear(a.pos,spot_b,6,false):
        a.wish=delta.normalized()*minf(.73,delta.length()*2.2)
    a.idle=_activity if t>2.33 else "stand"
    if a.idle=="phone":
        a.talking=.74*smoothstep(2.91,3.54,t)
        a.happy=.37
    return true

func _shoulders(p: Person,q: Person,center: Vector2,mode: int,life) -> bool:
    var forward:=center.direction_to(Vector2(sight.x,sight.z))
    var side:=forward.orthogonal()
    if side.dot(p.pos-q.pos)<.0:
        side=-side
    var reach:=.63 if mode==WINDOW else .513
    var x:=center+side*reach
    var y:=center-side*reach
    if not _together(p,q,x,y,life):
        return false
    if mode==MAP and side.cross(forward)<.0:
        _start(q,p,mode,y,x,life)
    else:
        _start(p,q,mode,x,y,life)
    return true

func _window(p: Person,q: Person,s: Ways.Stop,life) -> bool:
    var center:=s.at+s.look.direction_to(s.at)*.52
    if (life.ways.cell(center)&63)<13 or center.distance_squared_to(p.pos)>34.:
        return false
    return _shoulders(p,q,center,WINDOW,life)

func _portrait(p: Person,q: Person,s: Ways.Stop,life) -> bool:
    # Put the subject between their friend and the landmark. The camera
    # stays outside the traffic lane. Do not swap places to achieve it.
    var back:=s.look.direction_to(s.at)
    var front:=s.at+back*.22
    var rear:=s.at+back*2.83
    if (life.ways.cell(rear)&63)<14 or (life.ways.cell(front)&63)<11:
        return false
    var first:=p if p.pos.distance_squared_to(rear)<q.pos.distance_squared_to(rear) else q
    var second:=q if first==p else p
    if first.pos.distance_squared_to(rear)>40. or second.pos.distance_squared_to(front)>40.:
        return false
    if not _together(first,second,rear,front,life):
        return false
    _start(first,second,PICTURE,rear,front,life)
    return true

func _start(p: Person,q: Person,mode: int,x: Vector2,y: Vector2,life) -> void:
    kind=mode
    a=p
    b=q
    spot_a=x
    spot_b=y
    start=life.time
    since=start
    _rest_a=a.rest
    _idle_a=a.idle
    if b:
        _rest_b=b.rest
        _idle_b=b.idle
    if kind==POINT:
        phase=ACTION
    for actor: Person in [p,q]:
        if not actor:
            continue
        actor.absicht=self
        actor.interest=.0
        actor.glance=.0
        actor.next_outing=start+(15. if kind==POINT else 34.)+6.*sin(actor.phase)
        actor.think_time=.0
    if not b:
        return
    var variation:=.63*cos(a.phase+b.phase)
    match kind:
        POINT: length=3.38+variation*.47
        HELLO: length=4.36+variation
        FAREWELL: length=4.92+variation
        PICTURE: length=clampf(a.avatar.duration("photo")/a.relax,5.,9.2)
        WINDOW: length=5.29+variation
        MAP: length=4.74+variation

func cancel() -> void:
    if kind==ERRAND and is_instance_valid(a) and source!=a.target and source.owner==a.uid:
        source.owner=0
    for p: Person in [a,b]:
        if not is_instance_valid(p) or p.absicht!=self:
            continue
        p.absicht=null
        p.shared_attention=Vector3.INF
        p.think_time=.0
        if p.avatar is Person.Gesture:
            p.avatar.landmark=Vector3.INF
            p.avatar.share_with=Vector3.INF
            p.avatar.reading=false
        if kind!=POINT:
            p.rest=_rest_a if p==a else _rest_b
            p.idle=_idle_a if p==a else _idle_b
            p.wish=Vector2.ZERO
            p.course=Vector2.ZERO
            p.talking=.0
            p.next_meet=32.

func _leave(life) -> void:
    cancel()
    if kind==POINT:
        return
    if kind==HELLO and invitation:
        # The arriving friend already has a route. Release the waiter's
        # old spot only when they actually choose to leave together.
        life.unreserve(a)
        a.route.clear()
        a.cursor=0
        a.rest=.0
        b.rest=.0
        life.pair(b,a)
        b.escort=true
        b.next_outing=life.time+12.
    elif kind==FAREWELL:
        life.split(a)
        a.rest=4.13+.84*cos(a.phase)
        a.idle="stand"
        a.idle_time=1.42
        a.facing=a.pos.direction_to(source.look)
        b.last_stop=source
        b.rest=.0
        b.idle="stand"
        b.facing=(b.pos-a.pos).normalized()
        a.interest=1.52
        a.interest_at=b.pos+b.facing
        b.interest=.96
        b.interest_at=a.pos
    else:
        for actor: Person in [a,b]:
            actor.rest=.0
            actor.idle="stand"

func _review(life) -> bool:
    # After the shutter, close up on the side the subject already occupies.
    # Both will face the screen instead of staring through one another.
    var forward:=a.pos.direction_to(b.pos)
    var side:=forward.orthogonal()
    for hand in [-1.,1.]:
        var here:=a.pos+forward*.19
        var there:=a.pos+forward*.37+side*float(hand)*.97
        if _together(a,b,here,there,life):
            spot_a=here
            spot_b=there
            since=life.time
            phase=REVIEW
            length=4.55
            return true
    return false

func _update(life) -> bool:
    var now: float=life.time
    var elapsed:=now-since
    if not is_instance_valid(a) or not is_instance_valid(b) or a.absicht!=self or b.absicht!=self or \
        a.busy or b.busy or a.flee_time>.0 or b.flee_time>.0 or life.rain>.52 and not (a.sheltered and b.sheltered) or \
        a.pos.distance_squared_to(b.pos)>44. or (kind!=HELLO and a.partner!=b) or \
        a.crossing>.0 or b.crossing>.0 or now-start>23.:
        cancel()
        return false
    if phase==APPROACH:
        if elapsed>7. or (a.room.target.is_finite() or b.room.target.is_finite()) and kind==PICTURE:
            cancel()
            return false
        if a.pos.distance_squared_to(spot_a)<.14 and b.pos.distance_squared_to(spot_b)<.14 and \
            maxf(a.motion.length_squared(),b.motion.length_squared())<.196:
            phase=ACTION
            since=now
    elif elapsed>=length:
        if kind==PICTURE and phase!=REVIEW and _review(life):
            return true
        _leave(life)
        return false
    return true

func _aim(p: Person,at: Vector3) -> void:
    p.shared_attention=at
    var diff:=at-p.global_position
    var angle:=angle_difference(p.rotation.y,atan2(diff.x,diff.z))
    p.gaze.x=clampf(angle,-.84,.84)*.89
    p.gaze.y=clampf(atan2(p.avatar.height*p.avatar.scale.y-.136-diff.y,maxf(.53,Vector2(diff.x,diff.z).length())),-.31,.42)

func _hand(p: Person,at: Vector3,wave:=false) -> void:
    if p.avatar is Person.Gesture:
        p.avatar.landmark=at
        p.avatar.signal_friend=wave

func _face(q: Person) -> Vector3:
    if q.in_view and q.quality<2:
        return q.avatar.eyes_world()
    return q.global_position+Vector3.UP*(q.avatar.height*q.avatar.scale.y-.137)

# POINT is layered over a normal shared journey, not another path follower.
func walking(p: Person,life) -> void:
    if not _update(life):
        return
    var t: float=life.time-since
    var other:=b if p==a else a
    var where:=Vector2(sight.x,sight.z)-p.pos
    var shown:=t>(.0 if p==a else .42) and t<length-(1.14 if p==a else .61) and where.dot(p.facing)>.25
    if shown:
        _aim(p,sight)
    else:
        _aim(p,_face(other))
    if p==a:
        _hand(p,sight if shown and t>.1 and t<1.73 else Vector3.INF)
        p.talking=.71 if t<1.97 else .0
    else:
        p.talking=.51 if t>2.32 else .0
    p.happy=.41 if t>1.45 else .21

func _screen(p: Person) -> Vector3:
    if p._phone and p._phone.visible:
        return p._phone.global_position
    return p.global_position+p.global_basis*Vector3(-.12,p.avatar.height*.71,.33)

func _direction(p: Person,look: Vector2) -> void:
    var diff:=look-p.pos
    if diff.length_squared()>.004:
        p.facing=diff.normalized()

func _talk(p: Person,first: bool,t: float) -> void:
    var beats:=t if first else t-2.31
    var active:=beats>.06 and beats<1.91
    p.talking=.83 if active else .0
    p.idle="talk2" if active else "nod" if t>1.43 and not first else "listen"
    p.happy=.52 if t<1.45 else .31

func _act(p: Person,q: Person,t: float) -> void:
    var face:=_face(q)
    var first:=p==a
    var focus:=Vector2(sight.x,sight.z)
    if phase==REVIEW or kind==MAP:
        var screen:=_screen(a)
        var forward:=spot_a.direction_to(focus)
        if phase==REVIEW:
            forward=spot_a.direction_to(spot_b).orthogonal()
            if forward.dot(spot_a.direction_to(focus))<.0:
                forward=-forward
        var watching:=t<length-1.71 or phase==REVIEW
        if p.avatar is Person.Gesture:
            p.avatar.reading=not first and watching
            if first and watching and p._phone and p._phone._last=="text":
                p.avatar.share_with=face
                p.avatar.screen_bind=p._phone._bind
            else:
                p.avatar.share_with=Vector3.INF
        if not first and watching:
            _direction(p,Vector2(screen.x,screen.z)+forward*.27)
        else:
            _direction(p,p.pos+forward.lerp(p.pos.direction_to(q.pos),.28 if first else .44))
        if first:
            p.idle="text" if watching or t<length-1.14 else "nod"
            p.talking=.51 if t<1.43 else .0
        else:
            p.idle="listen" if t<length-1.87 else "laugh" if phase==REVIEW else "stand"
            p.talking=.62 if t>length-2.35 else .0
            if not watching:
                _hand(p,sight if t<length-.52 else Vector3.INF)
        _aim(p,screen if watching else sight)
        p.happy=.7 if phase==REVIEW else .13
    elif kind==PICTURE:
        _direction(p,q.pos)
        _aim(p,face)
        p.idle="photo" if first else "wave" if t<2.96 else "hands_hips"
        p.happy=.37 if first else .88
    elif kind==WINDOW:
        var showing:=t<(2.35 if first else 3.25)
        var front:=p.pos.direction_to(focus)
        _direction(p,p.pos+front.lerp(p.pos.direction_to(q.pos),.12 if showing else .78))
        _aim(p,sight if showing else face)
        if first:
            p.idle="stand" if showing else "listen"
            if t>.35 and t<1.93:
                _hand(p,sight)
            p.talking=.66 if showing else .0
        else:
            p.idle="listen" if showing else "nod" if sin(p.phase)>.0 else "shrug"
            p.talking=.64 if not showing else .0
        p.happy=.33 if t>2.75 else .12
    else:
        _direction(p,q.pos)
        _aim(p,face)
        _talk(p,first,t)
        if kind==FAREWELL and t>length-(1.14 if first else 1.65):
            p.idle="stand"
            _hand(p,face,true)
        elif kind==HELLO and not invitation and first and t>length-1.23:
            p.idle="stand"
            _hand(p,face,true)

func step(p: Person,life) -> bool:
    if kind==ERRAND:
        return _browse_step(life)
    if kind==POINT or not _update(life):
        return false
    var q:=b if p==a else a
    var t: float=life.time-since
    var to:=spot_a if p==a else spot_b
    var d:=to.distance_to(p.pos)
    p.talking=.0
    p.happy=.16
    p.formation=false
    p.idle="stand"
    _hand(p,Vector3.INF)
    if phase==ACTION or phase==REVIEW and (p==a or d<.34 or t>2.68):
        p.rest=.74
        _act(p,q,t)
    else:
        var stopped:=d<.24
        p.rest=.74 if stopped else .0
        if not stopped:
            if not life.ways.clear(p.pos,to,5,false):
                cancel()
                return false
            var pace:=minf(minf(p.speed*1.11,1.58),sqrt(maxf(.02,(d-.18)*3.1)))
            p.wish=p.pos.direction_to(to)*pace
            p.facing=p.wish.normalized()
        if kind==HELLO:
            var face:=_face(q)
            _aim(p,face)
            if stopped:
                _direction(p,q.pos)
            if t>(.0 if p==a else .66) and t<(1.58 if p==a else 1.91):
                _hand(p,face,true)
            p.happy=.59
        elif stopped:
            _direction(p,q.pos)
            _aim(p,_face(q))
        elif phase==REVIEW:
            _aim(p,_screen(a))
        else:
            _aim(p,sight)
    return true
