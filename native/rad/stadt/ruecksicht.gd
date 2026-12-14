extends RefCounted
## Short-horizon steering on the shared path. Compare the swept handlebar
## and wheels to where each person will be when the rider arrives there.
## No collision impulse, removal or repositioning of other street users.
const Ride=preload("res://rad/stadt/fahrt.gd")
const Path=preload("res://rad/stadt/weg.gd")
# Intersection of both approaches with the surveyed line 16 track.
# Fixed normal, independent of the rider's current steering angle.
const TRACK:=Vector2(-789.62,112.06)
const ACROSS_TRACK:=Vector2(.802,-.597)
const PASS:=[.0,1.52,-1.52,2.4,-2.4]
var crowd
var traffic
var tram
var ways
var player:=Vector2.INF
var velocity:=Vector2.ZERO
var player_radius:=.36
var stands:Array=[]
var near_cars:=[]
var _refresh:=.0
var _center:=Vector2.INF
var _contact:=PackedVector4Array()
var _radius:=PackedFloat32Array()
var _rider:Ride
var _origin:=PackedVector2Array()
var _side:=PackedVector2Array()
var _first_walker:=0
var _last_walker:=0
var _step:float
var _trial:float
var _pace:float
var _best:float
var _choice:float

func setup(game) -> void:
    crowd=game.leben
    traffic=game.verkehr
    ways=crowd.ways
    tram=crowd.tram

func observe(dt:float,eye:Vector2,body:Vector3,speed:Vector3) -> void:
    player=Vector2(body.x,body.z) if body.y> -1.5 and body.y<2.1 else Vector2.INF
    velocity=Vector2(speed.x,speed.z).limit_length(18.)
    player_radius=.47 if velocity.length_squared()>17. else .37
    _refresh-=dt
    if traffic and (_refresh<=.0 or eye.distance_squared_to(_center)>400.):
        _refresh=.32
        _center=eye
        near_cars.clear()
        for w in traffic.cars:
            if Vector2(w.position.x,w.position.z).distance_squared_to(eye)<16900.:
                near_cars.append(w)
        if traffic.patrol and not near_cars.has(traffic.patrol):
            near_cars.append(traffic.patrol)

func _add(p:Vector2,v:Vector2,radius:float) -> void:
    _contact.append(Vector4(p.x,p.y,v.x,v.y))
    _radius.append(radius)

func _walkers(group:Array) -> void:
    var r:=_rider
    for p in group:
        var d:Vector2=p.pos-r.at
        if d.length_squared()>225. or d.dot(r.dir)< -2.5:
            continue
        _add(p.pos,p.motion,.80 if p.down else .42 if p._bag else .34)
        # A walker can step around a slow bicycle even as the rider
        # waits. Borrow the pedestrian solver's own checked footwork,
        # preserving the destination and never pushing a character.
        if d.length_squared()<11.56 and r.speed<2.52 and not p.busy and not p.down:
            _footwork(p,r,d)

func _footwork(p,r:Ride,d:Vector2) -> void:
    if p.escort or p.flee_time>.0 or p.avatar.lock_pose or p.conversing:
        return
    if p.room.target.is_finite() or p.pos.distance_squared_to(player)<1.9:
        return
    var walking:Vector2=p.motion.lerp(p.course,.37)
    if walking.length_squared()<.04:
        if r.held<1.17 or d.dot(r.dir)<.0 or d.length_squared()>4.84 or p.partner: return
        walking=-r.dir
    var relative:=walking-r.dir*r.speed
    var t:=clampf(-d.dot(relative)/maxf(.01,relative.length_squared()),.0,1.52)
    var nearest:=d+relative*t
    var across:=Vector2(-r.dir.y,r.dir.x)
    var end:=maxf(.0,absf(nearest.dot(r.dir))-.55)
    if end*end+pow(nearest.dot(across),2)>.78 or t<.05:
        return
    var right:=Vector2(-walking.y,walking.x).normalized()
    var best:=INF
    var target:=Vector2.INF
    var road:bool=(ways.cell(p.pos)&192)==64
    for side in [right,-right,across,-across]:
        var v:Vector2=side
        var reach:=clampf(.96-v.dot(d)+absf(v.dot(r.dir))*.47,.39,1.26)
        var step:Vector2=p.pos+v*reach+walking.normalized()*.20
        if not ways.clear(p.pos,step,4,road) or step.distance_squared_to(player)<1.24:
            continue
        var location:=step-r.at
        var clearance:=sqrt(pow(location.dot(across),2)+pow(maxf(.0,absf(location.dot(r.dir))-.61),2))
        if clearance<.76: continue
        var cost:float=p.room._cost(p,step,t)+reach-.35*minf(1.1,clearance)
        if cost<best:
            best=cost
            target=step
    if target.is_finite():
        p.room._commit(p.pos,target,walking.normalized(),t)

