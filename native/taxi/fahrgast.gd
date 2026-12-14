extends Node3D
## A single live passenger rig from hand signal to goodbye. The same
## person seen waiting at the curb gets in and occupies the front seat.
const Human=preload("res://humans/swimmer.gd")
const Wagen=preload("res://verkehr/wagen.gd")
const Book=preload("res://taxi/funkbuch.gd")
var actor: Human
var id:=-1
var feet:=Vector3.INF
var clock:=.0
var _angle:=.0
var _hip:=Vector3.ZERO
var _outside:=Vector3.ZERO
var _door:=.0
var _approach:=.0
var _age:=.0
var _started:=false
var _motion:=Vector3.ZERO
var _landing:=BoxShape3D.new()
var _walk:=PackedVector3Array()
var _distance:=.0
var _touchdown:=.0

func clear() -> void:
    if actor:
        actor.visible=false
        actor.queue_free()
        actor=null
    id=-1
    feet=Vector3.INF
    _age=.0
    _started=false
    _walk.clear()
    _touchdown=.0

func cast_for(order: int,at: Vector3,face: Vector3) -> void:
    if id==order and actor: return
    clear()
    id=order
    feet=at
    _angle=atan2(face.x-at.x,face.z-at.z)
    actor=Human.new()
    add_child(actor)
    actor.setup(Book.FARES[id].model,0,.19+id*.53)
    actor._indices()
    actor.variation(Vector3(.97+.21*cos(id),.86+.25*sin(id*3.),.93+.26*sin(id)),Vector3(.79,.82,.86))
    actor.global_transform=Transform3D(Basis(Vector3.UP,_angle),feet)
    actor.play("wave",.0,.95,true)
    actor.advance(.001)
    _age=.0
    clock=.0

# Check both foot support and the arc of the door. Never open it into
# street furniture or another car. Query the actual sloping road surface.
func ground(p: Vector3) -> Vector3:
    var space:=get_world_3d().direct_space_state
    var ray:=PhysicsRayQueryParameters3D.create(p+Vector3.UP*.49,p-Vector3.UP*.49,1)
    var hit:=space.intersect_ray(ray)
    if hit.is_empty() or hit.normal.y<.81: return Vector3.INF
    var floor_y: Vector3=hit.position
    # The stone strip beside the dedicated bay is visual geometry over
    # a flat road collider. Keep toes on top of it in the boarding shot.
    var bay:=Basis(Vector3.UP,-.485)*(p-Vector3(-796.7,.0,137.6))
    if bay.x< -1.32 and bay.x> -2.96 and absf(bay.z)<3.2 and floor_y.y<.03:
        floor_y.y=.105
    return floor_y+Vector3.UP*.008

func open_space(p: Vector3,basis: Basis,size: Vector3) -> bool:
    var q:=PhysicsShapeQueryParameters3D.new()
    _landing.size=size
    q.shape=_landing
    q.transform=Transform3D(basis,p+Vector3.UP*(.20+size.y*.5))
    q.collision_mask=1|4
    return get_world_3d().direct_space_state.intersect_shape(q,1).is_empty()

func landing(car: Wagen) -> Vector3:
    var step:=car.pose*Vector3(-1.59,.0,-.17)
    if not open_space(step+car.forward*.34,car.pose.basis,Vector3(1.13,1.58,1.86)): return Vector3.INF
    return ground(step)

func wait_at(car: Wagen,other:=false) -> Vector3:
    for side: float in [1.97,2.52,3.55,1.64]:
        for back: float in ([-2.63,-1.98,-1.44] if other else [-1.59,-1.15,-.54]):
            var p:=ground(car.pose*Vector3(-side,.0,back))
            if p.is_finite() and open_space(p,car.pose.basis,Vector3(.69,1.65,.69)):
                return p
    return Vector3.INF

func waiting(dt: float,face: Vector3,rain: float) -> void:
    if not actor: return
    _age+=dt
    clock+=dt
    actor.attention=face
    actor.wetness=rain
    actor.smile=.32
    var waving:=fmod(_age,7.)<2.1
    if waving and actor.clip!="wave": actor.play("wave",.25,.95,true)
    if not waving: actor.play("stand",.42,.84)
    actor.advance(dt)

