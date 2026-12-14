extends Node3D
## Six small moving surfaces instead of a node per ingredient. The board,
## meal and drink are separate so changing a side leaves the meal intact.
const Card=preload("res://play/schmaus_karte.gd")
const Form=preload("res://play/schmaus_form.gd")
const Grill=preload("res://play/schmaus_grill.gd")
const Cafe=preload("res://play/schmaus_konditorei.gd")
const Fruit=preload("res://play/schmaus_obst.gd")
const Bite=preload("res://play/schmaus_biss.gd")
const Crust=preload("res://play/schmaus_krueste.gd")
const TRAY:={"grill":["842016","f6c471","fff2cd"],"obst":["854023","eeb565","ffedbf"],"cafe":["103931","e0ad4a","fff2cf"]}
const TOP:=.011
# For a clear glass the surface has to remain horizontal, including
# the floating mint. Fade the shear to zero at the heavy glass base.
const MENISCUS:="""
shader_type spatial;
uniform float slope=0.0;
uniform float depth=0.117;
void vertex(){
    float t=clamp(1.0+VERTEX.y/depth,0.0,1.0);
    VERTEX.y+=VERTEX.z*slope*t;
    NORMAL=normalize(vec3(NORMAL.xy,NORMAL.z-NORMAL.y*slope*t));
}
void fragment(){
    ALBEDO=COLOR.rgb;
    ROUGHNESS=.195;
    SPECULAR=.43;
}
"""
static var _water: Shader
var board: MeshInstance3D
var china: MeshInstance3D
var dish: MeshInstance3D
var shade: MeshInstance3D
var coaster: MeshInstance3D
var cup: MeshInstance3D
var glass: MeshInstance3D
var liquid: MeshInstance3D
var fork: MeshInstance3D
var sample: MeshInstance3D
var food:=""
var drink:=""
var hand_food:=false
var plated:=Transform3D.IDENTITY
var poured:=Transform3D.IDENTITY
var height:=.0
var radius:=.0
var _food_key:=""
var _whole: ArrayMesh
var _drink_key:=""
var _cup_level:=.0
var _light: OmniLight3D
var _shadows: Array[MeshInstance3D]=[]
var _steam: MeshInstance3D
var _steam_material: StandardMaterial3D
var _fluid: ShaderMaterial

func _part(parent: Node,gloss:=.54) -> MeshInstance3D:
    var node:=MeshInstance3D.new()
    var mat:=StandardMaterial3D.new()
    mat.roughness=gloss
    mat.vertex_color_use_as_albedo=true
    node.material_override=mat
    node.layers=1<<15
    node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    parent.add_child(node)
    return node

func _place_setting(shop: String) -> void:
    var t:=Form.new()
    var colors: Array=TRAY[shop]
    t.slab(colors[0],Vector3.ZERO,398,8,212,0.,15.)
    t.slab(colors[1],Vector3(0,8,0),396,1,210,0.,14.)
    t.slab(colors[0],Vector3(0,9,0),388,1,202,0.,12.)
    t.slab(colors[2],Vector3(0,10,0),365,1,190,0.,6.)
    # Narrow printed border on greaseproof paper, not a 3D label.
    for k in [-1,1]:
        t.slab(colors[1],Vector3(k*174,11,0),2,.35,178.)
        t.slab(colors[0],Vector3(k*170,11,0),1,.35,178.)
        for i in 13:
            t.slab(colors[0],Vector3(k*164,11,(i-6)*14),4,.42,4,PI*.25)
    board.mesh=t.surface()
    var plate:=Form.new()
    plate.turn("f7ead4",Vector3.ZERO,[1,0,54,0,57,1,60,3,82,8,93,13,96,16,96,17,92,17,87,14,68,6,56,4,1,4],48,.955)
    plate.ring(colors[1],Vector3.UP*17.,93.,1.24,46,.955)
    plate.ring(colors[0],Vector3.UP*15.,88.,.64,46,.955)
    china.mesh=plate.surface()

