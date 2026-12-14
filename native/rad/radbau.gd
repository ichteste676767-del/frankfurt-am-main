extends Node3D
## Mainwerk 069. The host supplies the complete local pose and owns the root
## transform. One shared opaque surface carries all the moving components.
const M = preload("res://rad/masse.gd")
const Packed = preload("res://packed.gd")
const ROOT := "res://content/radbau/"
const PAINT := preload("res://rad/werk/radbau.gdshader")
const CONTACT := preload("res://rad/werk/aufstand.gdshader")
const HEADLIGHT := Vector3(.0,.862,.491)
const TAILLIGHT := Vector3(.0,.731,-.868)
# Enamel, contrasting ink, leather, wall of the tyre.
const COLOURS := [
    ["ff481b","172435","9a4826","ce9560"],
    ["008b84","fff0d6","994824","ce925d"],
    ["122f59","ffbe44","b77242","dbad77"],
    ["e9dbb9","123a38","693422","76624f"],
    ["88235a","ffce99","492a25","c88f5c"],
    ["bedb3f","182326","202529","413e3a"],
]
static var _model: WeakRef
static var _contact: PlaneMesh
static var _water := .0
var _bike: MeshInstance3D
var _shadow: MeshInstance3D
var _motion := Vector4.INF
var _action := Vector4.INF
var _height := .0

static func _geometry() -> ArrayMesh:
    if _model:
        var existing: ArrayMesh = _model.get_ref()
        if existing:
            return existing
    var file := Packed.new(ROOT+"mainwerk.rad")
    var arrays := []
    arrays.resize(Mesh.ARRAY_MAX)
    for k in [Mesh.ARRAY_VERTEX,Mesh.ARRAY_NORMAL,Mesh.ARRAY_TEX_UV,
            Mesh.ARRAY_TEX_UV2,Mesh.ARRAY_COLOR,Mesh.ARRAY_INDEX]:
        arrays[k] = file.next()
    var lods := {}
    for error in [.0026,.0074,.018]:
        lods[error] = file.next()
    assert(file.done())
    var mesh := ArrayMesh.new()
    mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays,[],lods)
    var paint := ShaderMaterial.new()
    paint.shader = PAINT
    paint.set_shader_parameter("markings",Packed.texture(ROOT+"schrift.png"))
    paint.set_shader_parameter("water",_water)
    paint.set_shader_parameter("bb",M.HUB)
    paint.set_shader_parameter("left_grip",M.GRIP)
    paint.set_shader_parameter("pedal",Vector3(M.PEDAL_WIDTH,M.CRANK,.0))
    paint.set_shader_parameter("hinge",_point(file.header.stand))
    paint.set_shader_parameter("lever",_point(file.header.lever))
    var cogs: Array = file.header.cogs
    paint.set_shader_parameter("cogs",Vector4(cogs[0]*.001,cogs[1]*.001,cogs[2],cogs[3]*.001))
    paint.set_shader_parameter("run_ends",_point(file.header.run_ends))
    assert(_point(file.header.head).is_equal_approx(HEADLIGHT))
    assert(_point(file.header.tail).is_equal_approx(TAILLIGHT))
    mesh.surface_set_material(0,paint)
    var shadow := ShaderMaterial.new()
    shadow.shader = CONTACT
    shadow.render_priority = -3
    for surface in [paint,shadow]:
        surface.set_shader_parameter("bike_front",M.FRONT)
        surface.set_shader_parameter("bike_rear",M.REAR)
        surface.set_shader_parameter("bike_stem",M.STEM)
        surface.set_shader_parameter("bike_fork",M.FORK.normalized())
    _contact = PlaneMesh.new()
    _contact.material = shadow
    _contact.size = Vector2(1.02,2.14)
    _model = weakref(mesh)
    return mesh

static func _point(mm: Array) -> Vector3:
    return Vector3(mm[0],mm[1],mm[2])*.001

## Optional. The same building field and light cycle supply all six finishes.
static func bind_city(city) -> void:
    if not city or not city.street_glass:
        return
    var material := _geometry().surface_get_material(0) as ShaderMaterial
    if not city.street_glass.receivers.has(material):
        city.street_glass.bind_surface(material)

static func wet(amount: float) -> void:
    var film := clampf(amount,.0,1.)
    if absf(film-_water)<.005:
        return
    _water = film
    if _model:
        var mesh: ArrayMesh = _model.get_ref()
        if mesh:
            var mat := mesh.surface_get_material(0) as ShaderMaterial
            mat.set_shader_parameter("water",_water)

func setup(variant: int = 0) -> void:
    if not _bike:
        _bike = MeshInstance3D.new()
        _bike.name = "Mainwerk069"
        _bike.mesh = _geometry()
        _bike.skeleton = NodePath()
        # Steering and the deployed stand displace vertices outside bind space.
        _bike.custom_aabb = AABB(Vector3(-.49,-.05,-.97),Vector3(.98,1.3,1.95))
        add_child(_bike)
        _shadow = MeshInstance3D.new()
        _shadow.name = "Reifenaufstand"
        _shadow.mesh = _contact
        _shadow.skeleton = NodePath()
        _shadow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
        _shadow.visibility_range_end = 24.
        _shadow.extra_cull_margin = 1.
        add_child(_shadow)
    var colors: Array = COLOURS[posmod(variant,COLOURS.size())]
    var names := [&"paint",&"ink",&"hide_tint",&"gum"]
    for i in names.size():
        var rgb := Color(colors[i]).srgb_to_linear()
        _bike.set_instance_shader_parameter(names[i],Vector3(rgb.r,rgb.g,rgb.b))
    pose(.0,.0,.0,Vector2.ZERO,.0,.0,1.)
    ground(.0)

func pose(wheel: float, phase: float, steer: float, pedal_pitch: Vector2,
        brake: float, lamp: float, stand: float) -> void:
    var motion := Vector4(wheel,phase,steer,clampf(stand,.0,1.))
    var action := Vector4(pedal_pitch.x,pedal_pitch.y,clampf(brake,.0,1.),clampf(lamp,.0,1.))
    if motion.z!=_motion.z or motion.w!=_motion.w:
        _shadow.set_instance_shader_parameter(&"steer_stand",Vector2(motion.z,motion.w))
    if motion!=_motion:
        _bike.set_instance_shader_parameter(&"motion",motion)
        _motion = motion
    if action!=_action:
        _bike.set_instance_shader_parameter(&"action",action)
        _action = action

## Vertical clearance above the pavement for the optional jumping state.
func ground(height: float) -> void:
    var h := maxf(.0,height)
    if h!=_height:
        _height = h
        _shadow.set_instance_shader_parameter(&"lift",h)

