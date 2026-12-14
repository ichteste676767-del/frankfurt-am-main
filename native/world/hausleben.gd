extends RefCounted
## Compact batches of fixed, visual fittings. All positions are in the same
## surveyed planes as the existing profile meshes. Only the station clock
## changes at runtime, once per minute of game time.
const Pack = preload("res://packed.gd")
const Props = preload("res://world/props.gd")
const FINE_DETAIL := preload("res://fx/mirror.gd").FINE_DETAIL
const FILE := "res://content/haus/hausleben.pack"
const HALL := "res://content/haus/hausleben-bahnhof"
const ROOFS := "res://content/haus/hausleben-daecher.pack"
const FINISH = preload("res://world/hausleben.gdshader")
const LAYOUT := {"uv":true, "rgba":true, "custom":["finish"]}
# Visibility uses the batch centre. Include half a tile for the near edge.
const REACH := {"shutter":137., "juliet":138., "awning":149., "laurel":107., "screen":127., "laundry":112.}

var _caps := {}
var _removed := {}
var _clock_face: ShaderMaterial
var _sky: Node
var _minute := -1
var _stale := false
var entrance := preload("res://hbf/durchbruch.gd").new()

func install(host: Node3D, materials: Array[ShaderMaterial]) -> void:
    var shell := materials[0]
    if not FileAccess.file_exists(FILE) or not shell.get_shader_parameter("has_furnishings"):
        return
    var file := Pack.new(FILE)
    var group := Node3D.new()
    group.name = "Hausleben"
    host.add_child(group)
    var finish := ShaderMaterial.new()
    finish.shader = FINISH
    for channel in ["weathering","furnishings"]:
        finish.set_shader_parameter(channel,shell.get_shader_parameter(channel))
    materials.append(finish)
    var meshes := {}
    for entry in file.header.sections:
        var kind := str(entry[0])
        var mesh := Props.mesh(file,LAYOUT)
        var material := finish
        if kind == "station" or kind == "shutter":
            material = finish.duplicate() as ShaderMaterial
            material.set_shader_parameter("pavilion" if kind == "station" else "hinged",true)
            materials.append(material)
        mesh.surface_set_material(0,material)
        if kind == "station" or kind == "zeil":
            var item := MeshInstance3D.new()
            item.name = "Fahrkarten" if kind == "station" else "Zeil"
            item.mesh = mesh
            item.position = Vector3(-810.,0.,100.) if kind == "station" else Vector3(376.,0.,-608.)
            item.visibility_range_end = 201. if kind == "station" else 411.
            item.visibility_range_end_margin = 12.
            group.add_child(item)
        else:
            meshes[kind] = mesh
    for row in file.header.rows:
        var kind := str(row[0])
        var batch := MultiMesh.new()
        batch.transform_format = MultiMesh.TRANSFORM_3D
        batch.use_custom_data = true
        batch.mesh = meshes[kind]
        batch.instance_count = int(row[3])
        batch.buffer = file.next()
        var item := MultiMeshInstance3D.new()
        item.name = "%s_%d_%d" % [kind,row[1],row[2]]
        item.multimesh = batch
        item.layers = FINE_DETAIL
        item.visibility_range_end = REACH[kind]
        item.visibility_range_end_margin = 9.
        if kind != "awning":
            item.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
        group.add_child(item)
    assert(file.done())
    if FileAccess.file_exists(ROOFS):
        _roofs(group,shell,finish)
    if FileAccess.file_exists(HALL+".pack") and FileAccess.file_exists(HALL+".png"):
        _station(host,group,materials,file.header.get("lamps",[]))

func _roofs(group: Node3D, shell: ShaderMaterial, finish: ShaderMaterial) -> void:
    var file := Pack.new(ROOFS)
    var roofs := Node3D.new()
    roofs.name = "Walmdächer"
    group.add_child(roofs)
    for row in file.header.rows:
        for dormer in [false,true]:
            if dormer and int(row[3]) == 0:
                continue
            var item := MeshInstance3D.new()
            item.position = Vector3(row[0],0.,row[1])
            item.mesh = Props.mesh(file,LAYOUT if dormer else {"uv":true,"rgba":true})
            # Share the exact shell material, including deferred bind_south.
            item.material_override = finish if dormer else shell
            item.visibility_range_end = 286. if dormer else 638.
            item.visibility_range_end_margin = 18.
            if dormer:
                item.layers = FINE_DETAIL
                item.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
            roofs.add_child(item)
    assert(file.done())