func setup(shop: String) -> void:
    board=_part(self)
    china=_part(self,.28)
    dish=_part(self)
    shade=_part(china)
    var occlusion: StandardMaterial3D=shade.material_override
    occlusion.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
    occlusion.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
    coaster=_part(self,.34)
    cup=_part(self,.23)
    liquid=_part(cup,.19)
    if DisplayServer.get_name()!="headless":
        if not _water:
            _water=Shader.new()
            _water.code=MENISCUS
        _fluid=ShaderMaterial.new()
        _fluid.shader=_water
        liquid.material_override=_fluid
    glass=_part(cup,.09)
    var clear: StandardMaterial3D=glass.material_override
    clear.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
    clear.albedo_color=Color(1.,1.,1.,.139)
    clear.cull_mode=BaseMaterial3D.CULL_DISABLED
    fork=_part(self,.23)
    sample=_part(fork)
    _place_setting(shop)
    var cutlery:=Form.new()
    cutlery.tube("c6beb2",[Vector3(15,0,0),Vector3(47,4,0),Vector3(146,6,0)],2.3,8,1.3)
    cutlery.blob("b6a688",Vector3(134,6,0),Vector3(26,3,6))
    cutlery.blob("c1bba7",Vector3(23,0,0),Vector3(14,2.1,10))
    for k in 4:
        cutlery.tube("c1bba7",[Vector3(18,0,(k-1.5)*5.),Vector3(-19,0,(k-1.5)*5.)],1.2,6,.45)
    fork.mesh=cutlery.surface()
    for i in 2:
        var patch:=_part(self)
        var shadow:=Form.new()
        shadow.disk("291408",Vector3.ZERO,1.,.08,32)
        patch.mesh=shadow.surface()
        var mat: StandardMaterial3D=patch.material_override
        mat.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
        mat.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
        mat.albedo_color=Color(1,1,1,.21)
        _shadows.append(patch)
    if DisplayServer.get_name()!="headless":
        _light=OmniLight3D.new()
        _light.position=Vector3(-.26,.52,.21)
        _light.light_cull_mask=1<<15
        _light.light_color=Color("fff0d6")
        _light.light_energy=.34
        _light.omni_range=1.42
        add_child(_light)
        _steam=_part(cup)
        var mist:=Form.new()
        for k in 3:
            var path:=PackedVector3Array()
            for j in 17:
                path.append(Vector3(9.*sin(j*.37+k)+13.*(k-1),j*7.,10.*cos(j*.39-k)))
            mist.tube("fffbec",path,3.8,5,.1)
        _steam.mesh=mist.surface()
        _steam_material=_steam.material_override
        _steam_material.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
        _steam_material.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED

func _portion(id: String) -> void:
    var m:=Form.new()
    if id in Fruit.FLESH:
        var ink: String=Fruit.FLESH[id]
        m.blob(ink,Vector3(0,10,0),Vector3(15,13,12),.0,.084,11)
        m.blob(Fruit.SKIN[id],Vector3(-10,9,0),Vector3(6,11,12),.0,.09)
    elif id=="adana":
        m.blob("92401c",Vector3(0,8,0),Vector3(17,14,14),.0,.16)
        m.blob("ff4a26",Vector3(.0,17,0),Vector3(14,5,11))
    else:
        m.slab("e7a74f",Vector3(0,0,0),24,12,23,.12,3.)
        m.slab("ffe8a6",Vector3(0,12,0),24,11,24,.12,3.)
        m.slab("b4162c" if id=="kranz" else "dda95a",Vector3(0,11,0),25,3,24,.12,3.)
        m.blob("fff5d5",Vector3(0,23,0),Vector3(13,5,11))
    sample.mesh=m.surface()

func _shadow(id: String,opt: int) -> void:
    var shadow:=Form.new()
    match id:
        "elstar","birne","granny","tomate":
            for i in opt+2:
                var a:=TAU*i/(opt+2)
                shadow.contact(sin(a)*39+1,cos(a)*38+1,42,38)
        "dueruem": shadow.contact(0.,2.,46.,96.,.76)
        "mandel": shadow.contact(1.,1.,44.,42.)
        "kranz","kaese","streusel":
            shadow.contact(0.,7.,71.,69.)
            if opt==1:
                shadow.contact(59.,-12.,25.,26.)
        "grie","doener","falafel","koefte": shadow.contact(2.,2.,91.,66.)
        _: shadow.contact(1.,3.,79.,75.)
    shade.mesh=shadow.surface()
    shade.transform=Transform3D(Basis(Vector3.UP,-.23),Vector3.UP*.004)

