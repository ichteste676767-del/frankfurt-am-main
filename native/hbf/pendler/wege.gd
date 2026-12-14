extends RefCounted
## Keep evasive steps inside the clear aisles. The supplied route nodes
## are inset from these bounds. At intersections the adjacent lane
## remains accessible even while people are passing abreast.
const Guest=preload("res://hbf/pendler/gast.gd")
const Station=preload("res://hbf/lage.gd")
const BAY:=9.07
var player:=Vector2.INF
var eye:=Vector2.INF
var velocity:=Vector2.ZERO
var _last:=Vector2.INF
var _clock:=.0

static func aisle(z: float) -> float:
    return BAY*signf(z) if absf(z)>4.78 else .0

static func clear(q: Vector2) -> bool:
    var x:=q.x
    var z:=absf(q.y)
    if x< -73.36:
        return x> -234. and (q.y> -1.78 and q.y<1.36 or q.y>9.9 and q.y<11.94 or q.y< -13.6 and q.y> -15.54)
    if x< -56.63:
        return z<15.73
    var gap:=absf(q.y-aisle(q.y))
    if x> -1.73 and x<2.32:
        return gap<.975
    if x>=2.32:
        return x<13.22 and z<11.23
    if z<3.05:
        return true
    if x> -11.22 and x< -6.72 or x> -28.35 and x< -24.68 or x> -48.32 and x< -44.62:
        return z<9.66
    if absf(x+18.)<2.78 or absf(x+36.)<2.78:
        return z>8.11 and z<11.09
    return gap<.97

static func _legal(p: Guest,v: Vector2) -> bool:
    if p.exiting and absf(v.x-p.door)<.243 and v.y>=.0 and v.y<=3.06:
        return true
    return clear(v)

static func slide(p: Guest,at: Vector2) -> Vector2:
    if _legal(p,at):
        return at
    if _legal(p,Vector2(at.x,p.pos.y)):
        return Vector2(at.x,p.pos.y)
    if _legal(p,Vector2(p.pos.x,at.y)):
        return Vector2(p.pos.x,at.y)
    return p.pos

func scan(dt: float,local: Vector3,people: Array[Guest]) -> void:
    player=Vector2(local.x,local.z)
    if player.distance_squared_to(_last)<4.:
        velocity=velocity.lerp(((player-_last)/maxf(.001,dt)).limit_length(9.),1.-exp(-dt*21.))
    else:
        velocity=Vector2.ZERO
    _last=player
    _clock-=dt
    if _clock>.0:
        return
    _clock=.22
    # Broad phase runs at walking cadence, independent of pose or camera.
    for i in people.size():
        var p:=people[i]
        p.neighbours.clear()
        if p.in_coach:
            continue
        for j in i:
            var other:=people[j]
            if not other.in_coach and absf(other.pos.x-p.pos.x)<4.5 and p.pos.distance_squared_to(other.pos)<20.25:
                p.neighbours.append(other)
                other.neighbours.append(p)

func _pass(p: Guest,offset: Vector2,other: Vector2,radius: float,human: bool) -> Vector2:
    var sq:=offset.length_squared()
    if sq>12.25 and not human:
        return Vector2.ZERO
    var rel:=p.wish-other
    var t:=clampf(offset.dot(rel)/maxf(.01,rel.length_squared()),.0,1.16 if human else 1.)
    var closest:=offset-rel*t
    var gap:=closest.length()
    if gap>=radius+.23:
        return Vector2.ZERO
    var dist:=sqrt(sq)
    if dist<.003:
        return Vector2.RIGHT
    var push:=.0
    if dist<radius+.16:
        push=(radius+.16-dist)*(3.76 if human else 2.64)
    var correction:=-offset*(push/dist)
    if t<.02:
        return correction
    var side:=-rel.normalized().orthogonal()
    var lateral:=offset.dot(side)
    if absf(lateral)>.084:
        side*=-signf(lateral)
    var strength:=(1.-smoothstep(radius*.35,radius+.23,gap))*(1.-smoothstep(.29,1.16,t))
    if strength<=.0:
        return correction
    var at:=p.pos+side*.36
    if not _legal(p,at):
        if _legal(p,p.pos-side*.36) and dist>radius+.22:
            side=-side
        else:
            side=Vector2.ZERO
    var magnitude:=1.57 if human else 1.1
    correction+=side*(magnitude*strength)
    if human:
        p.passing=maxf(strength,p.passing)
    if t<.59 and offset.dot(p.wish)>.0:
        correction-=p.wish*(.58*strength)
    return correction