func _station(host: Node3D, group: Node3D, materials: Array[ShaderMaterial], lamps: Array) -> void:
    var file := Pack.new(HALL+".pack")
    for row in file.header.sections:
        _caps[Vector2i(row[0],row[1])] = [row[2],row[3],file.next(),file.next(),row[5] if row.size()>5 else ""]
    for row in file.header.trim:
        _removed["%s_%d_%d" % [row[0],row[1],row[2]]] = [row[3],file.next(),row[5] if row.size()>5 else ""]
    var station := Node3D.new()
    station.name = "Hauptbahnhof"
    var origin: Dictionary = file.header.origin
    station.position = Vector3(origin.x,0.,origin.z)
    station.rotation.y = origin.yaw
    group.add_child(station)
    _clock_face = ShaderMaterial.new()
    _clock_face.shader = preload("res://world/hausleben_halle.gdshader")
    for channel in ["weathering","relief"]:
        _clock_face.set_shader_parameter(channel,materials[0].get_shader_parameter(channel))
    _clock_face.set_shader_parameter("lettering",Pack.texture(HALL+".png"))
    materials.append(_clock_face)
    for row in file.header.parts:
        var item := MeshInstance3D.new()
        item.name = row[0]
        item.mesh = entrance.facade(file) if row[0] == "Empfang" else Props.mesh(file,LAYOUT)
        item.material_override = _clock_face
        item.visibility_range_end = row[2]
        item.visibility_range_end_margin = 18.
        if item.name == "Steinmetz":
            item.layers = FINE_DETAIL
            item.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
        station.add_child(item)
    entrance.distant(station,_clock_face)
    preload("res://steinschnitt/ost.gd").install(station,_clock_face)
    assert(file.done())
    var district := host.get_parent()
    if district and "weather" in district:
        _sky = district.weather
        clock()
    if district and "street_glass" in district:
        # District sets up its shared reflection tables after hauser.setup().
        # Lamps reuse the city's nearest-light pool, including its quality cap.
        district.street_glass.bind_surface.call_deferred(_clock_face)
        for i in [-1,0,1]:
            for side in [-1,1]:
                var at := Vector3(.84,3.874,-8.51+9.07*i+2.675*side)
                var axis := station.basis*Vector3(.41,-.89,-.14*side).normalized()
                district.street_glass.add_source(station.transform*at,axis,Color("ffda9d"),.87)
        for row in lamps:
            var pos := Vector3(row[0],row[1],row[2])
            var axis := Vector3(row[3],-.91,row[4]).normalized()
            district.street_glass.add_source(pos,axis,Color("ffe7bd"),.64)

func clock() -> void:
    if not _sky:
        return
    var m := floori(_sky.hours*60.) % 720
    if _minute == m:
        return
    _minute = m
    var hour := TAU*m/720.
    var minute := TAU*m/60.
    _clock_face.set_shader_parameter("hands",Vector4(sin(hour),-cos(hour),sin(minute),-cos(minute)))

func _matches(source: PackedByteArray, signature: String) -> bool:
    # Sparse indices are only valid in the original order. Check the
    # affected batches once at load time (under 1 MB in the Frankfurt pack).
    if signature.is_empty():
        return true
    var digest := HashingContext.new()
    digest.start(HashingContext.HASH_SHA256)
    digest.update(source)
    return digest.finish().hex_encode() == signature

func eaves(row: Array, arrays: Array) -> void:
    var key := Vector2i(row[0],row[1])
    if not _caps.has(key):
        return
    var edit: Array = _caps[key]
    var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
    if int(row[3]) != int(edit[0]) or vertices.size() != int(edit[1]) or not _matches(vertices.to_byte_array(),edit[4]):
        _stale = true
        return
    # The array also feeds the visual occluder. Survey collision comes from
    # an independent, untouched stream in hauser._shells.
    for p: Vector2 in edit[2]:
        vertices[int(p.x)].y = p.y
    arrays[Mesh.ARRAY_VERTEX] = vertices
    # Existing unfenestrated cut-stone finish (40 + 12) on deep returns.
    # No apartment windows in the narrow gaps between the stone piers.
    var colors: PackedColorArray = arrays[Mesh.ARRAY_COLOR]
    for i: int in edit[3]:
        colors[i] = Color(52./255.,colors[i].g,1./255.,1.)
    arrays[Mesh.ARRAY_COLOR] = colors

func fit_profiles(key: String, data: PackedFloat32Array, item: MultiMeshInstance3D) -> void:
    if not _removed.has(key):
        return
    var edit: Array = _removed[key]
    var n := int(edit[0])
    if n*16 != data.size() or not _matches(data.to_byte_array(),edit[2]):
        _stale = true
        return
    var omit: PackedInt32Array = edit[1]
    if omit.size() == n:
        item.visible = false
        return
    # Work backwards so swapping with the tail never moves a pending cut.
    for i in range(omit.size()-1,-1,-1):
        n -= 1
        for k in 16:
            data[omit[i]*16+k] = data[n*16+k]
    data.resize(16*n)

func fitted() -> void:
    if _stale:
        push_warning("Bahnhofsdaten passen nicht zum Gebäudebestand. Bitte node tools/native/hausleben.mjs ausführen.")
    _caps.clear()
    _removed.clear()
