extends Node3D
## A clockwork paper theatre. All dimensions in the workshop are mm.
## The hinge, folding rows, tram and three brass keys each have one pose.
const Form=preload("res://play/schmaus_form.gd")
const OX:="702a23"
const WINE:="3d1c24"
const RIM:="edb462"
const GOLD:="b87a3d"
const SKY:="103650"
const GLASS:="7eeade"
const PAPER:="fff09f"
const SEA:="197782"
const FINISH:="""
shader_type spatial;
render_mode cull_disabled;
uniform float watt = 0.0;
void fragment() {
    float brass = smoothstep(.16,.42,COLOR.r) * (1.-smoothstep(.15,.43,COLOR.b));
    ALBEDO=COLOR.rgb;
    ROUGHNESS=mix(.69,.31,brass);
    METALLIC=.41*brass;
    EMISSION=COLOR.rgb*(.115+watt);
}
"""
var _finish:=Shader.new()
var _wood:=ShaderMaterial.new()
var _light:=ShaderMaterial.new()
var _lid:=Node3D.new()
var _rows:=Node3D.new()
var _car:=Node3D.new()
var _folded:=true
var _keys: Array[Node3D]=[]
var _touch:=[.0,.0,.0]
var _opened:=.0
var _clock:=.0
var _shine:=.0
var _lamp:=OmniLight3D.new()

func _part(root: Node3D,f: Form,lit:=false) -> MeshInstance3D:
    var obj:=MeshInstance3D.new()
    obj.mesh=f.surface()
    obj.material_override=_light if lit else _wood
    obj.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF if lit else GeometryInstance3D.SHADOW_CASTING_SETTING_ON
    obj.layers=1<<15
    root.add_child(obj)
    return obj

func setup() -> void:
    _finish.code=FINISH
    _wood.shader=_finish
    _light.shader=_finish
    var shell:=Form.new()
    var lamps:=Form.new()
    for sign_: int in [-1,1]:
        for side: int in [-1,1]:
            var a:=Vector3(412*side,6,sign_*237)
            var b:=Vector3(335*side,773,-sign_*188)
            shell.tube("3f2a22",[a,b],15.,10)
            shell.disk(GOLD,a,18.,42.,12)
            shell.blob(RIM,Vector3(375*side,393,24*sign_),Vector3(19,18,19))
        shell.tube(GOLD,[Vector3(-363,615,sign_*101),Vector3(363,615,sign_*101)],8.)
    shell.slab(WINE,Vector3(0,747,0),1002,132,534,0,45)
    shell.slab(OX,Vector3(0,762,0),1008,108,541,0,43)
    shell.slab(GOLD,Vector3(0,866,0),1014,12,546,0,44)
    shell.slab(SKY,Vector3(0,877,0),978,7,506,0,32)
    shell.slab(SEA,Vector3(0,884,13),946,6,263,0,18)
    for sign_: int in [-1,1]:
        shell.slab(GOLD,Vector3(sign_*320,796,276),102,65,11,.0,5)
        shell.slab(RIM,Vector3(sign_*320,826,284),70,16,6)
        shell.slab(WINE,Vector3(sign_*320,808,284),12,16,6)
        shell.slab(WINE,Vector3(sign_*411,757,0),42,116,553,.0,12)
        for z in [-231,231]:
            shell.slab(GOLD,Vector3(sign_*455,747,z),96,32,89,.0,27)
    shell.tube("291921",[Vector3(-123,800,277),Vector3(-112,769,329),Vector3(-95,761,342),Vector3(95,761,342),Vector3(112,769,329),Vector3(123,800,277)],13.,10)
    for x in range(-23,24):
        lamps.blob(PAPER,Vector3(x*20,871,274),Vector3(4,4,4),.0,.0,5)
    _part(self,shell)
    _part(self,lamps,true)
    add_child(_lid)
    _lid.position=Vector3(0,.881,-.261)
    _backdrop()
    add_child(_rows)
    _rows.position.y=.892
    _rows.add_child(_car)
    for i in 3:
        var key:=Node3D.new()
        _keys.append(key)
        add_child(key)
        key.position=Vector3((i-1)*.142,.89,.208)
        var ivory:=Form.new()
        ivory.slab(RIM,Vector3.ZERO,118,22,82,0,13)
        ivory.slab("50252a",Vector3(0,22,0),109,6,74,0,11)
        _part(key,ivory)
        var inlay:=Form.new()
        for dot in i+1:
            inlay.disk([GLASS,PAPER,"ff8953"][i],Vector3((dot-i*.5)*25,28,0),9,2,14)
        _part(key,inlay,true)
    _lamp.light_color=Color("ffb564")
    _lamp.omni_range=2.1
    _lamp.position=Vector3(0,1.3,.25)
    add_child(_lamp)
    advance(.0,false)

