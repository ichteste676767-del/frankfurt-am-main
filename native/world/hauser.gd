extends Node3D
## Survey geometry and timber, masonry and aluminium details in world metres.
## Call setup once after attaching to the game world. The large survey
## atlases use BC7 mip chains. Hausleben adds two small local PNG atlases.
## No asset importer or worker required.
const Pack = preload("res://packed.gd")
const HausShader = preload("res://world/haus_shader.gd")
const DIR := "res://content/haus/"
# Values shared with HausShader.TRIM. Each batch contains one profile.
const PROFILE := {
    "sockel":1, "brüstung":2, "geländer":2, "eingang":3, "holz":4, "klingel":5, "kasten":6,
    "gründerzeit":7, "giebel":7, "putz":8, "büro":9, "traufstein":10, "band":10, "lisene":10
}
var _life := preload("res://world/hausleben.gd").new()
var _arcade := preload("res://kaiser/schnitt.gd").new()
var statistics: Dictionary = {}
var _materials: Array[ShaderMaterial] = []
var _previous_rain := -2.0
var _previous_daylight := -2.0

func _read_atlas(label: String, data: Array) -> Texture:
    var file := FileAccess.open(DIR + label + ".bc7",FileAccess.READ)
    if not file:
        push_error("Hausmaterial fehlt " + label)
        return null
    var images: Array[Image] = []
    var length := int(data[3])
    var decode_cpu := DisplayServer.get_name() != "headless" and not OS.has_feature("bptc")
    for layer in int(data[2]):
        var raw := file.get_buffer(length)
        var pic := Image.create_from_data(int(data[0]),int(data[1]),true,Image.FORMAT_BPTC_RGBA,raw)
        if pic == null or pic.is_empty():
            push_error("Bilddaten ungültig " + label)
            return null
        if decode_cpu and pic.decompress() != OK:
            push_error("BC7-Dekodierung fehlgeschlagen " + label)
            return null
        images.append(pic)
    if images.size() == 1:
        return ImageTexture.create_from_image(images[0])
    var texture := Texture2DArray.new()
    var result := texture.create_from_images(images)
    if result != OK:
        push_error("Texturgruppe ungültig " + label)
        return null
    return texture

func texture_atlas(channel: String) -> Texture:
    return _materials[0].get_shader_parameter(channel)

func bind_south(survey: ShaderMaterial) -> void:
    # Reuse the terrain's orthophoto and projection for the southern roofs.
    _materials[0].set_shader_parameter("south_area",survey.get_shader_parameter("world_area"))
    _materials[0].set_shader_parameter("south_aerial",survey.get_shader_parameter("ortho"))

func _material(code: String) -> ShaderMaterial:
    var shader := Shader.new()
    shader.code = code
    var m := ShaderMaterial.new()
    m.shader = shader
    _materials.append(m)
    return m

