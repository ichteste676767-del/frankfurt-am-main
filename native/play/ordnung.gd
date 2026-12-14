extends Node3D
## Foot patrols, pursuit and consequences of street events.
const Officer=preload("res://play/streife.gd")
const CAPTURE_TIME:=3.4
var game
var heat:=0.
var health:=100
var flash:=.0
var remotes: Array[Officer]=[]
var _delay:=.0
var _recover:=.0
var _contact:=.0
var _since_seen:=.0
var _cooldown:=.0
var _number:=0
var _rng:=RandomNumberGenerator.new()
var _patrol_wait:=.0

func setup(owner_node) -> void:
    game=owner_node
    _rng.seed=6939
    game.departing.connect(_leave_area)

func level() -> int:
    return clampi(ceili(heat/32.),0,3)

func raise_heat(amount: float) -> void:
    if amount<=0.:
        return
    if heat<=0.:
        _delay=1.5
        _since_seen=0.
    heat=clampf(heat+amount,0.,96.)
    _cooldown=4.

func hurt(amount: int) -> void:
    if amount<=0 or _recover>0.:
        return
    health=maxi(0,health-amount)
    flash=.47
    _recover=1.48
    if health==0:
        _reset_player(false)

func _remove(p: Officer) -> void:
    remotes.erase(p)
    p._physical(false)
    p.hide()
    p.queue_free()

func _leave_area() -> void:
    for p in remotes.duplicate():
        _remove(p)
    _contact=.0
    _delay=3.5 if heat>.0 else .0
    _patrol_wait=.0

func clear() -> void:
    _leave_area()
    heat=.0
    _since_seen=.0
    _cooldown=.0
    _patrol_wait=12.
    game.jagd.clear()

func _reset_player(arrested: bool) -> void:
    clear()
    health=100
    _recover=2.
    var penalty:=mini(game.cash,7500 if arrested else 4000)
    game.jobs.cancel("Auftrag verloren")
    game.travel(4)
    game.earn(-penalty,"Festgenommen" if arrested else "Wieder auf den Beinen")
    if arrested:
        game.say_line("cop_12",4)

func interrupted(p: Officer) -> void:
    p.interrupt()
    _contact=.0
    if p.down:
        _delay=maxf(_delay,3.8)

func _place(spot: Vector3, at: Vector3) -> Officer:
    var officer:=Officer.new()
    add_child(officer)
    _number+=1
    officer.arrive(_number,spot,at,game.leben.ways,_rng)
    remotes.append(officer)
    return officer

# Require the complete silhouette to be outside the camera, with extra
# room for the first step and a quick pan. Also used for the patrol car.
func offscreen(at: Vector3,padding: float) -> bool:
    var eye: Vector3=game.camera.to_local(at)
    var depth: float=-eye.z
    if depth< -padding:
        return true
    var view: Vector2=game.camera.get_viewport().get_visible_rect().size
    var aspect:=maxf(1.,view.x/maxf(view.y,1.))
    var half_width:=tan(deg_to_rad(game.camera.fov)*.5)*aspect
    return absf(eye.x)>maxf(.0,depth+padding)*half_width+padding

func _free(spot: Vector3,from_car: bool) -> bool:
    if not offscreen(spot+Vector3.UP,.97) or not game.leben._space(Vector2(spot.x,spot.z),null,1.38):
        return false
    for other in remotes:
        if other.global_position.distance_squared_to(spot)<10.:
            return false
    if not from_car and not game.verkehr.nearby(spot,3.35).is_empty():
        return false
    var space:=get_world_3d().direct_space_state
    var hit:=space.intersect_ray(PhysicsRayQueryParameters3D.create(spot+Vector3.UP*.43,spot-Vector3.UP*.32,1))
    if hit.is_empty() or hit.normal.y<.85 or absf(hit.position.y-spot.y)>.18:
        return false
    var query:=PhysicsShapeQueryParameters3D.new()
    query.shape=game.player.collider.shape
    query.transform=Transform3D(Basis.IDENTITY,hit.position+game.player.collider.position+Vector3.UP*.045)
    query.collision_mask=1|4
    return space.intersect_shape(query,1).is_empty()

