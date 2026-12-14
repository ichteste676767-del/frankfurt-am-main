extends RefCounted
## Arcade bicycle model, +Z forward. Speed is measured at the rear axle.
## Rear slip rotates the actual travel vector, not just the rendered model.
## The fitted front wheels use the same angle and wheelbase in lack.gdshader.
const Wagen=preload("res://verkehr/wagen.gd")
const Strike=preload("res://verkehr/blech_kontakt.gd")
const STEP:=1./60.
# Standing acceleration, terminal speed and lateral grip. The short wheelbase
# also changes the parking radius independently of the drivetrain.
const HANDLING:={
    "sedan": Vector3(7.10,26.,10.9),
    "taxi": Vector3(6.75,25.,10.5),
    "wagon": Vector3(6.60,25.,10.3),
    "hatch": Vector3(6.90,24.,11.1),
    "suv": Vector3(6.35,24.,9.90),
    "van": Vector3(5.45,21.,9.20),
    "coupe": Vector3(9.20,31.,11.8),
    "roadster": Vector3(8.95,30.,12.1)
}
var tuning: Vector3
var slip:=.0
var impact:=.0
var strike: Strike
var _last_body:=0
var _quiet:=.0
var _last_hit:=.0
var _recoil:=Vector3.ZERO
var _twist:=.0
var _spring:=Vector2.ZERO
var _rate:=Vector2.ZERO
var _carry:=1.
var game
var car: Wagen
var chassis:=PhysicsShapeQueryParameters3D.new()
var ray:=PhysicsRayQueryParameters3D.new()
var rear:=.0
var track:=.0
var shift:=.0
var _push:=.0
var _gear:=.0
var _wheels:=PackedVector3Array()
var boost:=1.
var boosting:=false
var _refill_wait:=.0
var _empty:=false
var _reaction_wait:=.0
const Contact=preload("res://play/fahrkontakt.gd")
var contact: Contact

func setup(app,w: Wagen,manual_drive:=false) -> void:
    game=app
    car=w
    tuning=HANDLING.get(w.type,HANDLING.sedan)
    rear=w.meta.wheels[0][2]
    track=w.meta.wheels[1][0]
    for wheel: Array in w.meta.wheels:
        _wheels.append(Vector3(wheel[0],.0,wheel[2]))
    var box:=BoxShape3D.new()
    box.size=Vector3(w.half_width*2.+.10,w.height-.14,w.half_length*2.+.08)
    chassis.shape=box
    # Only the player's moving hull resolves actors separately. AI,
    # delivery and door clearance retain the full obstruction query.
    if manual_drive:
        contact=Contact.new()
        contact.setup(game,car)
    chassis.collision_mask=1 if manual_drive else 1|4
    chassis.margin=.015
    ray.collision_mask=1

# Exact constant-curvature arc, including the offset of the rear axle
# from the centre of the model. Reversing retraces the very same arc.
func arc(distance: float,curvature: float,sideslip:=.0) -> Transform3D:
    var turn:=distance*curvature
    var chord:=2.*sin(turn*.5)/curvature if absf(curvature)>.00001 else distance
    var mid:=car.yaw+turn*.5-sideslip
    var next:=Basis(Vector3.UP,car.yaw+turn)
    var origin:=car.position+Vector3(sin(mid),.0,cos(mid))*chord
    origin+=(Vector3(sin(car.yaw),.0,cos(car.yaw))-next.z)*rear
    return Transform3D(next,origin)

# Reject unsupported tyres, stairs, steep faces and the cut-out at the
# river. A real bridge deck provides support in exactly the same way as land.
func _ground(space: PhysicsDirectSpaceState3D,pose: Transform3D) -> Transform3D:
    var heights:=Vector4.ZERO
    for i in 4:
        var p:=pose*_wheels[i]
        ray.from=p+Vector3.UP*.268
        ray.to=p-Vector3.UP*.245
        var hit:=space.intersect_ray(ray)
        if hit.is_empty() or hit.normal.y<.92 or absf(hit.position.y-p.y)>.151:
            return Transform3D(Basis.IDENTITY,Vector3.INF)
        heights[i]=hit.position.y
    pose.origin.y=(heights.x+heights.y+heights.z+heights.w)*.25
    var pitch:=(heights.z+heights.w-heights.x-heights.y)*.5/car.wheelbase
    var bank:=(heights.y+heights.w-heights.x-heights.z)*.25/track
    var normal:=(pose.basis*Vector3(-bank,1.,-pitch)).normalized()
    var left:=normal.cross(pose.basis.z).normalized()
    pose.basis=Basis(left,normal,left.cross(normal))
    return pose

