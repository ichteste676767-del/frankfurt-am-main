extends MultiMeshInstance3D

## A single short draw at the actual contact point. Paired fans throw the
## displaced water along the ship, then fall back onto the expanding wave.
const DROPS:=872
var _material:=ShaderMaterial.new()
var _water: ShaderMaterial
var _age:=3.
var _force:=.0

func setup(water: ShaderMaterial) -> void:
    _water=water
    _material.shader=preload("res://river/schifffahrt_gischt.gdshader")
    _material.set_shader_parameter("grain",water.get_shader_parameter("froth"))
    var quad:=QuadMesh.new()
    quad.material=_material
    multimesh=MultiMesh.new()
    multimesh.transform_format=MultiMesh.TRANSFORM_3D
    multimesh.use_custom_data=true
    multimesh.mesh=quad
    multimesh.instance_count=DROPS
    var random:=RandomNumberGenerator.new()
    random.seed=161249
    for i in DROPS:
        multimesh.set_instance_transform(i,Transform3D.IDENTITY)
        multimesh.set_instance_custom_data(i,Color(random.randf(),random.randf(),random.randf(),random.randf()))
    cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    gi_mode=GeometryInstance3D.GI_MODE_DISABLED
    layers=1<<17
    physics_interpolation_mode=Node.PHYSICS_INTERPOLATION_MODE_OFF
    extra_cull_margin=10.
    hide()

func burst(where: Vector3,n: Vector2,energy: float,slide: float) -> void:
    _age=.0
    _force=energy
    global_transform=Transform3D(Basis(Vector3(n.y,.0,-n.x),Vector3.UP,Vector3(n.x,.0,n.y)),where)
    _material.set_shader_parameter("drift",clampf(.23*slide,-3.6,3.6))
    multimesh.visible_instance_count=roundi(DROPS*(.32+.68*energy))
    show()

func tick(dt: float,day: float) -> void:
    if _force==.0:
        return
    _age+=dt
    if _age>1.82:
        hide()
    if _age>2.42:
        clear()
        return
    _material.set_shader_parameter("burst",Vector3(_age,_force,day))
    _water.set_shader_parameter("service_break",Vector4(position.x,position.z,_age,_force))

func clear() -> void:
    if _force>.0:
        _force=.0
        hide()
        _water.set_shader_parameter("service_break",Vector4.ZERO)
