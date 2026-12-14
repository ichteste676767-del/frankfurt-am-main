extends RefCounted

## Closest approach in relative velocity space. Prefer two small, early
## deviations to a late stop. Both participants have a mild right bias.
const Person = preload("res://street/leben_person.gd")
const Ways = preload("res://street/leben_wege.gd")
const ANGLES := [.21,-.21,.39,-.39,.62,-.62,.92,-.92,1.21,-1.21]
const SLOW := [.66,.32,.0]

static func _risk(offset: Vector2,closing: Vector2,space: float,span: float) -> float:
    var approach := offset.dot(closing)
    if approach<=.0001:
        return .0
    var t := minf(span,approach/maxf(.0001,closing.length_squared()))
    var miss := (offset-closing*t).length_squared()
    if miss>space*space:
        return .0
    var gap := sqrt(miss)
    var shoulder := maxf(.0,.733-gap)
    return ((space-gap)*(space-gap)*6.45+shoulder*shoulder*39.)*(1.15-.74*t/span)

static func _people(p: Person,velocity: Vector2,player: Vector2,player_speed: Vector2,narrow: bool) -> float:
    var cost := .0
    if player.is_finite() and p.distance<13.4:
        cost+=_risk(player-p.pos,velocity-player_speed,.816 if narrow else 1.155,1.56)
    for officer: Person in p.patrols:
        if officer.pos.distance_squared_to(p.pos)<36.:
            cost+=_risk(officer.pos-p.pos,velocity-officer.motion,1.33 if officer.down else .99,1.29)
    for q: Person in p.neighbours:
        var offset := q.pos-p.pos
        var distance := offset.length_squared()
        if distance>31.:
            continue
        var space := .872 if p.partner==q else 1.07
        if q.down:
            space=1.38
        elif q.person_id==p.person_id:
            space=3.23
        elif q.rest>.0 or q.busy:
            space=1.22
        if narrow and not q.down:
            space=.802
        var span := 2.19 if q.person_id==p.person_id else 1.77
        if p.partner==q and q.follows:
            span=.77
        var other := q.motion
        if q.rest<=.0 and not q.busy:
            other=other.lerp(q.wish,.16)
        cost+=_risk(offset,velocity-other,space,span)
    return cost

# In a bottleneck also make room for a passing neighbour. The player's
# line stays clear even when that neighbour is coming the other way.
static func _step_aside(p: Person,ways: Ways,player: Vector2,pace: Vector2,narrow: bool,keep_clear := Vector2.INF) -> Vector2:
    var speed := pace.length()
    if speed<.48:
        return Vector2.ZERO
    var forward := pace/speed
    var across := Vector2(-forward.y,forward.x)
    var relative := p.pos-player
    var along := relative.dot(forward)
    var gap := relative.dot(across)
    var time := along/speed
    var room := .795 if narrow else .986+.042*sin(p.phase)
    if along<.08 or time>1.56+.16*cos(p.phase) or absf(gap)>=room-(.04 if not p.pass_side.is_zero_approx() else .11):
        return Vector2.ZERO
    if not ways.clear(p.pos,player,1):
        return Vector2.ZERO
    var hand := signf(gap) if absf(gap)>.081 else (1. if p.lane<.0 else -1.)
    if absf(p.pass_side.dot(across))>.8:
        hand=signf(p.pass_side.dot(across))
    var road := (ways.cell(p.pos)&192)==Ways.ROAD
    for side: float in [hand,-hand]:
        if gap*side<-.19:
            continue
        for space: float in [room,.735]:
            var amount := space-side*gap
            if amount<.046:
                continue
            var point := p.pos+across*(amount*side)
            if point.distance_squared_to(keep_clear)<.55 or not ways.clear(p.pos,point,4,road):
                continue
            var clear := true
            for q: Person in p.neighbours:
                var other := q.pos+q.motion*minf(time,.43)
                if point.distance_squared_to(other)<(.92 if q.down else .49):
                    clear=false
                    break
            if clear:
                p.pass_side=across*side
                var rate := minf(1.21,amount/maxf(.25,time-.42))
                return p.pass_side*minf(rate,sqrt(4.7*amount))
    return Vector2.ZERO

