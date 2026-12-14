extends Node3D
## Street relief is visual only. The existing survey shells own collision.
const Pack = preload("res://packed.gd")
const FINE_DETAIL := preload("res://fx/mirror.gd").FINE_DETAIL
var _material: StandardMaterial3D

func setup() -> void:
    if _material:
        return
    var file := Pack.new("res://content/haus/suedfassaden.area")
    _material = StandardMaterial3D.new()
    _material.vertex_color_use_as_albedo = true
    _material.roughness = 0.84
    var box := BoxMesh.new()
    box.material = _material
    for i in int(file.header.cells):
        var values: PackedFloat32Array = file.next()
        assert(values.size() % 16 == 0)
        var batch := MultiMesh.new()
        batch.transform_format = MultiMesh.TRANSFORM_3D
        batch.use_colors = true
        batch.mesh = box
        batch.instance_count = values.size() >> 4
        batch.buffer = values
        var item := MultiMeshInstance3D.new()
        item.name = "Fassade_%d" % i
        item.multimesh = batch
        item.layers = FINE_DETAIL
        item.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
        item.visibility_range_end = 190.0
        item.visibility_range_end_margin = 8.0
        add_child(item)
    assert(file.done())

func tick(_dt: float, _cam: Vector3, _player: Vector3, rain: float, _daylight: float) -> void:
    var wet := clampf(rain,0.0,1.0)
    var roughness := lerpf(0.84,0.5,wet)
    if absf(_material.roughness - roughness) > 0.001:
        _material.roughness = roughness
        var value := 1.0 - 0.18 * wet
        _material.albedo_color = Color(value,value,value)
