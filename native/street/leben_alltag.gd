extends RefCounted

## Intentions and social behaviour. Companions share a destination but keep
## their own pace, gaze, personal space, stride phases and animation clocks.
const Person = preload("res://street/leben_person.gd")
const Ways = preload("res://street/leben_wege.gd")
const Avoid = preload("res://street/leben_abstand.gd")
const Outing=preload("res://street/feierabend.gd")

var ways: Ways
var rng: RandomNumberGenerator
var player := Vector2.INF
var player_speed := Vector2.ZERO
var intent:=Vector2.ZERO
var on_foot:=true
var by_bike:=false
var rain := .0
var night := false
var time := .0
var arrivals := 0
var rerouted := 0
var encounters := 0

func _init(network: Ways,random: RandomNumberGenerator) -> void:
    ways=network
    rng=random

func _pick(options: Array) -> String:
    return options[rng.randi_range(0,options.size()-1)]

func character(p: Person) -> void:
    var waterfront := p.pos.y> -82. and p.pos.y<185.
    var old := p.person_id in ["oma","rentner"]
    var office := p.person_id in ["buero","banker"]
    var tourist := p.person_id=="tourist" or rng.randf()<.156
    var run := p.person_id=="jogger" and rng.randf()<(.93 if waterfront else .27)
    var call := rng.randf()<(.21 if office else .047)
    var gait := "walk"
    if run:
        p.style="sport"
        gait=_pick(["jog","jog","g_jog","run2"])
    elif old:
        p.style="elder"
        gait=_pick(["oldwalk","oldwalk","stroll","walk"])
    elif office:
        p.style="office"
        gait="phonewalk" if call else _pick(["quickwalk","quickwalk","walk"])
    elif tourist:
        p.style="visit"
        gait=_pick(["walk","walk","stroll","confident"])
    else:
        p.style="local"
        gait=_pick(["walk","walk","walk","walk","g_pockets","confident","quickwalk","quickwalk","stroll"])
        if call:
            gait=_pick(["phonewalk","textwalk"])
    p.set_walk(gait,rng.randf_range(.961,1.16))
    if p.gait in ["phonewalk","textwalk"]:
        p.regular_gait="quickwalk" if office else "walk"
        p.hang_up=time+17.+8.24*cos(p.phase)

func unreserve(p: Person) -> void:
    if p.target and p.target.owner==p.uid:
        p.target.owner=0
    p.target=null

func split(p: Person) -> void:
    if p.absicht:
        p.absicht.cancel()
    var q: Person=p.partner
    p.partner=null
    p.follows=false
    p.formation=false
    p.falling_back=.0
    p.speaker=false
    p.joined=.0
    p.escort=false
    p.trail.clear()
    if is_instance_valid(q):
        q.partner=null
        q.follows=false
        q.formation=false
        q.falling_back=.0
        q.speaker=false
        q.joined=.0
        q.escort=false
        q.trail.clear()
        q.think_time=.0
        if not q.busy and q.rest>.0:
            q.rest=minf(q.rest,rng.randf_range(.32,1.46))
            q.idle="stand"

func pair(a: Person,b: Person) -> void:
    a.partner=b
    b.partner=a
    b.follows=true
    a.speaker=rng.randf()<.52
    b.speaker=not a.speaker
    a.talk_turn=rng.randf_range(1.71,4.13)
    # A pair entering view is already partway through a conversation.
    a.turn_length=minf(4.4,a.talk_turn+.12+1.86*fposmod(a.phase*1.13+b.phase*.23,1.))
    b.hand=1. if a.facing.cross(b.pos-a.pos)>=.0 else -1.
    var pace := minf(a.speed,b.speed)
    if a.speed>pace*1.27 or a.gait in ["phonewalk","textwalk"]:
        a.set_walk("walk" if pace>1.0 else "stroll",1.)
    if b.speed>pace*1.27 or b.gait in ["phonewalk","textwalk"]:
        b.set_walk("walk" if pace>1.0 else "stroll",1.)
    a.speed=pace
    b.speed=pace*rng.randf_range(.992,1.067)
    b.goal=a.goal
    b.rest=a.rest
    if a.rest>.0:
        _exchange(a,b)
        a.facing=(b.pos-a.pos).normalized().rotated(a.off_angle)
        b.facing=(a.pos-b.pos).normalized().rotated(b.off_angle)
    else:
        b.facing=a.facing
        b.wish=a.wish
        b.course=b.wish