# Resolve the near miss continuously before falling back to the sampled
# crowd solver. Correct only the component across the relative trajectory.
# Crossing traffic can usually let someone through by shortening a stride.
static func _pass(p: Person,player: Vector2,pace: Vector2,narrow: bool) -> Vector2:
    var v := p.wish
    var closing := v-pace
    var offset := player-p.pos
    var approach := offset.dot(closing)/maxf(.001,closing.length_squared())
    if approach<.09 or approach>1.91+.13*sin(p.phase):
        return v
    var across := Vector2(-closing.y,closing.x).normalized()
    var gap := -offset.dot(across)
    var room := .807 if narrow else 1.124+.044*cos(p.phase)
    if absf(gap)>=room:
        return v
    var speed := v.length()
    var hand := signf(gap) if absf(gap)>.14 else 1.
    var lateral := v.dot(across)
    var last := p.pass_side.dot(across)
    if absf(last)>.7 and gap*last>-.28:
        hand=signf(last)
    elif absf(gap)<.27 and absf(lateral)>.65*speed:
        hand=-signf(lateral)
    var change := (room-hand*gap)/maxf(.32,approach-.21)
    if hand*lateral<-.65*speed:
        return v*clampf(1.-change/absf(lateral),.08,1.)
    return (v+across*(hand*minf(change,1.21*speed))).limit_length(speed)

# Prefer the near-right lane early. Two approaching walkers can then pass
# on opposite sides of a person stopped by a parapet. Score the whole lane
# so a second person already standing there can override that preference.
static func _lane(p: Person,ways: Ways,player: Vector2,pace: Vector2,road_ok: bool) -> Vector2:
    var forward := p.wish.normalized()
    var right := Vector2(-forward.y,forward.x)
    var centre := Vector2.INF
    var along := 4.2
    if player.is_finite() and p.distance<4.2 and pace.length_squared()<.2:
        var relative := player-p.pos
        if relative.dot(forward)>.0 and absf(relative.dot(right))<.84:
            centre=player
            along=relative.dot(forward)
    for q: Person in p.neighbours:
        if q.rest<=.0 and not q.conversing or q==p.partner or q.down:
            continue
        var relative := q.pos-p.pos
        var ahead := relative.dot(forward)
        if ahead>.0 and ahead<along and absf(relative.dot(right))<.84:
            centre=q.pos
            along=ahead
    if not centre.is_finite():
        return Vector2.ZERO
    # A couple talking across the pavement is a single obstacle. Aim
    # outside the last shoulder, with room to round the corner. Otherwise
    # a late walker can keep sampling the occupied gap between the two.
    var low:=.0
    var high:=.0
    for q: Person in p.neighbours:
        if not q.conversing or q==p.partner or q.down:
            continue
        var delta:=q.pos-centre
        var lateral:=delta.dot(right)
        if absf(delta.dot(forward))<1.17 and absf(lateral)<1.52:
            low=minf(low,lateral)
            high=maxf(high,lateral)
    var aim := Vector2.ZERO
    var score := INF
    for offset: float in [.827,.756,.695,-.827,-.756,-.695]:
        var outside:=offset+(high if offset>.0 else low)
        var next:=centre+right*outside
        if high-low>.58:
            var width:=absf((next-p.pos).dot(right))
            next-=forward*minf(along,.88*smoothstep(.35,1.08,width))
        var d := p.pos.distance_to(next)+(.51 if offset<.0 else .0)-.81*absf(offset)
        if offset*right.dot(p.pass_side)<-.3:
            d+=.44
        if d>=score or not ways.clear(p.pos,next,4,road_ok):
            continue
        if player.is_finite() and centre!=player:
            d+=maxf(.0,.83-Geometry2D.get_closest_point_to_segment(player,p.pos,next).distance_to(player))*7.
        for q: Person in p.neighbours:
            if q.pos==centre or q.rest<=.0 and not q.busy and q.blocked<1.6:
                continue
            var near := Geometry2D.get_closest_point_to_segment(q.pos,p.pos,next)
            d+=maxf(.0,.83-near.distance_to(q.pos))*7.
        if d<score:
            aim=next-p.pos
            score=d
    if aim.length_squared()>.0074:
        p.pass_side=right*signf((aim+p.pos-centre).dot(right))
    return aim

