extends Node3D
## Bembel. Put the root at pavement height, with +Z along the route.
## The host owns translation, interaction and time. No autonomous process.
const Packed = preload("res://packed.gd")
const Movement = preload("res://tier/bewegung.gd")
const COAT = preload("res://tier/fell.gdshader")
const EYE = preload("res://tier/auge.gdshader")
const TRIM = preload("res://tier/detail.gdshader")
const CONTACT = preload("res://tier/kontakt.gdshader")
const PRINT_COUNT := 18
const SHADOWS := 14
const ROOT := "res://content/bembel/"
const BOUNDS := AABB(Vector3(-.44,-.055,-.61),Vector3(.88,.77,1.08))

## Optional host-provided saturation for rain or the aftermath preset.
var wetness := .0
var motion := Movement.new()
var _rig: RID
var _items: Array[MeshInstance3D] = []
var _eyes: MeshInstance3D
var _contact: MultiMesh
var _coat: Array[MeshInstance3D] = []
var _wet := -1.
var _print_age := PackedFloat32Array()
var _print_at := PackedVector3Array()
var _print_yaw := PackedFloat32Array()
var _print_side := PackedFloat32Array()
var _was_down := [false,false,false,false]
var _last := Vector3.INF
var _next := 0

func _ready() -> void:
    if _items.is_empty():
        _load_model()
        _shadows()
    # MeshInstance3D resolves its default Skeleton path on entering the
    # tree. Attach the manual RID only once all children have done that.
    _bind()

func _bind() -> void:
    _rig = RenderingServer.skeleton_create()
    RenderingServer.skeleton_allocate_data(_rig,Movement.COUNT,false)
    for part in _items:
        RenderingServer.instance_attach_skeleton(part.get_instance(),_rig)
    _apply()

func _exit_tree() -> void:
    if _rig.is_valid():
        for part in _items:
            if is_instance_valid(part):
                RenderingServer.instance_attach_skeleton(part.get_instance(),RID())
        RenderingServer.free_rid(_rig)
        _rig = RID()
    request_ready()

func _load_model() -> void:
    var stream := Packed.new(ROOT+"kater.meshbin")
    assert(stream.header.bones==Movement.COUNT)
    var pixels := FileAccess.get_file_as_bytes(ROOT+"fell.bptc")
    var side := int(stream.header.get("size",2048))
    var image := Image.create_from_data(side,side,true,Image.FORMAT_BPTC_RGBA,pixels)
    if DisplayServer.get_name()!="headless" and not OS.has_feature("bptc"):
        image.decompress()
    var texture := ImageTexture.create_from_image(image)
    for section: String in stream.header.parts:
        var arrays := []
        arrays.resize(Mesh.ARRAY_MAX)
        for k in [Mesh.ARRAY_VERTEX,Mesh.ARRAY_NORMAL,Mesh.ARRAY_TEX_UV,Mesh.ARRAY_COLOR,
                Mesh.ARRAY_INDEX,Mesh.ARRAY_BONES,Mesh.ARRAY_WEIGHTS]:
            arrays[k] = stream.next()
        var body := ArrayMesh.new()
        var lods := {}
        for level in stream.header.get("levels",{}).get(section,[]):
            lods[float(level[0])] = stream.next()
        body.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays,[],lods)
        var material := ShaderMaterial.new()
        var item := MeshInstance3D.new()
        if section=="auge":
            material.shader = EYE
            _eyes = item
        elif section=="detail":
            material.shader = TRIM
        else:
            material.shader = COAT
            _coat.append(item)
            material.set_shader_parameter("coat",texture)
            material.set_shader_parameter("fibres",section=="flaum")
        body.surface_set_material(0,material)
        item.mesh = body
        item.skeleton = NodePath()
        item.layers = 1<<15
        item.custom_aabb = BOUNDS
        item.visibility_range_end = 42. if section=="fell" else (4.28 if section=="flaum" else 14.)
        if section!="fell":
            item.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
        item.name = section.capitalize()
        add_child(item)
        _items.append(item)
    assert(stream.done())

func _shadows() -> void:
    var shade := MultiMeshInstance3D.new()
    var plane := PlaneMesh.new()
    plane.size = Vector2.ONE
    var mat := ShaderMaterial.new()
    mat.shader = CONTACT
    mat.render_priority = -7
    plane.material = mat
    _contact = MultiMesh.new()
    _contact.mesh = plane
    _contact.transform_format = MultiMesh.TRANSFORM_3D
    _contact.use_custom_data = true
    _contact.instance_count = SHADOWS+PRINT_COUNT
    _contact.visible_instance_count = SHADOWS
    _print_age.resize(PRINT_COUNT)
    _print_age.fill(10.)
    _print_at.resize(PRINT_COUNT)
    _print_side.resize(PRINT_COUNT)
    _print_yaw.resize(PRINT_COUNT)
    shade.multimesh = _contact
    shade.name = "Kontakt"
    shade.layers = 1<<17
    shade.visibility_range_end = 18.
    shade.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    shade.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
    add_child(shade)