func _box(pose: Transform3D) -> Transform3D:
    return pose.translated_local(Vector3.UP*(.117+car.height*.5))

# Sweep the complete body and test the rotated destination separately.
# At parking speed the front corners move sideways much more than the axle.
func _clearance(space: PhysicsDirectSpaceState3D,motion: Vector3) -> float:
    chassis.transform=_box(car.pose)
    chassis.motion=motion
    var fractions:=space.cast_motion(chassis)
    chassis.motion=Vector3.ZERO
    return fractions[0]*motion.length() if fractions.size() else .0

func _person(at: Vector3,velocity: Vector3,direction: float,curvature: float,reach: float) -> float:
    var delta:=at-car.position
    if absf(delta.y)>1.65 or delta.length_squared()>pow(reach+car.half_length+5.,2):
        return reach
    var along:=car.forward.dot(delta)*direction
    if along<.0:
        return reach
    var gap:=along-car.half_length
    var eta:=clampf(gap/maxf(absf(car.speed),2.),.0,1.35)
    var lateral:=car.left.dot(delta)
    var crossing:=lateral+car.left.dot(velocity)*eta
    var bend:=curvature*gap*(gap*.5+car.half_length-direction*rear)
    var side:=car.half_width+.49
    if absf(lateral)>side and absf(crossing-bend)>side and lateral*(crossing-bend)>.0:
        return reach
    return minf(reach,maxf(.0,gap-.78+minf(.0,car.forward.dot(velocity)*eta*direction)))

func _room(space: PhysicsDirectSpaceState3D,direction: float,curvature: float,reach: float) -> float:
    # The patrol anticipates obstructions. Manual driving tests the swept
    # volume for this tick only. A long chord through the next corner would
    # brake the car for a wall that the wheels were already steering around.
    var distance:=reach
    if not contact:
        distance=_clearance(space,arc(reach*direction,curvature).origin-car.position)
        for p in game.leben.people:
            distance=_person(p.global_position,p.velocity,direction,curvature,distance)
    for p in game.service.visible_actors:
        distance=_person(p.global_position,Vector3.ZERO,direction,curvature,distance)
    return distance

# People in the path step to the nearer side of the lane. The crowd
# picks a walkable retreat on its own map. Until they have actually moved,
# the ordinary clearance checks still apply.
func _yield_lane(dt: float,throttle: float) -> void:
    _reaction_wait=maxf(.0,_reaction_wait-dt)
    if _reaction_wait>.0 or (absf(car.speed)<.5 and absf(throttle)<.1):
        return
    _reaction_wait=.15
    var direction:=signf(car.speed) if absf(car.speed)>=.5 else signf(throttle)
    var reach:=car.half_length+clampf(absf(car.speed)*1.24,2.4,16.)
    if contact:
        # People notice the car at different times. Never turn a near miss
        # into a contact by teleporting someone out of the way.
        reach=car.half_length+clampf(absf(car.speed)*.82+2.25,3.8,13.)
    for p in game.leben.people:
        var diff: Vector3=p.global_position-car.position
        if absf(diff.y)>1.35 or diff.length_squared()>reach*reach+5.:
            continue
        var forward:=direction*car.forward.dot(diff)
        var lateral:=car.left.dot(diff)
        if forward<.0 or forward>reach or absf(lateral)>car.half_width+.61:
            continue
        if contact and forward>car.half_length+(reach-car.half_length)*(.64+.09*(p.uid%5)):
            continue
        if p.busy or p.down or p.flee_time>.0:
            continue
        var side:=1. if lateral>.0 else -1.
        p.flee(p.global_position-car.left*side-car.forward*direction*.12,1.27)

func _can_move(space: PhysicsDirectSpaceState3D,pose: Transform3D) -> bool:
    if not pose.origin.is_finite():
        return false
    var delta:=pose.origin-car.position
    if _clearance(space,delta)<delta.length()-.00001:
        return false
    chassis.transform=_box(pose)
    return space.intersect_shape(chassis,1).is_empty()

