extends MeshInstance3D
## Cast brass and enamel, echoing the red 13 on the sign behind Armin.
## One indexed surface with raised lettering. The attachment is expressed
## in unrotated spine space, so lifting an arm won't turn it upside down.
const Human=preload("res://humans/human.gd")
const OFFSET:=Vector3(.126,.031,.189)
var _mesh: SurfaceTool

func _shape(form: PrimitiveMesh,rgb: String,b: Basis,p: Vector3) -> void:
    var arrays:=form.get_mesh_arrays()
    _mesh.set_color(Color(rgb).srgb_to_linear())
    for i in arrays[Mesh.ARRAY_INDEX]:
        _mesh.set_normal(b*arrays[Mesh.ARRAY_NORMAL][i])
        _mesh.add_vertex(p+b*arrays[Mesh.ARRAY_VERTEX][i])

func _enamel(front: float,radius: float,height: float,colour: String) -> void:
    var disc:=CylinderMesh.new()
    disc.radial_segments=32
    disc.top_radius=radius
    disc.bottom_radius=radius+.00045
    disc.height=height
    _shape(disc,colour,Basis(Vector3.RIGHT,PI*.5),Vector3.BACK*(front-height*.5))

func _letter(x: float,y: float,w: float,h: float,tilt:=.0) -> void:
    var block:=BoxMesh.new()
    block.size=Vector3(w,h,1.35)*.001
    _shape(block,"fff1cc",Basis(Vector3.BACK,tilt),Vector3(x,y,5.6)*.001)

func _ready() -> void:
    _mesh=SurfaceTool.new()
    _mesh.begin(Mesh.PRIMITIVE_TRIANGLES)
    _enamel(.004,.028,.012,"eeb661")
    _enamel(.005,.025,.002,"cb301b")
    _letter(-8.,.0,4.7,25.)
    _letter(-11.6,8.35,9.,4.7,.58)
    _letter(12.7,.0,4.7,24.5)
    for i in 3:
        _letter(6.6,(i-1)*10.,14.,4.5)
    var varnish:=StandardMaterial3D.new()
    varnish.vertex_color_use_as_albedo=true
    varnish.metallic=.29
    varnish.roughness=.28
    _mesh.set_material(varnish)
    _mesh.index()
    mesh=_mesh.commit()
    _mesh=null
    layers=1<<15
    cast_shadow=SHADOW_CASTING_SETTING_OFF
    visibility_range_end=9.
    hide()

func fit(h: Human) -> void:
    visible=h._quality<2
    if not visible: return
    var joint:=h.joint_local("Spine")
    var tilt: Basis=(joint.basis*h.model.inverse[h.slots.Spine].basis).orthonormalized()
    var plane:=tilt*Basis(Vector3.UP,.23)*Basis(Vector3.RIGHT,-.31)
    transform=Transform3D(plane,joint.origin+tilt*OFFSET)
