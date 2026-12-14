extends "res://play/gleis_glas.gd"
## Reuse the native drinking motion and additive hand solver. This prop
## belongs to the kiosk, never to the avatar. It is built on the first order.
const Palm=preload("res://play/marktleute_hand.gd")
var hands: Array[Palm]=[]
var lip_error:=.0
var palm_error:=.0
var bite:=Node3D.new()
var cup:=Node3D.new()
var food:=false
var customer: Human
var age:=-1.

func _piece_on(parent: Node3D,shape: PrimitiveMesh,color: String,offset: Vector3,tilt:=.0) -> void:
    var mat:=StandardMaterial3D.new()
    mat.albedo_color=Color(color)
    mat.roughness=.66
    shape.material=mat
    var item:=MeshInstance3D.new()
    item.mesh=shape
    item.layers=1<<11
    item.position=offset
    item.rotation.y=tilt
    item.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    parent.add_child(item)

func _band(r:float,top:float,height:float,y:float,ink:String) -> void:
    var paper:=CylinderMesh.new()
    paper.top_radius=top
    paper.bottom_radius=r
    paper.height=height
    paper.radial_segments=24
    _piece_on(cup,paper,ink,Vector3.UP*y)

func _roll(size:Vector3,y:float,x:float,z:float,ink:String) -> void:
    var bun:=SphereMesh.new()
    bun.radius=.5
    bun.height=1.
    bun.radial_segments=16
    bun.rings=8
    _piece_on(bite,bun,ink,Vector3(x,y,z))
    bite.get_child(-1).scale=size

func _ready() -> void:
    super._ready()
    add_child(bite)
    add_child(cup)
    _band(.031,.039,.114,.0,"f7ebc4")
    _band(.033,.037,.046,.0,"0b594a")
    _band(.0366,.037,.008,.024,"ffc440")
    _band(.04,.04,.006,.056,"fff8e4")
    _band(.036,.036,.003,.059,"442317")
    _roll(Vector3(.151,.046,.105),-.019,.0,.0,"c67a38")
    _roll(Vector3(.15,.024,.094),.002,.0,.004,"80a238")
    _roll(Vector3(.068,.015,.065),.005,-.032,-.023,"c14a25")
    var slice:=BoxMesh.new()
    slice.size=Vector3(.126,.006,.09)
    _piece_on(bite,slice,"ffcd4e",Vector3(.0,.009,.0),.19)
    _roll(Vector3(.154,.057,.11),.029,.0,.0,"e39744")
    for n in 3:
        _roll(Vector3(.011,.005,.041),.06-absf(n-1.)*.006,(n-1.)*.031,.0,"ffda8f")
    for mesh in get_children():
        if mesh is MeshInstance3D: mesh.layers=1<<11

func take(player,which: int) -> void:
    stop(player)
    food=which==3
    var clip:="eat" if food else "drink"
    if not player.avatar.model.clips.has(clip): return
    customer=player.avatar
    hands=[Palm.new(customer,true)]
    if food: hands.append(Palm.new(customer,false))
    lip_error=.0
    palm_error=.0
    player.play_event(clip,.095,.19)
    age=.0
    kind("apfel" if which==2 else "wasser")
    for i in 3: get_child(i).visible=which in [1,2]
    cup.visible=which==0
    bite.visible=food
    if not food:
        liquid.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA if which==1 else BaseMaterial3D.TRANSPARENCY_DISABLED
        liquid.albedo_color=Color("acddec82") if which==1 else Color("e19527")

func stop(player) -> void:
    if is_instance_valid(customer) and player.avatar==customer and customer.clip in ["eat","drink"] and player.social_lock<=.11:
        player.social_lock=.0
        if player.state=="foot": customer.play("stand",.18)
    hands.clear()
    customer=null
    age=-1.
    reset()

func tick(player,dt:float) -> void:
    if age<.0: return
    age+=dt
    if age>2.29 or not is_instance_valid(customer) or player.avatar!=customer or customer.clip not in ["eat","drink"]:
        stop(player)
        return
    player.social_lock=.078
    # Define a real contact point on the food / near rim. Derive the
    # gesture from this frame's face, including the player's head turn.
    var lift:=smoothstep(.25,.97,age)*(1.-smoothstep(1.43,2.03,age))
    var tilt:=smoothstep(.87,1.3,age)*(1.-smoothstep(1.43,1.81,age))
    var reach:=smoothstep(.0,.33,age)*(1.-smoothstep(1.92,2.27,age))
    var axis:=customer.matrices[5].basis*customer.model.inverse[5].basis
    var lips:=customer.to_local(customer.eyes_world())+axis.orthonormalized()*Vector3(.0,-.071,.018)
    var touch:=Vector3(0,.01,-.054) if food else Vector3(0,.057,-.037)
    var turn:=Basis(Vector3.RIGHT,.12*lift if food else -.73*tilt)
    var pickup:=Vector3(.0 if food else -.19,lips.y-.49,.38)
    var pos:=pickup.lerp(lips-turn*touch,lift)+Vector3(-.032,.042,.071)*sin(lift*PI)
    var held:=Transform3D(turn,pos)
    global_transform=customer.global_transform*held
    visible=age>.265 and age<2.02
    if lift>.999:
        lip_error=maxf(lip_error,(held*touch).distance_to(lips))
    # Write only the display skeleton and return the input pose unchanged.
    var prior:=customer.matrices.duplicate()
    for hand in hands:
        var side:=hand.direction
        if food:
            hand.reach(customer,held*Vector3(-.076*side,-.012,-.018),turn*Vector3(.08*side,.02,1.),turn*Vector3(side,.36,.0),reach,.36*reach)
        else:
            hand.reach(customer,held*Vector3(-.043,-.004,.0),turn*Vector3(.38,.0,1.),turn*Vector3.RIGHT,reach,.62*reach)
        if reach>.998: palm_error=maxf(palm_error,hand.error)
        for j in range(hand.chain[0]-1,hand.chain[2]+1):
            RenderingServer.skeleton_bone_set_transform(customer.skeleton,j,customer.matrices[j]*customer.model.inverse[j])
        for j in hand.chain[3]:
            RenderingServer.skeleton_bone_set_transform(customer.skeleton,j,customer.matrices[j]*customer.model.inverse[j])
    customer.matrices=prior