# Only the manual hull reaches this path. Use the other car's *velocity*,
# including a queue moving in the same direction. Do not feed contact
# impulses back to the route follower or move its collision body.
func _strike(space: PhysicsDirectSpaceState3D,hit: Dictionary,target: Wagen,n: Vector3,
        pose: Transform3D,relative: Vector3,slide: bool) -> void:
    var speed:=maxf(.0,-relative.dot(n))
    var rub:=relative.slide(n).length() if slide else .0
    var fresh: bool=_quiet<=.0 or hit.collider_id!=_last_body or speed>_last_hit+2.6
    if speed<.34 and rub<.82:
        return
    _last_body=hit.collider_id
    var travel:=clampf((.44-_quiet)*rub+.14,.0,1.52)
    # As the car aligns to a wall the corner can clear it for a few
    # tenths between contacts. Keep this one continuous scrape.
    _quiet=.44 if slide else .18
    if fresh:
        _last_hit=speed
    elif rub<.82:
        return
    if strike and strike.speed>=speed:
        return
    if fresh:
        impact=maxf(impact,speed)
    strike=Strike.new()
    strike.resolve(space,car,pose,hit,n,target,relative,speed,slide,fresh,travel)
    if not fresh:
        return
    var force:=clampf(speed*strike.weight,.0,26.)
    var jolt:=minf(1.38,.078*force+.044)
    _rate.x-=car.forward.dot(n)*jolt
    _rate.y+=car.left.dot(n)*jolt*1.12-strike.local.x*jolt*.18
    if not slide and _carry<.08:
        # A boosted car can still have positive filtered acceleration at
        # rest. Set the initial transfer of weight from the solid impulse.
        var longitudinal:=clampf(car.forward.dot(n)*force*1.65,-14.,14.)
        car.acceleration=lerpf(car.acceleration,longitudinal,smoothstep(1.6,8.,force))
        _recoil=n*minf(2.85,force*.16)
        _twist=clampf(force*strike.torque*.076,-1.34,1.34)

# Sprung pitch and roll are also read by the driver's seat and passengers.
# Superimpose an underdamped response on the normal throttle/brake weight.
func _suspension(dt: float,curvature: float,v: float,response: float) -> void:
    var ringing:=_spring!=Vector2.ZERO or _rate!=Vector2.ZERO
    # Once stopped the sprung impulse already carries most of the weight
    # transfer. Don't hold the nose down a second time on the filtered G.
    var load_factor:=lerpf(.4,1.,smoothstep(.0,1.8,absf(v))) if ringing else 1.
    var dip:=lerpf(car.dip-_spring.x,clampf(-car.acceleration*.0038,-.018,.031)*load_factor,response)
    var lean:=lerpf(car.lean-_spring.y,clampf(curvature*v*v*.0039,-.046,.046),response)
    if ringing:
        _rate-=(_spring*236.+_rate*11.8)*dt
        _spring=(_spring+_rate*dt).limit_length(.079)
        if _spring.length_squared()+_rate.length_squared()<.0000001:
            _spring=Vector2.ZERO
            _rate=Vector2.ZERO
    car.dip=dip+_spring.x
    car.lean=lean+_spring.y

func _bounce(space: PhysicsDirectSpaceState3D,pose: Transform3D,dt: float) -> Transform3D:
    # Short compliant recoil, independent of the selected gear. Never
    # rotate a corner into another obstacle, or hop an unsupported edge.
    var candidate:=Transform3D(Basis(Vector3.UP,_twist*dt)*pose.basis,pose.origin+_recoil*dt)
    var decay:=exp(-dt*10.8)
    _twist*=decay
    _recoil*=decay
    if _recoil.length_squared()<.0016:
        _recoil=Vector3.ZERO
        _twist=.0
    var ground:=_ground(space,candidate)
    if _can_move(space,ground):
        return ground
    _twist=.0
    candidate.basis=pose.basis
    ground=_ground(space,candidate)
    if _can_move(space,ground):
        return ground
    _recoil=Vector3.ZERO
    return pose