func _exchange(a: Person,b: Person) -> void:
    var speaking := a if a.speaker else b
    var listening := b if a.speaker else a
    speaking.idle=_pick(["talk","talk2","talk","talk2","shrug"])
    listening.idle=_pick(["listen","listen","nod","arms_crossed","stand","think","laugh"])
    a.talk_turn=rng.randf_range(2.61,5.87)
    if speaking.idle=="shrug":
        a.talk_turn=1.78
    if listening.idle=="nod":
        a.talk_turn=2.14
    a.turn_length=a.talk_turn

func _preference(p: Person,s: Ways.Stop) -> float:
    if p._bag is Person.Roller and s.kind=="station" and not (p.last_stop and p.last_stop.kind=="station"):
        return 3.75
    if p.last_stop:
        # A destination has consequences. A visitor heads to a view from
        # the station, an office worker heads to the train after work.
        if s==p.last_stop:
            return -3.
        if p.last_stop.kind=="station":
            if p.style=="visit" and s.kind in ["view","river","meet"]:
                return 3.04
            if s.kind==("night" if night and p.partner else "cafe"):
                return 2.71
        elif p.last_stop.kind=="shop" and s.kind=="cafe":
            return 2.43
        elif p.last_stop.kind in ["cafe","night"] and s.kind=="station" and (night or p.style=="office"):
            return 3.24
        elif p.last_stop.kind in ["river","view"] and s.kind=="cafe" and p.style!="sport":
            return 2.53
    if night and s.kind=="night":
        return 2.2 if p.style in ["local","office"] else 1.1
    if p.style=="sport":
        return 2.67 if s.kind=="river" else .57
    if p.style=="office":
        return 1.91 if s.kind in ["station","cafe"] else .79
    if p.style=="visit" or p.style=="elder":
        return 1.75 if s.kind in ["view","river","cafe"] else .81
    return 1.34 if s.kind in ["shop","station","meet"] else 1.

func _choose(p: Person) -> Ways.Stop:
    var node := ways.nearest(p.pos)
    if node<0:
        return null
    var best := -INF
    var goal: Ways.Stop
    var desire := rng.randf_range(31.,87.) if p.style!="sport" else rng.randf_range(86.,131.)
    var previous := p.motion.normalized() if p.motion.length_squared()>.09 else p.facing
    for i in range(ways.offsets[node],ways.offsets[node+1]):
        var encoded := ways.local[i]
        var s := ways.stops[encoded&65535]
        if s.owner!=0 or p.target==s:
            continue
        var distance := float(encoded>>16)
        var delta := s.at-p.pos
        if distance<15. or delta.length_squared()<90.:
            continue
        var same := previous.dot(delta.normalized())
        var efficiency := minf(1.,delta.length()/distance)
        var score := .91*rng.randf()+_preference(p,s)*.42-absf(desire-distance)*.015+.43*efficiency
        score+=same*.34 if p.style!="visit" else same*.168
        if score>best:
            best=score
            goal=s
    if goal:
        return goal
    # In a narrow lane all named stops can be reserved. Walk to a visible
    # continuation of this street instead of taking a huge river detour.
    var first := node
    for hop in 10:
        var choice := -1
        var max_gain := -INF
        for n in ways.graph.get_point_connections(node):
            if n==first:
                continue
            var difference := ways.points[n]-p.pos
            var score := difference.length()+difference.dot(previous)*.47+rng.randf()
            if score>max_gain:
                choice=n
                max_gain=score
        if choice<0:
            break
        node=choice
        var c := ways.cell(ways.points[node])
        if (c&192)!=Ways.ROAD and (c&63)>=7 and ways.points[node].distance_to(p.pos)>24.:
            var point := ways.points[node]
            var ahead := point+(point-p.pos).normalized()*4.
            return Ways.Stop.new([node,point.x,point.y,ahead.x,ahead.y,"meet","Spaziergang"])
    return null

