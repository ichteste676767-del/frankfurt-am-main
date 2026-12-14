extends Node3D
## Terrassen, Stadtmobiliar und Abgänge der Frankfurter Hauptwache.
const Packed = preload("res://packed.gd")
const Props = preload("res://world/props.gd")
const DIR := "res://content/platz/"
const SOLID = preload("res://world/platz.gdshader")
const GLASS = preload("res://world/platz_glas.gdshader")
const CONTACT = preload("res://world/platz_schatten.gdshader")
const SCAN = preload("res://world/platz_scan.gdshader")
var data: Dictionary
var _materials: Dictionary
var _lamps: Array[OmniLight3D]
var _last := Vector3(-1.,-1.,-1.)
var _weather: Node

func _material_for(s: Dictionary) -> Material:
    var k: String = s.key
    if k == "print":
        k = "solid"
    if _materials.has(k):
        return _materials[k]
    var mat := ShaderMaterial.new()
    if k == "solid":
        mat.shader = SOLID
        var atlas: Texture2D
        var district := get_parent()
        if "sectors" in district and district.sectors.has("landmarks"):
            var tile: Material = district.sectors.landmarks.materials.slate
            atlas = tile.get_shader_parameter("diffuse_map")
        if not atlas:
            atlas = Packed.texture("res://content/landmarks/slate.jpg",768)
        mat.set_shader_parameter("slate",atlas)
        mat.set_shader_parameter("atlas",Packed.texture(DIR+"druck.png"))
        mat.set_shader_parameter("patina",Packed.texture(DIR+"patina.webp"))
        var v: Array = data.dial
        mat.set_shader_parameter("dial",Vector4(v[0],v[1],v[2],v[3]))
        v = data.circle
        mat.set_shader_parameter("circle",Vector4(v[0],v[1],v[2],v[3]))
    elif k == "glass":
        mat.shader = GLASS
        mat.set_shader_parameter("patina",_material_for({"key":"solid"}).get_shader_parameter("patina"))
    elif k == "shadow":
        mat.shader = CONTACT
    else:
        mat.shader = SCAN
        mat.set_shader_parameter("leaves",k == "laub")
        mat.set_shader_parameter("ceramic",k == "keramik")
        if k != "keramik":
            mat.set_shader_parameter("pigment",Packed.texture(DIR+k+".webp"))
            mat.set_shader_parameter("finish",Packed.texture(DIR+k+"_p.webp"))
    _materials[k] = mat
    return mat

func _furniture() -> void:
    var file := Packed.new(DIR+"mobiliar.area")
    for s in file.header.surfaces:
        var mesh := Props.mesh(file,s)
        mesh.surface_set_material(0,_material_for(s))
        var by_cell := {}
        for r in data.instances.get(s.id,[]):
            var cell := Vector2i(floori(r[0]/42.),floori(r[2]/42.))
            if not by_cell.has(cell):
                by_cell[cell] = []
            by_cell[cell].append(r)
        for group in by_cell.values():
            var mm := MultiMesh.new()
            mm.mesh = mesh
            mm.transform_format = MultiMesh.TRANSFORM_3D
            mm.instance_count = group.size()
            for i in group.size():
                var v: Array = group[i]
                var basis := Basis(Vector3.UP,v[3]) * Basis.from_scale(Vector3(v[4],v[5],v[6]))
                mm.set_instance_transform(i,Transform3D(basis,Vector3(v[0],v[1],v[2])))
            var mi := MultiMeshInstance3D.new()
            mi.name = s.id
            mi.multimesh = mm
            mi.visibility_range_end = s.distance
            mi.visibility_range_end_margin = 8.
            add_child(mi)
    assert(file.done())

func _collisions() -> void:
    var body := Props.wall(self)
    for r in data.boxes:
        Props.box(body,Vector3(r[0],r[1],r[2]),Vector3(r[3],r[4],r[5]),r[6])
    for r in data.drums:
        var s := CylinderShape3D.new()
        s.radius = r[3]
        s.height = r[4]
        Props.shape(body,s,Vector3(r[0],r[1],r[2]))
    # Render actual treads. A continuous incline lets the camera, feet and
    # floor snap cross all noses without picking up vertical motion.
    for r in data.ramps:
        var slope := Props.box(body,Vector3(r[0],r[1],r[2]),Vector3(r[3],r[7] if r.size() > 7 else .18,r[4]))
        slope.basis = Basis(Vector3.UP,r[5]) * Basis(Vector3.RIGHT,r[6])

func setup() -> void:
    if data:
        return
    data = JSON.parse_string(FileAccess.get_file_as_string(DIR+"platz.json"))
    if "weather" in get_parent():
        _weather = get_parent().weather
    for area in data.areas:
        Props.build(self,DIR+area+".area",_material_for)
    _furniture()
    _collisions()
    for r in data.lights:
        var lamp := OmniLight3D.new()
        lamp.position = Vector3(r[0],r[1],r[2])
        lamp.set_meta("power",r[3])
        lamp.omni_range = r[4]
        lamp.light_color = Color.html(r[5])
        lamp.omni_attenuation = 1.53
        lamp.light_specular = .45
        lamp.light_bake_mode = Light3D.BAKE_DISABLED
        lamp.distance_fade_enabled = true
        lamp.distance_fade_begin = 24.
        lamp.distance_fade_length = 12.
        lamp.visible = false
        add_child(lamp)
        _lamps.append(lamp)

func tick(_dt: float,cam: Vector3,_player: Vector3,rain: float,daylight: float) -> void:
    var hours: float = _weather.hours if _weather else 16.4
    var prev := Vector3(rain,daylight,roundf(hours*120.)/120.)
    var night := maxf(_weather.street_lights if _weather else .0,1.-smoothstep(.07,.88,daylight))
    if _last.distance_squared_to(prev) > .000001:
        _last = prev
        for mat in _materials.values():
            if mat.shader == CONTACT:
                continue
            mat.set_shader_parameter("wet",rain)
            if mat.shader != SCAN:
                mat.set_shader_parameter("lamps",night)
        _materials.solid.set_shader_parameter("hours",hours)
    for lamp in _lamps:
        var amount := maxf(night,.31 if lamp.position.y < 0. else .0)
        lamp.visible = amount > .005 and lamp.global_position.distance_squared_to(cam) < 1444.
        if lamp.visible:
            lamp.light_energy = amount * float(lamp.get_meta("power"))
