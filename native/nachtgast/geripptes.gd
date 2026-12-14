extends Node3D
## Diamond relief, heavy base, two distinct rims. Only two of these exist,
## and only while a guest is inside. Origin at the middle of the tumbler.
const INK:={"tonic":"b2dd9d","sauer":"ef9b27","apfel":"d98316"}
const EDGE:=Vector3(.0,.062,-.037)
var fluid:ShaderMaterial
var _lemon:Node3D
var _clear:StandardMaterial3D

func _part(mesh:Mesh,mat:Material,at:Vector3=Vector3.ZERO) -> MeshInstance3D:
    var piece:=MeshInstance3D.new()
    piece.layers=1<<15
    piece.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    piece.mesh=mesh
    piece.material_override=mat
    piece.position=at
    add_child(piece)
    return piece

func _surface(ink:Color,rough:float,metal:=.0) -> StandardMaterial3D:
    var mat:=StandardMaterial3D.new()
    mat.albedo_color=ink
    mat.roughness=rough
    mat.metallic=metal
    if ink.a<.99:
        mat.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
        mat.cull_mode=BaseMaterial3D.CULL_DISABLED
    return mat

static func _tile(x:float,row:float,raised:float) -> Vector3:
    var y:=clampf(row,.0,7.)/7.
    var radius:=lerpf(.032,.038,y)+raised
    var a:=TAU*x/14.
    return Vector3(sin(a)*radius,lerpf(-.062,.062,y),cos(a)*radius)

func _glass() -> ArrayMesh:
    var st:=SurfaceTool.new()
    st.begin(Mesh.PRIMITIVE_TRIANGLES)
    for k in 14:
        for i in range(-1,15):
            var middle:=float(k)+.5*posmod(i,2)
            var half:=i*.5
            var centre:=_tile(middle,half,.00148 if i>0 and i<13 else .0)
            var points:=[_tile(middle-.5,half,.0),_tile(middle,half+.5,.0),
                        _tile(middle+.5,half,.0),_tile(middle,half-.5,.0)]
            for j in 4:
                var a:Vector3=points[j]
                var b:Vector3=points[(j+1)%4]
                var n:Vector3=(b-centre).cross(a-centre).normalized()
                if n.length_squared()<.2: continue
                var normal:=(Vector3(centre.x,0,centre.z).normalized()*.32+n).normalized()
                st.set_normal(normal)
                st.add_vertex(centre)
                st.add_vertex(a)
                st.add_vertex(b)
    st.index()
    return st.commit()

func _ring(y:float,radius:float,mat:Material) -> void:
    var shape:=TorusMesh.new()
    shape.inner_radius=radius-.0013
    shape.outer_radius=radius+.0013
    shape.rings=36
    shape.ring_segments=6
    _part(shape,mat,Vector3(.0,y,.0))

func _ready() -> void:
    _clear=_surface(Color(.84,.94,1.,.134),.061,.12)
    _part(_glass(),_clear)
    var rim:=_surface(Color(.96,.986,1.,.71),.127,.62)
    _ring(.062,.03765,rim)
    _ring(-.057,.032,rim)
    _ring(-.061,.031,rim)
    var base:=CylinderMesh.new()
    base.radial_segments=32
    base.height=.009
    base.bottom_radius=.031
    base.top_radius=.032
    _part(base,_surface(Color(.8,.88,.92,.35),.114,.43),Vector3(.0,-.056,.0))
    fluid=ShaderMaterial.new()
    fluid.shader=preload("res://nachtgast/geripptes.gdshader")
    var drink:=CylinderMesh.new()
    drink.top_radius=.0341
    drink.bottom_radius=.0301
    drink.height=.084
    drink.radial_segments=36
    # Express both top and bottom in glass coordinates for the liquid shader.
    var a:=drink.get_mesh_arrays()
    var v:PackedVector3Array=a[Mesh.ARRAY_VERTEX]
    for i in v.size(): v[i].y-=.006
    a[Mesh.ARRAY_VERTEX]=v
    var juice:=ArrayMesh.new()
    juice.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,a)
    _part(juice,fluid)
    _lemon=Node3D.new()
    add_child(_lemon)
    var rind:=CylinderMesh.new()
    rind.height=.006
    rind.top_radius=.019
    rind.bottom_radius=.019
    rind.radial_segments=22
    var outer:=_part(rind,_surface(Color("88bf34"),.26))
    outer.reparent(_lemon,false)
    var fruit:=CylinderMesh.new()
    fruit.height=.0068
    fruit.top_radius=.0164
    fruit.bottom_radius=.0164
    fruit.radial_segments=22
    var inner:=_part(fruit,_surface(Color("edf0a1"),.32))
    inner.reparent(_lemon,false)
    _lemon.position=Vector3(.031,.055,.021)
    _lemon.rotation=Vector3(1.48,-.58,.08)
    hide()

func fill(key:String) -> void:
    fluid.set_shader_parameter("tint",Color(INK[key]))
    _lemon.visible=key=="tonic"

func tilt(angle:float,level:float,ripple:float) -> void:
    fluid.set_shader_parameter("angle",angle)
    fluid.set_shader_parameter("level",level)
    fluid.set_shader_parameter("ripple",ripple)