func _depart(p: Person) -> void:
    p.route.clear()
    p.curb=-1
    p.crossing=.0
    p.cursor=0
    p.blocked=.0
    p.progress=p.pos
    p.idle="stand"
    p.happy=.0
    for attempt in 3:
        var s := _choose(p)
        if not s:
            break
        var route := ways.route(p.pos,s,p.lane)
        if route.is_empty():
            continue
        if attempt<2:
            var travel := p.pos.distance_to(route[0])
            for i in range(1,route.size()):
                travel+=route[i-1].distance_to(route[i])
            if travel>p.pos.distance_to(s.at)*2.1+12.:
                continue
        unreserve(p)
        s.owner=p.uid
        p.target=s
        p.route=route
        p.goal=s.title
        p.rest=.0
        return
    unreserve(p)
    p.rest=rng.randf_range(2.,5.)
    p.goal="Orientiert sich"
    p.idle="think"

# When two uses of the same model would pass face to face, select a nearby
# alternative errand early, while both people still have room to turn.
func separate(a: Person,b: Person) -> void:
    if minf(a.redirect_after,b.redirect_after)>time:
        return
    var delta := b.pos-a.pos
    var closing := a.motion-b.motion
    var approach := delta.dot(closing)
    if approach<=.1 or delta.length_squared()>135.:
        return
    var near := clampf(approach/maxf(.001,closing.length_squared()),.0,5.5)
    if (delta-closing*near).length_squared()>13.69 or not ways.clear(a.pos,b.pos,3):
        return
    for p: Person in [b,a]:
        if p.busy or p.absicht or p.follows or p.rest>.0 or p.flee_time>.0 or p.crossing>.0 or p.redirect_after>time:
            continue
        if (ways.cell(p.pos)&192)==Ways.ROAD:
            continue
        var q: Person=b if p==a else a
        var node := ways.nearest(p.pos)
        if node<0:
            continue
        var score := -INF
        var destination: Ways.Stop
        for i in range(ways.offsets[node],ways.offsets[node+1]):
            var s := ways.stops[ways.local[i]&65535]
            if s.owner!=0:
                continue
            var offset := s.at-p.pos
            if offset.length_squared()<27. or offset.length_squared()>4225.:
                continue
            var course := offset.normalized()
            # A matching coat can wait until the next corner. Turning
            # straight back into the player looks more conspicuous.
            if p.distance<8. and course.dot(p.facing)<.26:
                continue
            var distance := (p.pos+course*minf(4.5,p.speed*near)).distance_to(q.pos+q.motion*near)
            if distance<4.64:
                continue
            var weight := minf(7.,distance)+2.4*course.dot(p.facing)
            if weight<=score or not ways.clear(p.pos,s.at,7,false):
                continue
            destination=s
            score=weight
        if destination:
            unreserve(p)
            p.target=destination
            destination.owner=p.uid
            p.goal=destination.title
            p.route=PackedVector2Array([destination.at])
            p.cursor=0
            p.curb=-1
            p.blocked=.0
            p.progress=p.pos
            p.think_time=.0
            p.redirect_after=time+12.
            q.redirect_after=maxf(time+4.,q.redirect_after)
            return

func _escape(p: Person) -> void:
    if p.partner:
        split(p)
    unreserve(p)
    var away := (p.pos-p.alarm).normalized()
    if away.is_zero_approx():
        away=p.facing
    var score := -INF
    var refuge := p.pos
    for angle: float in [.0,.48,-.48,.93,-.93,1.41,-1.41,1.97,-1.97,PI]:
        var direction := away.rotated(angle)
        for span in [17.,8.,3.,1.5]:
            var rating: float=span*(1.-absf(angle)*.27)
            if rating<=score:
                break
            var point: Vector2=p.pos+direction*span
            if ways.clear(p.pos,point,4):
                score=rating
                refuge=point
                break
    p.route=PackedVector2Array([refuge])
    p.goal="Entfernt sich"
    p.cursor=0
    p.curb=-1
    p.crossing=.0
    p.blocked=.0
    p.progress=p.pos

