extends RefCounted
## Only detach props that are actually in hand. Their centres, size and
## angular motion differ. The street clock also controls the fade and pause.
const GRAVITY:=9.81
const LIMIT:=10
class Drop:
    var mesh: MeshInstance3D
    var centre: Vector3
    var start: Vector3
    var launch: Basis
    var rest: Basis
    var scale: Vector3
    var end: Vector3
    var flight: float
    var lift: float
    var age:=.0
    var spin: float

    func move() -> void:
        var t:=minf(flight,age)
        var u:=t/flight
        var position:=start.lerp(end,u)
        position.y=start.y+lift*t-.5*GRAVITY*t*t
        var rotation:=launch.slerp(rest,smoothstep(.03,1.,u))
        rotation=rotation.rotated(Vector3.UP,spin*sin(PI*u))
        var bounce:=clampf((age-flight)/.139,.0,1.)
        position.y+=.094*bounce*(1.-bounce)
        rotation=rotation.scaled_local(scale)
        mesh.global_transform=Transform3D(rotation,position-rotation*centre)

var _items: Array[Drop]=[]

func clear() -> void:
    for item in _items:
        if is_instance_valid(item.mesh):
            item.mesh.queue_free()
    _items.clear()

func release(crowd,p) -> void:
    var bag: bool=is_instance_valid(p._bag) and p._bag.visible
    var mesh: MeshInstance3D=p._bag if bag else p._phone
    if not is_instance_valid(mesh) or not mesh.is_visible_in_tree() or p.quality>1:
        return
    var item:=Drop.new()
    item.mesh=mesh
    item.centre=Vector3(0.,-.296,.0) if bag else Vector3.ZERO
    item.start=mesh.global_transform*item.centre
    item.launch=mesh.global_basis.orthonormalized()
    item.scale=mesh.global_basis.get_scale()
    var sign_x:=1. if p.uid%2==0 else -1.
    item.spin=sign_x*(.62 if bag else 1.36)
    item.rest=Basis(Vector3.UP,p.rotation.y+item.spin)*Basis(Vector3.BACK if bag else Vector3.RIGHT,PI*.5*sign_x)
    item.lift=.38 if bag else .84
    var drift: Vector2=p._slide.limit_length(9.)*(.105 if bag else .16)
    drift+=Vector2(p.global_basis.x.x,p.global_basis.x.z)*(.53 if bag else -.61)
    var shift:=Vector3(drift.x,.0,drift.y)
    var space: PhysicsDirectSpaceState3D=p.get_world_3d().direct_space_state
    var side:=space.intersect_ray(PhysicsRayQueryParameters3D.create(item.start,item.start+shift,1))
    if not side.is_empty():
        shift=shift.limit_length(maxf(.0,item.start.distance_to(side.position)-.22))
    var to:=item.start+shift
    var floor_hit:=space.intersect_ray(PhysicsRayQueryParameters3D.create(to+Vector3.UP*.15,to-Vector3.UP*2.6,1))
    if floor_hit.is_empty() or floor_hit.normal.y<.94:
        return
    item.rest=Basis(Quaternion(Vector3.UP,floor_hit.normal))*item.rest
    item.end=floor_hit.position+floor_hit.normal*(.064*item.scale.x if bag else .009)
    if item.end.y>item.start.y:
        return
    item.flight=(item.lift+sqrt(item.lift*item.lift+2.*GRAVITY*(item.start.y-item.end.y)))/GRAVITY
    if bag:
        p._bag=null
    else:
        p._phone=null
    mesh.reparent(crowd,true)
    mesh.reset_physics_interpolation()
    if _items.size()>=LIMIT:
        _items.pop_front().mesh.queue_free()
    _items.append(item)

func tick(dt: float) -> void:
    for i in range(_items.size()-1,-1,-1):
        var item:=_items[i]
        if not is_instance_valid(item.mesh):
            _items.remove_at(i)
            continue
        var moving:=item.age<item.flight+.14
        item.age+=dt
        if moving:
            item.move()
        if item.age>34.:
            item.mesh.queue_free()
            _items.remove_at(i)
        elif item.age>30.:
            item.mesh.transparency=smoothstep(30.,34.,item.age)