func _surfaces() -> void:
    var meta: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(DIR + "material.json"))
    var a: Dictionary = meta.atlas
    var relief := _read_atlas("putz", a.putz)
    # One extra layer at the resolution and block size of a relief slice.
    # Keep older local city packs usable until tools/native/alterung.mjs runs.
    var weathering: Texture
    if FileAccess.file_exists(DIR+"patina.bc7"):
        weathering = _read_atlas("patina", [a.putz[0], a.putz[1], 1, a.putz[3]])
    if not weathering:
        var neutral := Image.create_from_data(1,1,false,Image.FORMAT_RGBA8,PackedByteArray([89,70,128,255]))
        weathering = ImageTexture.create_from_image(neutral)
    var shell := _material(HausShader.SHELL)
    var trim := _material(HausShader.TRIM)
    var parts := ShaderMaterial.new()
    parts.shader = trim.shader
    _materials.append(parts)
    for m in _materials:
        m.set_shader_parameter("relief",relief)
        m.set_shader_parameter("weathering",weathering)
    parts.set_shader_parameter("modular",true)
    shell.set_shader_parameter("facades",_read_atlas("fassaden",a.fassaden))
    shell.set_shader_parameter("shops",_read_atlas("laeden",a.laeden))
    shell.set_shader_parameter("aerial",_read_atlas("luftbild",a.luftbild))
    shell.set_shader_parameter("rooms",_read_atlas("zimmer",a.zimmer))
    if FileAccess.file_exists(DIR+"hausleben.png"):
        shell.set_shader_parameter("furnishings",Pack.texture(DIR+"hausleben.png"))
        shell.set_shader_parameter("has_furnishings",true)
    if FileAccess.file_exists(DIR+"hauslicht.png"):
        shell.set_shader_parameter("living",Pack.texture(DIR+"hauslicht.png"))
        shell.set_shader_parameter("furnished_flats",true)
    var lut := Image.create_from_data(int(meta.lut[0]),int(meta.lut[1]),false,Image.FORMAT_RGBAF,
        FileAccess.get_file_as_bytes(DIR+"fenster.lut"))
    shell.set_shader_parameter("layout_map",ImageTexture.create_from_image(lut))
    var b: Array = meta.bounds
    shell.set_shader_parameter("bounds",Vector4(b[0],b[1],b[2],b[3]))

func _body(faces: PackedVector3Array) -> void:
    var shape := ConcavePolygonShape3D.new()
    shape.backface_collision = true
    shape.set_faces(faces)
    var solid := StaticBody3D.new()
    solid.collision_layer = 1
    solid.collision_mask = 1
    var region := CollisionShape3D.new()
    region.shape = shape
    solid.add_child(region)
    add_child(solid)

func _mesh(arrays: Array, mat: Material) -> ArrayMesh:
    var m := ArrayMesh.new()
    m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
    m.surface_set_material(0,mat)
    return m

func _display(mesh: ArrayMesh, label: String, distance_m := 0.0) -> void:
    var instance := MeshInstance3D.new()
    instance.name = label
    instance.mesh = mesh
    if distance_m > 0.0:
        instance.visibility_range_end = distance_m
        instance.visibility_range_end_margin = 18.0
    add_child(instance)

func _shells(label: String) -> void:
    var file := Pack.new(DIR+label+".pack")
    for row in file.header.rows:
        var arrays := []
        arrays.resize(Mesh.ARRAY_MAX)
        arrays[Mesh.ARRAY_VERTEX] = file.next()
        arrays[Mesh.ARRAY_NORMAL] = file.next()
        arrays[Mesh.ARRAY_TEX_UV] = file.next()
        arrays[Mesh.ARRAY_TEX_UV2] = file.next()
        arrays[Mesh.ARRAY_COLOR] = file.next()
        arrays[Mesh.ARRAY_INDEX] = file.next()
        var faces: PackedVector3Array = file.next() if int(row[4]) > 0 else PackedVector3Array()
        var opaque: PackedInt32Array = file.next() if int(row[5]) > 0 else PackedInt32Array()
        if label == "altstadt":
            _life.eaves(row,arrays)
            faces = preload("res://kneipe/umbau.gd").cut(row,arrays,faces)
            var opening := _arcade.open(row,arrays,faces,opaque)
            opening = _life.entrance.cut(row,arrays,opening[0],opening[1])
            faces = opening[0]
            opaque = opening[1]
            preload("res://pforte/schnitt.gd").open(row,arrays,faces,opaque)
        var m := _mesh(arrays,_materials[0])
        var reach := 2450.0 if float(row[2]) > 49.0 else 1125.0
        _display(m,"Block_%d_%d" % [row[0],row[1]],reach)
        if not faces.is_empty():
            _body(faces)
        if int(row[5]) > 0:
            var walls := ArrayOccluder3D.new()
            walls.set_arrays(arrays[Mesh.ARRAY_VERTEX], opaque)
            var occlusion := OccluderInstance3D.new()
            occlusion.occluder = walls
            add_child(occlusion)
    assert(file.done())

