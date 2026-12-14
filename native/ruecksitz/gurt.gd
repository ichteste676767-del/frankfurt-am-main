extends MeshInstance3D
## Anchor, shoulder, sternum and latch. All three profiles were fitted
## against the dressed sit poses. The upper web moves with the clavicle.
var _shoulder:=Vector3.ZERO
var _side:=1.
var _mount:=Vector3.ZERO
var _bone:=0
var _id:=""

func fit(h,hip: Vector3,pilot: bool) -> void:
    if _id==h.person_id: return
    _id=h.person_id
    name="Fahrergurt" if pilot else "Fondgurt"
    _side=1. if pilot else -1.
    _bone=h.slots.LeftShoulder if pilot else h.slots.RightShoulder
    _mount=hip
    var slim: bool=_id=="jessi"
    var points:=PackedVector3Array()
    var profile: Array
    if pilot:
        _shoulder=Vector3(.066,.493,-.025)
        profile=[Vector2(.510,.004),Vector2(.464,.035),
            Vector2(.411,.064),Vector2(.34,.078),Vector2(.26,.08),Vector2(.149,.09)]
    elif slim:
        _shoulder=Vector3(.051,.443,.035)
        profile=[Vector2(.504,-.016),Vector2(.478,.051),Vector2(.42,.091),
            Vector2(.33,.125),Vector2(.27,.123),Vector2(.207,.109),Vector2(.142,.088)]
    else:
        _shoulder=Vector3(.067,.522,-.007)
        profile=[Vector2(.56,-.058),Vector2(.536,.019),Vector2(.48,.068),
            Vector2(.417,.093),Vector2(.339,.103),Vector2(.226,.101),Vector2(.142,.103)]
    if pilot:
        # Inside face of the B post at shoulder height, just behind
        # the driver's door. The free span is taut up to the shoulder.
        # Across the 46 mm strap the inclined trim spans x=.692–.712.
        var anchor:=Vector3(.717,1.19,-.103)
        var crest:=hip+Vector3(.201,.528,-.058)
        points.append(anchor)
        points.append(anchor.lerp(crest,.68))
        points.append(crest)
    else:
        points.append(Vector3(.694*_side,1.184,hip.z-.307))
        points.append(hip+Vector3(.191*_side,.564,-.129))
    for point: Vector2 in profile:
        points.append(hip+Vector3(_side*(.669*point.x-.19),point.x,point.y))
    points.append(hip+Vector3(-.187*_side,.069,.101))
    points.append(hip+Vector3(-.228*_side,-.036,.052))
    var curve:=Curve3D.new()
    curve.bake_interval=.014
    for i in points.size():
        var tangent:=(points[mini(i+1,points.size()-1)]-points[maxi(i-1,0)])*.154
        curve.add_point(points[i],-tangent,tangent)
    points=curve.get_baked_points()
    var strap:=SurfaceTool.new()
    strap.begin(Mesh.PRIMITIVE_TRIANGLES)
    var distance:=.0
    var across:=Vector3.ZERO
    for i in points.size():
        var p:=points[i]
        var dir:=points[maxi(i-1,0)].direction_to(points[mini(i+1,points.size()-1)])
        var width_axis:=Vector3(1.,-.669*_side,.0).slide(dir).normalized()
        if i>0: distance+=points[i-1].distance_to(p)
        across=Vector3.DOWN.lerp(width_axis*_side,smoothstep(.04,.31,distance)).normalized()*_side
        for s in 2:
            var delta:=float(s)-.5
            strap.set_uv(Vector2(float(s),distance))
            strap.set_normal(dir.cross(across).normalized())
            strap.add_vertex(p+across*delta*.046)
        if i>0:
            var k:=i*2
            for index: int in [k-2,k,k-1,k-1,k,k+1]: strap.add_index(index)
    var fabric:=ShaderMaterial.new()
    fabric.shader=preload("res://ruecksitz/gurt.gdshader")
    strap.set_material(fabric)
    mesh=strap.commit()
    cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    extra_cull_margin=.055

func follow(h,relative: Transform3D) -> void:
    var p: Vector3=relative*h.matrices[_bone].origin
    var shift:=(p-_mount-_shoulder).limit_length(.05)
    set_instance_shader_parameter("shoulder",shift)
