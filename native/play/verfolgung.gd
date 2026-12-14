extends Node3D
## A single marked estate follows the driven route, using the same wheels,
## steering and street collision queries as the player's cars.
const DISPATCH_DELAY:=.45
const Wagen=preload("res://verkehr/wagen.gd")
const Drive=preload("res://play/fahren_physik.gd")
var game
var car: Wagen
var motion: Drive
var _path:=PackedVector3Array()
var _delay:=DISPATCH_DELAY
var _left: StandardMaterial3D
var _right: StandardMaterial3D
var _glow: OmniLight3D
var _siren: AudioStreamPlayer3D

func setup(owner_node) -> void:
    game=owner_node

func points() -> PackedVector3Array:
    return PackedVector3Array([car.position]) if car else PackedVector3Array()

func distance() -> float:
    if not car or not game.fahren.active:
        return INF
    return car.position.distance_to(game.fahren.car.position)

func clear() -> void:
    _delay=DISPATCH_DELAY
    _path.clear()
    if not car:
        return
    _siren.stop()
    _siren=null
    _glow=null
    _left=null
    _right=null
    game.verkehr.patrol=null
    game.verkehr.fleet.collision(car,false)
    game.verkehr.fleet.set_level(car,-1)
    car=null
    motion=null

func foot_point() -> Vector3:
    if not car or car.speed>1.5 or car.position.distance_squared_to(game.player.global_position)>21.*21.:
        return Vector3.INF
    var space: PhysicsDirectSpaceState3D=get_world_3d().direct_space_state
    var probe:=PhysicsShapeQueryParameters3D.new()
    probe.shape=game.player.collider.shape
    probe.collision_mask=1|4
    for right in [false,true]:
        var at:=car.entry_point(right)
        var floor_hit:=space.intersect_ray(PhysicsRayQueryParameters3D.create(at+Vector3.UP*.38,at-Vector3.UP*.29,1))
        if floor_hit.is_empty() or floor_hit.normal.y<.85:
            continue
        var feet: Vector3=floor_hit.position+Vector3.UP*.03
        probe.transform=Transform3D(Basis.IDENTITY,feet+game.player.collider.position)
        if space.intersect_shape(probe,1).is_empty():
            return feet
    return Vector3.INF

func _dispatch(target: Wagen) -> void:
    var trial: Wagen=game.verkehr._make(false,"wagon")
    var drive:=Drive.new()
    drive.setup(game,trial)
    var space:=get_world_3d().direct_space_state
    for gap: float in [14.,17.5,11.,20.]:
        for side: float in [.0,2.85,-2.85]:
            var origin:=target.position-target.forward*gap+target.left*side
            if not game.ordnung.offscreen(origin+Vector3.UP,trial.half_length+.8):
                continue
            var heading:=origin.direction_to(target.position)
            var pose:=drive._ground(space,Transform3D(Basis(Vector3.UP,atan2(heading.x,heading.z)),origin))
            if not pose.origin.is_finite():
                continue
            drive.chassis.transform=drive._box(pose)
            if not space.intersect_shape(drive.chassis,1).is_empty():
                continue
            drive.chassis.motion=pose.basis.z*2.
            var blocked:=space.cast_motion(drive.chassis)
            drive.chassis.motion=Vector3.ZERO
            if blocked.is_empty() or blocked[0]<1.:
                continue
            if not space.intersect_ray(PhysicsRayQueryParameters3D.create(pose.origin+Vector3.UP,target.position+Vector3.UP,1)).is_empty():
                continue
            car=trial
            motion=drive
            car.controlled=true
            car.relocated=true
            car.paint=Color("c4cbd3")
            car.drive(pose,clampf(target.speed,0.,12.),0.,0.)
            game.verkehr.patrol=car
            var fleet=game.verkehr.fleet
            fleet.set_level(car,0)
            fleet.collision(car,true)
            var exclude: Array[RID]=[car.collider.get_rid()]
            motion.chassis.exclude=exclude
            motion.ray.exclude=exclude
            car.driver_position.y=minf(car.seat.y,car.height-.108-fleet.heights[3])
            car.person=fleet._mesh(fleet.seats[3])
            car.person.set_instance_shader_parameter("footwell",.284-car.driver_position.y)
            car.body.set_instance_shader_parameter("patrol",true)
            fleet.show(car,game.elapsed,1.)
            _lightbar()
            return

