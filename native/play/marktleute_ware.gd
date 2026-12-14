extends MeshInstance3D
## Single draw per moving object. In metres, origin on its contact surface.
var _tool: SurfaceTool
var _cube:=BoxMesh.new()
var _disc:=CylinderMesh.new()
var _orb:=SphereMesh.new()
static var _forms: Dictionary={}
var jacket: Texture2D
var _vinyl: Mesh
var _sleeve: BoxMesh
var _paper_ink: ShaderMaterial
var _polish: Material
const COVER:="""
shader_type spatial;
#include "res://fx/innenlicht.gdshaderinc"
uniform sampler2D ink : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform vec3 stock;
uniform bool folded;
varying vec3 paper;
varying vec4 light_field;
void vertex(){
    paper=vec3(VERTEX.x/stock.x+.5,VERTEX.z*sign(NORMAL.y)/stock.z+.5,abs(NORMAL.y));
    if(folded) paper.y=(paper.y+step(.0,NORMAL.y))*.5;
    VERTEX.y+=stock.y*.5;
    light_field=ffm_people((MODEL_MATRIX*vec4(VERTEX,1.)).xyz,normalize(MODEL_NORMAL_MATRIX*NORMAL));
}
void fragment(){
    vec3 print_color=texture(ink,paper.xy).rgb;
    vec2 edge=min(paper.xy,vec2(1.)-paper.xy);
    float border=1.-smoothstep(.0,.009,min(edge.x,edge.y));
    vec3 cut=folded?vec3(.63,.54,.43):vec3(.35,.25,.16);
    ALBEDO=mix(cut,mix(print_color,vec3(.58,.47,.35),border*.33),paper.z);
    IRRADIANCE=light_field;
    ROUGHNESS=.52;
    SPECULAR=.29;
}
"""

func _print(size_m: Vector3,folded: bool) -> ShaderMaterial:
    var mat:=ShaderMaterial.new()
    mat.shader=Shader.new()
    mat.shader.code=COVER
    mat.set_shader_parameter("stock",size_m)
    mat.set_shader_parameter("folded",folded)
    return mat

func show_record(art: Texture2D) -> void:
    if art==jacket: return
    if not _sleeve:
        _vinyl=mesh
        _polish=material_override
        _sleeve=BoxMesh.new()
        _sleeve.size=Vector3(.316,.008,.316)
        _paper_ink=_print(_sleeve.size,false)
    jacket=art
    _paper_ink.set_shader_parameter("ink",art)
    mesh=_sleeve if art else _vinyl
    material_override=_paper_ink if art else _polish

func _add(shape: PrimitiveMesh,ink: String,p: Vector3,size: Vector3,rot:=Basis.IDENTITY) -> void:
    var key:=str(shape.get_class(),shape.radial_segments if shape is CylinderMesh else 0)
    if not _forms.has(key):
        _forms[key]=shape.get_mesh_arrays()
    var data: Array=_forms[key]
    _tool.set_color(Color(ink).srgb_to_linear())
    for i in data[Mesh.ARRAY_INDEX]:
        _tool.set_normal((rot*(data[Mesh.ARRAY_NORMAL][i]/size)).normalized())
        var point: Vector3=p+rot*(data[Mesh.ARRAY_VERTEX][i]*size)
        _tool.set_uv(Vector2(point.x,point.z+point.y))
        _tool.add_vertex(point)

func _box(ink: String,p: Vector3,size: Vector3,turn:=.0) -> void:
    _add(_cube,ink,p,size,Basis(Vector3.UP,turn))

func _round(ink: String,p: Vector3,r: float,t: float) -> void:
    _add(_disc,ink,p,Vector3(r,t,r))

func _cloth(fold: bool) -> void:
    var dark:="823b8a" if fold else "187b82"
    var warm:="d86860" if fold else "e5dfc4"
    var w:=.226 if fold else .196
    for i in 3:
        var y:=.006+i*.01
        _box(dark if i==1 else warm,Vector3(i*.002,y,0),Vector3(w,.011,.133),.016*i)
        for side in [-1,1]:
            _add(_disc,dark if i==1 else warm,Vector3(w*side*.5,y,0),Vector3(.006,.133,.006),Basis(Vector3.RIGHT,PI*.5))
    for k in [-1,1]:
        for j in 3:
            _box(dark,Vector3(k*(w*.5-.013-.009*j),.032,0),Vector3(.004,.001,.131))
    if fold:
        _box("f2bb69",Vector3(.0,.032,.0),Vector3(.036,.001,.136))

