extends Node3D
## Ground floor shopfronts and the two walk-in stores.
## After setup(), services contains world-space points for counter interactions.
const Data = preload("res://packed.gd")
const Props = preload("res://world/props.gd")
const Surface = preload("res://street/laden_material.gd")
const DIR := "res://content/laden/"
const CELL := 25.0
const LIGHT_COUNT := 7
const COLOURS := [Color(1.,.775,.509),Color(.923,.946,1.),Color(.908,.426,.42)]
var services: Array[Dictionary] = []
var statistics: Dictionary = {}
var _materials: Dictionary = {}
var _lights: Array[OmniLight3D] = []
var _lanterns: Dictionary = {}
var _current: Array = []
var _last_pos := Vector3.INF
var _wet := -2.
var _day := -2.
var _timer := .0
var photocell := .0
var _last_light := -1.

func _atlas(label: String, w: int, h: int, count: int) -> Texture:
    var stream := FileAccess.open(DIR + label + ".bc7",FileAccess.READ)
    if not stream:
        push_error("Material fehlt " + label)
        return null
    var pics: Array[Image] = []
    var stride := int(stream.get_length() / count)
    var cpu := DisplayServer.get_name() != "headless" and not OS.has_feature("bptc")
    for i in count:
        var pic := Image.create_from_data(w,h,true,Image.FORMAT_BPTC_RGBA,stream.get_buffer(stride))
        if not pic or pic.is_empty() or (cpu and pic.decompress() != OK):
            push_error("Ladenmaterial nicht lesbar " + label)
            return null
        pics.append(pic)
    if count == 1:
        return ImageTexture.create_from_image(pics[0])
    var array := Texture2DArray.new()
    if array.create_from_images(pics) != OK:
        push_error("Materialgruppe nicht lesbar " + label)
        return null
    return array

func _volume(key: String) -> Texture3D:
    var payload := FileAccess.get_file_as_bytes(DIR + key + ".ao")
    var data := payload.decompress(256*128*256,FileAccess.COMPRESSION_ZSTD)
    assert(data.size()==256*128*256)
    var planes: Array[Image] = []
    for z in 256:
        var bytes := data.slice(z*32768,(z+1)*32768)
        planes.append(Image.create_from_data(256,128,false,Image.FORMAT_R8,bytes))
    var volume := ImageTexture3D.new()
    if volume.create(Image.FORMAT_R8,256,128,256,false,planes) != OK:
        push_error("Schattenvolumen nicht lesbar " + key)
        return null
    return volume

func _paint() -> void:
    var paper := _atlas("druck",2048,4096,1)
    var relief := _atlas("oberflaechen",512,512,8)
    var backstube := _volume("kranz")
    var markt := _volume("mainkauf")
    var enamel := Shader.new()
    var pane := Shader.new()
    enamel.code = Surface.SOLID
    pane.code = Surface.GLASS
    for kind in ["road","bakery","market","window","window_market","glass"]:
        var mat := ShaderMaterial.new()
        mat.shader = pane if kind in ["window","window_market","glass"] else enamel
        mat.set_shader_parameter("layers",relief)
        mat.set_shader_parameter("interior",kind in ["bakery","market","glass"])
        if mat.shader == enamel:
            mat.set_shader_parameter("print_sheet",paper)
            mat.set_shader_parameter("market",kind=="market")
            mat.set_shader_parameter("visibility_volume",markt if kind=="market" else backstube)
        elif kind != "glass":
            var photo := "mainkauf.jpg" if kind=="window_market" else "kranz.jpg"
            if FileAccess.file_exists(DIR+photo):
                mat.set_shader_parameter("opposite",Data.texture(DIR+photo))
            else:
                # A fresh level bake may precede the fixed reflection captures.
                # Retain physical sky reflections until those stills are present.
                mat.set_shader_parameter("has_capture",false)
        _materials[kind] = mat

func _batch(data, meshes: Dictionary) -> void:
    var instances := 0
    var groups := 0
    for row in data.header.rows:
        var profile: Dictionary = meshes[row[0]]
        var mm := MultiMesh.new()
        mm.transform_format = MultiMesh.TRANSFORM_3D
        mm.use_custom_data = true
        mm.mesh = profile.mesh
        mm.instance_count = int(row[4])
        mm.buffer = data.next()
        var obj := MultiMeshInstance3D.new()
        obj.name = "%s_%d_%d" % [row[0],row[1],row[2]]
        obj.multimesh = mm
        if row[0] in ["griff","schwelle","flasche","gebäck","geranie","leergut","steg","strebe"]:
            obj.layers = preload("res://fx/mirror.gd").FINE_DETAIL
        obj.visibility_range_end = row[3]
        obj.visibility_range_end_margin = 8.0
        if not profile.shadow:
            obj.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
        add_child(obj)
        instances += mm.instance_count
        groups += 1
    statistics["instances"] = instances
    statistics["groups"] = groups