func _section(file, index: int) -> ArrayMesh:
    var arrays := []
    arrays.resize(Mesh.ARRAY_MAX)
    arrays[Mesh.ARRAY_VERTEX] = file.next()
    arrays[Mesh.ARRAY_NORMAL] = file.next()
    arrays[Mesh.ARRAY_COLOR] = file.next()
    arrays[Mesh.ARRAY_TEX_UV] = file.next()
    arrays[Mesh.ARRAY_INDEX] = file.next()
    if index==2:
        preload("res://world/baukosten_profil.gd").compact(arrays)
    return _mesh(arrays,_materials[index])

func _passages() -> void:
    var file := Pack.new(DIR+"durchgaenge.pack")
    for row in file.header.rows:
        var m := _section(file,1)
        _display(m,row[0])
        if int(row[2]) > 0:
            _body(file.next())
    assert(file.done())

func _details() -> void:
    var sections := Pack.new(DIR+"profile.pack")
    var meshes := {}
    # One shared material per profile. Reserving an instance-uniform block
    # for each of the 9,000+ tiles exhausted the renderer's global buffer.
    var profiles:={0:_materials[2]}
    for row in sections.header.rows:
        var kind: int=PROFILE.get(row[0],0)
        if not profiles.has(kind):
            var material:=_materials[2].duplicate() as ShaderMaterial
            material.set_shader_parameter("profile_kind",kind)
            _materials.append(material)
            profiles[kind]=material
        var section:=_section(sections,2)
        section.surface_set_material(0,profiles[kind])
        meshes[row[0]]=section
    assert(sections.done())
    var file := Pack.new(DIR+"ausbau.pack")
    var spatial := preload("res://world/baukosten.gd").new()
    for row in file.header.rows:
        var instance := MultiMeshInstance3D.new()
        var key := "%s_%d_%d" % [row[0],row[1],row[2]]
        var transforms: PackedFloat32Array = file.next()
        _life.fit_profiles(key,transforms,instance)
        _arcade.trim(row,transforms)
        if transforms.is_empty():
            instance.free()
            continue
        if row[0] in ["putz","büro","gründerzeit","schelle","klingel","rinne","kasten","klima","giebel"]:
            instance.layers = preload("res://fx/mirror.gd").FINE_DETAIL
            # The solid shell already shadows the street. Thin trim only
            # adds subpixel shadow-map noise at low sun angles.
            if row[0] not in ["klima","giebel"]:
                instance.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
        instance.name = key
        instance.visibility_range_end = float(row[3])
        instance.visibility_range_end_margin = 8.0
        spatial.fit(instance,meshes[row[0]],key,transforms)
        add_child(instance)
    assert(file.done())

func setup() -> void:
    if not _materials.is_empty():
        return
    statistics = JSON.parse_string(FileAccess.get_file_as_string(DIR+"bestand.json"))
    _surfaces()
    _life.install(self,_materials)
    _shells("altstadt")
    assert(_arcade.ready())
    assert(_life.entrance.ready())
    _shells("horizont")
    _shells("niederrad")
    _passages()
    _details()
    _life.fitted()
    preload("res://world/hausrelief.gd").install(self,_materials)

func tick(_dt: float, _camera_position: Vector3, _player_position: Vector3, rain_0_1: float, daylight_0_1: float) -> void:
    _life.clock()
    if absf(_previous_rain-rain_0_1) < 0.0007 and absf(_previous_daylight-daylight_0_1) < 0.0007:
        return
    _previous_rain = rain_0_1
    _previous_daylight = daylight_0_1
    for m in _materials:
        m.set_shader_parameter("wetness",clampf(rain_0_1,0.0,1.0))
        m.set_shader_parameter("daylight",clampf(daylight_0_1,0.0,1.0))
