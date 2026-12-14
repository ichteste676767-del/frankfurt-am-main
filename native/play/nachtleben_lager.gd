extends Node3D
## Flache Matratze, eingerollte Decke, Umzugskiste als Sitz, Pfand und Becher.
## Ein gemeinsames Mesh je Stand, die Münzen verschwinden beim Griff in den Becher.
var _mesh:=SurfaceTool.new()
var money: MeshInstance3D
var coffee: MeshInstance3D
const LAYER:=1<<15

func _quad(a: Vector3,b: Vector3,c: Vector3,d: Vector3,ink: Color) -> void:
    _mesh.set_normal((b-a).cross(c-a).normalized())
    _mesh.set_color(ink.srgb_to_linear())
    for point in [a,c,b,a,d,c]:
        _mesh.add_vertex(point)

func _box(p: Vector3,size: Vector3,ink: Color,angle:=.0) -> void:
    var basis:=Basis(Vector3.UP,angle)
    var axes:=[basis.x*size.x*.5,basis.y*size.y*.5,basis.z*size.z*.5]
    for j in 3:
        var u: Vector3=axes[(j+1)%3]
        var v: Vector3=axes[(j+2)%3]
        var a: Vector3=p+axes[j]
        var b: Vector3=p-axes[j]
        _quad(a-u-v,a+u-v,a+u+v,a-u+v,ink)
        _quad(b-u-v,b-u+v,b+u+v,b+u-v,ink.darkened(.09))

func _round(p: Vector3,low: float,high: float,height: float,ink: Color,cap:=true) -> void:
    var top:=p+Vector3.UP*height
    for j in 12:
        var a:=Vector3(cos(j*PI/6.),0.,sin(j*PI/6.))
        var b:=Vector3(cos((j+1)*PI/6.),0.,sin((j+1)*PI/6.))
        _quad(p+a*low,top+a*high,top+b*high,p+b*low,ink)
        if cap:
            _quad(top,top+b*high,top+(a+b)*high*.5,top+a*high,ink)

func _blanket(tint: Color) -> void:
    # Quilted fabric, narrowing and sagging where two straps squeeze it.
    var last:=PackedVector3Array()
    for j in 37:
        var ring:=PackedVector3Array()
        var x:=-1.52+j*.041
        var band:=j in [9,10,26,27]
        var rad:=.146+.012*sin(j*1.5)-(.026 if band else .0)
        if j==0 or j==36:
            rad=.017
        for k in 16:
            var t:=k*PI/8.
            ring.append(Vector3(x,.154+rad*.82*sin(t),-.4+rad*1.13*cos(t)+.024*sin(j*.46)))
        if j>0:
            for k in 16:
                _quad(last[k-1],ring[k-1],ring[k],last[k],Color("292625") if band else tint)
        last=ring

func _finish() -> MeshInstance3D:
    var mat:=StandardMaterial3D.new()
    mat.vertex_color_use_as_albedo=true
    mat.roughness=.84
    mat.cull_mode=BaseMaterial3D.CULL_DISABLED
    _mesh.set_material(mat)
    var item:=MeshInstance3D.new()
    item.mesh=_mesh.commit()
    item.layers=LAYER
    item.visibility_range_end=49.
    add_child(item)
    return item

func arrange(text: String,blue: bool) -> void:
    _mesh.begin(Mesh.PRIMITIVE_TRIANGLES)
    var tint:=Color("344964") if blue else Color("8b4436")
    var crate:=Color("766042")
    var trim:=Color("3c3e38")
    _box(Vector3(-.6,.009,-.15),Vector3(2.12,.012,.88),Color("97754d"),.032)
    _box(Vector3(-.91,.039,-.085),Vector3(1.25,.04,.68),Color("525b51"),.031)
    _blanket(tint)
    _box(Vector3(0.,.223,-.042),Vector3(.51,.443,.403),crate)
    for y in [.04,.399,.441]:
        _box(Vector3(0.,y,-.042),Vector3(.522,.023,.416),trim)
    for x in [-.212,.212]:
        _box(Vector3(x,.22,-.042),Vector3(.036,.44,.417),trim)
    _box(Vector3(0.,.32,.161),Vector3(.172,.033,.01),Color("28221d"))
    for j in 3:
        var base:=Vector3(-1.37+.094*j,.061,.071+.06*(j%2))
        _round(base,.032,.032,.165,Color("28432b"))
        _round(base+Vector3.UP*.163,.032,.013,.046,Color("294b32"))
        _round(base+Vector3.UP*.209,.013,.014,.056,Color("27402a"))
        _round(base+Vector3.UP*.054,.033,.033,.07,Color("d9c696"))
    var cup:=Vector3(.489,.01,.398)
    _round(cup,.052,.074,.132,Color("eddcc0"),false)
    _round(cup+Vector3.UP*.038,.06,.07,.061,Color("ad4130"),false)
    _round(cup+Vector3.UP*.106,.066,.066,.001,Color("483324"))
    _box(Vector3(-.76,.175,.252),Vector3(.754,.264,.021),Color("bd975f"))
    _finish()
    _mesh.begin(Mesh.PRIMITIVE_TRIANGLES)
    for j in 6:
        var at:=cup+Vector3(.035*cos(j*2.7),.109+j*.0025,.026*sin(j*2.7))
        _round(at,.018,.018,.003,Color("efc878") if j%2 else Color("b4aea0"))
    money=_finish()
    _mesh.begin(Mesh.PRIMITIVE_TRIANGLES)
    var base:=Vector3(-.368,.07,.07)
    _round(base,.037,.049,.142,Color("f1e7d8"))
    _round(base+Vector3.UP*.036,.042,.047,.067,Color("b26537"))
    _round(base+Vector3.UP*.14,.053,.05,.016,Color("292420"))
    coffee=_finish()
    coffee.hide()
    _mesh=null
    var sign:=Label3D.new()
    sign.text=text
    sign.font_size=38
    sign.pixel_size=.0024
    sign.outline_size=0
    sign.modulate=Color("2e231e")
    sign.no_depth_test=false
    sign.position=Vector3(-.76,.177,.265)
    sign.rotation.z=.021
    sign.visibility_range_end=15.
    sign.layers=LAYER
    add_child(sign)