func _idle(p: Person) -> void:
    var kind := p.target.kind if p.target else ""
    match kind:
        "night":
            p.idle=_pick(["stand","hands_hips","think","arms_crossed","phone"])
        "river","view":
            p.idle=_pick(["think","stand","arms_crossed","hands_hips","stand"])
            if rain<.56 and rng.randf()<(.72 if p.style=="visit" else .219):
                p.idle="photo"
        "shop","cafe":
            p.idle=_pick(["think","stand","stand","arms_crossed","text"])
        "station":
            p.idle=_pick(["stand","arms_crossed","phone","text","text","think"])
        _:
            p.idle=_pick(["stand","stand","think","text","phone","hands_hips","arms_crossed"])
    p.idle_time=rng.randf_range(4.69,9.58)
    if p.idle=="photo":
        p.idle_time=8.39
        p.rest=maxf(p.rest,8.35)
    if p.target:
        p.facing=(p.target.look-p.pos).normalized()
        if p.idle!="photo":
            p.facing=p.facing.rotated(p.off_angle)

func visit(p: Person,s: Ways.Stop,initial := false) -> void:
    if not initial:
        arrivals+=1
    p.last_stop=s
    p.target=s
    s.owner=p.uid
    p.goal=s.title
    p.route.clear()
    p.cursor=0
    p.wish=Vector2.ZERO
    p.course=Vector2.ZERO
    p.rest=rng.randf_range(5.2,17.4)
    if s.kind=="station":
        p.rest*=1.32
    elif night and s.kind=="night":
        p.rest*=1.58
    if p.style=="sport":
        p.rest=rng.randf_range(2.4,6.1)
    if rain>.55:
        p.rest*=.66
    if p.partner:
        var q: Person=p.partner
        p.rest=rng.randf_range(10.3,25.9)
        q.rest=p.rest
        _exchange(p,q)
        if not initial:
            Outing.arrive(p,q,s,self)
    else:
        _idle(p)
    if initial:
        p.rest*=rng.randf_range(.49,1.14)

# A brief check of an approaching face precedes the pass. Use the actual
# body direction for peripheral vision and track the moving face, not the
# point on the pavement where the player first drew attention.
func _glance(p: Person,dt: float) -> void:
    p.glance=maxf(.0,p.glance-dt)
    p.next_glance=maxf(.0,p.next_glance-dt)
    if not player.is_finite() or p.distance>10. or p.crossing>.0 or p.flee_time>.0:
        p.glance=.0
        return
    if p.next_glance>.0 and p.glance<=.0:
        return
    var delta := player-p.pos
    var forward := Vector2(sin(p.rotation.y),cos(p.rotation.y))
    if delta.dot(forward)<.09*delta.length():
        p.glance=.0
        return
    if p.glance>.0 or p.idle=="photo":
        return
    var closing := p.wish-player_speed
    var when := delta.dot(closing)/maxf(.001,closing.length_squared())
    var passing := when>.23 and when<1.38+.23*cos(p.phase) and (delta-closing*when).length_squared()<2.56
    if not passing and (p.next_look>.0 or p.distance>3.7 or player_speed.length_squared()>.16):
        return
    p.next_glance=5.1+1.6*sin(p.phase)
    var chance := .67 if passing else .21
    if p.partner:
        if p.partner.glance>.0:
            return
        chance*=.68
    if p.avatar.clip in ["phone","text","textwalk","phonewalk"]:
        chance*=.33
    if fposmod(p.phase*1.72+time*.033,1.)<chance and ways.clear(p.pos,player,1):
        p.glance=.476+.124*sin(2.*p.phase)
        p.interest=.0

