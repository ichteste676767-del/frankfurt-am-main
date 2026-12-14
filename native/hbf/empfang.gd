extends Node3D
## Frankfurt (Main) Hbf • Empfang. All mesh coordinates are in the common
## station frame, including the continuous 92 cm rise to the platforms.
const Pack = preload("res://packed.gd")
const Props = preload("res://world/props.gd")
const ROOT := "res://content/hbf/empfang/"
const LAYOUT := {"uv":true, "rgba":true, "custom":["finish"]}
const DETAIL := preload("res://fx/mirror.gd").FINE_DETAIL

var statistics: Dictionary
var forecourt
var _weather: Node
var _stone := ShaderMaterial.new()
var _glass := ShaderMaterial.new()
var _floor := ShaderMaterial.new()
var _minute := -1
var _last := Vector2.INF
var _sun := Vector4.INF
var _lamps: Array[OmniLight3D] = []
var _powers := PackedFloat32Array()

func setup(game) -> void:
    if not statistics.is_empty():
        return
    if game and "city" in game and game.city:
        _weather = game.city.weather
    var data := Pack.new(ROOT+"empfang.pack")
    statistics = data.header
    _stone.shader = preload("res://hbf/empfang.gdshader")
    _floor.shader = preload("res://hbf/empfang_boden.gdshader")
    _glass.shader = preload("res://hbf/empfang_glas.gdshader")
    var relief := Pack.texture("res://content/vorplatz/patina.png")
    for mat in [_stone,_floor,_glass]:
        mat.set_shader_parameter("patina",relief)
    _floor.set_shader_parameter("ground",Pack.texture(ROOT+"boden.png"))
    var artwork := Pack.texture(ROOT+"druck.png")
    _stone.set_shader_parameter("print_atlas",artwork)
    _floor.set_shader_parameter("print_atlas",artwork)
    var inlay: Array = statistics.inlay
    _floor.set_shader_parameter("inlay",Vector4(inlay[0],inlay[1],inlay[2],inlay[3]))
    var dial: Array = statistics.dial
    _stone.set_shader_parameter("dial",Vector4(dial[0],dial[1],dial[2],dial[3]))
    for row in statistics.surfaces:
        var mesh: ArrayMesh = forecourt.mesh(data,row) if forecourt else Props.mesh(data,LAYOUT)
        var item := MeshInstance3D.new()
        item.name = row.name
        item.mesh = mesh
        var glass: bool = row.name == "Glas"
        var granite: bool = row.name == "Granit"
        item.material_override = _glass if glass else (_floor if granite else _stone)
        if row.distance > 0.:
            item.visibility_range_end = row.distance
            item.visibility_range_end_margin = 3.
            item.layers = DETAIL
        if glass or granite or row.distance > 0.:
            item.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
        else:
            item.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_DOUBLE_SIDED
        add_child(item)
    assert(data.done())
    if forecourt:
        forecourt.seal(self,_stone,true)
    var body := Props.wall(self)
    body.name = "Empfang_Kollision"
    for row in statistics.bodies:
        Props.box(body,Vector3(row[0],row[1],row[2]),Vector3(row[3],row[4],row[5]))
    var slope := -atan(.92/8.)
    var top := Vector3(-52.,.46,.0)
    var normal := Vector3.UP.rotated(Vector3.BACK,slope)
    var ramp := Props.box(body,top-.16*normal,Vector3(8./cos(slope),.32,34.))
    ramp.name = "Rampenboden"
    ramp.rotation.z = slope
    for v in statistics.lights:
        var lamp := OmniLight3D.new()
        lamp.position = Vector3(v[0],v[1],v[2])
        lamp.omni_range = v[3]
        # The paired pendants light both shoulders in the middle aisle.
        # Shorter-range lamps stay local to the counter and door leaves.
        lamp.omni_attenuation = 1.16 if v[3]>7. else 1.33
        lamp.light_color = Color.html(v[5])
        lamp.light_specular = .62
        lamp.light_bake_mode = Light3D.BAKE_DISABLED
        lamp.distance_fade_enabled = true
        lamp.distance_fade_begin = 33.
        lamp.distance_fade_length = 20.
        lamp.light_volumetric_fog_energy = .41
        add_child(lamp)
        _lamps.append(lamp)
        _powers.append(v[4]*(1.55 if v[3]>7. else 1.))
    tick(.0,Vector3.ZERO,_weather.daylight if _weather else .58,_weather.rain if _weather else .0)

func tick(_dt: float, _local_player: Vector3, daylight: float, rain: float) -> void:
    var hours: float = _weather.hours if _weather else 20.+31./60.
    var minute := floori(hours*60.)%1440
    if minute != _minute:
        _minute = minute
        var short := TAU*minute/720.
        var long_hand := TAU*minute/60.
        _stone.set_shader_parameter("hands",Vector4(sin(short),-cos(short),sin(long_hand),-cos(long_hand)))
    if _weather and _weather.sun and is_inside_tree():
        var direction: Vector3 = global_basis.transposed()*_weather.sun.global_basis.z
        var strength: float = smoothstep(.01,.094,direction.y)*(1.-_weather.cover)*daylight
        var local := Vector4(direction.x,direction.y,direction.z,strength)
        if _sun.distance_squared_to(local)>.000001:
            _sun=local
            for mat in [_stone,_floor]:
                mat.set_shader_parameter("sun_local",local)
    var state := Vector2(daylight,rain)
    if _last.distance_squared_to(state)<.000001:
        return
    _last = state
    for mat in [_stone,_floor,_glass]:
        mat.set_shader_parameter("daylight",daylight)
    _floor.set_shader_parameter("rain",rain)
    for i in _lamps.size():
        _lamps[i].light_energy = _powers[i]*(1.31-.45*daylight)

