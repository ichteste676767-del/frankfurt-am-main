extends Node3D
## A small cast at the actual addresses. In particular, Lotte's two
## short horn blasts get a physical response from across the pavement.
const Book=preload("res://taxi/funkbuch.gd")
const Human=preload("res://humans/human.gd")
var person: Human
var hat: Node3D
var bunch: Node3D
var point:=Vector3.INF
var heard:=false
var _clock:=.0
var _checked:=false

func clear() -> void:
    if person:
        person.hide()
        person.queue_free()
    person=null
    hat=null
    bunch=null
    point=Vector3.INF
    heard=false
    _checked=false
    _clock=.0

func _shape(parent: Node3D,at: Vector3,size: Vector3,color: Color,stick:=false) -> void:
    var mesh: PrimitiveMesh
    if stick:
        var stem:=CylinderMesh.new()
        stem.radial_segments=6
        stem.height=1.
        stem.top_radius=.5
        stem.bottom_radius=.5
        mesh=stem
    else:
        var ball:=SphereMesh.new()
        ball.radial_segments=16
        ball.rings=8
        ball.radius=.5
        ball.height=1.
        mesh=ball
    var paint:=StandardMaterial3D.new()
    paint.albedo_color=color
    paint.roughness=.91
    mesh.material=paint
    var part:=MeshInstance3D.new()
    part.mesh=mesh
    part.position=at
    part.scale=size
    parent.add_child(part)

func _flowers() -> void:
    bunch=Node3D.new()
    person.add_child(bunch)
    for i in 5:
        var stem:=Node3D.new()
        bunch.add_child(stem)
        stem.rotation=Vector3(.32*cos(i*2.39),.0,.30*sin(i*2.39))
        _shape(stem,Vector3(.0,.06,.0),Vector3(.009,.34,.009),Color("427044"),true)
        _shape(stem,Vector3(.0,.241,.0),Vector3(.086,.08,.08),Color("ffb72f" if i%2 else "cd2743"))
        _shape(stem,Vector3(.0,.263,.0),Vector3(.049,.065,.044),Color("fff09e" if i%2 else "f26068"))

func _where(s) -> Vector3:
    var place:=Book.point(s.order)
    var road: Transform3D=s.game.nav.drive.curb(place)
    if not road.origin.is_finite(): return Vector3.INF
    # Prefer the same side as the passenger door. The near end of the
    # Baseler Platz block still has paving, before the large junction.
    for side: float in [-1.,1.]:
        for ahead: float in [5.4,2.4,8.9,-1.7]:
            for width: float in [5.1,6.6,8.3,9.3,10.6]:
                var spot:=road*Vector3(width*side,.0,ahead)
                var cell: int=s.game.leben.ways.cell(Vector2(spot.x,spot.z))
                if cell>=64 or cell<10: continue
                var at: Vector3=s.guest.ground(spot)
                if at.is_finite() and s.guest.open_space(at,road.basis,Vector3(.92,1.77,.92)):
                    return at
    return Vector3.INF

func _greet(s) -> void:
    var id: String
    match s.order:
        0: id="rentner"
        1: id="tuch" if s.answer==1 else "bau"
        2:
            if s.answer!=1: return
            id="brille"
        3: id="student"
        7: id="buero"
        9: id="leder"
        10: id="studentin"
        16: id="tourist"
        _: return
    point=_where(s)
    if not point.is_finite(): return
    person=Human.new()
    add_child(person)
    person.setup(id,0,2.154)
    person.global_position=point
    person.rotation.y=atan2(s.car.position.x-point.x,s.car.position.z-point.z)
    person.smile=.52
    person.play("stand",.0,.94)
    person.advance(.001)
    if s.order==0:
        hat=Node3D.new()
        person.add_child(hat)
        _shape(hat,Vector3.ZERO,Vector3(.247,.187,.256),Color("bc2435"))
        _shape(hat,Vector3(.0,-.045,.0),Vector3(.258,.055,.267),Color("991628"),true)
        _shape(hat,Vector3(.0,.092,.0),Vector3(.072,.072,.072),Color("f7c066"))
        _flowers()
    elif s.order in [3,7]:
        _flowers()

func tick(dt: float,s) -> void:
    if s.state not in [s.RIDE,s.EXIT,s.PAID]:
        if _checked: clear()
        return
    var gap: float=Book.point(s.order).distance_to(s.car.position)
    if gap>106.:
        if _checked: clear()
        return
    if not _checked and gap<84.:
        _checked=true
        _greet(s)
    if not person: return
    var target: Vector3=s.car.position+Vector3.UP*1.14
    if s.state==s.PAID and s.guest.actor: target=s.guest.actor.eyes_world()
    person.rotation.y=lerp_angle(person.rotation.y,atan2(target.x-point.x,target.z-point.z),1.-exp(-dt*5.))
    person.attention=target
    person.wetness=s.game.city.weather.rain
    _clock+=dt
    var ready: bool=s.meter.wish_done if s.order in [0,9] else gap<29.
    if ready and not heard:
        heard=true
        _clock=.0
        person.play("wave",.18,1.,true)
    if heard:
        if fmod(_clock,4.6)>2.24:
            person.play("stand",.25,.84)
        elif person.clip!="wave":
            person.play("wave",.19,1.,true)
    person.advance(dt)
    if hat:
        hat.global_position=person.eyes_world()+Vector3.UP*.111-person.global_basis.z*.076
    if bunch:
        bunch.global_position=person.joint("LeftHand")+.051*person.global_basis.z
        bunch.rotation.x=.58
