extends MeshInstance3D
## A small two-sided printed card. The pinch follows the thumb and index
## joints of the actual hand, including the transition back to rest.
const Human=preload("res://humans/human.gd")
const Palm=preload("res://play/marktleute_hand.gd")
const Cream:=Color("ffdfc0")
const Claret:=Color("a81240")
const Rose:=Color("e32b52")
var hand: Palm
var _amount:=.0
var _first:=0
var _shoulder:=0
var _builder: SurfaceTool
var _tilt:=.0

func _patch(ink: Color,x: float,y: float,z: float,w: float,h: float,angle:=.0) -> void:
    var origin:=Vector3(x,y,z)
    var dx:=Vector3(cos(angle),sin(angle),.0)*w*.5
    var dy:=Vector3(-sin(angle),cos(angle),.0)*h*.5
    _builder.set_color(ink.srgb_to_linear())
    _builder.set_normal(Vector3.FORWARD if z>.0 else Vector3.BACK)
    for vertex: Vector3 in [origin-dx-dy,origin-dx+dy,origin+dx+dy,origin+dx+dy,origin+dx-dy,origin-dx-dy]:
        _builder.add_vertex(vertex)

func _stock() -> ArrayMesh:
    _builder=SurfaceTool.new()
    _builder.begin(Mesh.PRIMITIVE_TRIANGLES)
    for side in [1.,-1.]:
        _patch(Cream,.0,.0,side*.0006,.171,.09)
        for flip in [-1.,1.]:
            _patch(Claret,.0,.039*flip,side*.001,.159,.0027)
            _patch(Claret,.079*flip,.0,side*.001,.0027,.08)
            _patch(Rose,.054*flip,.0,side*.001,.012,.012,.785)
        for j in 3:
            _patch(Claret,.0,.013-.007*j,side*.001,.079-.009*j,.0038)
        _patch(Rose,.0,-.015,side*.001,.039,.0054)
    var stock:=StandardMaterial3D.new()
    stock.vertex_color_use_as_albedo=true
    stock.cull_mode=BaseMaterial3D.CULL_DISABLED
    stock.roughness=.91
    _builder.set_material(stock)
    _builder.index()
    var result:=_builder.commit()
    _builder=null
    return result

func setup(actor: Human) -> void:
    layers=1<<11
    cast_shadow=SHADOW_CASTING_SETTING_OFF
    hand=Palm.new(actor,false)
    _first=actor.slots.LeftFinger0
    _shoulder=actor.slots.LeftShoulder
    mesh=_stock()
    visible=false

func raise(actor: Human,hold: bool,offer: bool,dt: float,t: float) -> void:
    _amount=move_toward(_amount,1. if hold else .0,dt*1.67)
    if _amount<.001:
        visible=false
        return
    var u:=smoothstep(.0,1.,_amount)
    _tilt=lerpf(_tilt,1. if offer else .0,1.-exp(-dt*5.))
    var target:=Vector3(.137+.015*sin(1.84*t),actor.height*.717+.017*sin(1.26*t),.372+.107*_tilt)
    var fingers:=Vector3(-.134,.25+.048*sin(3.21*t),1.)
    hand.reach(actor,target,fingers,Vector3(-1.,.165,.0),u,.39)
    for j in range(_shoulder,_first+15):
        RenderingServer.skeleton_bone_set_transform(actor.skeleton,j,actor.matrices[j]*actor.model.inverse[j])
    var grip:=actor.matrices[_first+2].origin.lerp(actor.matrices[_first+4].origin,.5)
    var nod:=.174+.071*sin(t*1.56)
    var normal:=Vector3(-1.,.32+.17*_tilt,-.45+.84*_tilt).normalized()
    var right:=Vector3(.0,nod,1.).slide(normal).normalized()
    var up:=normal.cross(right)
    var centre:=grip+up*.028+right*.048
    global_transform=actor.global_transform*Transform3D(Basis(right,up,normal),centre)
    if not visible: reset_physics_interpolation()
    visible=true