func _backdrop() -> void:
    var f:=Form.new(100)
    var lit:=Form.new()
    f.slab(WINE,Vector3(0,0,-12),1004,526,51,.0,15)
    f.slab(OX,Vector3(0,10,-16),1008,506,47,.0,16)
    f.slab(RIM,Vector3(0,5,12),998,516,8)
    f.slab(SKY,Vector3(0,17,20),966,492,9)
    # The hinged grip is also the hand target, on the outside of the lid.
    f.tube(RIM,[Vector3(-491,361,-4),Vector3(-509,369,-69),Vector3(-511,381,-88),Vector3(-511,455,-88),Vector3(-509,467,-69),Vector3(-491,471,-4)],9.,9)
    f.tube(WINE,[Vector3(-511,384,-88),Vector3(-511,452,-88)],13.,10)
    for y in [360,469]:
        f.blob(RIM,Vector3(-493,y,-3),Vector3(13,15,12),.0,.0,7)
    for side: int in [-1,1]:
        for x in [316,405]:
            f.slab(GOLD,Vector3(side*x,3,-11),47,531,44,.0,9)
        for y in range(25,510,24):
            lit.blob(PAPER,Vector3(side*488,y,31),Vector3(5,5,6),.0,.0,5)
    for j in 59:
        var p:=Vector3(f.rng.randf_range(-454,454),f.rng.randf_range(92,489),32)
        lit.blob(GLASS if j%4 else PAPER,p,Vector3.ONE*f.rng.randf_range(1.7,3.8),.0,.0,5)
    lit.blob("ffb457",Vector3(-236,325,35),Vector3(112,112,8),.0,.0,28)
    for j in 32:
        var x: int=j*29-448
        var h:=f.rng.randi_range(38,150)
        f.slab("1b5064",Vector3(x,23,48),30,h,11)
        for y in range(42,h+14,21):
            if f.rng.randf()>.4: lit.slab("4d9d97",Vector3(x,y,54),14,6,2)
    _part(_lid,f)
    _part(_lid,lit,true)