func _stamp(i: int, p: Vector3, width: float, length: float, alpha: float) -> void:
    # Kaiserstraße drains are at 6 mm, cross courses at 8 mm. Use
    # a narrow contact ellipse above the inlaid stone, like the shoes.
    p.y = .0087
    _contact.set_instance_transform(i,Transform3D(Basis.from_scale(Vector3(width,1.,length)),p))
    _contact.set_instance_custom_data(i,Color(alpha,1.,.0,1.))

func _prints(dt: float, world: Transform3D) -> void:
    var wet := clampf(wetness,.0,1.)
    if absf(_wet-wet)>.007:
        for coat in _coat:
            coat.set_instance_shader_parameter("wetness",wet)
        _wet = wet
    if wet<.04:
        if _contact.visible_instance_count>SHADOWS:
            _contact.visible_instance_count = SHADOWS
            _print_age.fill(10.)
        return
    if _last.distance_squared_to(world.origin)>1.:
        _print_age.fill(10.)
    _last = world.origin
    var local := world.affine_inverse()
    var yaw := atan2(world.basis.z.x,world.basis.z.z)
    for i in 4:
        # Keep each mark in world space, even around a corner.
        var down: bool = motion._planted[i]
        if down and not _was_down[i]:
            var j := _next
            _next = (_next+1)%PRINT_COUNT
            _print_age[j] = .0
            _print_at[j] = world*(motion.feet[i]+Vector3.BACK*.012)
            var axis: Vector3 = motion.pose[11+4*i].basis.z
            _print_yaw[j] = yaw+atan2(axis.x,axis.z)
            _print_side[j] = float(i%2)
        _was_down[i] = down
    var count := SHADOWS
    for j in PRINT_COUNT:
        var age := _print_age[j]+dt
        _print_age[j] = age
        if age>4.5:
            continue
        var here := local*_print_at[j]
        if absf(here.y-.016)>.031 or here.length_squared()>4.6:
            continue
        here.y = .0086
        var axes := Basis(Vector3.UP,_print_yaw[j]-yaw).scaled_local(Vector3(.066,1.,.075))
        var strength := wet*.63*(1.-smoothstep(.29,4.5,age))
        _contact.set_instance_transform(count,Transform3D(axes,here))
        _contact.set_instance_custom_data(count,Color(strength,.0,_print_side[j],1.))
        count += 1
    _contact.visible_instance_count = count

func _apply() -> void:
    for i in motion.pose.size():
        RenderingServer.skeleton_bone_set_transform(_rig,i,motion.pose[i])
    _eyes.set_instance_shader_parameter("expression",motion.expression)
    _eyes.set_instance_shader_parameter("up_axis",motion.pose[4].basis.y)
    _eyes.set_instance_shader_parameter("front_axis",motion.pose[4].basis.z)
    _stamp(0,motion.rump.lerp(motion.chest,.53),.565,.93,.51)
    _stamp(1,motion.rump,.43,.48,.15+.58*motion.sit)
    for i in 4:
        var point: Vector3 = motion.feet[i]+Vector3.BACK*.012
        var lift := maxf(.0,point.y-.016)
        _stamp(i+2,point,.188+lift,.244+lift,.63*(1.-smoothstep(.0,.048,lift)))
        _stamp(i+6,point,.093,.149,.71*(1.-smoothstep(.0,.013,lift)))
    for i in 4:
        var segment := 6+i*3
        var tip := motion.pose[24+segment]*(Movement.TAIL+Vector3.FORWARD*(.022*segment))
        _stamp(i+10,tip,.183,.193,.49*(1.-smoothstep(.023,.098,tip.y)))

func step(dt: float, speed: float = .0, mood: String = "idle", focus: Vector3 = Vector3.INF) -> void:
    motion.advance(dt,speed,mood,focus,global_transform if is_inside_tree() else transform)
    if _contact:
        _prints(clampf(dt,.0,.12),global_transform if is_inside_tree() else transform)
    if _rig.is_valid():
        _apply()

func head_position() -> Vector3:
    return (global_transform if is_inside_tree() else transform)*motion.head