# Withdraw the nearer shoulder a fraction of a second before passing.
# A person walking alongside at the same speed needs no such adjustment.
static func _shoulder(offset: Vector2,closing: Vector2,left: Vector2) -> float:
    var speed := closing.length_squared()
    if speed<.14 or offset.length_squared()>16.:
        return .0
    var near := clampf(offset.dot(closing)/speed,.0,.38)
    var gap := offset-closing*near
    var side := gap.dot(left)
    return clampf(side*3.1,-1.,1.)*(1.-smoothstep(.76,1.39,gap.length()))*smoothstep(.14,1.,speed)

func _clearance(p: Person) -> void:
    p.shoulder=.0
    if not p.in_view or p.camera_distance>=16. or p.quality>=2:
        return
    var left := Vector2(cos(p.rotation.y),-sin(p.rotation.y))
    if player.is_finite() and p.distance<4.4:
        p.shoulder=_shoulder(player-p.pos,p.motion-player_speed,left)
    for q: Person in p.neighbours:
        if q!=p.partner and not q.down:
            var value := _shoulder(q.pos-p.pos,p.motion-q.motion,left)
            if absf(value)>absf(p.shoulder):
                p.shoulder=value

func _gaze(p: Person,dt: float) -> void:
    p.next_look-=dt
    p.interest-=dt
    p.happy=move_toward(p.happy,.0,dt*.26)
    p.talking=.0
    var neutral := Vector2(.093*sin(time*.89+p.phase),.036*sin(time*.61+2.*p.phase))
    var steady := p.rest>.0 or p.crossing>.0
    var look := p.facing
    if not steady and p.course.length_squared()>.07:
        look=p.course.normalized().lerp(p.facing,.27)
    if p.partner:
        var q: Person=p.partner
        # A chance encounter has two autonomous walkers and no follower.
        # Let the person who initiated it keep the shared speaking clock.
        var lead: Person=q if p.follows or q.joined>.0 else p
        if lead==p:
            p.talk_turn-=dt
            if p.talk_turn<=.0:
                p.speaker=not p.speaker
                q.speaker=not p.speaker
                p.talk_turn=rng.randf_range(2.2,4.2)
                p.turn_length=p.talk_turn
                if p.rest>.0:
                    _exchange(p,q)
        var age := lead.turn_length-lead.talk_turn
        if steady or q.busy:
            look=q.pos-p.pos
        elif maxf(p.falling_back,q.falling_back)<.25:
            # The speaker checks in towards the end of a phrase. The
            # listener looks over after hearing its first few words.
            var cue := lead.talk_turn if p.speaker else age
            var delay := .19+.115*sin(p.phase)
            var turn := smoothstep(delay,delay+.27,cue)*(1.-smoothstep(.79,1.34+.16*cos(p.phase),cue))
            look+=(q.pos-p.pos).normalized()*turn*.94
        p.happy=.14 if not q.busy else .0
        if p.speaker and not q.busy:
            p.talking=.71 if steady else .47*smoothstep(.0,.21,minf(age,lead.talk_turn))
        neutral.y=clampf((p.avatar.height-q.avatar.height)*.51,-.137,.144)
        if not (steady or p.speaker or q.busy) and maxf(p.falling_back,q.falling_back)<.25:
            var beat := age-.65-.14*cos(p.phase)
            neutral.y+=.105*smoothstep(.0,.16,beat)*(1.-smoothstep(.16,.42,beat))
    elif p.rest>.0 and p.target:
        look=p.target.look-p.pos
        if p.target.kind=="view":
            neutral.y=-.173
        elif p.target.kind=="river":
            neutral.y=.082
    _glance(p,dt)
    if p.next_look<=0.:
        p.next_look=rng.randf_range(2.3,6.14)
        if not p.neighbours.is_empty() and rng.randf()<.31:
            var q: Person=p.neighbours[rng.randi_range(0,p.neighbours.size()-1)]
            p.interest_at=q.pos
            p.interest=rng.randf_range(.38,.96)
        elif not steady:
            p.interest_at=p.pos+p.facing.rotated(rng.randf_range(-.86,.86))*6.
            p.interest=rng.randf_range(.72,1.78)
    if p.glance>.0:
        look=player-p.pos
        neutral.y=clampf((p.avatar.height-1.77)*.42,-.11,.09)
    elif p.interest>.0:
        look=p.interest_at-p.pos
    var angle := wrapf(atan2(look.x,look.y)-p.rotation.y,-PI,PI)
    if absf(angle)<1.76:
        neutral.x+=clampf(angle,-.78,.78)*.88
    if p.crossing>.0:
        neutral.x=.79 if p.crossing>.45 else -.72
    if p.idle=="photo" or p.avatar.clip in ["phone","text","textwalk","phonewalk"]:
        neutral*=.14
    if p.avatar.clip in ["phone","phonewalk"] and not p.partner:
        p.talking=.72*smoothstep(-.4,.42,sin(time*1.41+p.phase))
    p.gaze=neutral