func _course(p: Guest) -> Vector2:
    if p.exiting:
        if p.pos.y>1.22:
            return Vector2(clampf((p.door-p.pos.x)*2.8,-.4,.4),-1.22)
        p.exiting=false
    # Aim for the opening first, then for a distant destination in it.
    # Otherwise a tiny component along the wall can lock two walkers
    # abreast at a crossing where the side aisle narrows again.
    if p.wish.length_squared()>.04:
        var path:=p.wish.normalized()
        if not clear(p.pos+path*.68):
            if absf(path.x)>.53 and p.mark.x!=p.pos.x:
                var gate:=clampf(p.mark.y,-.55,.55) if absf(p.pos.x)<3. or p.pos.x< -71. else p.mark.y
                if absf(p.mark.y)>7.:
                    gate=aisle(p.mark.y) if p.pos.x> -56. else p.mark.y
                var lateral:=Vector2(.0,signf(gate-p.pos.y))
                if absf(gate-p.pos.y)>.07 and clear(p.pos+lateral*.18):
                    p.wish=(lateral+path*.275).normalized()*minf(1.25,p.speed)
            elif absf(p.mark.x-p.pos.x)>.13:
                var align:=Vector2(signf(p.mark.x-p.pos.x),.0)
                if clear(p.pos+align*.16):
                    p.wish=(align+path*.22).normalized()*minf(1.21,p.speed)
    # On a narrow shop aisle agree on the side *before* two paths meet.
    # An errand may start on either side of the central line. Only force
    # the passing lane on long stretches, not at a crossing or destination.
    if p.pos.x> -56. and p.pos.x< -3. and absf(p.pos.y)>7.91 and absf(p.mark.x-p.pos.x)>1.86 and absf(p.wish.x)>.54:
        var along:=signf(p.mark.x-p.pos.x)
        var lane:=aisle(p.pos.y)+along*.486
        var lateral:=clampf(2.23*(lane-p.pos.y),-.86,.86)
        p.wish=Vector2(along,lateral).normalized()*p.speed
    var avoid:=Vector2.ZERO
    var sheltered:=absf(p.pos.x)<3.42
    var player_delta:=player-p.pos
    if player_delta.length_squared()<17.64 and not (p.pos.x< -74. and player.y>2.32):
        var space:=.86 if p.spacing<.8 else .99
        if p.stay>.0 and velocity.length_squared()<.12:
            space=.724
        avoid+=_pass(p,player_delta,velocity,space,true)
    var behind:=eye-player
    var camera_length:=behind.length_squared()
    if camera_length>1.21 and camera_length<37. and player_delta.length_squared()<camera_length+3. and p.stay<=.0:
        var portion:=-player_delta.dot(behind)/camera_length
        if portion>.11 and portion<1.19:
            var offset:=player_delta+behind*clampf(portion,.0,1.)
            if offset.length_squared()<.86:
                avoid-=offset.normalized()*(1.-smoothstep(.11,.91,offset.length()))*1.42
    for q: Guest in p.neighbours:
        if q.in_coach or p.partner==q and (p.hug>.0 or q.hug>.0):
            continue
        var delta:=q.pos-p.pos
        if p.hug>.0:
            continue
        if q.task in ["group","proof"] and p.task not in ["group","proof"] and p.stay<=.0:
            # Give an occupied photo mark a wider berth than one walker.
            var group_gap:=delta.length()
            if group_gap<1.64:
                avoid-=delta.normalized()*(1.64-group_gap)*1.62
        if q.hug>.0 and absf(delta.x)<2.57:
            # Go behind the pair. Keeping to the train side would squeeze
            # a passing traveller between them and the platform edge.
            avoid.y-=maxf(.0,1.58-delta.y)*1.32

        if p.stay>.0 and delta.length_squared()>.69:
            continue
        var r:=maxf(q.spacing,p.spacing)
        if sheltered:
            r=minf(r,.75)
        if p.partner==q:
            r=.66
        avoid+=_pass(p,delta,q.motion,r,false)*(.33 if p.stay>.0 else 1.)
    # Keep a committed pass soft for a few steps instead of bouncing
    # between two equivalent openings shoulder to shoulder.
    if p.stay>.0 or p.listen>.0:
        var anchor:=p.mark-p.pos if p.stay>.0 else Vector2.ZERO
        var correction:=(anchor*2.35).limit_length(.65) if anchor.length_squared()>(.00008 if p.hug>.0 else .024) else Vector2.ZERO
        return (avoid+correction).limit_length(1.43)
    if p.stalled>.49 and p.wish.length_squared()>.04:
        var advance:=p.pos.direction_to(p.mark)
        if p.stalled>1.17:
            # One person can have made a turn during the pass. Re-evaluate
            # the open half of the aisle using both space and body positions.
            var left:=advance.orthogonal()
            var best:=-INF
            var escape:=advance
            for turn in [.0,.85,-.85,1.81,-1.81,3.8,-3.8]:
                var pick: Vector2=(advance+float(turn)*left).normalized()
                var mid:=p.pos+pick*.34
                var target:=p.pos+pick*.69
                if not clear(mid) or not clear(target):
                    continue
                var gap:=minf(1.37,target.distance_to(player))
                for other: Guest in p.neighbours:
                    if not other.in_coach:
                        gap=minf(gap,target.distance_to(other.pos+other.motion*.16))
                var score:=gap+advance.dot(pick)*.36
                if score>best:
                    best=score
                    escape=pick
            if best>-.1:
                return escape*.94
        if p.pass_side.is_zero_approx() or not _legal(p,p.pos+p.pass_side*.22):
            p.pass_side=-advance.orthogonal()
            if not _legal(p,p.pos+p.pass_side*.47):
                p.pass_side=-p.pass_side
        if _legal(p,p.pos+p.pass_side*.17):
            var cross_step:=p.pass_side*1.04+advance*.61
            if player_delta.length_squared()>.93 or player_delta.dot(cross_step)<.0:
                return cross_step
    elif p.stalled<.15:
        p.pass_side=Vector2.ZERO
    return (p.wish+avoid).limit_length(maxf(1.28,p.wish.length()+.21))