func _serve(id: String,opt: int) -> void:
    var key:=id+str(opt)
    if key==_food_key:
        dish.mesh=_whole
        return
    _food_key=key
    var m: Form
    if id in Fruit.FLESH:
        var produce:=Fruit.new()
        produce.fruit(id,opt)
        m=produce
    elif Card.MENU[id][2]=="cake":
        var pastry:=Cafe.new()
        pastry.pastry(id,opt)
        m=pastry
    else:
        var grill:=Grill.new()
        grill.meal(id,opt)
        m=grill
    _whole=m.surface()
    dish.mesh=_whole
    _shadow(id,opt)
    if DisplayServer.get_name()!="headless":
        dish.material_override=Crust.finish(.0 if id in Fruit.FLESH else 1.,_whole.get_aabb().size.y)
    hand_food=id in ["grie","doener","dueruem","koefte","falafel","mandel"]
    if not hand_food:
        _portion(id)

func _pour(id: String,opt: int) -> void:
    var key:=id+str(opt)
    if key==_drink_key:
        return
    _drink_key=key
    var m:=Cafe.new()
    if id in Cafe.WARM:
        m.saucer(id,opt)
        coaster.mesh=m.surface()
        m=Cafe.new()
    m.cup(id)
    cup.mesh=m.surface()
    m=Cafe.new()
    m.liquid(id,opt)
    liquid.mesh=m.surface()
    m=Cafe.new()
    m.glass(id)
    glass.mesh=m.surface()
    height=Cafe.rim(id).y*.001
    radius=Cafe.rim(id).x*.001

func offer(id: String,opt: int,side: String) -> void:
    food="" if Card.beverage(id) else id
    drink=id if food.is_empty() else side
    var pair:=not food.is_empty() and not drink.is_empty()
    dish.visible=not food.is_empty()
    china.visible=dish.visible
    _shadows[0].visible=dish.visible
    cup.visible=not drink.is_empty()
    coaster.visible=drink in Cafe.WARM
    _shadows[1].visible=cup.visible
    fork.hide()
    if dish.visible:
        _serve(food,opt)
        var x:=-.067 if pair else .0
        china.position=Vector3(x,TOP,.0)
        _shadows[0].position=china.position+Vector3(.001,.0006,.002)
        _shadows[0].scale=Vector3(85.,1.,79.)
        plated=Transform3D(Basis(Vector3.UP,-.23),china.position+Vector3.UP*.004)
        dish.transform=plated
        shade.show()
    if cup.visible:
        _pour(drink,opt if not pair else 0)
        var x:=.103 if pair else 0.
        coaster.position=Vector3(x,TOP,0)
        _shadows[1].position=coaster.position+Vector3(.0,.0006,.003)
        _shadows[1].scale=Vector3(61.,1.,58.) if coaster.visible else Vector3(34.,1.,32.)
        poured=Transform3D(Basis.IDENTITY,coaster.position+Vector3.UP*(.005 if coaster.visible else .0))
        cup.transform=poured
        _cup_level=height-(.009 if height>.09 else .006)
        liquid.transform=Transform3D(Basis.IDENTITY,Vector3.UP*_cup_level)
        if _fluid:
            _fluid.set_shader_parameter("depth",_cup_level-.008)
            _fluid.set_shader_parameter("slope",.0)
        if _steam:
            _steam.visible=coaster.visible

func taste(second: bool) -> void:
    if food=="mandel" and second:
        dish.hide()
        shade.hide()
    elif dish.visible:
        dish.mesh=Bite.after(dish.mesh,food,second)

func animate(t: float,lift: float,sip: bool,swallow: float) -> void:
    if dish.visible and hand_food:
        shade.visible=sip or lift<.11
    if cup.visible:
        # A visible meniscus remains on return. The clear juice and tea
        # bodies contract from the top, leaving their bases on the glass.
        var fill:=_cup_level-swallow*height*.19
        var tilt:=maxf(.0,cup.basis.y.z)/maxf(.5,cup.basis.y.y)
        if glass.mesh:
            fill=minf(fill,height-.002-radius*tilt)
        var shrink:=clampf(1.-fill/_cup_level,.0,.42)
        var width:=1.-shrink*(.61 if drink=="cay" else .13)
        var column:=1.-shrink if glass.mesh else 1.
        liquid.transform=Transform3D(Basis.from_scale(Vector3(width,column,width)),Vector3.UP*fill)
        if _fluid and glass.mesh and sip:
            _fluid.set_shader_parameter("slope",tilt*width/column)
        if _steam and _steam.visible:
            var u:=fposmod(t*.69,1.)
            _steam.position=Vector3(sin(4.*u)*.006,height+u*.036,.0)
            _steam.rotation.y=t*.87
            _steam_material.albedo_color=Color(1.,1.,1.,.097*sin(PI*u)*(1.-lift))
        if not coaster.visible and sip:
            _shadows[1].visible=lift<.06
