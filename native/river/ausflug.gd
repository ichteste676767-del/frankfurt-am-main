extends Node3D
## MS Pauline. +Z points to the bow, the surveyed docks use +Z out to water.
## Two independent legs allow for different approach angles, turns and the
## sideways manoeuvre around Mainperle. The course never joins a traffic lane.
const Pack=preload("res://packed.gd")
const Props=preload("res://world/props.gd")
const River=preload("res://river/main.gd")
const Fleet=preload("res://river/schifffahrt.gd")
const Contact=preload("res://river/schifffahrt_kontakt.gd")
const DIR:="res://content/ausflug/"
const STOPS:=["Mainkai","St. Leonhard"]
const FLOOR:=.634
const TOP:=.067
const SLOPE:=7.6
const END:=9.65
const PIERS:=2
const LOA:=15.8
const BEAM:=4.52

class Leg:
    var frames: PackedVector4Array
    var speeds: PackedFloat32Array
    var spacing: float
    var length: float

    func _init(data: Pack,metres: float) -> void:
        frames=data.next()
        speeds=data.next()
        assert(speeds.size()==frames.size())
        spacing=metres
        length=metres*(frames.size()-1)

    func pose(s: float) -> Transform3D:
        var at:=clampf(s/spacing,.0,frames.size()-1.)
        var i:=mini(int(at),frames.size()-2)
        var sample:=frames[i].lerp(frames[i+1],at-i)
        var z:=Vector3(sample.z,.0,sample.w).normalized()
        return Transform3D(Basis(Vector3.UP.cross(z),Vector3.UP,z),Vector3(sample.x,River.LEVEL,sample.y))

    func limit(s: float) -> float:
        var at:=clampf(s/spacing,.0,frames.size()-1.)
        var i:=mini(int(at),frames.size()-2)
        return lerpf(speeds[i],speeds[i+1],at-i)

var river: River
var fleet: Fleet
var legs: Array[Leg]=[]
var quays: Array[Node3D]=[]
var hull: StaticBody3D
var ship: Node3D
var ports: Array[Node3D]=[]
var _paint: ShaderMaterial
var _waterline: PackedVector2Array
var _mooring:=Contact.Mooring.new()
var _trim:=Vector3.ZERO
var _swing:=.0
var _accel:=.0
var _wake:=false
var pier:=0
var station:=.0
var speed:=.0
var opened:=.0
var brake:=false
var underway:=false

func _material(part: Dictionary) -> ShaderMaterial:
    return fleet._glass if part.key=="Scheiben" else _paint

func _model(path: String,parent: Node3D) -> Node3D:
    var obj:=Props.build(parent,DIR+path+".area",_material)
    var tint:=Color("0b4855").srgb_to_linear()
    for part in obj.get_children():
        if part.material_override==_paint:
            part.set_instance_shader_parameter("ship",Vector4(tint.r,tint.g,tint.b,.0))
        if parent==hull:
            # Switch berth only outside render distance of both piers.
            if part.visibility_range_end==.0 or part.visibility_range_end>121.:
                part.visibility_range_end=121.
                part.visibility_range_end_margin=3.
    return obj

func _pier(i: int,info: Array) -> void:
    var q:=_model("kai"+str(i),self)
    q.position=Vector3(info[0],.0,info[1])
    q.rotation.y=info[2]
    quays.append(q)
    var wall:=Props.wall(q)
    var bottom:=River.LEVEL+FLOOR
    var angle:=atan2(TOP-bottom,SLOPE)
    var span:=Vector2(SLOPE,TOP-bottom).length()
    var centre:=Vector3(.0,(TOP+bottom)*.5,SLOPE*.5)
    Props.box(wall,centre-Vector3.UP*.064,Vector3(1.934,.122,span)).rotation.x=angle
    Props.box(wall,Vector3(.0,bottom-.731,8.625),Vector3(4.,1.462,2.055))
    for side: float in [-1.,1.]:
        Props.box(wall,centre+Vector3(.953*side,.475,.0),Vector3(.095,.944,span)).rotation.x=angle
        Props.box(wall,Vector3(side*1.863,bottom+.493,8.625),Vector3(.105,1.016,2.))
        for end: float in [-1.,1.]:
            Props.box(wall,Vector3(side*1.428,bottom+.493,8.625+.947*end),Vector3(.966,1.018,.113))
    Props.box(wall,Vector3(-1.3,.446,-.216),Vector3(.178,.888,.173))
    Props.box(wall,Vector3(1.59,.861,-.244),Vector3(.149,1.722,.165))
    Props.box(wall,Vector3(1.59,1.71,-.244),Vector3(1.61,.737,.15))

