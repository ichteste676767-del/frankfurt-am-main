extends Node3D

# The land mesh and this module both consume the repaired geographic outline.
# Only the player controller changes locomotion state. All coordinates here
# are world metres and all projected containment checks ignore y.
const Osthafen = preload("res://river/osthafen.gd")
const Packed = preload("res://packed.gd")
const WaterShader = preload("res://river/water_shader.gd")
const BankShader = preload("res://river/bank_shader.gd")
const Spray = preload("res://river/spray.gd")
const Wake = preload("res://river/kielwasser.gd")
const DATA := "res://content/river/"
const EAST_TRACK := "res://content/schifffahrt/kurs-ost.bin"
static var extended_course := Osthafen.active and FileAccess.file_exists(EAST_TRACK)
const LEVEL := -4.0
const MAX_RIPPLES := 10
const WATER_LAYER := 1 << 19

class Landing:
    var water: Vector3
    var stand: Vector3
    var normal: Vector2
    var stairs: bool
    var top: Vector3
    func _init(record: Dictionary) -> void:
        var w: Array = record["water"]
        var s: Array = record["stand"]
        var n: Array = record["normal"]
        water = Vector3(w[0],w[1],w[2])
        stand = Vector3(s[0],s[1],s[2])
        normal = Vector2(n[0],n[1])
        stairs = record["type"] == "stairs"
        if stairs:
            var t: Array = record["top"]
            top = Vector3(t[0],t[1],t[2])
        else:
            top = stand

var _outline := PackedVector2Array()
var _holes: Array[PackedVector2Array] = []
var _bounds := Rect2()
var _water_edges: Array[PackedVector4Array] = []
var _exits: Array[Landing] = []
var landings: Array[Landing] = []
var _ost: Osthafen
var _sheet: MeshInstance3D
var _water: ShaderMaterial
var _mirror_texture: Texture2D
var _currents: Image
var _map_origin := Vector2.ZERO
var _stone: ShaderMaterial
var _spray: Spray
var _wake:=Wake.new()
var _grid_center := Vector2.ZERO
var _time := 0.0
var _rain := 0.0
var _daylight := 1.0
var _modes := PackedVector4Array()
var _ripples := PackedVector4Array()
var _count := 0
var _next_stroke := 0.0
var _last_player := Vector3.ZERO
var _swimming := false
var _left := false

func setup() -> void:
    if is_instance_valid(_sheet):
        return
    var shape: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(Osthafen.file(DATA+"main.json")))
    _outline = _polygon(shape["p"])
    _bounds = Rect2(_outline[0],Vector2.ZERO)
    for p in _outline:
        _bounds = _bounds.expand(p)
    for hole in shape["i"]:
        _holes.append(_polygon(hole))
    _index_water_edges()
    _modes = PackedVector4Array([
        _mode(-0.49,0.225,0.035),
        _mode(-0.62,0.92,0.020),
        _mode(1.48,-0.46,0.0095),
        _mode(-0.136,0.33,0.012)
    ])
    _ripples.resize(MAX_RIPPLES)
    var source := Packed.new(Osthafen.file(DATA+"banks.bin"))
    var header := source.header
    if header.get("version") != 1:
        push_error("Unbekanntes Format der Mainuferdaten")
        return
    _materials(header["flow"])
    var grid := _grid_mesh(source)
    _sheet = MeshInstance3D.new()
    _sheet.name = "Main"
    _sheet.mesh = grid
    _sheet.layers = WATER_LAYER
    _sheet.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    _sheet.extra_cull_margin = 0.6
    _sheet.position = Vector3(0,LEVEL,0)
    add_child(_sheet)
    for chunk in header["chunks"]:
        _add_bank(source,chunk)
    var faces: PackedVector3Array = source.next()
    assert(source.done())
    var body := StaticBody3D.new()
    body.name = "Kaimauern"
    body.collision_layer = 1
    body.collision_mask = 1
    var collision := CollisionShape3D.new()
    var solid := ConcavePolygonShape3D.new()
    solid.backface_collision = true
    solid.set_faces(faces)
    collision.shape = solid
    body.add_child(collision)
    add_child(body)
    for record in header["exits"]:
        _exits.append(Landing.new(record))
    landings.assign(_exits)
    if Osthafen.active:
        _ost = Osthafen.new()
        _ost.name = "Osthafen"
        add_child(_ost)
        for record in _ost.setup(_water.get_shader_parameter("froth")):
            landings.append(Landing.new(record))
    _spray = Spray.new(_water.get_shader_parameter("froth"))
    add_child(_spray)

