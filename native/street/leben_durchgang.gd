extends RefCounted

## Ein konkreter Tritt neben die Laufspur. Der Fußgänger behält seine
## Verabredung, Blickrichtung und den Weg nach der Begegnung. Das Ziel
## liegt auf dem Pflaster und wandert nicht mit jeder Kamerabewegung mit.
const Ways=preload("res://street/leben_wege.gd")
const Phone=preload("res://street/leben_handy.gd")
var target:=Vector2.INF
var side:=Vector2.ZERO
var remaining:=.0
var pace:=.0
var notice:=.0
var brush:=.0
var hand:=.0
var cooldown:=.0
var settled:=.0
var last_gap:=INF

func clear() -> void:
    target=Vector2.INF
    remaining=.0
    side=Vector2.ZERO
    brush=.0
    notice=.0
    cooldown=.0
    settled=.0
    last_gap=INF

func advance(at: Vector2,dt: float) -> Vector2:
    if not target.is_finite() and maxf(maxf(cooldown,notice),settled)<=.0:
        return Vector2.ZERO
    notice=maxf(.0,notice-dt)
    brush=maxf(.0,brush-dt*1.82)
    cooldown=maxf(.0,cooldown-dt)
    settled=maxf(.0,settled-dt)
    remaining-=dt
    if not target.is_finite():
        return Vector2.ZERO
    var gap:=target-at
    var d:=gap.length()
    if d<.028 or remaining<=.0:
        target=Vector2.INF
        settled=.67
        return Vector2.ZERO
    # Bremsweg bis zum Aufsetzen des zweiten Fußes.
    return gap/d*minf(pace,sqrt(7.7*d))

# Prüfe den Weg zum freien Platz mit, sonst kann ein Ziel jenseits der
# Begleitung gewinnen. Eingeschlagene Schritte zählen vor dem nächsten
# KI-Takt bereits als belegter Raum.
func _cost(p,point: Vector2,time: float,except=null) -> float:
    var at: Vector2=p.pos
    var price:=.0
    for q in p.neighbours:
        if q==except:
            continue
        var here: Vector2=q.pos
        if here.distance_squared_to(at)>8.:
            continue
        var future: Vector2=here+q.motion*minf(.54,time)
        if q.room.target.is_finite():
            future=q.room.target
        var closest:=Geometry2D.get_closest_point_to_segment(here,at,point)
        var gap:=minf(point.distance_to(future),closest.distance_to(here))
        var minimum:=.87 if q.down else .658
        if gap<minimum and gap+.005<at.distance_to(here):
            return INF
        price+=maxf(.0,minimum+.18-gap)*2.
    for officer in p.patrols:
        if point.distance_squared_to(officer.pos)<.58:
            return INF
    if p.tram and p.tram.blocks(point,.4):
        return INF
    return price

func _place(p,ways: Ways,forward: Vector2,cross: float,room: float,time: float,lead: float) -> Vector2:
    var at: Vector2=p.pos
    var across:=Vector2(-forward.y,forward.x)
    var preferred:=signf(cross) if absf(cross)>.07 else (1. if p.lane<.0 else -1.)
    if settled>.0 and absf(across.dot(side))>.78 and cross*across.dot(side)>-.18:
        preferred=signf(across.dot(side))
    var road:=(ways.cell(at)&192)==Ways.ROAD
    var best:=INF
    var chosen:=Vector2.INF
    for hand_side: float in [preferred,-preferred]:
        if cross*hand_side<-.32:
            continue
        for width: float in [room,.726]:
            var delta:=width-cross*hand_side
            if delta<.048:
                continue
            for drift: float in [lead,.4,-.36,.79,-.67]:
                var price:=delta+absf(lead-drift)*.78+(room-width)*2.6
                if hand_side!=preferred:
                    price+=.16
                if price>=best or (drift<-.13 and time<.86):
                    continue
                var point:=at+across*(delta*hand_side)+forward*drift
                if not ways.clear(at,point,4,road):
                    continue
                price+=_cost(p,point,time)
                price+=maxf(.0,7.-float(ways.cell(point)&63))*.051
                if price<best:
                    best=price
                    chosen=point
    return chosen

func _commit(at: Vector2,point: Vector2,forward: Vector2,time: float) -> void:
    side=Vector2(-forward.y,forward.x)*signf(forward.cross(point-at))
    target=point
    var length:=at.distance_to(point)
    var maximum:=lerpf(1.69,1.14,smoothstep(.22,1.06,time))
    pace=clampf(length/maxf(.25,time-.44),.53,maximum)
    remaining=length/pace+.48