func setup(game) -> void:
    river=game.city.river
    fleet=game.city.sectors.schifffahrt
    _paint=ShaderMaterial.new()
    _paint.shader=preload("res://river/schifffahrt.gdshader")
    _paint.set_shader_parameter("grain",fleet._paint.get_shader_parameter("grain"))
    _paint.set_shader_parameter("register_map",Pack.texture(DIR+"schrift.png"))
    var data:=Pack.new(DIR+"kurs.bin")
    for i in PIERS:
        legs.append(Leg.new(data,data.header.steps[i]))
        _pier(i,data.header.quays[i])
    assert(data.done())
    hull=Props.wall(self)
    hull.name="Pauline"
    ship=_model("pauline",hull)
    var info: Dictionary=ship.get_meta("details")
    _waterline=Contact.polygon(info.sections)
    var envelope:=PackedVector3Array()
    for p in _waterline:
        envelope.append(Vector3(p.x,-1.24,p.y))
        envelope.append(Vector3(p.x,FLOOR+.977,p.y))
    var shape:=ConvexPolygonShape3D.new()
    shape.points=envelope
    Props.shape(hull,shape,Vector3.ZERO)
    # Share the continuous contact test with MONA even before Jolt has
    # published the new location after a map trip across the city.
    _mooring.radius=8.39
    _mooring.title="MS Pauline"
    var exceptions: Array[RID]=game.boot._query.exclude
    exceptions.append(hull.get_rid())
    game.boot._query.exclude=exceptions
    for side: float in [-1.,1.]:
        var gate:=_model("tor",ship)
        gate.position=Vector3(side*2.174,FLOOR,-.81)
        ports.append(gate)
    _park(0)
    _paint.set_shader_parameter("weather",fleet._climate)

func _park(i: int) -> void:
    pier=i
    station=.0
    brake=false
    underway=false
    speed=.0
    _accel=.0
    _swing=.0
    _trim=Vector3.ZERO
    hull.transform=legs[pier].pose(.0)
    ship.transform=Transform3D.IDENTITY
    var p:=hull.position
    var z:=hull.basis.z
    _mooring.centre=Vector2(p.x,p.z)
    _mooring.outline=Contact.frame(Vector2(z.x,z.z))*_waterline
    fleet.visitor=_mooring
    hull.collision_layer=1
    hull.reset_physics_interpolation()
    gate(.0,true)

func nearest(at: Vector3) -> int:
    return 0 if quays[0].position.distance_squared_to(at)<quays[1].position.distance_squared_to(at) else 1

func locate(at: Vector3,force:=false) -> bool:
    var i:=nearest(at)
    var d:=quays[i].position.distance_squared_to(at)
    if i!=pier and (force or d<123.*123.):
        _park(i)
    return d<148.*148.

func gate(progress: float,force:=false) -> void:
    if progress==opened and not force:
        return
    opened=progress
    # Slide the boarding panel outboard and behind the first post. No
    # swinging leaf crosses a passenger waiting at the gate.
    var n:=1 if pier==0 else 0
    var u:=smoothstep(.0,1.,opened)
    var side:=1. if n==1 else -1.
    ports[1-n].position=Vector3(-side*2.174,FLOOR,-.81)
    ports[n].position=Vector3(side*(2.174+.073*smoothstep(.0,.13,u)),FLOOR,-.81-1.727*u)