func _frankfurt() -> void:
    var town:=Form.new(12)
    var glow:=Form.new()
    # Stagger the façades behind the iron bridge. Yellow signature
    # triangles, red radio mast, twin towers and a stepped gable row.
    for block in [[-400,130,61],[-332,222,51],[-265,220,57],[-182,168,77],[-72,285,88],[38,374,95],[134,191,60],[203,260,55],[259,141,49],[366,190,49]]:
        var x: int=block[0]
        var h: int=block[1]
        var w: int=block[2]
        town.slab("22465b",Vector3(x,0,-148),w,h,78)
        town.slab(GOLD,Vector3(x,h,-148),w+3,6,79)
        for y in range(18,h-4,17):
            for col in range(x-w/2+7,x+w/2-6,14):
                if town.rng.randf()<.69:
                    glow.slab("ffce70" if town.rng.randf()<.34 else "55cedf",Vector3(col,y,-108),8,7,3)
        if x==38:
            for j in range(10,376,115):
                town.slab(RIM,Vector3(x,j,-106),97,11,5)
            for side: int in [-1,1]:
                glow.slab(PAPER,Vector3(x+45*side,2,-105),4,h,4)
            town.tube(RIM,[Vector3(x-35,h,-148),Vector3(x-35,455,-148)],3.)
            glow.blob("ff513a",Vector3(x-35,457,-148),Vector3.ONE*6)
    for i in 6:
        var x: int=43+i*70
        var h: int=65+12*(i%3)
        town.slab(["c04532","c58147","d1b066"][i%3],Vector3(x,0,-52),65,h,48)
        for j in 5: town.slab(OX,Vector3(x,h+7*j,-51),70-13*j,8,55)
        for row in 2:
            for col in 3: glow.slab(PAPER,Vector3(x+18*(col-1),9+row*28,-27),9,16,4)
    for z in [29,102]:
        town.slab("182b34",Vector3(0,43,z),926,9,13)
        var path:=PackedVector3Array()
        for x in range(-450,451,25):
            var y:=63.+54.*pow(absf(x)/450.,2.)
            path.append(Vector3(x,y,z))
            town.tube(GOLD,[Vector3(x,52,z),Vector3(x,y,z)],1.9,5)
        town.tube(RIM,path,3.,6)
        for x in [-445,445]:
            town.slab("193d45",Vector3(x,0,z),22,143,23)
            glow.blob(PAPER,Vector3(x,143,z),Vector3.ONE*9.)
    for j in 32:
        glow.slab(GLASS,Vector3(town.rng.randf_range(-416,416),1,town.rng.randf_range(-16,130)),town.rng.randf_range(9,53),1,3)
    _part(_rows,town)
    _part(_rows,glow,true)

func _streetcar() -> void:
    var body:=Form.new()
    var lit:=Form.new()
    body.slab("13655f",Vector3(0,59,68),209,65,62,.0,14)
    body.slab("ffcd80",Vector3(0,82,68),211,7,64,.0,15)
    body.slab("cfab76",Vector3(0,124,68),203,7,63,.0,12)
    body.tube("292125",[Vector3(-14,130,68),Vector3(4,151,68),Vector3(-17,163,68)],2.)
    for i in 8:
        lit.slab("ffdc82",Vector3(-85+i*24,90,68),17,27,64)
    for side: int in [-1,1]:
        body.blob("24262e",Vector3(side*69,61,68),Vector3(13,13,28))
        lit.blob(PAPER,Vector3(side*103,76,68),Vector3(5,6,6))
    _part(_car,body)
    _part(_car,lit,true)

func handle() -> Vector3:
    return _lid.to_global(Vector3(-.511,.418,-.088))

func reach() -> float:
    return smoothstep(.0,.196,_opened)*(1.-smoothstep(.82,1.,_opened))

func press(index: int) -> void:
    _touch[index]=1.
    _shine=1.

func advance(dt: float,up: bool) -> void:
    _clock+=dt
    _opened=move_toward(_opened,1. if up else .0,dt*.72)
    _shine=move_toward(_shine,.0,dt*1.52)
    var u:=smoothstep(.193,.818,_opened)
    _lid.rotation.x=lerpf(PI*.5,-.069,u)
    var rise:=smoothstep(.72,1.,_opened)
    if _folded and _opened>.08:
        _folded=false
        _frankfurt()
        _streetcar()
    _rows.visible=rise>.001
    _rows.scale.y=maxf(.001,rise)
    _car.position.x=.319*sin(_clock*1.31)
    for i in 3:
        _touch[i]=move_toward(_touch[i],.0,dt*3.47)
        _keys[i].position.y=.887-.017*_touch[i]
        _keys[i].visible=_opened>.286
    _light.set_shader_parameter("watt",1.82+_shine*2.7+.23*sin(_clock*4.))
    _lamp.light_energy=.33+u*.36+_shine*.41