func _box(x: float,span: float,color: Color) -> StandardMaterial3D:
    var lens:=MeshInstance3D.new()
    var shape:=BoxMesh.new()
    shape.size=Vector3(span,.127,.27)
    var mat:=StandardMaterial3D.new()
    mat.albedo_color=color
    mat.emission_enabled=true
    mat.emission=color
    mat.roughness=.18
    shape.material=mat
    lens.mesh=shape
    car.body.add_child(lens)
    lens.position=Vector3(x,car.height+.074,.015)
    return mat

func _lightbar() -> void:
    var blue:=Color("1983ff")
    _left=_box(.46,.36,blue)
    _right=_box(-.46,.36,blue)
    _box(.0,.56,Color("193254"))
    var label:=Label3D.new()
    label.text="POLIZEI"
    label.font_size=42
    label.pixel_size=.00252
    label.outline_size=0
    label.no_depth_test=false
    label.position=Vector3(.0,car.height+.074,.154)
    car.body.add_child(label)
    _glow=OmniLight3D.new()
    _glow.light_color=blue
    _glow.omni_range=7.
    car.body.add_child(_glow)
    _glow.position=Vector3(0.,car.height+.27,.0)
    # Share the city mixer's master, pause and listener panning.
    _siren=AudioStreamPlayer3D.new()
    _siren.stream=_tone()
    _siren.unit_size=8.
    _siren.max_distance=66.
    _siren.volume_db=-6.
    if game.klang.mix and game.klang.mix.exterior!=&"":
        _siren.bus=game.klang.mix.exterior
    car.body.add_child(_siren)
    _siren.play()

func _tone() -> AudioStreamWAV:
    var clip:=AudioStreamWAV.new()
    clip.mix_rate=22050
    clip.format=AudioStreamWAV.FORMAT_16_BITS
    clip.loop_mode=AudioStreamWAV.LOOP_FORWARD
    var count:=roundi(clip.mix_rate*.62)
    clip.loop_end=count*2
    var samples:=PackedByteArray()
    samples.resize(count*4)
    for i in count*2:
        var t:=float(i%count)/clip.mix_rate
        var phase:=TAU*t*(440. if i<count else 585.)
        var fade:=smoothstep(.0,.02,t)*(1.-smoothstep(.58,.62,t))
        samples.encode_s16(i*2,roundi(5600.*fade*(sin(phase)+.17*sin(phase*3.))))
    clip.data=samples
    return clip

func _follow(target: Wagen,dt: float) -> void:
    if _path.is_empty() or target.position.distance_squared_to(_path[-1])>2.25:
        _path.append(target.position)
    var look:=clampf(4.5+car.speed*.45,4.5,11.)
    while _path.size()>1 and (car.position.distance_squared_to(_path[0])<look*look or _path.size()>45):
        _path.remove_at(0)
    var axle:=car.position+car.forward*motion.rear
    var ahead:=_path[0]-axle
    var turn:=atan(2.*car.wheelbase*car.left.dot(ahead)/maxf(1.,ahead.length_squared()))
    var lock:=minf(.59,atan(car.wheelbase*(6.35-1.42*game.city.weather.rain)/maxf(1.,car.speed*car.speed)))
    var gap:=distance()-car.half_length-target.half_length
    var corner:=sqrt(6.1*car.wheelbase/maxf(.025,absf(tan(turn))))
    var speed:=clampf(target.speed+(gap-2.25)*1.26,.0,minf(corner,15.2+game.ordnung.level()))
    var brake:=gap<1.6 or gap<car.speed*car.speed*.06+1.1 and target.speed<.5 or car.speed>speed+.38
    var input:=Vector2(clampf(-turn/lock,-1.,1.),clampf(speed-car.speed,.0,1.))
    motion.step(dt,input,false,brake)

func tick(dt: float) -> void:
    if not game or not game.get("ordnung") or game.screen!="play":
        return
    if game.club.in_club or game.ordnung.heat<=.0:
        if car or _delay!=DISPATCH_DELAY:
            clear()
        return
    if not car:
        if not game.fahren.active:
            return
        _delay-=dt
        if _delay>.0:
            return
        _delay=.58
        _dispatch(game.fahren.car)
        if not car:
            return
    if game.fahren.active:
        _follow(game.fahren.car,dt)
    elif car.speed>0.:
        motion.step(dt,Vector2.ZERO,false,true)
    var bright:=fposmod(game.elapsed,.54)<.27
    _left.emission_energy_multiplier=7. if bright else .31
    _right.emission_energy_multiplier=.31 if bright else 7.
    _glow.position.x=.4 if bright else -.4
    _glow.light_energy=2.15+1.35*cos(game.elapsed*TAU/.27)
    _siren.volume_db=-6. if game.fahren.active else -17.
    game.verkehr.fleet.show(car,game.elapsed,1.)