# When someone is walking into the outside shoulder, the companion drops
# one stride behind. Stay there until both shoulders have passed, then
# rejoin gradually. The leader's route is steadier than each evasive step.
func _single_file(p: Person,shoulder: Vector2,dir: Vector2) -> bool:
    var lead: Person=p.partner
    if not player.is_finite() or p.distance>13. or lead.rest>.0 or lead.busy:
        return false
    var closing := dir*lead.speed-player_speed
    var delta := player-shoulder
    var when := delta.dot(closing)/maxf(.01,closing.length_squared())
    if when<-.36 or when>2.19 or closing.dot(dir)<.57:
        return false
    var clear := closing.normalized()
    var gap := absf(clear.cross(delta if p.falling_back>.0 else player-p.pos))
    var inside := absf(clear.cross(player-lead.pos))
    return gap<1.17 and gap+.17<inside and ways.clear(p.pos,player,1)

func _follow(p: Person,dt: float) -> void:
    var lead: Person=p.partner
    p.formation=false
    p.goal=lead.goal
    var d := lead.pos-p.pos
    var dir := lead.facing
    var side := Vector2(-dir.y,dir.x)*p.hand
    # Nach einer Ecke oder einem Gespräch steht man manchmal schon auf
    # der anderen Seite. Dort weitergehen, nicht vor dem Partner kreuzen.
    if not lead.busy and lead.rest<=.0 and p.falling_back<.22 and d.dot(side)>.59:
        p.hand=-p.hand
        side=-side
    var shoulder := lead.pos+side*1.12+dir*(.11+.17*sin(time*.63+p.phase))
    var behind := lead.pos-dir*1.19
    var queue := _single_file(p,shoulder,dir)
    p.falling_back=move_toward(p.falling_back,1. if queue else .0,dt*(1.34 if queue else .69))
    var formation := shoulder.lerp(behind+side*.13,smoothstep(.0,1.,p.falling_back))
    var trace := formation
    if not ways.clear(p.pos,trace,6):
        trace=behind
        if not ways.clear(p.pos,trace,4):
            trace=p.pos
            for j in range(lead.trail.size()-1,-1,-1):
                if ways.clear(p.pos,lead.trail[j],4):
                    trace=lead.trail[j]
                    break
    if lead.rest>.0 or lead.busy:
        if d.length()<(2.35 if p.rest>.0 else 1.74) and ways.clear(p.pos,lead.pos,4):
            p.facing=d.normalized().rotated(p.off_angle)
            p.wish=Vector2.ZERO
            if lead.rest>.0:
                p.rest=lead.rest
            else:
                p.idle="listen"
            return
        trace=lead.pos if ways.clear(p.pos,lead.pos,4) else trace
    else:
        p.rest=.0
        p.idle="stand"
    var gain := trace-p.pos
    var wish := lead.motion+gain*1.48 if trace==formation else gain.normalized()*minf(1.76,gain.length()*1.67)
    if lead.rest<=.0 and not lead.busy and d.length_squared()<7.3 and (trace==formation or trace==behind):
        # A companion who is half a step ahead can shorten their stride.
        # Turning round to chase a moving shoulder makes a tight circle.
        # Use the shared route as the pelvis direction even during the
        # brief pause while the other walker turns to leave a shopfront.
        var speed:=maxf(.0,lead.motion.dot(dir))
        var along:=maxf(.0,speed+gain.dot(dir)*1.37)
        var across:=gain.dot(side)*1.38+lead.motion.dot(side)*.65
        var slack:=.087+.71*smoothstep(.04,.87,along)
        if absf(across)<.08:
            across=.0
        wish=dir*along+side*clampf(across,-slack,slack)
        if speed<.09 and wish.length_squared()<.013:
            wish=Vector2.ZERO
        # Inside a turn the companion can be just ahead, with the leader
        # pinned against the shopfront. Waiting for one another here
        # leaves both stationary. Open the nearer shoulder by half a step.
        var shoulder_gap:=d.dot(side)
        if speed<.29 and d.dot(dir)<-.11 and d.length_squared()<1.49 and absf(shoulder_gap)<.77:
            var outward:=side if shoulder_gap<=.04 else -side
            var room:=p.pos+outward*(.91-absf(shoulder_gap))
            if ways.clear(p.pos,room,4,false):
                wish=outward*.65+dir*.14
        p.formation=true
        p.facing=dir
    p.wish=wish.limit_length(maxf(1.45,p.speed*1.24))
    if not p.formation and p.wish.length_squared()>.01:
        p.facing=p.wish.normalized()
    if d.length()>5.7:
        split(p)
        p.route.clear()
        p.rest=.0