func _record() -> void:
    _disc.radial_segments=40
    _round("161b23",Vector3(0,.002,0),.152,.004)
    for side in [-1,1]:
        var y: float=.002+side*.0021
        for i in 4:
            _round("303442" if i%2==0 else "1a2129",Vector3(0,y+.00022*i*side,0),.142-.022*i,.00038)
        _round("f36c30",Vector3(0,y+.001*side,0),.051,.00046)
        _round("241e43",Vector3(0,y+.0013*side,0),.005,.00044)
        for k in 4:
            _box("ffefb9",Vector3(0,y+.0015*side,.019+.004*k),Vector3(.054-k*.006,.00044,.002))

const FOLD:=Vector3(.214,.016,.149)
const LETTERS:={
    "A":[14,17,17,31,17,17,17],"B":[30,17,17,30,17,17,30],
    "C":[15,16,16,16,16,16,15],"E":[31,16,16,30,16,16,31],
    "H":[17,17,17,31,17,17,17],"L":[16,16,16,16,16,16,31],
    "N":[17,25,25,21,19,19,17],"O":[14,17,17,17,17,17,14],
    "P":[30,17,17,30,16,16,16],"R":[30,17,17,30,20,18,17],
    "S":[15,16,16,14,1,1,30],"T":[31,4,4,4,4,4,4],
    "U":[17,17,17,17,17,17,14],"V":[17,17,17,17,17,10,4],
    "Z":[31,1,2,4,8,16,31],"-":[0,0,0,31,0,0,0],"?":[14,17,1,2,4,0,4]
}

func _headline(pic: Image,copy: String,y: int,pitch: int,c: Color) -> void:
    var x:=160-3*pitch*copy.length()
    for letter in copy:
        if LETTERS.has(letter):
            var glyph: Array=LETTERS[letter]
            for j in 7:
                for i in 5:
                    if glyph[j] & (16>>i):
                        pic.fill_rect(Rect2i(x+i*pitch,y+j*pitch,pitch+1,pitch),c)
        x+=6*pitch

# Pit holds a folded copy of the issue on the rack. The customer sees the
# front page, Pit sees the columns on the reverse. Rasterize once at setup.
func newsprint() -> ShaderMaterial:
    var pic:=Image.create_empty(320,448,false,Image.FORMAT_RGBA8)
    var cream:=Color("ebe3cd")
    var coral:=Color("c32d1d")
    var charcoal:=Color("1b292e")
    var gold:=Color("ffba45")
    pic.fill(cream)
    pic.fill_rect(Rect2i(8,8,304,47),coral)
    _headline(pic,"TAUNUS-ECHO",17,4,cream)
    pic.fill_rect(Rect2i(9,62,302,3),charcoal)
    _headline(pic,"LETZTE BAHN",73,4,charcoal)
    _headline(pic,"VERPASST?",108,4,coral)
    pic.fill_rect(Rect2i(8,144,304,100),Color("2c505e"))
    for i in 17:
        var top:=153+(i*19)%37
        pic.fill_rect(Rect2i(9+i*18,top,15,244-top),charcoal)
        for j in 5:
            pic.fill_rect(Rect2i(13+i*18,top+j*9+3,4,3),gold if (j+i)%2 else cream)
    pic.fill_rect(Rect2i(75,178,171,46),Color("42a999"))
    for i in 10: pic.fill_rect(Rect2i(79+i*17,183,12,22),cream)
    pic.fill_rect(Rect2i(75,209,171,6),gold)
    _headline(pic,"TAUNUS-ECHO",255,3,charcoal)
    pic.fill_rect(Rect2i(9,286,302,4),coral)
    for i in 4:
        for j in 17:
            pic.fill_rect(Rect2i(10+i*77,301+j*7,66-(j*5+i)%13,3),Color("5b5146"))
    pic.fill_rect(Rect2i(9,427,302,11),charcoal)
    pic.generate_mipmaps()
    var mat:=_print(FOLD,true)
    mat.set_shader_parameter("ink",ImageTexture.create_from_image(pic))
    return mat