# A shallow scrape sheds the normal component, preserving travel along the
# wall. Reject a second obstacle and unsupported wheels even during a slide.
func _travel(space: PhysicsDirectSpaceState3D,next: Transform3D,dt: float,v: float) -> Transform3D:
    _carry=1.
    next=_ground(space,next)
    if not next.origin.is_finite():
        _carry=.0
        return car.pose
    var motion:=next.origin-car.position
    var length:=motion.length()
    var direction:=motion.normalized()
    # Leave the bumper a little room to steer away, even while creeping.
    var path:=motion+direction*(.042 if contact else .0)
    chassis.transform=_box(car.pose)
    chassis.motion=path
    var fractions:=space.cast_motion(chassis)
    chassis.motion=Vector3.ZERO
    var swept:=fractions.size()==2 and fractions[0]<1.
    if not swept:
        chassis.transform=_box(next)
        if space.intersect_shape(chassis,1).is_empty():
            return next
    _carry=.0
    if not contact:
        return car.pose
    if swept:
        chassis.transform=_box(car.pose.translated(path*fractions[1]+direction*.009))
    var hit:=space.get_rest_info(chassis)
    var obstacle:=instance_from_id(hit.collider_id) if not hit.is_empty() else null
    var lead: Wagen=obstacle.get_meta("fahrzeug") if obstacle and obstacle.has_meta("fahrzeug") else null
    var relative:=motion/dt
    if lead:
        relative-=lead.forward*lead.speed
    var contact_pose:=car.pose.translated(path*fractions[0]) if swept else next
    var face:=Vector3.ZERO
    if not hit.is_empty():
        var normal: Vector3=hit.normal
        if absf(normal.y)<.45:
            normal.y=.0
            normal=normal.normalized()
            face=normal
            # A rotating corner can touch even when the centre moves
            # parallel to a wall. Count its approach at the actual point.
            var omega:=car.forward.signed_angle_to(next.basis.z,Vector3.UP)/dt
            relative+=Vector3.UP.cross(hit.point-contact_pose.origin)*omega
            var closing:=maxf(.0,-direction.dot(normal))
            if closing<.59 and absf(car.forward.dot(normal))<.55:
                var tangent:=car.forward.slide(normal)
                var yaw:=rotate_toward(car.yaw,atan2(tangent.x,tangent.z),dt*2.35)
                var along:=motion.slide(normal)
                var slide:=_ground(space,Transform3D(Basis(Vector3.UP,yaw),car.position+along))
                if _can_move(space,slide):
                    _carry=maxf(.0,1.-closing*closing)*exp(-dt*1.24)
                    _strike(space,hit,lead,normal,contact_pose,relative,true)
                    slip*=.46
                    return slide
    # Head-on: move as far as the safe fraction permits, never through an
    # obstacle. Keep the prior yaw when a rotating corner caused the hit.
    # Bumper-to-bumper traffic moves with the lead car. Use relative
    # closing speed for the impact, and still enforce the swept safe pose.
    if lead:
        _carry=clampf(lead.forward.dot(direction)*lead.speed/absf(v),.0,1.)
    if face!=Vector3.ZERO:
        _strike(space,hit,lead,face,contact_pose,relative,false)
    else:
        impact=maxf(impact,absf(v)*(1.-_carry))
    if swept:
        var remaining:=minf(length,path.length()*fractions[0]-.042)
        if remaining>.001:
            var final:=_ground(space,car.pose.translated(direction*remaining))
            if _can_move(space,final):
                return final
    return car.pose

func steer_limit(speed: float,rain: float,loose:=.0) -> float:
    if not contact:
        return minf(.59,atan(car.wheelbase*(6.35-1.42*rain)/maxf(1.,speed*speed)))
    var grip:=(tuning.z+.10*speed)*(1.-.16*rain)
    var limit:=grip*(1.+.48*loose)/maxf(1.,speed*speed)
    return minf(.61,atan(car.wheelbase*limit))

func step(dt: float,move: Vector2,sprint: bool,brake: bool) -> void:
    impact=.0
    strike=null
    _yield_lane(dt,.0 if brake else move.y)
    var space: PhysicsDirectSpaceState3D=game.get_world_3d().direct_space_state
    var left:=dt
    while left>.000001:
        var t:=minf(left,STEP)
        _advance(space,t,move,sprint,brake)
        left-=t