func _journey(p: Person,dt: float) -> void:
    if p.route.is_empty():
        if p.flee_time>.0:
            _escape(p)
        else:
            _depart(p)
        if p.route.is_empty():
            return
    while p.cursor<p.route.size():
        var waypoint := p.route[p.cursor]
        var offset := waypoint-p.pos
        var d := offset.length()
        var last := p.cursor==p.route.size()-1
        var threshold := .34 if last else .45
        # The destination denotes a stop, not an exact place for two sets
        # of feet. Arrive alongside someone already at the same viewpoint.
        if last and d<1.22 and p.target and p.flee_time<=.0 and (ways.cell(p.pos)&192)!=Ways.ROAD:
            if player_speed.length_squared()<.2 and waypoint.distance_squared_to(player)<.54:
                threshold=1.09
            for q: Person in p.neighbours:
                if (q.rest>.0 or q.busy) and waypoint.distance_squared_to(q.pos)<.54:
                    threshold=1.09
                    break
        var can_cut := false
        if not last and d<2.86:
            var after := p.route[p.cursor+1]
            can_cut=(ways.cell(waypoint)&192)!=Ways.ROAD and ways.clear(p.pos,after,7,false)
        if d<threshold or can_cut:
            p.cursor+=1
            continue
        if p.crossing>.0:
            p.crossing-=dt
            p.wish=Vector2.ZERO
            return
        if p.flee_time<=.0 and p.curb!=p.cursor and (ways.cell(waypoint)&192)==Ways.ROAD and (ways.cell(p.pos)&192)!=Ways.ROAD:
            p.curb=p.cursor
            p.crossing=rng.randf_range(.67,1.64)
            p.wish=Vector2.ZERO
            p.facing=offset.normalized()
            return
        # A sustained look into a shopfront shortens a leisurely stride.
        # Feed the actual speed to motion matching, never retime the feet
        # independently from the distance travelled.
        var tempo := 1.+.035*sin(.76*time*p.relax+p.phase)+.019*sin(1.39*time*(2.-p.relax)+2.*p.phase)
        if p.style in ["visit","local","elder"] and not p.partner and p.interest>.0:
            tempo-=.128*smoothstep(.22,.62,absf(p.gaze.x))*smoothstep(.0,.4,p.interest)
        p.pace_factor=move_toward(p.pace_factor,tempo,dt*.225)
        var pace := p.speed*(p.pace_factor+.139*rain)
        if p.flee_time>.0:
            pace=3.92
        elif p.partner:
            var q: Person=p.partner
            if q.busy or q.down:
                pace=.0
            else:
                pace*=1.-.86*smoothstep(1.73,3.54,p.pos.distance_to(q.pos))
            if p.trail.is_empty() or p.trail[-1].distance_squared_to(p.pos)>.146:
                p.trail.append(p.pos)
                if p.trail.size()>17:
                    p.trail.remove_at(0)
        if last:
            pace=minf(pace,sqrt(maxf(.01,(d-.235)*3.95)))
        p.facing=offset.normalized()
        p.wish=p.facing*pace
        return
    if p.flee_time>.0:
        _escape(p)
    elif p.target:
        visit(p,p.target)
    else:
        p.route.clear()

