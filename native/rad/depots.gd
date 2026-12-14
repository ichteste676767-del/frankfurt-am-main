extends RefCounted
## Locations share the pavement with normal pedestrians. Heights refer to
## the actual wheel contact surface, including the main river promenade.
const HOME := [
    [Vector3(-816.63,.0,126.4),.57,0],
    [Vector3(400.862,.0,-627.698),-1.465,3],
    [Vector3(415.45,.02,-36.52),1.791,1],
    [Vector3(445.586,.0,-221.17),-1.80,4],
    [Vector3(209.022,.0,-517.396),2.718,2],
    [Vector3(460.782,.0,139.36),1.43,5],
    [Vector3(180.451,.0,-613.525),-1.537,2],
    [Vector3(-2089.598,.0,4335.38),-.76,1],
    [Vector3(-529.36,.0,-155.96),-1.04,3],
]
const START := Vector3(-816.136,.166,125.444)
const VIEW := -.464
const M := preload("res://rad/masse.gd")
const FLANK := .103
const TURN := .108
const REST := TAU-2.0
const Bike := preload("res://rad/radbau.gd")

class Stand:
    var node: Node3D
    var centre: Vector3
    var yaw: float
    var phase := REST
    var wheel := .0
    var pitch := .0
    var number: int
    var obstacle: StaticBody3D

    func build_obstacle(parent: Node3D) -> void:
        # Keep these separate from the leaning frame and spinning wheels.
        # The long rounded side lets the player slide around either tyre.
        obstacle=StaticBody3D.new()
        obstacle.name="Radstand%d"%number
        obstacle.collision_layer=0
        obstacle.collision_mask=0
        parent.add_child(obstacle)
        for part in [Vector3(.34,.0,.157),Vector3(.78,-.04,.157)]:
            var shape:=CapsuleShape3D.new()
            shape.radius=part.z
            shape.height=1.8 if part.y==.0 else 1.06
            var body:=CollisionShape3D.new()
            body.shape=shape
            body.position=Vector3(part.x*FLANK,part.x,part.y)
            body.rotation.x=PI*.5
            obstacle.add_child(body)

    func park() -> void:
        obstacle.global_transform=Transform3D(Basis(Vector3.UP,yaw)*Basis(Vector3.RIGHT,-pitch),centre)
        obstacle.collision_layer=4
        node.global_transform = M.frame(centre,yaw,FLANK,pitch)
        node.ground(.0)
        node.pose(wheel,phase,TURN,Vector2.ZERO,.0,.0,1.)
    func return_home() -> void:
        centre=HOME[number][0]
        yaw=HOME[number][1]
        pitch=.0
        wheel=.0
        phase=REST
        park()
        node.reset_physics_interpolation()

var stands:Array[Stand]=[]
var next:Stand
var _eye:=Vector3.INF

func setup(parent: Node3D,city) -> void:
    for i in HOME.size():
        var s:=Stand.new()
        s.number=i
        var cycle:=Bike.new()
        parent.add_child(cycle)
        cycle.setup(HOME[i][2])
        s.node=cycle
        s.build_obstacle(parent)
        s.return_home()
        s.node.hide()
        stands.append(s)
    Bike.bind_city(city)

func find(eye:Vector3,player:Vector3,ride:Stand,refresh:=false) -> void:
    var cull:=refresh or eye.distance_squared_to(_eye)>8.
    next=null
    var best:=2.05*2.05
    for s in stands:
        if s==ride:
            continue
        if cull:
            s.node.visible=eye.distance_squared_to(s.centre)<68.*68.
        if ride!=null: continue
        var d:=player.distance_squared_to(s.centre)
        if d<best and absf(player.y-s.centre.y)<.58:
            best=d
            next=s
    if cull:
        _eye=eye