func _passable(a: Vector3,b: Vector3,car: Wagen) -> bool:
    var v:=b-a
    if v.length()<.10: return true
    if not open_space((a+b)*.5,Basis(Vector3.UP,atan2(v.x,v.z)),Vector3(.58,1.51,v.length()+.27)): return false
    # The player's car drops its own physics hull while controlled.
    # Check the swept path against the inflated hull in local space too.
    var inv:=car.pose.affine_inverse()
    var box:=AABB(Vector3(-1.23,-.26,-2.74),Vector3(2.46,2.1,5.48))
    return box.intersects_segment(inv*a,inv*b)==null

func approach(car: Wagen,step: Vector3) -> bool:
    _walk=PackedVector3Array([feet])
    var inv:=car.pose.affine_inverse()
    if not _passable(feet,step,car):
        var local:=inv*feet
        var z:=3.28 if local.z>=.0 else -3.28
        for x: float in [1.71,-1.71]:
            if x>0. and local.x<1.28: continue
            var point:=ground(car.pose*Vector3(x,.0,z))
            if not point.is_finite() or not _passable(_walk[-1],point,car): return false
            _walk.append(point)
        if not _passable(_walk[-1],step,car): return false
    _walk.append(step)
    _distance=.0
    for i in _walk.size()-1: _distance+=_walk[i].distance_to(_walk[i+1])
    return _distance<12.

func enter(car: Wagen,step: Vector3) -> void:
    _outside=step
    _door=.0
    _started=false
    _approach=maxf(.24,_distance/1.94)
    clock=.0
    actor.attention=Vector3.INF
    actor.play("quickwalk",.22)
    _fit(car)

func exit_to(car: Wagen,step: Vector3) -> void:
    _outside=step
    _door=1.
    _started=true
    _angle=car.yaw-1.42
    clock=.0
    _motion=Vector3.ZERO
    actor.attention=Vector3.INF

func _fit(car: Wagen) -> void:
    # Fit the avatar's pelvis to the cushion and leave clearance for
    # individual hairstyles under the low crossmember.
    _hip=Vector3(-car.seat.x,clampf(.55-(actor.height-1.73)*.51,.478,.56),car.seat.z+.043)

func board(dt: float,car: Wagen) -> bool:
    clock+=dt
    if not _started:
        var done:=minf(clock/_approach,1.)
        var along:=done*_distance
        for i in _walk.size()-1:
            var length:=_walk[i].distance_to(_walk[i+1])
            if along>length and i<_walk.size()-2:
                along-=length
                continue
            var direction:=_walk[i].direction_to(_walk[i+1])
            _angle=lerp_angle(_angle,atan2(direction.x,direction.z),1.-exp(-dt*14.))
            actor.global_transform=Transform3D(Basis(Vector3.UP,_angle),_walk[i]+direction*along)
            break
        actor.advance(dt)
        if done<1.: return false
        _started=true
        clock=.0
    _door=minf(1.,clock/1.26)
    _sit(dt,car,_door,false)
    return _door>=1.

func seated(dt: float,car: Wagen,look: Vector3,talking: bool,fear: float,joy: float,glance: bool) -> void:
    clock+=dt
    var engaged:=glance or (talking and sin(clock*1.52)>-.42)
    actor.attention=look if engaged else Vector3.INF
    actor.look_yaw=.11*sin(clock*1.6)+car.steer*.54
    _touchdown=lerpf(_touchdown,1. if engaged else .0,1.-exp(-dt*5.))
    actor.look_pitch=.068*sin(clock*1.8)
    actor.fear=lerpf(actor.fear,fear,1.-exp(-dt*5.))
    actor.smile=lerpf(actor.smile,joy,1.-exp(-dt*4.))
    actor.speak=.52+.35*sin(clock*19.) if talking else .0
    actor.wetness=move_toward(actor.wetness,.0,dt*.064)
    _sit(dt,car,1.,false)

func alight(dt: float,car: Wagen) -> bool:
    clock+=dt
    _door=maxf(.0,1.-clock/1.25)
    _sit(dt,car,_door,true)
    if _door>.0: return false
    actor.lock_pose=false
    actor.play("wave",.18,1.,true)
    feet=_outside
    actor.global_transform=Transform3D(Basis(Vector3.UP,car.yaw+1.39),feet)
    clock=.0
    return true