static func _polygon(coordinates: Array) -> PackedVector2Array:
    var result := PackedVector2Array()
    for i in range(0,coordinates.size(),2):
        result.append(Vector2(coordinates[i],coordinates[i+1]))
    return result

static func _mode(kx: float, kz: float, amplitude: float) -> Vector4:
    var k := Vector2(kx,kz).length()
    # Gravity-wave dispersion at an effective depth of three metres.
    var omega := sqrt(9.81*k*tanh(3.0*k))
    return Vector4(kx,kz,omega,amplitude)

static func _shader(code: String) -> ShaderMaterial:
    var shader := Shader.new()
    shader.code = code
    var result := ShaderMaterial.new()
    result.shader = shader
    return result

func _materials(bounds: Array) -> void:
    _water = _shader(WaterShader.SOURCE)
    _stone = _shader(BankShader.SOURCE)
    var froth := Packed.texture(DATA+"foam.png")
    _water.set_shader_parameter("map_bounds",Vector4(bounds[0],bounds[1],bounds[2],bounds[3]))
    var field := Packed.image(Osthafen.file(DATA+"flow.png"))
    _water.set_shader_parameter("hydraulic_map",ImageTexture.create_from_image(field))
    # A two-metre CPU field takes only ~1 MiB. Never read back a GPU texture.
    _map_origin = Vector2(bounds[0],bounds[1])
    _currents = field.duplicate()
    _currents.shrink_x2()
    _currents.convert(Image.FORMAT_RG8)
    _water.set_shader_parameter("waves_a",Packed.texture(DATA+"wave_a.png"))
    _water.set_shader_parameter("waves_b",Packed.texture(DATA+"wave_b.png"))
    _water.set_shader_parameter("froth",froth)
    _water.set_shader_parameter("modes",_modes)
    _water.set_shader_parameter("ripples",_ripples)
    _stone.set_shader_parameter("modes",_modes)
    _stone.set_shader_parameter("stone",Packed.texture(DATA+"quay_diff.jpg",1024))
    _stone.set_shader_parameter("relief",Packed.texture(DATA+"quay_nor.jpg"))
    _stone.set_shader_parameter("noise_map",froth)

func _grid_mesh(source: Packed) -> ArrayMesh:
    var arrays := []
    arrays.resize(Mesh.ARRAY_MAX)
    arrays[Mesh.ARRAY_VERTEX] = source.next()
    arrays[Mesh.ARRAY_INDEX] = source.next()
    var mesh := ArrayMesh.new()
    mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
    mesh.surface_set_material(0,_water)
    return mesh

func _add_bank(source: Packed, chunk: Dictionary) -> void:
    var arrays := []
    arrays.resize(Mesh.ARRAY_MAX)
    for key in [Mesh.ARRAY_VERTEX,Mesh.ARRAY_NORMAL,Mesh.ARRAY_TEX_UV,Mesh.ARRAY_COLOR,Mesh.ARRAY_INDEX]:
        arrays[key] = source.next()
    var mesh := ArrayMesh.new()
    mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
    mesh.surface_set_material(0,_stone)
    var part := MeshInstance3D.new()
    part.name = chunk["name"]
    part.mesh = mesh
    if chunk["detail"]:
        part.visibility_range_end = 224.0
        part.visibility_range_end_margin = 18.0
    add_child(part)

# A high quality reflection viewport can be supplied by the main renderer.
# Exclude WATER_LAYER from its camera. Project using Godot camera NDC.
func set_reflection(texture: Texture2D, view_projection: Projection, strength: float) -> void:
    if not is_instance_valid(_water):
        return
    if _mirror_texture != texture:
        _mirror_texture = texture
        _water.set_shader_parameter("mirror_map",texture)
    _water.set_shader_parameter("mirror_projection",view_projection)
    var weight := clampf(strength,0.0,1.0) if is_instance_valid(texture) else 0.0
    _water.set_shader_parameter("mirror_strength",weight)

# A long oblique segment against the whole map can count a distant vertex
# twice, rejecting one millimetre of otherwise open water. Bucket the original
# edges by Z and use the same half-open scanline rule as the hydraulic map.
const WATER_BAND := 4.0
func _index_water_edges() -> void:
    _water_edges.clear()
    for i in floori(_bounds.size.y/WATER_BAND)+1:
        _water_edges.append(PackedVector4Array())
    for ring: PackedVector2Array in [_outline]+_holes:
        var a := ring[-1]
        for b in ring:
            if a.y != b.y:
                var lo := floori((minf(a.y,b.y)-_bounds.position.y)/WATER_BAND)
                var hi := floori((maxf(a.y,b.y)-_bounds.position.y)/WATER_BAND)
                for row in range(lo,hi+1):
                    _water_edges[row].append(Vector4(a.x,a.y,b.x,b.y))
            a = b

