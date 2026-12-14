extends Node3D
## Rein optische Einbauten. Auch jede Weichenzunge und jeder Randstein
## bleiben Teil eines statischen MultiMesh. Keine neuen Fahrhindernisse.
const Packed = preload("res://packed.gd")
const Footprint = preload("res://world/trittprofil.gd")
const DETAIL = preload("res://fx/mirror.gd").FINE_DETAIL
const PAINT = preload("res://world/strassenprofil.gdshader")
const PROFILE = preload("res://world/strassenprofil_einbau.gdshader")
const ROOT := "res://content/boden/"
var _materials: Array[ShaderMaterial] = []
var _ground: Node
var _weather := Vector2.INF
var statistics: Dictionary
var footprint:=Footprint.new()

func _texture(name_: String) -> Texture2D:
    if _ground and _ground._terrain:
        return _ground._terrain.get_shader_parameter(name_)
    return Packed.texture(ROOT+name_+".jpg")

func setup() -> void:
    if not _materials.is_empty():
        return
    var city := get_parent()
    if city and "sectors" in city:
        _ground = city.sectors.get("boden")
        if _ground:
            footprint=_ground.footprint
    var data := Packed.new(ROOT+"strassenprofil.bin")
    var stencils := Packed.texture(ROOT+"strassenprofil.png")
    var stone := _texture("sidewalk")
    var grain := _texture("asphalt_n")
    var relief := _texture("relief")
    var asphalt := _texture("asphalt")
    statistics = data.header.counts
    for surface in data.header.surfaces:
        var mat := ShaderMaterial.new()
        mat.shader = PAINT if surface.part == 0 else PROFILE
        mat.set_shader_parameter("pattern",stencils)
        mat.set_shader_parameter("grain",grain)
        mat.set_shader_parameter("patina",relief)
        mat.set_shader_parameter("limit",float(surface.range))
        if surface.part != 0:
            mat.set_shader_parameter("part",int(surface.part))
            mat.set_shader_parameter("mineral",stone)
            mat.set_shader_parameter("tar",asphalt)
        _materials.append(mat)
        var a := []
        a.resize(Mesh.ARRAY_MAX)
        for key in [Mesh.ARRAY_VERTEX,Mesh.ARRAY_NORMAL,Mesh.ARRAY_TEX_UV,Mesh.ARRAY_INDEX]:
            a[key] = data.next()
        var mesh := ArrayMesh.new()
        mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,a)
        mesh.surface_set_material(0,mat)
        var group := Node3D.new()
        group.name = surface.kind
        add_child(group)
        var section: Footprint.Section
        if surface.part!=0:
            section=Footprint.Section.new(int(surface.part),a[Mesh.ARRAY_VERTEX])
        for row in surface.tiles:
            var batch := MultiMesh.new()
            batch.transform_format = MultiMesh.TRANSFORM_3D
            batch.use_custom_data = true
            batch.mesh = mesh
            batch.instance_count = int(row[2])
            var buf: PackedFloat32Array = data.next()
            batch.buffer = buf
            if section:
                footprint.add(row,section,buf)
            var tile := MultiMeshInstance3D.new()
            tile.multimesh = batch
            tile.position = Vector3(row[0],0.,row[1])
            tile.layers = DETAIL
            # Das Gehrungsprofil ragt bis zu 36 cm über sein Rohmesh.
            # Die tatsächliche Zellgrenze zählt, auch für schmale Straßen.
            var bounds := AABB(Vector3(row[3],-.03,row[4]),Vector3(row[5],.17,row[6]))
            tile.custom_aabb = bounds
            tile.visibility_range_end = float(surface.range)+.5*bounds.size.length()+4.
            tile.visibility_range_end_margin = 3.
            tile.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
            group.add_child(tile)
    assert(data.done())

func tick(_dt: float, _cam: Vector3, _player: Vector3, rain: float, daylight: float) -> void:
    var wet: float = _ground.retained_water() if _ground else rain
    var state := Vector2(wet,daylight)
    if _weather.distance_squared_to(state)<.000001:
        return
    _weather = state
    for mat in _materials:
        mat.set_shader_parameter("wetness",wet)
        mat.set_shader_parameter("daylight",daylight)