func setup(task: String) -> void:
    _cube.size=Vector3.ONE
    _disc.height=1.
    _disc.top_radius=1.
    _disc.bottom_radius=1.
    _disc.radial_segments=14
    _disc.rings=0
    _orb.radial_segments=16
    _orb.rings=8
    _orb.height=1.
    _orb.radius=.5
    _tool=SurfaceTool.new()
    _tool.begin(Mesh.PRIMITIVE_TRIANGLES)
    match task:
        "grill","mode":
            _cloth(task=="mode")
        "cafe":
            _round("16433c",Vector3(0,.005,0),.077,.009)
            _round("c18e37",Vector3(0,.01,0),.078,.003)
            _round("fff1cb",Vector3(0,.012,0),.074,.003)
            _round("194942",Vector3(0,.046,0),.042,.065)
            _round("e4b453",Vector3(0,.076,0),.043,.005)
            _round("fff6d8",Vector3(0,.079,0),.042,.004)
            _round("7c4121",Vector3(0,.081,0),.038,.002)
            for i in 3:
                _add(_orb,"ffedc8",Vector3(0,.082,-.016+i*.013),Vector3(.032+.006*i,.002,.013))
            for i in 9:
                var a:=(i-4.)*.4
                _add(_orb,"f9eecb",Vector3(-.041-.024*cos(a),.048+.023*sin(a),0),Vector3(.014,.019,.012),Basis(Vector3.BACK,-a))
        "obst":
            _add(_orb,"ff8516",Vector3(0,.049,0),Vector3(.107,.098,.106))
            _round("705627",Vector3(0,.101,0),.005,.012)
            _add(_orb,"679d32",Vector3(.023,.1,.008),Vector3(.047,.006,.02),Basis(Vector3.UP,-.37))
        "friseur":
            _box("ba6027",Vector3(0,.005,-.014),Vector3(.211,.01,.025))
            _box("f7c579",Vector3(.056,.005,-.014),Vector3(.079,.008,.036))
            for i in 21:
                _box("783923" if i%4 else "df8e3f",Vector3(.012-.0056*i,.005,.014),Vector3(.003,.005,.036))
        "salon":
            for i in 7:
                _round("eeb44f" if i%2 else "a46528",Vector3(0,.004+.008*i,0),.025,.008)
            _round("edc969",Vector3(0,.056,0),.019,.001)
        "vinyl":
            _record()
        "nacht":
            _box("701537",Vector3(0,.043,0),Vector3(.146,.086,.117))
            _box("bc2054",Vector3(0,.085,0),Vector3(.151,.024,.122))
            _box("ffb862",Vector3(0,.05,0),Vector3(.019,.098,.124))
            _box("ef993b",Vector3(0,.05,0),Vector3(.153,.099,.015))
            for side in [-1,1]:
                _add(_orb,"f9c270",Vector3(.02*side,.111,0),Vector3(.052,.018,.02),Basis(Vector3.BACK,side*.37))
        "kiosk":
            _box("f4eaca",Vector3.ZERO,FOLD)
        "local":
            _box("231b1c",Vector3(0,.006,0),Vector3(.048,.012,.095))
            _box("e6debf",Vector3(0,.014,0),Vector3(.047,.005,.094))
            _box("382c23",Vector3(0,.017,0),Vector3(.045,.001,.002))
            for u in [-1,1]:
                for v in [-1,1]:
                    _round("301717",Vector3(u*.013,.017,.024+v*.013),.004,.001)
            _round("301717",Vector3(0,.017,-.024),.004,.001)
    _tool.index()
    mesh=_tool.commit()
    _tool=null
    _disc=null
    _cube=null
    _orb=null
    layers=1<<15
    cast_shadow=SHADOW_CASTING_SETTING_OFF
