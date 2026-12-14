extends Node3D
## Static architecture from tools/native/kirche.mjs. Surveyed walls remain
## in the district. Here only the treads and projecting jambs are solid.
const Pack = preload("res://packed.gd")
const Props = preload("res://world/props.gd")
const ShaderSource = preload("res://world/kirche.gdshader")
const PATH := "res://content/kirche/katharinenkirche.area"
const SCANS := "res://content/landmarks/"
var model: Node3D
var finish: ShaderMaterial
var lights: Array[OmniLight3D]
var _weather: Node
var _previous := Vector3(-1.,-1.,-1.)

func setup() -> void:
    if is_instance_valid(model):
        return
    var district := get_parent()
    var shared := {}
    if "weather" in district:
        _weather = district.weather
    if "sectors" in district and district.sectors.has("landmarks"):
        shared = district.sectors.landmarks.materials
    finish = ShaderMaterial.new()
    finish.shader = ShaderSource
    for scan in ["plaster","stone","slate"]:
        for suffix in ["_map","_n"]:
            var normal: bool = suffix == "_n"
            var texture: Texture2D
            if shared.has(scan):
                texture = shared[scan].get_shader_parameter("normal_map" if normal else "diffuse_map")
            if not texture:
                texture = Pack.texture(SCANS+scan+("_n.jpg" if normal else ".jpg"))
            finish.set_shader_parameter(scan+suffix,texture)
    finish.set_shader_parameter("boards",Pack.texture("res://content/kirche/tafeln.png"))
    finish.set_shader_parameter("weathering",Pack.texture("res://content/kirche/kalk.jpg"))
    model = Props.build(self,PATH,func(_s): return finish,false)
    var data: Dictionary = model.get_meta("details")
    model.rotation.y = data.yaw
    var steps := Props.wall(model)
    steps.name = "Eingänge"
    for entry in data.entries:
        _entrance(steps,entry)
    for row in data.lights:
        var light := OmniLight3D.new()
        model.add_child(light)
        light.position = Vector3(row.p[0],row.p[1],row.p[2])
        light.light_color = Color(.997,.721,.425)
        light.omni_range = 5.68
        light.omni_attenuation = 1.41
        light.light_specular = .45
        light.light_bake_mode = Light3D.BAKE_DISABLED
        light.distance_fade_enabled = true
        light.distance_fade_begin = 31.
        light.distance_fade_length = 12.
        light.set_meta("power",row.power)
        light.visible = false
        lights.append(light)
    tick(.0,Vector3.ZERO,Vector3.ZERO,.0,1.)

# A shallow, chamfered ramp matches the stair noses. Its lower edge sits
# inside the square, so the player capsule can step onto it from the side.
func _entrance(body: StaticBody3D,entry: Dictionary) -> void:
    var origin := Vector3(entry.pos[0],entry.pos[1],entry.pos[2])
    var yaw: float = entry.yaw
    var upper: float = entry.radius + .074
    var lower: float = entry.radius + .517
    var reach := 1.191 if entry.tower else .779
    var landing := .407 if entry.tower else .293
    var points := PackedVector3Array()
    for sign_x in [-1.,1.]:
        points.append(Vector3(sign_x*upper,.161,-.095))
        points.append(Vector3(sign_x*upper,.161,landing))
        points.append(Vector3(sign_x*lower,-.081,-.095))
        points.append(Vector3(sign_x*lower,-.051,reach*.699))
        points.append(Vector3(sign_x*upper*.61,-.025,reach))
        var offset := Vector3(sign_x*entry.colX,1.688,.181 if entry.major else .105)
        var width := .446 if entry.major else .361
        var size := Vector3(width,3.376,.421 if entry.major else .249)
        Props.box(body,origin+offset.rotated(Vector3.UP,yaw),size,yaw)
    var hull := ConvexPolygonShape3D.new()
    hull.points = points
    hull.margin = .002
    Props.shape(body,hull,origin,yaw)

func tick(_dt: float,cam: Vector3,_player: Vector3,rain: float,daylight: float) -> void:
    var hour: float = _weather.hours if _weather != null else 16.3
    var key := Vector3(rain,daylight,hour)
    var night := 1.-smoothstep(.07,.88,daylight)
    if _previous.distance_squared_to(key) > .000001:
        finish.set_shader_parameter("wet",rain)
        finish.set_shader_parameter("lamps",night)
        finish.set_shader_parameter("hands",Vector2(hour/12.,hour)*TAU)
        _previous = key
    for light in lights:
        light.visible = night>.001 and light.global_position.distance_squared_to(cam)<1940.
        if light.visible:
            light.light_energy = float(light.get_meta("power"))*night
