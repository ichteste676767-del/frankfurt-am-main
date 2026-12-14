extends "res://street/leben_person.gd"
## Officers use the same body, event track and motion capture as residents.
## Their route and intentions come from the pursuit, not the crowd scheduler.
var _route_wait:=.0
var _step_back:=.0
var _swing_wait:=.0
var _swing_time:=-1.
var _side:=.0
var _space: PhysicsDirectSpaceState3D
var patrol_heading:=Vector2.DOWN

func arrive(number: int, spot: Vector3, at: Vector3, ways: Ways, rng: RandomNumberGenerator) -> void:
    var id: String="cop_m" if number%2==1 else "cop_f"
    setup(-number,id,Vector2(spot.x,spot.z),ways,1,rng)
    name="Streife_%d"%number
    _space=get_world_3d().direct_space_state
    _side=1. if number%2==1 else -1.
    _swing_wait=1.3
    facing=(Vector2(at.x,at.z)-pos).normalized()
    style="local"
    set_walk("run",1.)
    initial_pose()

# Anticipate a passer-by's path before the final capsule separation. Never
# copy the temporary correction into the long-term heading of the beat.
func _passers(step: Vector2) -> Vector2:
    if step.is_zero_approx():
        return step
    var closest:=1.16
    var offset:=Vector2.ZERO
    var forward:=step.normalized()
    var across:=forward.orthogonal()
    for other in neighbours:
        if not is_instance_valid(other) or other.is_queued_for_deletion():
            continue
        var delta: Vector2=other.pos-pos
        if delta.dot(forward)<.0 or delta.length_squared()>21.:
            continue
        var closing: Vector2=step-other.motion
        var eta:=delta.dot(closing)/maxf(.001,closing.length_squared())
        if eta<.0 or eta>closest:
            continue
        var gap:=delta-closing*eta
        if gap.length_squared()>.99:
            continue
        closest=eta
        var side:=gap.dot(across)
        var sign_x:=-signf(side) if absf(side)>.075 else 1.
        offset=across*sign_x*minf(1.38,(1.02-absf(side))/maxf(.33,eta))
    if offset.is_zero_approx():
        return step
    var preferred:=(step+offset).limit_length(step.length())
    var target:=pos+preferred*.52
    if _ways.clear(pos,target,4) and _can_step(target):
        return preferred
    return step*clampf(closest-.18,.0,.73)

func _can_step(at: Vector2) -> bool:
    if not _slide.is_zero_approx() or (_ways.cell(pos)&63)<4:
        return _slide_clear(at)
    # Footpaths and driveable ground share the same clearance field.
    if (_ways.cell(at)&63)<4:
        return false
    var delta:=at-pos
    if delta.is_zero_approx():
        return true
    var start:=global_position+Vector3.UP*.94
    var end:=start+Vector3(delta.x,0.,delta.y)*(1.+.26/delta.length())
    return _space.intersect_ray(PhysicsRayQueryParameters3D.create(start,end,1)).is_empty()

func _steer(goal_: Vector2,dt: float) -> Vector2:
    _route_wait-=dt
    if _route_wait<=.0:
        _route_wait=.29
        route.clear()
        if not _ways.clear(pos,goal_,5):
            var stop_id:=_ways.nearest(goal_)
            if stop_id>=0:
                var stop:=Ways.Stop.new([stop_id,goal_.x,goal_.y,0.,0.,"walk",""])
                route=_ways.route(pos,stop,.0)
    while not route.is_empty() and route[0].distance_squared_to(pos)<.36:
        route.remove_at(0)
    var direction:=pos.direction_to(goal_ if route.is_empty() else route[0])
    if not _can_step(pos+direction*.17):
        for turn: float in [.76,-.76,1.35,-1.35]:
            var around:=direction.rotated(turn*_side)
            if _can_step(pos+around*.16):
                return around
    return direction

# An ordinary patrol follows its own street. Only pursuit tracks the player.
func walk_beat(dt: float,here: Vector2,eye: Vector3,traffic) -> void:
    distance=pos.distance_to(here)
    camera_distance=global_position.distance_to(eye)
    detail(0 if camera_distance<9. else 1 if camera_distance<23. else 2,true,distance<5.)
    think_time-=dt
    if not busy and think_time<=.0:
        think_time=1.7
        wish=Vector2.ZERO
        for angle: float in [.0,.48,-.48,1.,-1.,1.62,-1.62,PI]:
            var way:=patrol_heading.rotated(angle*_side)
            var target:=pos+way*3.25
            if not _ways.clear(pos,target,5,false) or not _can_step(pos+way*.63):
                continue
            if target.distance_squared_to(here)<2. or not traffic.nearby(_ways.floor_at(target),2.2).is_empty():
                continue
            patrol_heading=way
            facing=way
            wish=way*1.35
            break
    if not busy:
        course=_passers(wish)
        gaze=Vector2(.23*sin(1.42*avatar.clock+phase),.026*cos(.78*avatar.clock+phase))
    integrate(dt,here)
    animate(dt,.0)

func interrupt() -> void:
    _swing_time=-1.
    _swing_wait=1.3
    _step_back=.18
    course=Vector2.ZERO
    motion=Vector2.ZERO

func _visible_player(at: Vector3) -> bool:
    var offset:=Vector3.UP*1.24
    return _space.intersect_ray(PhysicsRayQueryParameters3D.create(global_position+offset,at+offset,1)).is_empty()

func pursue(game,dt: float,rank: int) -> float:
    var at: Vector3=game.player.global_position
    var goal_:=Vector2(at.x,at.z)
    distance=pos.distance_to(goal_) if absf(at.y-position.y)<2. else INF
    camera_distance=global_position.distance_to(game.camera.global_position)
    var visible_now:=distance<10. and _visible_player(at)
    var ready:=not busy and not down
    var driving: bool=game.fahren.active
    _swing_wait=maxf(0.,_swing_wait-dt)
    _step_back=maxf(0.,_step_back-dt)
    if down or eliminated:
        course=Vector2.ZERO
    if ready:
        facing=pos.direction_to(goal_)
        var stop:=2.34 if driving else 1.16
        if not visible_now or distance>stop+.07:
            var approach:=_steer(goal_,dt)
            var top:=4.12+float(rank)*.19
            var difference:=distance-stop if visible_now else distance
            course=_passers(approach*clampf(difference*3.1,.55,top))
        else:
            course=Vector2.ZERO
        if distance<stop+1.23:
            motion=motion.move_toward(course,dt*12.)
        elif motion.length()<2.3:
            motion=motion.move_toward(course,dt*4.6)
        if not driving and visible_now and distance<1.52 and _swing_wait<=0. and game.player.state=="foot":
            react("punch",.85,at)
            avatar.rate=1.43
            _swing_time=.33
            _swing_wait=1.9
    elif _step_back>0.:
        _towards=goal_
    # Resolve at the recorded moment of contact. The player can interrupt
    # the event, back away or step to the side before it gets there.
    if _swing_time>0.:
        _swing_time-=dt
        if _swing_time<=0. and not down and _event=="punch" and not driving and visible_now and distance<1.67:
            game.streit.counter(self,10+rank*2)
            if is_queued_for_deletion():
                return INF
    detail(0 if camera_distance<8. else 1 if camera_distance<22. else 2,true,not eliminated and distance<5.)
    integrate(dt,goal_)
    animate(dt,.0)
    if down or busy and _event!="punch":
        return INF
    return distance if visible_now or distance>=10. else INF