# Only at a camera cut. Choose a free point *before* first showing an
# arriving rider if the newly populated crowd covers the old position.
func arrival(r:Ride,others:Array) -> void:
    for i in 12:
        var s:=fposmod(r.s+(-1. if i%2 else 1.)*float((i+1)/2)*2.65,r.route.length)
        var point:=r.at if i==0 else r.route.position(s)
        if point.distance_squared_to(player)<7.: continue
        if tram and tram.visible and tram.blocks(point,1.,1.4): continue
        var free:=true
        for p in crowd.people:
            if point.distance_squared_to(p.pos)<4.:
                free=false
                break
        if not free: continue
        for other:Ride in others:
            if other!=r and point.distance_squared_to(other.at)<9.:
                free=false
                break
        for stand in stands:
            if point.distance_squared_to(Vector2(stand.centre.x,stand.centre.z))<5.:
                free=false
                break
        for car in near_cars:
            if point.distance_squared_to(Vector2(car.position.x,car.position.z))<13.:
                free=false
                break
        if not free: continue
        if i>0:
            r.s=s
            r.at=point
            r.dir=r.route.side_at(s).orthogonal()
            r.yaw=atan2(r.dir.x,r.dir.y)
            r.lane=.0
            r.slope=.0
        return

func _gather(r:Ride,others:Array) -> void:
    _contact.clear()
    _radius.clear()
    var d:=r.at.distance_squared_to(player)
    if d<576.:
        _add(player,velocity,player_radius)
        if r.look_time<=.0 and d<23. and d>6. and (player-r.at).dot(r.dir)>.5:
            r.attention(player,.63)
    _first_walker=_contact.size()
    if crowd:
        _walkers(crowd.people)
        _walkers(crowd.patrols)
    _last_walker=_contact.size()
    for stand in stands:
        if not stand.node.visible: continue
        var p:=Vector2(stand.centre.x,stand.centre.z)
        if p.distance_squared_to(r.at)<180.:
            var axis:=Vector2(sin(stand.yaw),cos(stand.yaw))
            var v:=velocity if p.distance_squared_to(player)<.03 else Vector2.ZERO
            _add(p+axis*.5,v,.36)
            _add(p-axis*.5,v,.36)
    for other:Ride in others:
        if other==r or other.at.distance_squared_to(r.at)>324.:
            continue
        # On the forecourt the rider ahead sets the pace. A following
        # bicycle must never cause the leading rider to emergency-brake.
        if r.route.id>=Path.WACHE and other.route==r.route:
            if absf(wrapf(other.s-r.s,-.5*r.route.length,.5*r.route.length))<14.: continue
        var motion:=other.dir*other.speed
        _add(other.at-other.dir*.5,motion,.37)
        _add(other.at+other.dir*.5,motion,.37)
    for w in near_cars:
        var p:=Vector2(w.position.x,w.position.z)
        var delta:=p-r.at
        if delta.length_squared()>900. or absf(w.position.y)>1.65:
            continue
        var f:=Vector2(w.forward.x,w.forward.z)
        var v:Vector2=f*w.speed
        # Cull cars going past on the parallel carriageway.
        var rel:=r.dir*maxf(2.,r.speed)-v
        var t:=clampf(delta.dot(rel)/maxf(.01,rel.length_squared()),.0,2.4)
        if (delta-rel*t).length_squared()>31.:
            continue
        var end:Vector2=f*(w.half_length-.58)
        var radius:float=w.half_width+.21+maxf(w.doors.x,w.doors.y)*.65
        _add(p-end,v,radius)
        _add(p,v,radius)
        _add(p+end,v,radius)

