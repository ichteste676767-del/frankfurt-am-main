extends Node3D
## Kaiserstraße, Hbf to Moselstraße. Static groups, shared patina with
## the neighbouring stop, no per-prop scripts or runtime geometry builds.
const Pack = preload("res://packed.gd")
const Props = preload("res://world/props.gd")
const DETAIL := preload("res://fx/mirror.gd").FINE_DETAIL
const ROOT := "res://content/kaiserstrasse/"
const LAYOUT := {"uv":true, "rgba":true, "custom":["finish"]}
var _solid := ShaderMaterial.new()
var _contact := ShaderMaterial.new()
var _glass := ShaderMaterial.new()
var _steam := ShaderMaterial.new()
var _ground: Node
var _weather: Node
var _last := Vector3.INF
var _minute := -1
var _lamps: Array[OmniLight3D] = []
var _powers := PackedFloat32Array()
var statistics: Dictionary

func setup() -> void:
    if not statistics.is_empty():
        return
    var city := get_parent()
    if city and "sectors" in city:
        _ground = city.sectors.get("boden")
    if city and "weather" in city:
        _weather = city.weather
    var data := Pack.new(ROOT+"kaisersack.pack")
    statistics = data.header
    var origin: Dictionary = statistics.origin
    position = Vector3(origin.x,.0,origin.z)
    rotation.y = origin.yaw
    var patina := Pack.texture("res://content/vorplatz/patina.png")
    _solid.shader = preload("res://kaiserstrasse/kaiserstrasse.gdshader")
    _solid.set_shader_parameter("signs",Pack.texture(ROOT+"druck.png"))
    _solid.set_shader_parameter("patina",patina)
    var d: Array = statistics.dial
    _solid.set_shader_parameter("dial",Vector4(d[0],d[1],d[2],d[3]))
    _contact.shader = preload("res://world/vorplatz_kontakt.gdshader")
    _contact.set_shader_parameter("wash",patina)
    _contact.render_priority = -4
    _glass.shader = preload("res://world/kaufhaus_glas.gdshader")
    if city and "street_glass" in city:
        city.street_glass.bind_surface(_glass)
    _steam.shader = preload("res://kaiserstrasse/dampf.gdshader")
    _steam.set_shader_parameter("wash",patina)
    var materials := {"contact":_contact,"pane":_glass,"steam":_steam}
    for row in statistics.surfaces:
        var mesh := Props.mesh(data,LAYOUT)
        mesh.surface_set_material(0,materials.get(row.key,_solid))
        var group := MeshInstance3D.new()
        group.mesh = mesh
        group.position = Vector3(row.x,.0,row.z)
        group.name = row.id+"_"+row.key
        group.visibility_range_end = row.distance
        group.visibility_range_end_margin = 5.
        if row.key!="solid":
            group.layers = DETAIL
            group.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
        add_child(group)
    assert(data.done())
    if not statistics.bodies.is_empty():
        var body := Props.wall(self)
        for v in statistics.bodies:
            Props.box(body,Vector3(v[0],v[1],v[2]),Vector3(v[3],v[4],v[5]),v[6])
    for v in statistics.lights:
        var lamp := OmniLight3D.new()
        lamp.position = Vector3(v[0],v[1],v[2])
        lamp.omni_range = v[3]
        lamp.omni_attenuation = 1.31
        lamp.light_specular = .41
        lamp.light_bake_mode = Light3D.BAKE_DISABLED
        lamp.light_color = Color.html(v[5])
        lamp.distance_fade_enabled = true
        lamp.distance_fade_begin = 40.
        lamp.distance_fade_length = 18.
        lamp.visible = false
        add_child(lamp)
        _lamps.append(lamp)
        _powers.append(v[4])

func tick(_dt: float,cam: Vector3,_player: Vector3,rain: float,daylight: float) -> void:
    if cam.distance_squared_to(position)>320.*320.:
        return
    var wet: float = _ground.retained_water() if _ground else rain
    var night: float = _weather.street_lights if _weather else 1.-smoothstep(.085,.79,daylight)
    var state := Vector3(wet,night,daylight)
    if _last.distance_squared_to(state) > .000001:
        _last = state
        _solid.set_shader_parameter("daylight",daylight)
        _glass.set_shader_parameter("daylight",daylight)
        _glass.set_shader_parameter("wet",wet)
        _steam.set_shader_parameter("lamps",night)
        for mat in [_solid,_contact]:
            mat.set_shader_parameter("wetness",wet)
            mat.set_shader_parameter("lamps",night)
        for i in _lamps.size():
            _lamps[i].light_energy = _powers[i]*night
            _lamps[i].visible = night>.025
    var hours: float = _weather.hours if _weather else 16.4
    var minute := floori(hours*60.)%1440
    if minute != _minute:
        _minute = minute
        var short := TAU*minute/720.
        var long_hand := TAU*minute/60.
        _solid.set_shader_parameter("hands",Vector4(sin(short),-cos(short),sin(long_hand),-cos(long_hand)))

## Optional, once at district load. Rasterize the same oriented footprints
## as the physics body into a caller-supplied clearance field. Distances
## are in decimetres in bits 0..5. Keep original surface flags, obstacles
## and bounds. 3 m of falloff covers a 2.1 m sphere-tracing step plus
## the lateral clearance. There is no dependency on a pedestrian system.
func stamp_footprints(field: PackedByteArray,origin: Vector2,stride: int,scale: float) -> void:
    if field.is_empty() or stride<=0 or scale<=.0:
        return
    var rows := floori(float(field.size())/stride)
    for v in statistics.bodies:
        if v[1]-v[4]*.5 > 1.5:
            continue
        var mid := to_global(Vector3(v[0],.0,v[2]))
        var centre := (Vector2(mid.x,mid.z)-origin)*scale
        var half := Vector2(v[3],v[5])*.5
        var radius := (half.length()+3.25)*scale
        var yaw: float = global_rotation.y+v[6]
        var dx := Vector2(cos(yaw),sin(yaw))/scale
        var dz := Vector2(-dx.y,dx.x)
        var left := maxi(0,floori(centre.x-radius))
        var right := mini(stride,ceili(centre.x+radius))
        var bottom := mini(rows,ceili(centre.y+radius))
        for z in range(maxi(0,floori(centre.y-radius)),bottom):
            var p := dx*(left+.5-centre.x)+dz*(z+.5-centre.y)
            var k := z*stride+left
            for x in range(left,right):
                var distance := (p.abs()-half).max(Vector2.ZERO).length()
                if distance<3.25:
                    var dm := maxi(0,floori((distance-.09)*10.))
                    if dm < (field[k]&63):
                        field[k] = (field[k]&192)|dm
                p += dx
                k += 1