func _advance(space: PhysicsDirectSpaceState3D,dt: float,move: Vector2,sprint: bool,brake: bool) -> void:
    _quiet=maxf(.0,_quiet-dt)
    var recoiling:=_recoil!=Vector3.ZERO
    var rain: float=game.city.weather.rain
    var v:=car.speed
    var speed:=absf(v)
    var steering:=clampf(-move.x,-1.,1.)
    var thrust:=clampf(move.y,-1.,1.)
    var loose:=smoothstep(4.,9.,v) if contact and brake else .0
    var lock:=steer_limit(speed,rain,loose)
    # Scale the rack speed with lock. A short key tap makes a small lane
    # correction even at full boost. Counter-steer centres the rack faster.
    var returning:=absf(steering)<.03 or steering*car.steer<.0
    var rate:=lock*lerpf(4.5,6.2,smoothstep(2.,11.,speed))*(1.7 if returning else 1.)
    if not contact:
        rate=lerpf(1.48,.65,smoothstep(3.,13.,speed))*(1.55 if absf(steering)<.03 else 1.)
    var steer:=move_toward(car.steer,steering*lock,dt*rate)
    var curvature:=tan(steer)/car.wheelbase
    var braking:=brake or thrust*v<.0
    # Short bursts, with a lockout to prevent a stutter when Shift stays
    # held on an empty charge. Steering and braking keep normal priority.
    boosting=sprint and thrust>.18 and not braking and not _empty
    if boosting:
        boost=maxf(.0,boost-dt/3.6)
        _refill_wait=.85
        _empty=boost<=.0
    else:
        _refill_wait=maxf(.0,_refill_wait-dt)
        if _refill_wait<=.0:
            boost=minf(1.,boost+dt/7.8)
        if boost>=.45 or (not sprint and boost>.06):
            _empty=false
    var decel:=14.2-2.25*rain if contact else 11.8-1.85*rain
    # A straight handbrake stop still works. Locking the rear axle during
    # a turn trades some braking force for oversteer. S stays the foot brake.
    if brake and thrust>=.0:
        decel=lerpf(decel,7.3,loose*absf(steering))
    var direction:=signf(v) if speed>.0 else signf(thrust)
    if braking:
        _push=.0
        v=move_toward(v,.0,dt*decel)
        if v==.0:
            shift=.21
    elif absf(thrust)>.01:
        if _gear!=signf(thrust) and shift>.0:
            shift-=dt
        else:
            _gear=signf(thrust)
            var limit:=6.5 if thrust<.0 else (29.2 if boosting else 19.5)
            var pick_up:=3.6 if thrust<.0 else (10.4 if boosting else 4.82)
            var ground: String=game.city.sectors.boden.surface_at(car.position)
            if contact:
                var road:=ground=="asphalt" or ground=="water"
                var soft:=ground=="grass" or ground=="gravel"
                var traction:=(1. if road else (.67 if soft else .89))*(1.-rain*.1)
                limit=8. if thrust<.0 else tuning.y+(9. if boosting else .0)
                if not road:
                    limit=minf(limit,(13. if soft else 19.)+(5. if boosting else .0))
                var engine:=tuning.x*(1.-.38*smoothstep(3.,limit,speed))
                pick_up=traction*(4.9 if thrust<.0 else engine+(5.25 if boosting else .0))
            elif ground!="asphalt" and ground!="water":
                limit=minf(limit,14.2 if boosting else 9.8)
            var response_time:=.128 if contact else pick_up/(28. if boosting else 17.)
            _push=move_toward(_push,pick_up*thrust,dt*pick_up/response_time)
            v=move_toward(v,signf(thrust)*limit,dt*(absf(_push) if speed<limit else 4.1))
    else:
        _push=move_toward(_push,.0,dt*15.3)
        v=move_toward(v,.0,dt*(.69+.006*speed*speed))
        shift=maxf(.0,shift-dt)
    var pose:=car.pose
    if v!=.0:
        var safety:=decel*.74
        # Long straight sweeps cut across buildings in turns. The
        # destination always gets its own swept-volume test below.
        var reach:=minf(1.08+v*v/(2.*safety),maxf(10.,absf(v)*.81))
        var room:=_room(space,direction,curvature,reach)
        var safe_speed:=sqrt(2.*safety*maxf(.0,room-.27))
        if room<reach-.001 and absf(v)>safe_speed:
            v=direction*safe_speed
            braking=true
        if v!=.0:
            # Integrate the difference between body yaw and the rear tyres'
            # velocity. Grip brings the heading and momentum back together
            # after release. Rotating travel preserves its magnitude.
            var prior:=slip
            if contact:
                var grip:=lerpf(13.,2.15,loose)*(1.-.24*rain)
                var yaw_rate:=v*curvature
                var demand:=yaw_rate*lerpf(.43,1.,loose)*smoothstep(3.,10.,v)
                slip=lerpf(slip,clampf(demand/grip,-.63,.63),1.-exp(-dt*grip))
            pose=_travel(space,arc(v*dt,curvature,(slip+prior)*.5),dt,v)
            v*=_carry
            if _carry==.0:
                braking=true
    if v==.0:
        slip=.0
    if recoiling:
        # A small backward suspension kick must not push through someone
        # standing behind a stopped car. Ordinary driving retains its
        # separate swept actor test and the accepted arc below.
        var mask:=chassis.collision_mask
        chassis.collision_mask=mask|4
        pose=_bounce(space,pose,dt)
        chassis.collision_mask=mask
    if contact and pose.origin!=car.position:
        v=contact.sweep(pose,v,dt)
    if braking:
        _push=.0
    var response:=1.-exp(-dt*8.6)
    car.acceleration=lerpf(car.acceleration,clampf((v-car.speed)/dt,-decel,decel),response)
    _suspension(dt,curvature,v,response)
    car.drive(pose,v,steer,dt,braking,steer if absf(steer)>.31 else .0)