func _safe(p: Guest,at: Vector2,dt: float) -> Vector2:
    # Non-solid for the player. A planted bystander can sidestep or yield,
    # never jam a gate or push the player into the train.
    if at.distance_squared_to(player)<.48 and not (p.pos.x< -74. and player.y>2.33):
        var away:=at-player
        at+=away.normalized()*minf(2.4*dt,maxf(.0,.68-away.length()))
    for q: Guest in p.neighbours:
        if q.in_coach:
            continue
        var gap:=.64 if p.spacing<.8 and q.spacing<.8 else .711
        if p.partner==q:
            if p.hug>.0 or q.hug>.0:
                gap=.365
            else:
                # The two people leave an embrace under their own power.
                # Never teleport the first person directly to a full gap.
                gap=minf(gap,p.pos.distance_to(q.pos)+dt*.58)
        if at.distance_squared_to(q.pos)<gap*gap:
            var away:=at-q.pos
            at=q.pos+away.normalized()*gap if not away.is_zero_approx() else p.pos
    return slide(p,at)

func move(p: Guest,dt: float) -> void:
    if p.in_coach or p.seat:
        return
    p.passing=move_toward(p.passing,.0,dt*2.58)
    var route:=_course(p)
    var resting:=p.stay>.0 or p.listen>.0 or p.held_for_arrival
    var adjust:=route.length_squared()>.027
    var direction:=p.facing if resting or not adjust else route.normalized()
    if adjust and not resting:
        p.facing=direction
    var turn:=angle_difference(p.rotation.y,atan2(direction.x,direction.y))
    var cap:=4.23 if not resting else 3.48
    var step:=clampf(turn*(1.-exp(-dt*8.46)),-cap*dt,cap*dt)
    if absf(turn)>1.24 and p._turn_time<=.0 and p.motion.length_squared()<.04 and not resting:
        p._turn_time=.46
        p._turn_anim="turnL" if turn>.0 else "turnR"
    p._turn_time-=dt
    p.rotation.y+=step
    if not resting:
        route*=1.-smoothstep(.64,2.,absf(turn))
    p.course=route
    var accel:=4.1 if resting or route.length_squared()<p.motion.length_squared() else 2.82
    p.motion=p.motion.move_toward(route,dt*(accel+3.1*p.passing))
    var next:=_safe(p,p.pos+p.motion*dt,dt)
    var displacement:=next-p.pos
    if p.wish.length_squared()>.02 and displacement.dot(p.wish.normalized())<dt*.16:
        p.stalled+=dt
    else:
        p.stalled=maxf(.0,p.stalled-dt*1.45)
    p.moved+=displacement.length()
    p.motion=(displacement/dt).limit_length(maxf(p.motion.length(),.52))
    p.velocity=Vector3(p.motion.x,.0,p.motion.y)
    p.pos=next
    p.position=Vector3(p.pos.x,Station.floor_y(p.pos.x),p.pos.y)
    p.avatar.lean=clampf(-step/dt*p.motion.length()*.015,-.113,.113)
    p.shoulder=clampf(p.motion.cross(p.wish)*.44,-.73,.73)