func water_at(p: Vector3) -> bool:
    if not _bounds.has_point(Vector2(p.x,p.z)):
        return false
    var row := floori((p.z-_bounds.position.y)/WATER_BAND)
    var inside := false
    for e in _water_edges[row]:
        if (e.y>p.z)!=(e.w>p.z) and p.x<e.x+(p.z-e.y)*(e.z-e.x)/(e.w-e.y):
            inside = not inside
    return inside

# Optional physical drift, in world metres per second. Interpolate the same
# local velocity field that moves the foam through the bridge openings.
func current_at(p: Vector3) -> Vector3:
    if not water_at(p):
        return Vector3.ZERO
    var q := (Vector2(p.x,p.z)-_map_origin)*0.5-Vector2(0.5,0.5)
    var x := clampi(floori(q.x),0,_currents.get_width()-2)
    var y := clampi(floori(q.y),0,_currents.get_height()-2)
    var a := _currents.get_pixel(x,y).lerp(_currents.get_pixel(x+1,y),q.x-x)
    var b := _currents.get_pixel(x,y+1).lerp(_currents.get_pixel(x+1,y+1),q.x-x)
    var flow := a.lerp(b,q.y-y)
    return Vector3(2.0*flow.r-1.0,0.0,2.0*flow.g-1.0)

# Exactly the same phases, gravity waves and impulse envelope as the local
# vertex shader. Waves beyond the playable near field are filtered for LOD.
func base_level(p: Vector3) -> float:
    var h := 0.0
    for m in _modes:
        h += m.w*sin(p.x*m.x+p.z*m.y-_time*m.z)
    return LEVEL+h*(1.0+0.58*_rain)

func boat_wake(p: Vector3,forward: Vector3,speed: float,length:=6.1,beam:=2.25) -> void:
    _wake.boat(p,forward,speed,length,beam)

func clear_boat() -> void:
    _wake.clear()

# Waterplane quadrature. Integrate over the beam and length so a short
# crest at a single corner cannot rotate the entire boat. The footprint
# remains horizontal even when the visible hull has roll or trim.
func _support(p: Vector3) -> float:
    if _wake.count<6:
        return base_level(p)
    return base_level(p)+_wake.elevation(Vector2(p.x,p.z),_time,true)

func hull_plane(p: Vector3,forward: Vector3,length: float,beam: float) -> Vector4:
    var along:=Vector3(forward.x,.0,forward.z).normalized()
    if along.length_squared()<.01:
        along=Vector3.BACK
    var across:=Vector3(along.z,.0,-along.x)
    var l:=maxf(.25,length*.34)
    var w:=maxf(.12,beam*.36)
    var a:=_support(p+along*l+across*w)
    var b:=_support(p+along*l-across*w)
    var c:=_support(p-along*l+across*w)
    var d:=_support(p-along*l-across*w)
    var e:=_support(p+across*w)
    var f:=_support(p-across*w)
    var grade:=along*((a+b-c-d)/(4.*l))+across*((a-b+c-d+2.*(e-f))/(8.*w))
    var n:=(Vector3.UP-grade).normalized()
    return Vector4(n.x,n.y,n.z,(a+b+c+d+2.*(e+f))*.125)

func hull_level(p: Vector3,forward: Vector3,length:=6.1,beam:=2.25) -> float:
    return hull_plane(p,forward,length,beam).w

func hull_normal(p: Vector3,forward: Vector3,length:=6.1,beam:=2.25) -> Vector3:
    var plane:=hull_plane(p,forward,length,beam)
    return Vector3(plane.x,plane.y,plane.z)

func surface_at(p: Vector3) -> float:
    var h := base_level(p)-LEVEL
    if _wake.active or _wake.count>1:
        h+=_wake.elevation(Vector2(p.x,p.z),_time)
    for i in range(_count):
        var r := _ripples[i]
        var age := _time-r.z
        var s := Vector2(p.x-r.x,p.z-r.y).length()-age*2.45
        if absf(s) > 1.9 or age > 3.1 or age < 0.0:
            continue
        var loss := 1.61 if r.w>.09 else 2.26
        var gain := r.w*exp(-2.87*s*s-loss*age)*smoothstep(0.0,0.072,age)
        h += gain*cos(s*7.9)
    return LEVEL+clampf(h,-0.36,0.36)

