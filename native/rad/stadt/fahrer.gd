extends Node3D
## A visual is commissioned once, the first time a trip approaches the eye.
## Skeleton evaluation can thin out independently of the wheel transforms.
const Human=preload("res://humans/human.gd")
const Frame=preload("res://rad/masse.gd")
const Cycle=preload("res://rad/radbau.gd")
const Pedals=preload("res://rad/kurbel.gd")
const Cargo=preload("res://rad/stadt/gepaeck.gd")
const Ride=preload("res://rad/stadt/fahrt.gd")
const PEOPLE:=["studentin","buero","brille","pulli","gruen","leder","banker","hoodie","tuch","student","tourist","jogger"]
const DYES:=[
    Vector3(1.38,.67,.40),Vector3(.58,.91,1.27),Vector3(.62,1.19,.96),
    Vector3(1.18,1.04,.89),Vector3(.82,.77,1.24),Vector3(1.21,.69,.78),
    Vector3(.80,.97,1.20),Vector3(1.32,1.11,.62)]
var proximity:=preload("res://rad/stadt/gegenverkehr.gd").new()
var bike:=Cycle.new()
var human:=Human.new()
var crank:=Pedals.new()
var body:StaticBody3D
var level:=-1
var _opacity:=.0
var _held:=.0

func setup(r:Ride) -> void:
    name="Unterwegs_%d"%r.uid
    add_child(bike)
    bike.setup(1+r.uid%4)
    var id:String=PEOPLE[(r.uid*5+r.route.id*3)%PEOPLE.size()]
    var cargo:int=[0,1,0,2,4,0,2][r.uid%7]
    if r.uid in [4,9,15,19,23,28]: cargo=3
    if r.uid==25: cargo=1
    if id=="jogger": cargo=0
    Cargo.fit(bike,cargo)
    add_child(human)
    human.setup(id,2,r.uid*.6137)
    var top:Vector3=DYES[(r.uid+3)%DYES.size()]
    var jeans:=Vector3(.71,.81,1.03) if r.uid%2 else Vector3(.93,.81,.76)
    human.variation(top,jeans)
    var mat:=ShaderMaterial.new()
    mat.shader=preload("res://humans/fern.gdshader")
    mat.set_shader_parameter("diffuse_map",human.model.materials.far.albedo_texture)
    mat.set_shader_parameter("has_zones","_part" in human.model.info.surfaces.far.custom)
    mat.set_shader_parameter("stature",human.height)
    mat.set_shader_parameter("top_tint",top)
    mat.set_shader_parameter("bottom_tint",jeans)
    human.parts.far.material_override=mat
    crank.setup(human)
    proximity.setup(self,human)

func park() -> void:
    proximity.clear()
    visible=false
    if body: body.collision_layer=0

func _contact(at:Vector3,yaw:float,solid:bool) -> void:
    if not solid:
        if body: body.collision_layer=0
        return
    if not body:
        body=StaticBody3D.new()
        body.name="Standkontakt"
        body.collision_mask=0
        body.collision_layer=0
        add_child(body)
        var upright:=CollisionShape3D.new()
        var shell:=CapsuleShape3D.new()
        shell.radius=.30
        shell.height=1.65
        upright.shape=shell
        upright.position=Vector3(.0,.87,-.12)
        body.add_child(upright)
        var wheels:=CollisionShape3D.new()
        var shape:=BoxShape3D.new()
        shape.size=Vector3(.21,.56,1.61)
        wheels.shape=shape
        wheels.position.y=.35
        body.add_child(wheels)
    body.global_transform=Transform3D(Basis(Vector3.UP,yaw),at)
    body.collision_layer=4

func present(r:Ride,dt:float,light:float,seen:bool,close:bool) -> void:
    var at:=Vector3(r.at.x,.004,r.at.y)
    _contact(at,r.yaw,close)
    if not seen:
        if visible: visible=false
        return
    var fresh:=not visible or level<0
    var d:=r.distance
    visible=true
    var detail:=0 if d<(12.5 if level==0 else 11.) else 1 if d<(23. if level==1 else 21.) else 2
    if detail!=level:
        human.set_detail(detail)
        level=detail
        fresh=true
    var fade:=smoothstep(82.,106.,d)
    if absf(fade-_opacity)>.015 or (fade==.0 and _opacity>.0):
        _opacity=fade
        for mesh in bike.get_children():
            if mesh is GeometryInstance3D: mesh.transparency=fade
        human.parts.far.transparency=fade
    var frame:=Frame.frame(at,r.yaw,r.lean,.0)
    bike.global_transform=frame
    _held+=dt
    var period:=.0 if detail==0 else .03 if detail==1 else .055 if d<40. else .11
    if fresh or _held+.00001>=period:
        human.wetness=r.wet
        crank.ride(minf(_held,.11),frame,r.phase,r.steer,r.speed,r.effort,.0,r.slow,r.look)
        bike.pose(r.wheel,r.phase,r.steer,crank.pedal_pitch,r.brake,light,.0)
        _held=.0
    else:
        human.global_transform=frame

func _exit_tree() -> void:
    proximity.clear()
    crank.release()
