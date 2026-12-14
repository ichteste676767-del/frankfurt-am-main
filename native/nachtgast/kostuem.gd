extends Node3D
## A warm metal tuning fork on the lobe, a fine acetate frame at the eye.
## Geometry is attached in the live head's own space, never to the camera.
const Wardrobe=preload("res://humans/vielfalt.gd")
const Human=preload("res://humans/human.gd")
var guest:Human
var _items:Array[MeshInstance3D]=[]
var _angle:=Vector2.ZERO
var _spin:=Vector2.ZERO
var _drift:=Vector3.ZERO
var _last:=Vector3.INF
var _tool:SurfaceTool

func _begin() -> void:
    _tool=SurfaceTool.new()
    _tool.begin(Mesh.PRIMITIVE_TRIANGLES)

func _piece(mesh:PrimitiveMesh,basis:Basis,center:Vector3,ink:Color) -> void:
    var a:=mesh.get_mesh_arrays()
    var normals:PackedVector3Array=a[Mesh.ARRAY_NORMAL]
    var verts:PackedVector3Array=a[Mesh.ARRAY_VERTEX]
    var m:=basis.inverse().transposed()
    for i in a[Mesh.ARRAY_INDEX]:
        _tool.set_color(ink.srgb_to_linear())
        _tool.set_normal((m*normals[i]).normalized())
        _tool.add_vertex(center+basis*verts[i])

func _finish(metal:float,rough:float,count:=1) -> void:
    var mat:=StandardMaterial3D.new()
    mat.vertex_color_use_as_albedo=true
    mat.metallic=metal
    mat.roughness=rough
    _tool.set_material(mat)
    _tool.index()
    var mesh:=_tool.commit()
    for i in count:
        var item:=MeshInstance3D.new()
        item.layers=1<<15
        item.mesh=mesh
        item.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
        add_child(item)
        _items.append(item)
    _tool=null

func _bar(a:Vector3,b:Vector3,radius:float,color:Color) -> void:
    var beam:=CylinderMesh.new()
    beam.top_radius=radius
    beam.bottom_radius=radius
    beam.radial_segments=8
    beam.height=a.distance_to(b)
    _piece(beam,Basis(Quaternion(Vector3.UP,a.direction_to(b))),a.lerp(b,.5),color)

func _stud(at:Vector3,size:Vector3,ink:Color) -> void:
    var stone:=SphereMesh.new()
    stone.radial_segments=10
    stone.rings=5
    _piece(stone,Basis.from_scale(size*2.),at,ink)

func _fork() -> void:
    var gold:=Color("f7c874")
    var loop:=TorusMesh.new()
    loop.outer_radius=.00545
    loop.inner_radius=.00418
    loop.rings=20
    loop.ring_segments=6
    _begin()
    _stud(Vector3.ZERO,Vector3(.0036,.0036,.0034),gold)
    _piece(loop,Basis(Vector3.RIGHT,PI*.5),Vector3(0,-.006,0),gold)
    _bar(Vector3(0,-.010,0),Vector3(0,-.019,0),.0014,gold)
    _bar(Vector3(-.004,-.019,0),Vector3(.004,-.019,0),.00117,gold)
    for side in [-1.,1.]:
        var tip:=Vector3(.004*side,-.036,0)
        _bar(Vector3(.004*side,-.019,0),tip,.00117,gold)
        _stud(tip,Vector3(.00146,.00146,.00146),gold)
    _stud(Vector3(0,-.025,0),Vector3(.00266,.0048,.00266),Color("54dcc2"))
    _finish(.66,.22,2)

func _glasses() -> void:
    var bridge:=Color("bd9752")
    var brown:=Color("45261d")
    var radius:=.025
    var half:=guest.model.eye_span*.5
    var rim:=TorusMesh.new()
    rim.outer_radius=radius+.00126
    rim.inner_radius=radius-.00126
    rim.rings=42
    rim.ring_segments=8
    _begin()
    var middle:=Vector3(0,.006,.029)
    for side in [-1.,1.]:
        var center:=Vector3(half*side,-.002,.027)
        var axis:=Basis(Vector3.UP,.099*side)*Basis(Vector3.RIGHT,PI*.5)
        _piece(rim,axis*Basis.from_scale(Vector3(1.,1.,.876)),center,brown)
        var nose:=center+axis*Vector3(-side*radius,.0,-.004)
        _bar(middle,nose,.00143,bridge)
        var hinge:=center+axis*Vector3(side*radius,0,-.005)
        var front:=Vector3(side*.072,.003,.021)
        var back:=Vector3(side*.081,-.001,-.078)
        _bar(hinge,front,.00232,brown)
        _bar(front,back,.00189,brown)
        _bar(back,back+Vector3(0,-.022,-.021),.00211,brown)
        _stud(front,Vector3.ONE*.00242,bridge)
    _finish(.29,.28)

func setup(h:Human,chapter:int) -> void:
    guest=h
    # Keep both the shared base mesh and all other actors' dyes untouched.
    var cloth:={"fabric":str([0,2,1,0][chapter])}
    Wardrobe._fabric({"avatar":h,"person_id":h.person_id},cloth,false)
    # The scarf from row seven, and the headphones for the studio call,
    # have weights on these exact scans. They travel with the shoulders.
    var slot:=5 if h.person_id=="leder" and chapter==0 else 1 if h.person_id=="gruen" and chapter==1 else -1
    if slot>=0 and Wardrobe.catalog().has(h.person_id):
        var shape:Array=Wardrobe.catalog()[h.person_id][slot]
        var dress:={"look":shape,"slot":slot,"tint":Vector3(1.,.899,.763)}
        Wardrobe._layer({"avatar":h,"person_id":h.person_id},dress,false)
    if guest.person_id=="gruen":
        _fork()
        h.variation(Vector3(.88,.85,.82),Vector3(.78,.76,.87))
    else:
        _glasses()
        h.variation(Vector3(.74,.82,.86),Vector3(.78,.81,.94))
    fit(.0)

func fit(dt:float) -> void:
    var joint:=guest.joint_local("Head")
    var orient:Basis=(joint.basis*guest.model.inverse[5].basis).orthonormalized()
    if _items.size()==1:
        _items[0].transform=Transform3D(orient,joint*guest.model.eye_center)
        return
    var head:=guest.to_global(joint.origin)
    var diff:=head-_last
    if dt>.1 or dt<.0001 or not diff.is_finite() or diff.length_squared()>.045:
        _angle=Vector2.ZERO
        _spin=Vector2.ZERO
        _drift=Vector3.ZERO
    else:
        var velocity:=_drift.lerp(diff/dt,1.-exp(-dt*17.))
        var local:=guest.global_basis.inverse()*((velocity-_drift)/dt)
        var demand:=Vector2(local.z,-local.x).limit_length(7.)*.067
        var n:=ceili(dt*120.)
        var step:=dt/float(n)
        for i in n:
            _spin+=((demand-_angle)*292.-_spin*9.)*step
            _angle=(_angle+_spin*step).limit_length(.56)
        _drift=velocity
    _last=head
    for i in 2:
        var anchor:=Vector3(-.074,.025,.016) if i==0 else Vector3(.075,.026,.013)
        var heading:=orient.get_euler().y+(-.61 if i==0 else .61)
        _items[i].transform=Transform3D(Basis.from_euler(Vector3(_angle.x,heading,_angle.y)),joint.origin+orient*anchor)
