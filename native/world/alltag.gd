extends Node3D
## Kleine Einbauten auf vorhandenen Hausprofilen. Eine Oberfläche pro 36-m-Feld.
const Packed = preload("res://packed.gd")
const Props = preload("res://world/props.gd")
const DIR := "res://content/alltag/"
const FINISH = preload("res://world/alltag.gdshader")
const LAYOUT := {"uv":true, "rgba":true}
var statistics: Dictionary
var _material: ShaderMaterial
var _weather := Vector2(-1.,-1.)

func setup() -> void:
    if _material:
        return
    var data := Packed.new(DIR+"alltag.pack")
    statistics = data.header
    _material = ShaderMaterial.new()
    _material.shader = FINISH
    _material.set_shader_parameter("atlas", Packed.texture(DIR+"druck.png"))
    for row in statistics.rows:
        var cell := MeshInstance3D.new()
        cell.name = "Haus_" + str(row[0])
        cell.mesh = Props.mesh(data, LAYOUT)
        cell.material_override = _material
        cell.visibility_range_end = 48.
        cell.visibility_range_end_margin = 4.
        cell.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
        add_child(cell)
    assert(data.done())

func tick(_dt: float, _cam: Vector3, _player: Vector3, rain: float, daylight: float) -> void:
    var weather := Vector2(rain, daylight)
    if _weather.distance_squared_to(weather) > .000001:
        _weather = weather
        _material.set_shader_parameter("wet", clampf(rain, 0., 1.))
        _material.set_shader_parameter("night", 1.-smoothstep(.07, .88, daylight))
