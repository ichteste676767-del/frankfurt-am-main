extends Node3D
## MONA, runabout. Local +Z points forward. The origin tracks the waterline.
const SITZ:=Vector3(-.442,.535,.05)
const RAD:=Vector3(-.442,.935,.487)
const Props=preload("res://world/props.gd")
const Pack=preload("res://packed.gd")
const ROOT="res://content/boot/"
const PAINT=preload("res://river/boot_modell.gdshader")
const GLASS="""
shader_type spatial;
render_mode cull_disabled,depth_draw_never;
void fragment() {
    vec3 n=FRONT_FACING?NORMAL:-NORMAL;
    float rim=pow(1.-clamp(dot(n,VIEW),0.,1.),3.);
    ALBEDO=vec3(.043,.124,.144);
    NORMAL=n;
    ROUGHNESS=.10;
    SPECULAR=.74;
    METALLIC=.19;
    ALPHA=.143+.49*rim;
}
"""
var _finish:=ShaderMaterial.new()
var _glass:=ShaderMaterial.new()
var _wheel: MeshInstance3D
var _last:=Vector3.INF

func _material(row: Dictionary) -> ShaderMaterial:
    return _glass if row.key=="Scheibe" else _finish

func setup() -> void:
    if _wheel:
        return
    _finish.shader=PAINT
    _finish.set_shader_parameter("markings",Pack.texture(ROOT+"mona.png"))
    var glass:=Shader.new()
    glass.code=GLASS
    _glass.shader=glass
    var shell:=Props.build(self,ROOT+"mona.area",_material,false)
    _wheel=shell.get_node("Steuer")
    _wheel.transform=Transform3D(Basis(Vector3.RIGHT,.41888),RAD)
    tick(0.,0.,0.,0.,1.)

func tick(_dt: float,speed: float,steer: float,rain: float,daylight: float) -> void:
    # The controller already damps the helm. Match the grip angle in fahren_sitz.
    var turn:=-clampf(steer,-1.,1.)*.79
    _wheel.basis=Basis(Vector3.RIGHT,.41888)*Basis(Vector3.BACK,turn)
    var state:=Vector3(rain,daylight,roundf(absf(speed)*8.)*.125)
    if state.distance_squared_to(_last)>.000001:
        _finish.set_shader_parameter("conditions",state)
        _last=state