func farewell(dt: float,car: Wagen,meet:=Vector3.INF) -> void:
    clock+=dt
    var walk:=clock>1.92
    if meet.is_finite() and clock>.72:
        var toward:=feet.direction_to(meet)
        if _motion.is_zero_approx() and _passable(feet,meet,car):
            _motion=toward*1.72
        if feet.distance_to(meet)<1.17:
            actor.play("talk",.25,.84)
            actor.attention=meet+Vector3.UP*1.61
            actor.smile=.75
            actor.advance(dt)
            return
        if not _motion.is_zero_approx(): walk=true
    if walk and _motion.is_zero_approx():
        var lateral:=car.left if car.left.dot(feet-car.position)>.0 else -car.left
        for direction: Vector3 in [lateral,lateral*.25-car.forward,car.forward,-car.forward]:
            var to:=feet+direction*2.35
            if ground(to).is_finite() and open_space(feet+direction*1.22,Basis(Vector3.UP,atan2(direction.x,direction.z)),Vector3(.66,1.55,2.62)):
                _motion=direction.normalized()*1.14
                break
        if _motion.is_zero_approx(): _motion=Vector3.UP*.0001
    if walk and _motion.length_squared()>.01:
        var next:=ground(feet+_motion*dt)
        if next.is_finite():
            feet=next
            actor.play("quickwalk" if _motion.length()>1.4 else "walk",.35,.86)
            actor.rotation.y=lerp_angle(actor.rotation.y,atan2(_motion.x,_motion.z),1.-exp(-dt*6.))
    elif walk: actor.play("stand",.28)
    actor.global_position=feet
    actor.advance(dt)

func _sit(dt: float,car: Wagen,t: float,exiting: bool) -> void:
    var h:=actor
    var sink:=smoothstep(.20,.70,t)
    var pivot:=smoothstep(.43,.81,t)
    var seated_pose:=smoothstep(.53,.86,t)
    if t<1.:
        h.speak=.0
        h.look_pitch=.21*sin(sink*PI)
    h.lock_pose=t<.84
    if h.lock_pose:
        h.play("stand_up" if exiting else "sit_down",.16)
        var sample:=smoothstep(.14,.83,t)
        h.elapsed=(1.-sample if exiting else sample)*h.duration()
    else:
        h.play("sit",.23,.84)
    h.advance(dt)
    var angle:=lerp_angle(_angle,car.yaw-1.36,smoothstep(.04,.31,t))
    var forward:=Basis(Vector3.RIGHT,car.dip)*Basis(Vector3.BACK,car.lean)
    var axle:=Vector3.UP*car.radius
    var seat:=car.pose*(axle+forward*(_hip-axle))
    var turn:=Basis(Vector3.UP,angle).slerp(car.pose.basis*forward,pivot)
    var hips:=h.matrices[0].origin
    var root:=(_outside+Vector3.UP*hips.y).lerp(seat,sink)
    h.global_transform=Transform3D(turn,root-turn*hips)
    car.set_door(true,1.09*smoothstep(.0,.25,t)*(1.-smoothstep(.76,1.,t)))
    if seated_pose<=.0: return
    # Place both feet in the footwell. The original chair animation
    # otherwise leaves taller riders' shoes protruding below the sill.
    var tilt:=Basis(Vector3.UP,.27*_touchdown*seated_pose)*Basis(Vector3.RIGHT,seated_pose*.082)
    for i in range(1,int(h.slots.LeftUpLeg)):
        h.matrices[i].origin=hips+tilt*(h.matrices[i].origin-hips)
        h.matrices[i].basis=tilt*h.matrices[i].basis
    h.matrices[h.slots.Head].basis=Basis(Vector3.RIGHT,-seated_pose*.082)*h.matrices[h.slots.Head].basis
    for i in 2:
        var side:=1. if i==0 else -1.
        var leg: Array=h._legs[i]
        var foot:=hips+Vector3(side*.118,.249-_hip.y,.576+side*.033)
        h._chain(leg,h.matrices[leg[2]].origin.lerp(foot,seated_pose),Vector3(side*.13,1.,.12))
    for j in h.matrices.size():
        RenderingServer.skeleton_bone_set_transform(h.skeleton,j,h.matrices[j]*h.model.inverse[j])