# An der Scheibe kann nur die Person auf der Innenseite zuerst Platz
# machen. Ein halber Schritt der Begleitung genügt oft. In einer Reihe
# kann ein Wartender auch versetzt stehen. Keine Ketten durch die Menge.
func _together(p,ways: Ways,forward: Vector2,cross: float,time: float) -> Vector2:
    var at: Vector2=p.pos
    var across:=Vector2(-forward.y,forward.x)
    for q in p.neighbours:
        var paired: bool=p.conversing and q.conversing or p.partner==q and q.rest>.0 and not q.busy
        if not paired and (q.busy or q.rest<=.0 or q.motion.length_squared()>.075 or q.partner):
            continue
        if q.down or q.flee_time>.0 or q.room.target.is_finite() or q.avatar.lock_pose:
            continue
        var between: Vector2=q.pos-at
        var width:=across.dot(between)
        if absf(width)<.65 or absf(width)>1.49 or absf(between.dot(forward))>.6:
            continue
        var inward:=across*signf(width)
        var delta:=.773-signf(width)*cross
        var back:=maxf(.23,delta+.924-absf(width))
        if delta>1.08 or back>1.06:
            continue
        for stagger: float in [.0,-.8,.8]:
            var first: Vector2=q.pos+inward*(back if stagger==.0 else .19)+forward*(stagger if stagger!=.0 else -.087)
            var second:=at+inward*delta+forward*(.074-stagger*.175)
            if not ways.clear(q.pos,first,4,false) or not ways.clear(at,second,4,false):
                continue
            # Test the two simultaneous steps in relative space as well.
            if Geometry2D.get_closest_point_to_segment(Vector2.ZERO,between,first-second).length_squared()<.432:
                continue
            if _cost(q,first,time,p)>1. or _cost(p,second,time,q)>1.:
                continue
            q.room._commit(q.pos,first,forward,time-.17)
            return second
    return Vector2.INF

func plan(p,ways: Ways,player: Vector2,velocity: Vector2,intent: Vector2) -> void:
    if not player.is_finite() or p.distance>10.7 or p.down or p.flee_time>.0 or p.avatar.lock_pose:
        return
    var at: Vector2=p.pos
    var rel:=at-player
    var d:=rel.length()
    var approach_dist:=last_gap-d if last_gap<2. else .0
    last_gap=d
    var speed:=velocity.length()
    var moving: bool=not p.busy and p.wish.length_squared()>.001
    var phase: float=p.phase
    var chest:=Vector2(sin(p.rotation.y),cos(p.rotation.y))
    # Nach dem Kontakt kann die gemessene Geschwindigkeit schon null sein.
    # Nur die tatsächlich weiter gedrückte Richtung überbrückt diese Lücke.
    var pressing:=d<1.53 and rel.dot(intent)>.26*d
    if pressing and (speed<.85 or intent.dot(velocity)<.49*speed):
        velocity=intent.normalized()*maxf(.93,speed)
        speed=velocity.length()
    if d<.72 and cooldown<=.0 and (pressing or approach_dist>.027):
        var lateral:=chest.cross(rel)
        hand=signf(lateral) if absf(lateral)>.035 else (1. if p.lane>.0 else -1.)
        brush=(.68+.21*cos(phase))*(.77+.34*smoothstep(.03,.31,approach_dist))
        brush*=1.-.49*smoothstep(.627,.72,d)
        notice=.52+.08*sin(phase)
        cooldown=1.36
    if speed<.43:
        if target.is_finite() and not pressing and d>1.17:
            # The visitor stopped to talk. Finish planting the loaded
            # foot, rather than sliding to the end of an empty lane.
            var landing:=maxf(.045,p.motion.length_squared()/8.35)
            target=at+(target-at).limit_length(landing)
        elif not moving and not target.is_finite() and brush>.42 and d<.698 and d>.01 and settled<=.0:
            var back:=at+rel/d*(.919-d)
            if ways.clear(at,back,4,false) and _cost(p,back,.46)<1.:
                _commit(at,back,rel/d,.83)
        return
    var forward:=velocity/speed
    var along:=rel.dot(forward)
    var cross:=forward.cross(rel)
    if along<.035 or absf(cross)>1.03:
        return
    var time:=along/speed
    var narrow:=(ways.cell(at)&63)<11 or (ways.cell(at)&192)==Ways.ALTE
    var room:=.802 if narrow else .963+.049*sin(phase)
    var horizon:=1.43+.146*cos(phase)-.126*chest.dot(forward)
    if p.avatar.clip in Phone.HOLD:
        horizon-=.14
    if absf(cross)>room-.085 or time>horizon or settled>.0 and absf(cross)>.605:
        return
    if not ways.clear(at,player,1) and d>1.04:
        return
    if target.is_finite():
        return
    if not moving and time>1.08 and d>2.6:
        # A person further back cannot see through the first row. Avoid
        # clearing the entire gallery in synchrony when someone sprints.
        for q in p.neighbours:
            var offset: Vector2=q.pos-at
            var between:=-offset.dot(forward)
            if between>.38 and between<along-.22 and absf(forward.cross(offset)+cross*between/along)<.49:
                return
    var lead:=.071*cos(phase)
    if moving:
        # Bei Gegenverkehr und beim Überholen hat die normale Bahnplanung
        # Vorrang. Nur ein unmittelbar drohender Kontakt braucht den Tritt.
        var approach: Vector2=velocity-p.motion
        var when:=rel.dot(approach)/maxf(.01,approach.length_squared())
        if when<.0 or when>.55 or (rel-approach*when).length_squared()>.44:
            return
        var planned: Vector2=rel+(p.course-velocity)*when
        if planned.length_squared()>.54 and d>1.12:
            return
        time=when
        lead=clampf(p.motion.dot(forward)*.55,.03,.69)
        room=minf(room,.858)
    var next:=_place(p,ways,forward,cross,room,time,lead)
    if not moving and (not next.is_finite() or absf((next-at).dot(forward))>.55):
        var shared:=_together(p,ways,forward,cross,time)
        if shared.is_finite():
            next=shared
    if not next.is_finite():
        return
    _commit(at,next,forward,time)
    if cooldown<=.0 and (at.distance_to(next)>.38 or time<.68):
        notice=.52+.11*sin(phase)

