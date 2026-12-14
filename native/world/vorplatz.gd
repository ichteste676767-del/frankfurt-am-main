extends Node3D
## Emilie-und-Oskar-Schindler-Platz, Taxivorfahrt und Haltestelle.
## Visual details only. Physics, traffic and pedestrians retain their routes.
const Pack = preload("res://packed.gd")
const Props = preload("res://world/props.gd")
const DETAIL := preload("res://fx/mirror.gd").FINE_DETAIL
const ROOT := "res://content/vorplatz/"
const LAYOUT := {"uv":true, "rgba":true, "custom":["finish"]}
var _solid := ShaderMaterial.new()
var _contact := ShaderMaterial.new()
var _wire := ShaderMaterial.new()
var _ground: Node
var _weather: Node
var _last := Vector3.INF
var _minute := -1
var statistics: Dictionary

func _batch(mesh: ArrayMesh, row: Dictionary) -> GeometryInstance3D:
    if row.instances == null:
        var piece := MeshInstance3D.new()
        piece.mesh = mesh
        piece.position = Vector3(row.x,0.,row.z)
        return piece
    var mm := MultiMesh.new()
    mm.transform_format = MultiMesh.TRANSFORM_3D
    mm.mesh = mesh
    mm.instance_count = row.instances.size()
    for i in mm.instance_count:
        var v: Array = row.instances[i]
        var p := Vector3(v[0],v[3] if v.size()>3 else .0,v[1])
        mm.set_instance_transform(i,Transform3D(Basis(Vector3.UP,v[2] if v.size()>2 else .0),p))
    var set_piece := MultiMeshInstance3D.new()
    set_piece.multimesh = mm
    return set_piece

func setup() -> void:
    if not statistics.is_empty():
        return
    var city := get_parent()
    if city and "sectors" in city:
        _ground = city.sectors.get("boden")
    if city and "weather" in city:
        _weather = city.weather
    var data := Pack.new(ROOT+"schindler.pack")
    var origin: Dictionary = data.header.origin
    position = Vector3(origin.x,.0,origin.z)
    rotation.y = origin.yaw
    statistics = data.header.stats
    var patina := Pack.texture(ROOT+"patina.png")
    _solid.shader = preload("res://world/vorplatz.gdshader")
    _solid.set_shader_parameter("signs",Pack.texture(ROOT+"anschriften.png"))
    _solid.set_shader_parameter("surface",patina)
    if _ground and "_terrain" in _ground and _ground._terrain:
        var asphalt: Texture2D = _ground._terrain.get_shader_parameter("asphalt")
        if asphalt:
            _solid.set_shader_parameter("pavement",asphalt)
            _solid.set_shader_parameter("has_pavement",true)
    var d: Array = data.header.digits
    _solid.set_shader_parameter("numeral_rect",Vector4(d[0],d[1],d[2],d[3]))
    _contact.shader = preload("res://world/vorplatz_kontakt.gdshader")
    _contact.set_shader_parameter("wash",patina)
    _contact.render_priority = -4
    _wire.shader = preload("res://world/vorplatz_draht.gdshader")
    for row in data.header.surfaces:
        var mesh := Props.mesh(data,LAYOUT)
        var key := str(row.key)
        var mat := _contact if key=="contact" else (_wire if key=="wire" else _solid)
        mesh.surface_set_material(0,mat)
        var group := _batch(mesh,row)
        group.name = row.id+"_"+key
        group.visibility_range_end = row.distance
        group.visibility_range_end_margin = 5.
        if key!="solid":
            group.layers = DETAIL
            group.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
        if key=="wire":
            group.extra_cull_margin = .45
        add_child(group)
    assert(data.done())

func tick(_dt: float, cam: Vector3, _player: Vector3, rain: float, daylight: float) -> void:
    if cam.distance_squared_to(position)>430.*430.:
        return
    var wet: float = _ground.retained_water() if _ground else rain
    var night: float = _weather.street_lights if _weather else 1.-smoothstep(.085,.79,daylight)
    var state := Vector3(wet,night,daylight)
    if _last.distance_squared_to(state) > .000001:
        _last = state
        _solid.set_shader_parameter("daylight",daylight)
        _solid.set_shader_parameter("wetness",wet)
        _solid.set_shader_parameter("lamps",night)
        _contact.set_shader_parameter("wetness",wet)
        _contact.set_shader_parameter("lamps",night)
        _wire.set_shader_parameter("daylight",daylight)
    var hours: float = _weather.hours if _weather else 16.4
    var minute := floori(hours*60.)%1440
    if minute != _minute:
        _minute = minute
        _solid.set_shader_parameter("digits",Vector4(floori(minute/600.),floori(minute/60.)%10,floori(minute%60/10.),minute%10))
