extends Node3D
## Kennedyallee, Niederrad und der Weg über das Oberforsthaus zum Stadion.
## Schmale, zurückgesetzte Körper nur an großen, festen Einbauten.
## Routen und Navigation bleiben in den bestehenden Straßendaten.
const Pack = preload("res://packed.gd")
const Props = preload("res://world/props.gd")
const DETAIL := preload("res://fx/mirror.gd").FINE_DETAIL
const ROOT := "res://content/suedleben/"
var _solid := ShaderMaterial.new()
var _wire := ShaderMaterial.new()
var _shade := ShaderMaterial.new()
var _glass := ShaderMaterial.new()
var _ground: Node
var _weather: Node
var _last := Vector3.INF
var _minute := -1
var statistics: Dictionary

func setup() -> void:
    if not statistics.is_empty():
        return
    var city := get_parent()
    if city and "sectors" in city:
        _ground = city.sectors.get("boden")
    if city and "weather" in city:
        _weather = city.weather
    var data := Pack.new(ROOT+"sueden.area")
    var patina := Pack.texture(ROOT+"patina.png")
    _solid.shader = preload("res://world/suedleben.gdshader")
    _solid.set_shader_parameter("druck",Pack.texture(ROOT+"druck.webp"))
    _solid.set_shader_parameter("patina",patina)
    var rect: Array = data.header.clock
    _solid.set_shader_parameter("clock_rect",Vector4(rect[0],rect[1],rect[2],rect[3]))
    var reel: Array = data.header.posters
    _solid.set_shader_parameter("poster_rect",Vector4(reel[0],reel[1],reel[2],reel[3]))
    _solid.set_shader_parameter("poster_step",reel[4])
    _wire.shader = preload("res://world/vorplatz_draht.gdshader")
    _shade.shader = preload("res://world/vorplatz_kontakt.gdshader")
    _shade.set_shader_parameter("wash",patina)
    _shade.render_priority = -4
    _glass.shader = preload("res://world/suedleben_glas.gdshader")
    _glass.set_shader_parameter("patina",patina)
    var materials := {"Draht":_wire, "Kontakt":_shade, "Scheibe":_glass}
    for row in data.header.surfaces:
        var mesh := Props.mesh(data,row)
        mesh.surface_set_material(0,materials.get(row.key,_solid))
        var item := MeshInstance3D.new()
        item.name = "%s_%d" % [row.key,get_child_count()]
        item.mesh = mesh
        item.position = Vector3(row.x,0.,row.z)
        item.visibility_range_end = row.distance
        item.visibility_range_end_margin = minf(9.,row.distance*.075)
        if not row.shadow:
            item.layers = DETAIL
            item.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
        if row.key=="Draht":
            item.extra_cull_margin = .09
        add_child(item)
    assert(data.done())
    _install_solids(data.header.solids)
    statistics = data.header.stats
    statistics["triangles"] = int(data.header.triangles)

# Group neighbouring shapes on one body. One city-wide AABB would enter
# the broad phase for every single street query across the southern map.
func _install_solids(rows: Array) -> void:
    var bodies := {}
    for row in rows:
        var p := Vector3(row[0],row[5]*.5,row[1])
        var key := Vector2i(floori(p.x/128.),floori(p.z/128.))
        if not bodies.has(key):
            var group := Props.wall(self)
            group.name = "Einbauten_%d_%d" % [key.x,key.y]
            group.position = Vector3(key.x*128.+64.,0.,key.y*128.+64.)
            bodies[key] = group
        var body: StaticBody3D = bodies[key]
        Props.box(body,p-body.position,Vector3(row[3],row[5],row[4]),row[2])

func tick(_dt: float,cam: Vector3,_player: Vector3,rain: float,daylight: float) -> void:
    if cam.z<858. or cam.x>202.:
        return
    var wet: float = _ground.retained_water() if _ground else clampf(rain,0.,1.)
    var night: float = _weather.street_lights if _weather else 1.-smoothstep(.085,.79,daylight)
    var state := Vector3(wet,night,daylight)
    if _last.distance_squared_to(state)>.000001:
        _last = state
        _solid.set_shader_parameter("lamps",night)
        _solid.set_shader_parameter("daylight",daylight)
        _solid.set_shader_parameter("wetness",wet)
        _shade.set_shader_parameter("lamps",night)
        _shade.set_shader_parameter("wetness",wet)
        _wire.set_shader_parameter("daylight",daylight)
        _glass.set_shader_parameter("daylight",daylight)
        _glass.set_shader_parameter("wetness",wet)
    var hours: float = _weather.hours if _weather else 16.4
    var minute := floori(hours*60.)%1440
    if minute!=_minute:
        _minute = minute
        _solid.set_shader_parameter("digits",Vector4(floori(minute/600.),floori(minute/60.)%10,floori(minute%60/10.),minute%10))