## Pedestrians normally steer against the rider's centre, as they do for a
## person on foot. A wheel arrives about 70 cm sooner, and when they cross
## the rider's path the trailing half of the bike is still in their way.
func bike(p,ways:Ways,rider:Vector2,v:Vector2) -> void:
    if target.is_finite() or not rider.is_finite() or p.down or p.flee_time>.0 or p.avatar.lock_pose: return
    var speed:=v.length()
    if speed<.62: return
    var forward:=v/speed
    var lead:Vector2=p.pos-rider
    var ahead:=forward.dot(lead)
    if ahead<.34 or ahead>1.3+1.47*speed: return
    var cross:=forward.cross(lead)
    if absf(cross)>2.85: return
    var heading:Vector2=p.motion
    var closing:=speed-heading.dot(forward)
    if closing<.44: return
    var time:=maxf(.0,(ahead-.72)/closing)
    var edge:float=1.2+.16*sin(p.phase)
    if p.avatar.clip in Phone.HOLD: edge*=.73
    if time>edge: return
    var lateral:=heading.dot(Vector2(-forward.y,forward.x))
    var near:=cross+time*lateral
    var far:=near+lateral*1.36/closing
    if minf(near,far)>.72 or maxf(near,far)<-.72: return
    if absf(cross)>.88 and time<.14: return
    if not ways.clear(p.pos,rider,1): return
    var drift:=clampf(heading.dot(forward)*.46,-.26,.93)
    var dest:=Vector2.INF
    if absf(cross)>.918:
        # A walker approaching from the side need only wait for the back wheel.
        var left:Vector2=p.pos+heading*minf(.19,maxf(.0,absf(cross)-.86)/maxf(.01,absf(lateral)))
        if left.distance_squared_to(p.pos)>.0004 and ways.clear(p.pos,left,4,false) and _cost(p,left,time)<.98:
            dest=left
    else:
        dest=_place(p,ways,forward,cross,1.04,time,drift)
    if dest.is_finite():
        _commit(p.pos,dest,forward,time)
        pace=maxf(pace,minf(1.81,p.pos.distance_to(dest)/maxf(.33,time-.12)))
        notice=.71
        p.interest_at=rider
        p.interest=maxf(p.interest,.69)