func _add_ripple(p: Vector3, amplitude: float) -> void:
    if _count == MAX_RIPPLES:
        for i in range(1,_count):
            _ripples[i-1] = _ripples[i]
        _count -= 1
    _ripples[_count] = Vector4(p.x,p.z,_time,amplitude)
    _count += 1
    _water.set_shader_parameter("disturbance",Vector2(p.x,p.z))
    _water.set_shader_parameter("ripples",_ripples)
    _water.set_shader_parameter("ripple_count",_count)

func splash(p: Vector3, velocity: Vector3) -> void:
    if not water_at(p):
        return
    var speed := Vector2(velocity.x,velocity.z).length()
    var impact := clampf((maxf(0.0,-velocity.y)+speed*0.25)/12.0,0.12,1.0)
    var point := Vector3(p.x,surface_at(p),p.z)
    _add_ripple(point,0.038+0.177*impact)
    _spray.burst(point,velocity,impact)
    _next_stroke = _time+0.29

# Approach a ladder or the open bottom landing from the water side.
# No teleport across solid quay faces, island corners or bridge decks.
func exit_point(p: Vector3) -> Variant:
    if p.y>LEVEL+1.05 or p.y<LEVEL-3.1 or not water_at(p):
        return null
    for e in landings:
        var delta := Vector2(p.x-e.water.x,p.z-e.water.z)
        if delta.length_squared()>10.24:
            continue
        var side := delta.dot(e.normal)
        var along := delta.cross(e.normal)
        if e.stairs:
            if side>=-0.56 and side<1.46 and absf(along)<1.86:
                return e.stand
            # The last five steps continue under the water.
            if side>=-2.55 and side<0.44 and along>0.72 and along<2.8:
                return e.stand
        elif side>=-0.54 and side<1.39 and absf(along)<1.25:
            return e.stand
    return null

func nearest_exit(p: Vector3) -> Vector3:
    var best := INF
    var target := Vector3.ZERO
    for e in landings:
        var delta := Vector2(p.x-e.water.x,p.z-e.water.z)
        var score := delta.length_squared()
        if score>=best or delta.dot(e.normal)<-5.0:
            continue
        best = score
        target = e.water
    return target

func tick(dt: float, camera_position: Vector3, player_position: Vector3,
        rain_0_1: float, daylight_0_1: float) -> void:
    if not is_instance_valid(_sheet):
        return
    var delta := maxf(dt,0.0)
    _time += delta
    var centre := Vector2(snappedf(camera_position.x,2.0),snappedf(camera_position.z,2.0))
    if centre != _grid_center:
        _grid_center = centre
        _water.set_shader_parameter("grid_center",_grid_center)
    _water.set_shader_parameter("time_s",_time)
    _stone.set_shader_parameter("time_s",_time)
    var weather := clampf(rain_0_1,0.0,1.0)
    var light := clampf(daylight_0_1,0.0,1.0)
    if _rain != weather:
        _rain = weather
        _water.set_shader_parameter("rain",_rain)
        _stone.set_shader_parameter("rain",_rain)
    if _daylight != light:
        _daylight = light
        _water.set_shader_parameter("daylight",_daylight)
        _stone.set_shader_parameter("daylight",_daylight)
    if _count>0 and _time-_ripples[_count-1].z>3.1:
        _count = 0
        _water.set_shader_parameter("ripple_count",0)
    _wake.advance(delta,_time,self,_water,_spray)
    _spray.advance(delta,_daylight)
    if _ost:
        _ost.tick(camera_position,weather,light)
    var in_river := not _wake.active and player_position.y<=LEVEL+0.22 and player_position.y>LEVEL-2.9 and water_at(player_position)
    if in_river and _swimming and _time>=_next_stroke and delta>0.0:
        var speed := (player_position-_last_player)/delta
        speed.y = 0.0
        var magnitude := speed.length()
        if magnitude<9.0:
            var point := player_position
            point.y = surface_at(point)
            if magnitude>0.33:
                var heading := speed/magnitude
                point += Vector3(heading.z,0.0,-heading.x)*(0.32 if _left else -0.32)-.22*heading
                _left = not _left
                var force := clampf(magnitude/3.35,0.2,1.0)
                _add_ripple(point,0.008+0.013*force)
                _spray.burst(point,speed,0.19*force,true)
                _next_stroke = _time+lerpf(0.5,0.302,force)
            else:
                _add_ripple(point,0.006)
                _next_stroke = _time+1.13
    _last_player = player_position
    _swimming = in_river