func _score(lane:float,preference:float) -> void:
    var r:=_rider
    var loss:=absf(lane-preference)*.39+absf(lane-r.lane)*.12
    loss+=absf(lane-r.want)*(.73 if r.passing>.0 else .19)
    if loss>=_best:
        return
    var pace:=INF
    var penalty:=.0
    var run:=maxf(4.5,absf(lane-r.lane)*3.1)
    for i in _origin.size():
        var ds:=i*_step
        var t:=ds/_trial
        var side:=_side[i]
        var offset:=lerpf(r.lane,lane,smoothstep(.0,run,ds))
        var pos:=_origin[i]+side*offset
        var axis:=side.orthogonal()
        var danger:=.0
        for j in _contact.size():
            var q:=_contact[j]
            var delta:=Vector2(q.x+t*q.z,q.y+t*q.w)-pos
            if delta.length_squared()>11.:
                continue
            var along:=delta.dot(axis)
            if i==0 and along<-.21:
                continue
            var across:=absf(delta.dot(side))
            var width:=_radius[j]+.38
            if across>width+.73:
                continue
            var x:=maxf(.0,absf(along)-.57)
            var room:=sqrt(x*x+across*across)-width
            danger=maxf(danger,(.65-room)*(1.-.16*t))
            # A walker already passing the bar has less need of the
            # high-speed comfort margin. Roll through at walking pace,
            # preserving actual shoulder and luggage clearance.
            if r.speed<1.46 and j>=_first_walker and j<_last_walker and across>width-.025 and room<.24:
                pace=minf(pace,.82)
                continue
            if room<.27:
                var safe:=maxf(.0,ds+maxf(.0,along)-.57-width-.46)
                var v:=sqrt(4.62*safe)
                if room>.065:
                    v=lerpf(v,_trial,smoothstep(.065,.27,room))
                pace=minf(pace,v)
        penalty=maxf(penalty,danger)
        if pace<=.01:
            break
    loss+=penalty*3.2+maxf(.0,_trial-pace)*1.47
    if loss<_best:
        _best=loss
        _pace=pace
        _choice=lane

# Return true only for an audible, imminent passing warning.
func plan(r:Ride,others:Array) -> bool:
    _rider=r
    _gather(r,others)
    var room:=r.corridor()
    var pref:=clampf(r.preference(),room.x,room.y)
    var old:=r.want
    r.limit=INF
    var ring:=false
    if _contact.is_empty():
        r.want=clampf(old if r.passing>.0 else pref,room.x,room.y)
    else:
        _trial=maxf(2.42,r.speed)
        _step=_trial*.15
        _origin.clear()
        _side.clear()
        for i in 16:
            _origin.append(r.route.position(r.s+i*_step))
            _side.append(r.route.side_at(r.s+i*_step))
        _pace=INF
        _best=INF
        _score(clampf(old,room.x,room.y),pref)
        for delta in PASS:
            if _best<.12: break
            var lane:=clampf(pref+float(delta),room.x,room.y)
            if absf(lane-old)>.04:
                _score(lane,pref)
        r.want=_choice
        r.limit=_pace
        if absf(r.want-old)>.46:
            r.passing=.87
        if r.chime<=.0 and r.heard<=.0 and r.speed>2. and r.distance<29.:
            var ahead:=(player-r.at).dot(r.dir)
            ring=(ahead>2. and ahead<8.6 and absf(r.dir.cross(player-r.at))<1.46) or (r.limit<r.speed-.86 and _best>2.7)
            if ring:
                r.chime=10.+fposmod(r.clock,5.)
    if r.route.id>=Path.WACHE:
        crossing(r,others)
    # Do not enter the track until the rear wheel can clear the entire
    # crossing. When the tram is at the stop its three boxes still count.
    if tram and r.route.id==Path.KAISER and tram.visible:
        var delta:=TRACK-r.at
        var front:=delta.dot(ACROSS_TRACK)*signf(r.dir.x)
        if front>2.1 and front<16. and delta.length_squared()<300. and tram.blocks(TRACK,1.58,6.4):
            r.limit=minf(r.limit,sqrt(3.9*maxf(.0,front-4.9)))
    return ring

# The two narrow crossings have a passing place on the island west
# of the track. Never wait on the track or in the other rider's exit.
# Eastbound traffic has priority on simultaneous arrivals.
func crossing(r:Ride,others:Array) -> void:
    var x:=r.at.x
    var east:=r.dir.x>.10
    var station:=east and x> -831. and x< -822. and r.at.y>115.
    var shops:=not east and x> -754. and x< -742.
    var island:=x> -804. and x< -789.
    for other:Ride in others:
        if other==r or other.route!=r.route: continue
        var separation:=fposmod(other.s-r.s,r.route.length)
        if separation<14.:
            var space_ahead:=separation-3.32
            var following:=sqrt(other.speed*other.speed+3.86*maxf(.0,space_ahead))
            r.limit=minf(r.limit,maxf(.0,following+minf(.0,space_ahead)))
        if r.route.id!=Path.KAISER or (not station and not shops and not island): continue
        var y:=other.at.x
        var space:=INF
        if east and other.dir.x<.0:
            if station and y> -822. and y< -798.5:
                space=-824.-x
            elif island and x< -794. and y< -753. and y> -794.:
                space=-796.5-x
        elif not east and other.dir.x>.0:
            # A tram bringing passengers onto the island needs more
            # space. Keep the second rider on the shopping street.
            var grant:=-818. if tram and tram.visible else -799.
            if shops and y>grant and y< -748.:
                space=x+751.5
            elif island and x> -799. and y> -826.8 and y< -795.:
                space=x+796.9
        if is_finite(space):
            r.limit=minf(r.limit,sqrt(4.*maxf(.0,space)))
