extends Node3D
const Props=preload("res://world/props.gd")
const Packed=preload("res://packed.gd")
var surfaces: Array[ShaderMaterial]
var _key:=Vector2(-1,-1)
var model: Node3D

func setup() -> void:
    if model:
        return
    var shell:=ShaderMaterial.new()
    var pane:=ShaderMaterial.new()
    shell.shader=preload("res://world/kaufhaus.gdshader")
    pane.shader=preload("res://world/kaufhaus_glas.gdshader")
    var world=get_parent()
    if "sectors" in world and world.sectors.has("landmarks") and world.sectors.landmarks.materials.has("stone"):
        var stone: ShaderMaterial=world.sectors.landmarks.materials.stone
        shell.set_shader_parameter("scan",stone.get_shader_parameter("diffuse_map"))
        shell.set_shader_parameter("relief",stone.get_shader_parameter("normal_map"))
    else:
        shell.set_shader_parameter("scan",Packed.texture("res://content/landmarks/stone.jpg"))
        shell.set_shader_parameter("relief",Packed.texture("res://content/landmarks/stone_n.jpg"))
    surfaces.assign([shell,pane])
    model=Props.build(self,"res://content/haus/zeilhaus.area",func(s: Dictionary):return pane if s.key=="glass" else shell,false)

func tick(_dt: float,_cam: Vector3,_player: Vector3,rain: float,daylight: float) -> void:
    var key:=Vector2(rain,daylight)
    if _key.distance_squared_to(key)<.000001:
        return
    _key=key
    for mat in surfaces:
        mat.set_shader_parameter("daylight",daylight)
        mat.set_shader_parameter("wet",rain)