func _notice(p: Person) -> void:
    p.next_meet=rng.randf_range(10.,19.)
    if p.partner or p.hang_up>.0 or p.style in ["sport","office"] or rain>.44 or (ways.cell(p.pos)&63)<16:
        return
    for q: Person in p.neighbours:
        if q.busy or q.absicht or q.partner or q.hang_up>.0 or q.flee_time>.0 or q.rest>.0 or q.style=="sport" or q.crossing>.0:
            continue
        var shift := q.pos-p.pos
        if shift.length()<1.61 or shift.length()>2.55 or shift.dot(p.motion)<.18 or shift.dot(q.motion)>-.13:
            continue
        if (ways.cell(q.pos)&192)==Ways.ROAD or (ways.cell(p.pos)&192)==Ways.ROAD:
            continue
        if p.person_id!=q.person_id and rng.randf()<.31 and ways.clear(p.pos,q.pos,8):
            # Two people who recognise one another share a few words, then
            # resume their own routes. Their destination reservations stay.
            p.joined=rng.randf_range(4.1,10.3)
            p.rest=p.joined
            q.rest=p.rest
            p.partner=q
            q.partner=p
            p.speaker=true
            q.speaker=false
            _exchange(p,q)
            q.think_time=.0
            q.next_meet=35.
            encounters+=1
        break

func think(p: Person,dt: float) -> void:
    if p.busy:
        if p.down and p.partner:
            split(p)
        if p.conversing and on_foot:
            p.room.plan(p,ways,player,player_speed,intent)
        elif by_bike and p.conversing and p.distance<12.5:
            p.room.bike(p,ways,player,player_speed)
        return
    p.wish=Vector2.ZERO
    p.next_meet-=dt
    if p.hang_up>.0 and (time>=p.hang_up or p.rest>.0):
        p.gait=p.regular_gait
        p.hang_up=.0
    if not p.absicht and not p.follows and time>=p.next_outing:
        Outing.consider(p,self)
    if p.absicht and p.absicht.step(p,self):
        _steer(p)
        return
    if p.next_meet<=.0 and p.rest<=.0 and p.crossing<=.0 and p.flee_time<=.0:
        _notice(p)
    if p.follows and p.flee_time<=.0:
        _follow(p,dt)
    elif p.rest>.0:
        p.rest-=dt
        p.idle_time-=dt
        if p.partner:
            var q: Person=p.partner
            p.facing=(q.pos-p.pos).normalized().rotated(p.off_angle)
            if p.rest<=.0 and (p.joined>.0 or not p.follows and not q.follows):
                split(p)
                p.next_meet=32.
        elif p.idle_time<=.0 and p.rest>3.7:
            _idle(p)
    else:
        _journey(p,dt)
    if p.wish.length_squared()>.04 and not p.follows:
        p.blocked+=dt
        if p.progress.distance_squared_to(p.pos)>.74:
            p.progress=p.pos
            p.blocked=.0
        if p.blocked>3.65:
            p.route.clear()
            p.blocked=.0
            rerouted+=1
    _steer(p)
    _gaze(p,dt)
    if p.absicht and p.absicht.kind==Outing.POINT:
        p.absicht.walking(p,self)

func _steer(p: Person) -> void:
    p.course=Avoid.choose(p,ways,player,player_speed,on_foot)
    if on_foot and p.distance<10.7:
        p.room.plan(p,ways,player,player_speed,intent)
    elif by_bike and p.distance<12.5:
        p.room.bike(p,ways,player,player_speed)
    _clearance(p)