func _street() -> void:
    var parts := Data.new(DIR+"profile.pack")
    var meshes := {}
    for desc in parts.header.surfaces:
        var mesh := Props.mesh(parts,desc)
        mesh.surface_set_material(0,_materials.road)
        meshes[desc.key] = {"mesh":mesh,"shadow":desc.shadow}
    assert(parts.done())
    var road := Data.new(DIR+"strasse.pack")
    _batch(road,meshes)
    var lights: PackedFloat32Array = road.next()
    for i in int(road.header.lamps):
        var j := 5*i
        var p := Vector3(lights[j],lights[j+1],lights[j+2])
        var k := Vector2i(floori(p.x/CELL),floori(p.z/CELL))
        if not _lanterns.has(k):
            _lanterns[k] = []
        _lanterns[k].append([p,int(lights[j+3]),lights[j+4]])
    for i in LIGHT_COUNT:
        var lamp := OmniLight3D.new()
        lamp.visible = false
        lamp.light_specular = .45
        lamp.omni_attenuation = 1.15
        lamp.light_bake_mode = Light3D.BAKE_DISABLED
        lamp.light_energy = 0.0
        _lights.append(lamp)
        add_child(lamp)
    statistics["light_points"] = int(road.header.lamps)
    statistics["obstacles"] = int(road.header.obstacles)
    var collision := ConcavePolygonShape3D.new()
    collision.backface_collision = true
    collision.set_faces(road.next())
    Props.shape(Props.wall(self),collision,Vector3.ZERO)
    assert(road.done())

static func _xyz(v: Array) -> Vector3:
    return Vector3(v[0],v[1],v[2])

func _material(desc: Dictionary) -> Material:
    return _materials[desc.key]

func _shop(key: String) -> void:
    var group := Props.build(self,DIR+key+".pack",_material)
    var h: Dictionary = group.get_meta("details")
    group.rotation.y = float(h.yaw)
    var body := Props.wall(group)
    for box in h.boxes:
        Props.box(body,_xyz(box[0]),_xyz(box[1]),float(box[2]))
    for loc in h.lights:
        var lamp := OmniLight3D.new()
        lamp.position = _xyz(loc[0])
        lamp.light_color = Color(loc[1][0],loc[1][1],loc[1][2])
        lamp.light_energy = loc[2]
        lamp.omni_range = loc[3]
        lamp.omni_attenuation = loc[4]
        lamp.light_specular = .53
        lamp.light_bake_mode = Light3D.BAKE_DISABLED
        lamp.distance_fade_enabled = true
        lamp.distance_fade_begin = 45.
        lamp.distance_fade_length = 29.
        group.add_child(lamp)
    var spot := {"id":key,"title":h.title,"facing":group.global_basis.z.normalized()}
    for tag in h.points:
        spot[tag] = group.to_global(_xyz(h.points[tag]))
    services.append(spot)
    statistics[key] = {"solids":h.boxes.size(),"lights":h.lights.size(),"triangles":h.triangles}

func setup() -> void:
    if not _materials.is_empty():
        return
    _paint()
    _street()
    _shop("kranz")
    _shop("mainkauf")

func _select_lights(p: Vector3) -> void:
    var cell := Vector2i(floori(p.x/CELL),floori(p.z/CELL))
    var candidates := []
    for z in range(-1,2):
        for x in range(-1,2):
            for entry in _lanterns.get(cell+Vector2i(x,z),[]):
                var point: Vector3 = entry[0]
                var dist := point.distance_squared_to(p)
                if dist < 22.*22.:
                    candidates.append([dist,entry])
    candidates.sort_custom(func(a,b): return a[0]<b[0])
    _current.clear()
    for i in LIGHT_COUNT:
        var lamp := _lights[i]
        if i >= candidates.size():
            lamp.visible = false
            continue
        var entry: Array = candidates[i][1]
        lamp.position = entry[0]
        lamp.light_color = COLOURS[entry[1]]
        lamp.omni_range = entry[2]
        _current.append(lamp)
    _last_pos = p

func tick(dt: float, camera_position: Vector3, _player_position: Vector3, rain_0_1: float, daylight_0_1: float) -> void:
    var rain := clampf(rain_0_1,.0,1.)
    var day := clampf(daylight_0_1,.0,1.)
    var change := absf(_day-day)>.0007 or absf(_wet-rain)>.0007
    if change:
        _day = day
        _wet = rain
        for mat in _materials.values():
            mat.set_shader_parameter("wetness",rain)
            mat.set_shader_parameter("daylight",day)
    var night := maxf(photocell,1.-smoothstep(.15,.95,day))
    change = change or absf(_last_light-night)>.0007
    if change:
        _last_light = night
    if night < .001:
        if change:
            for light in _lights:
                light.visible = false
        return
    _timer -= dt
    var move := _last_pos.distance_squared_to(camera_position)
    var rebuild := move > 4. or (_timer <= .0 and move > .08)
    if rebuild:
        _select_lights(camera_position)
        _timer = .129
    if change or rebuild:
        var cut := 19.0
        if _current.size() == LIGHT_COUNT:
            cut = minf(cut,_current.back().position.distance_to(camera_position)+.68)
        for light in _current:
            var w := 1.-smoothstep(cut*.67,cut,light.position.distance_to(camera_position))
            light.visible = w > .01
            light.light_energy = night*w*3.13