func _create(at: Vector3,index: int,patrol:=false) -> void:
    var ways=game.leben.ways
    var here:=Vector2(at.x,at.z)
    var spawn: Vector3=Vector3.INF if patrol or index>0 else game.jagd.foot_point()
    if spawn.is_finite() and (spawn.distance_to(at)<8. or not _free(spawn,true)):
        spawn=Vector3.INF
    var view: Vector3=game.camera.movement(Vector2.DOWN)
    var facing:=Vector2(view.x,view.z)
    var side:=1. if _number%2==0 else -1.
    if not spawn.is_finite():
        # Enter from a side street or the far side of the camera. Snap to
        # the same walkable pavement graph that the crowd uses.
        for i in 28:
            var turn:=side*(1.34+.275*(i%7))*(-1. if i%2 else 1.)
            var radius: float=(14. if patrol else 17.)+float(i%4)*2.1
            var probe:=here+facing.rotated(turn)*radius
            var id: int=ways.nearest(probe,3.8,false,true)
            if id<0:
                continue
            var point: Vector2=ways.points[id]
            if here.distance_squared_to(point)<132.25 or not _free(ways.floor_at(point),false):
                continue
            if not ways.clear(point,here,4):
                var target: int=ways.nearest(here)
                if target<0 or ways.graph.get_id_path(id,target).is_empty():
                    continue
            spawn=ways.floor_at(point)
            break
    if not spawn.is_finite():
        _delay=1.2
        _patrol_wait=3.5
        return
    var p:=_place(spawn,at)
    _delay=4.2
    if patrol:
        p.set_walk("walk",1.)
        p.patrol_heading=p.pos.direction_to(here+facing*6.8)
        p.facing=p.patrol_heading
        p.initial_pose()
    else:
        game.say_line("cop_2" if game.fahren.active else ("cop_1" if index==0 else "cop_10"),2)

func _patrol(dt: float,at: Vector3) -> void:
    _patrol_wait-=dt
    if remotes.is_empty() and _patrol_wait<=0. and absf(at.y)<1.9 and game.player.state in ["foot","drive"]:
        _create(at,0,true)
    var here:=Vector2(at.x,at.z)
    for p: Officer in remotes.duplicate():
        var far:=p.global_position.distance_squared_to(at)
        if far>83.*83. or absf(at.y)>12. or (far>47.*47. and offscreen(p.global_position,.9)):
            _remove(p)
            _patrol_wait=2.
            continue
        p.walk_beat(dt,here,game.camera.global_position,game.verkehr)

func tick(dt: float) -> void:
    if game.screen!="play":
        return
    flash=maxf(0.,flash-dt)
    _recover=maxf(0.,_recover-dt)
    var at: Vector3=game.player.global_position
    if heat<=0.:
        if not game.club.in_club:
            _patrol(dt,at)
        return
    _delay-=dt
    _cooldown-=dt
    var nearest:=INF
    var moving: bool=game.fahren.active and absf(game.fahren.car.speed)>2.
    if not game.club.in_club:
        var count:=0
        for p: Officer in remotes.duplicate():
            if p.global_position.distance_squared_to(at)>88.*88.:
                _remove(p)
                continue
            if not p.down:
                count+=1
            if p.gait!="run":
                p.set_walk("run",1.)
            var gap:=p.pursue(game,dt,level())
            if heat<=0.:
                return
            nearest=minf(nearest,gap)
        if _delay<=0. and count<mini(level(),2) and remotes.size()<5 and not moving and absf(at.y)<2. and game.player.state!="swim":
            _create(at,count)
    var chase_distance: float=game.jagd.distance()
    _since_seen=.0 if nearest<9.5 or chase_distance<25. else _since_seen+dt
    var grab:=nearest<(2.8 if game.fahren.active else 1.65) and not moving
    _contact=clampf(_contact+(dt if grab else -2.5*dt),0.,CAPTURE_TIME)
    if _contact>=CAPTURE_TIME:
        _reset_player(true)
        return
    if _cooldown<=0. and _since_seen>2.8:
        heat=maxf(0.,heat-dt*(7. if nearest>22. and chase_distance>42. else 4.))
    if heat<=0.:
        clear()
        game.hud.notice("Polizei abgehängt",2.5)
        if not game.club.in_club:
            game.say_line("cop_14",2)

func arrest_progress() -> float:
    return _contact/CAPTURE_TIME