func embark() -> void:
    hull.collision_layer=0
    fleet.visitor=null

func depart() -> void:
    brake=false
    underway=true

func remaining() -> float:
    return legs[pier].length-station

func leave() -> void:
    if _wake:
        river.clear_boat()
        _wake=false
    _park(pier)

func _advance(dt: float) -> void:
    var course:=legs[pier]
    var before:=speed
    var old_axis:=hull.basis.z
    # Solve the stopping distance *after* the trapezoidal integration step.
    # Using sqrt(2*a*d) directly leaves a small bump on the last centimetre.
    var brake_step:=.73*dt
    var safe:=maxf(.0,sqrt(maxf(.0,brake_step*brake_step*.25+1.46*remaining()-brake_step*speed))-brake_step*.5)
    var target:=.0 if brake else minf(course.limit(station),safe)
    if not brake and remaining()<.28:
        target=safe
    speed=move_toward(speed,target,dt*(.68 if target>speed else .84))
    station=minf(course.length,station+.5*(before+speed)*dt)
    hull.transform=course.pose(station)
    _accel=lerpf(_accel,(speed-before)/maxf(dt,.001),1.-exp(-dt*3.1))
    var rate:=old_axis.signed_angle_to(hull.basis.z,Vector3.UP)/maxf(dt,.001)
    _swing=lerpf(_swing,rate*speed,1.-exp(-dt*2.89))
    _wake=true
    # Lateral docking thrust does not throw a full stern wave.
    var flow:=speed*(smoothstep(.0,14.,remaining()) if pier==1 else 1.)
    river.boat_wake(hull.position,hull.basis.z,flow,LOA,BEAM)
    if remaining()<.0000001:
        underway=false
        speed=.0
        pier=1-pier
        station=.0
        hull.transform=legs[pier].pose(.0)
        river.clear_boat()
        _wake=false

func tick(dt: float,active: bool,player: Vector3) -> bool:
    if not active and not locate(player):
        return false
    _paint.set_shader_parameter("weather",fleet._climate)
    if underway:
        _advance(dt)
    else:
        _accel*=exp(-dt*3.5)
        _swing*=exp(-dt*3.5)
    # Roll about the keel, not the actor. Ship, people and deck shadows
    # inherit one pitch/heave/roll transform at exactly the same instant.
    var forward:=hull.basis.z
    var plane:=river.hull_plane(hull.position,forward,LOA,BEAM)
    var normal:=Vector3(plane.x,plane.y,plane.z)
    var wash:=fleet.wash_plane(hull.position,forward)
    var moored:=lerpf(.41,1.,smoothstep(.0,1.93,speed))
    var roll:=-normal.dot(hull.basis.x)+wash.z*.24+_swing*.031
    var pitch:=-normal.dot(forward)+wash.x*.26+_accel*.006+.00072*speed
    var lift:=plane.w-River.LEVEL+wash.y*.36
    var want:=Vector3(clampf(pitch,-.009,.009),clampf(lift,-.083,.083),clampf(roll,-.033,.033))*moored
    _trim=_trim.lerp(want,1.-exp(-dt*4.44))
    ship.transform=Transform3D(Basis(Vector3.RIGHT,-_trim.x)*Basis(Vector3.BACK,_trim.z),Vector3.UP*_trim.y)
    return true

static func floor_height(z: float) -> float:
    var t:=maxf(.0,z/7.9)
    return FLOOR+.186*pow(t,3.8)+.105*pow(maxf(.0,-z/7.9),4.)

static func ramp_height(z: float) -> float:
    if z<.0:
        return lerpf(.024,TOP,smoothstep(-.92,-.42,z))
    return lerpf(TOP,River.LEVEL+FLOOR,clampf(z/SLOPE,.0,1.))