static func choose(p: Person,ways: Ways,player: Vector2,player_speed: Vector2,footwork:=false) -> Vector2:
    var v := p.wish
    var c := ways.cell(p.pos)
    # Keep the chosen lane as we step off the narrow edge into the open.
    # Dropping it on that first wider cell repeatedly turns the pedestrian
    # back towards the very same obstruction.
    var narrow := (c&192)==Ways.ALTE or (c&63)<11 or p.blocked>1.17 or p.rounding
    p.rounding=false
    if v.length_squared()<.001:
        # Platform guidance and vehicles still use the velocity-only
        # response. Normal walking has the player's actual stick input.
        if not footwork and player.is_finite() and p.distance<10.7 and (p.rest>.0 or p.crossing>.0):
            var aside:=_step_aside(p,ways,player,player_speed,narrow)
            if not aside.is_zero_approx():
                return aside
        if narrow and p.rest>.0:
            for q: Person in p.neighbours:
                if q==p.partner or q.busy or q.rest>.0 or q.pos.distance_squared_to(p.pos)>12.:
                    continue
                var step := _step_aside(p,ways,q.pos,q.motion,true,player)
                if not step.is_zero_approx():
                    return step
        p.pass_side=Vector2.ZERO
        return Vector2.ZERO
    var road_ok := (c&192)==Ways.ROAD or p.flee_time>.0 or p.follows
    if p.cursor<p.route.size():
        road_ok=road_ok or (ways.cell(p.route[p.cursor])&192)==Ways.ROAD
    var horizon := .86
    if p.cursor<p.route.size() and not p.follows:
        horizon=minf(horizon,p.pos.distance_to(p.route[p.cursor])/maxf(.1,v.length()))
    var free := ways.clear(p.pos,p.pos+v*horizon,4,road_ok)
    var lane := _lane(p,ways,player,player_speed,road_ok) if narrow and p.flee_time<=.0 else Vector2.ZERO
    if lane.length_squared()>.0074:
        p.rounding=true
        v=lane.normalized()*minf(1.22,v.length())
        horizon=minf(.66,lane.length()/maxf(.1,v.length()))
        free=true
    else:
        if player.is_finite() and p.distance<13.4 and p.flee_time<=.0:
            var pass_by := _pass(p,player,player_speed,narrow)
            if pass_by!=v and ways.clear(p.pos,p.pos+pass_by*horizon,4,road_ok):
                if _people(p,pass_by,player,player_speed,narrow)<.142:
                    p.pass_side=(pass_by-v).normalized()
                    return pass_by
        p.pass_side=Vector2.ZERO
    var current := _people(p,v,player,player_speed,narrow)
    if current<.025 and free:
        return v
    var speed := v.length()
    var best := current if free else INF
    var selected := v
    # Keep a passing side until clear, without forcing a wrong-way turn when
    # the better choice is to let somebody cross our path first.
    var old := p.course.normalized()
    if not old.is_zero_approx():
        best+=.24*(1.-old.dot(v/speed))
    for angle: float in ANGLES:
        var bias := .58*angle*angle+(.038 if angle<.0 else .0)
        if bias>=best:
            continue
        var choice := v.rotated(angle)*(1.-absf(angle)*.188)
        if not ways.clear(p.pos,p.pos+choice*maxf(.45,horizon),4,road_ok):
            continue
        var rating := bias+.34*(1.-old.dot(choice.normalized()))+_people(p,choice,player,player_speed,narrow)
        if rating<best:
            best=rating
            selected=choice
    for fraction: float in SLOW:
        var bias := .18+(1.-fraction)*.79
        if bias>=best:
            continue
        var choice := v*fraction
        if fraction>.0 and not ways.clear(p.pos,p.pos+choice*horizon,4,road_ok):
            continue
        var rating := bias+_people(p,choice,player,player_speed,narrow)
        if rating<best:
            best=rating
            selected=choice
    if narrow and selected.length_squared()<.04 and p.blocked>.65:
        # At a squared-off corner no oblique step can clear the first
        # cell. Take only the lateral part, then resume forward travel.
        if not free:
            var ahead := v.normalized()
            for axis: Vector2 in [Vector2.LEFT,Vector2.RIGHT,Vector2.UP,Vector2.DOWN]:
                if axis.dot(ahead)<-.1:
                    continue
                var edge := p.pos+axis*.184
                if edge.distance_squared_to(player)<.48 or not ways.clear(p.pos,edge,4,road_ok):
                    continue
                if not ways.clear(edge,edge+ahead*.31,4,road_ok):
                    continue
                var open := true
                for q: Person in p.neighbours:
                    if edge.distance_squared_to(q.pos)<(.8 if q.down else .46):
                        open=false
                        break
                if open:
                    return axis*.48
        # A stopped pedestrian beside a parapet takes one short step onto
        # the clearer side. A small, safe shoulder gap beats deadlock.
        for angle: float in [1.32,-1.32,.68,-.68,.36,-.36,.0]:
            var choice := v.normalized().rotated(angle)*.51
            if not ways.clear(p.pos,p.pos+choice,4,road_ok):
                continue
            var point := p.pos+choice
            if point.distance_squared_to(player)<.48:
                continue
            var margin := .0
            for q: Person in p.neighbours:
                if point.distance_squared_to(q.pos)<.518:
                    margin+=2.
            var reversal:=maxf(.0,-old.dot(choice.normalized()))
            var rating := margin+absf(angle)*.26+reversal*.87+_people(p,choice,player,player_speed,true)
            if rating<best:
                best=rating
                selected=choice
    return selected
