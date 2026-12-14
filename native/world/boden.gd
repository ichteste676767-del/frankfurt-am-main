extends Node3D
## Gemeinsame ebene Lauf- und Sichtfläche. Der Main ist hier tatsächlich
## ausgeschnitten. Seine Gehstege, Uferwände und Brücken entstehen separat.

const Osthafen = preload("res://river/osthafen.gd")
const Packed = preload("res://packed.gd")
const GroundShader = preload("res://world/boden.gdshader")
const DepthShader = preload("res://world/bodenzeit_tiefe.gdshader")
const CurbShader = preload("res://world/boden_bord.gdshader")
const Footprint = preload("res://world/trittprofil.gd")
var footprint:=Footprint.new()
const PaintShader = preload("res://world/boden_zeichen.gdshader")
const IronShader = preload("res://world/boden_eisen.gdshader")
const ROOT := "res://content/boden/"
const MAPS := ["sett", "sett_n", "cobble", "cobble_n", "sidewalk", "sidewalk_n",
    "asphalt", "asphalt_n", "grass", "grass_n", "gravel", "gravel_n", "relief"]

const SURFACE_LAYER:=1<<18
var _terrain: ShaderMaterial
var _south: ShaderMaterial
var _color_shader: Shader
var _depth_material: ShaderMaterial
var _split_depth:=false
var _woods: Image
const SOUTH:=Rect2(-3200.,1224.,3100.,3876.)
var _image: Texture2D
var _field: Image
var _area: Rect2
var _edge: Image
var _world: Rect2
var _main: PackedVector2Array
var _openings: Array[PackedVector2Array] = []
var _islands: Array[PackedVector2Array] = []
var _wet := -1.0
var _aftermath:=false
var _materials: Array[ShaderMaterial] = []

func _ring(flat: Array) -> PackedVector2Array:
    var points := PackedVector2Array()
    for i in range(0, flat.size(), 2):
        points.append(Vector2(flat[i], flat[i + 1]))
    return points

func _bounds(values: Array) -> Vector4:
    return Vector4(values[0], values[1], values[2], values[3])

func setup() -> void:
    if _terrain != null:
        return
    var banks: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(Osthafen.file("res://content/river/main.json")))
    _main = _ring(banks.p)
    for hole in banks.i:
        _islands.append(_ring(hole))

    var stream := Packed.new(Osthafen.file(ROOT + "boden.bin"))
    for area_ in stream.header.terrain.get("cutouts",[]):
        _openings.append(_ring(area_))
    var area := _bounds(stream.header.play)
    _area = Rect2(area.x, area.y, area.z, area.w)
    _field = Packed.image(ROOT + "karte.png")
    _terrain = ShaderMaterial.new()
    _terrain.shader = GroundShader
    _terrain.set_shader_parameter("district", ImageTexture.create_from_image(_field))
    # tools/native/belag.mjs erzeugt lineare Masken. Die Spurkoordinaten
    # werden in Metern interpoliert, nur die Materialscans brauchen Mips.
    _terrain.set_shader_parameter("road_profile", Packed.texture(ROOT + "belag-stadt.png", 0, false))
    _terrain.set_shader_parameter("patina", Packed.texture(ROOT + "belag-spuren.png"))
    _terrain.set_shader_parameter("zeil_plan", Packed.texture(ROOT + "belag-zeil.png", 0, false))
    _terrain.set_shader_parameter("stone_anchors", Packed.texture(ROOT + "anker.png", 0, false))
    _terrain.set_shader_parameter("ortho", Packed.texture(ROOT + "ferne.jpg"))
    _terrain.set_shader_parameter("play_area", area)
    var world:=_bounds(stream.header.world)
    _world=Rect2(world.x,world.y,world.z,world.w)
    _terrain.set_shader_parameter("world_area", world)
    var border:=FileAccess.open("res://content/umkreis/belag.bin",FileAccess.READ)
    var w:=border.get_32()
    var h:=border.get_32()
    var bytes:=border.get_buffer(border.get_length()-8).decompress(w*h*2,FileAccess.COMPRESSION_ZSTD)
    _edge=Image.create_from_data(w,h,false,Image.FORMAT_RG8,bytes)
    _terrain.set_shader_parameter("outskirts",ImageTexture.create_from_image(_edge))
    for channel in MAPS:
        var soil: bool = channel == "grass_n" or channel == "gravel_n"
        var path: String = "belag-" + channel + ".png" if soil else channel + ".jpg"
        _terrain.set_shader_parameter(channel, Packed.texture(ROOT + path))

    var vertices: PackedVector3Array = stream.next()
    var indices: PackedInt32Array = stream.next()
    var normals := PackedVector3Array()
    normals.resize(vertices.size())
    normals.fill(Vector3.UP)
    var arrays := []
    arrays.resize(Mesh.ARRAY_MAX)
    arrays[Mesh.ARRAY_VERTEX] = vertices
    arrays[Mesh.ARRAY_NORMAL] = normals
    arrays[Mesh.ARRAY_INDEX] = indices
    var mesh := ArrayMesh.new()
    mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
    var land := MeshInstance3D.new()
    land.name = "Altstadt"
    land.layers = SURFACE_LAYER
    land.mesh = mesh
    land.material_override = _terrain
    land.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    add_child(land)

    var body := StaticBody3D.new()
    body.name = "Laufboden"
    body.collision_layer = 1
    body.collision_mask = 1
    var collider := CollisionShape3D.new()
    collider.shape = mesh.create_trimesh_shape()
    body.add_child(collider)
    add_child(body)
    assert(stream.done())
    _extension()
    _depth_profile()
    _street()

# In Forward+ führt die Normalen-Vorbereitung sonst auch den Relief- und
# Nässepfad aus. Für SSAO genügt die geometrische Normale der Laufebene.
# SSIL und SSR benötigen dagegen die Materialnormalen und die Rauheit.
# Bei deaktiviertem SSAO gibt es ohnehin keine solche Doppelarbeit.
func _depth_profile() -> void:
    if not is_inside_tree() or not RenderingServer.get_rendering_device():
        return
    var env:=get_world_3d().environment
    var split:=env!=null and env.ssao_enabled and not env.ssr_enabled and not env.ssil_enabled
    if split==_split_depth:
        return
    if not _color_shader:
        _color_shader=Shader.new()
        _color_shader.code="#define BODENZEIT_FARBE\n"+GroundShader.code
        _depth_material=ShaderMaterial.new()
        _depth_material.shader=DepthShader
    for surface: ShaderMaterial in [_terrain,_south]:
        surface.shader=_color_shader if split else GroundShader
        # Forward+ sortiert depth_draw_never mit den transparenten Flächen.
        # Erst den Belag zeichnen, dann die Schatten von Schuhen, Rädern
        # und Fahrzeugen sowie Wasserspuren und sämtliche Glasscheiben.
        surface.render_priority=Material.RENDER_PRIORITY_MIN if split else 0
        surface.next_pass=_depth_material if split else null
    _split_depth=split

func _extension() -> void:
    # Unveränderte OSM-Belegung in RG, getrennte Richtungsfahrbahnen in BA.
    _woods=Packed.image(ROOT+"belag-wege.png")
    _south=_terrain.duplicate(false)
    var extent:=Vector4(SOUTH.position.x,SOUTH.position.y,SOUTH.size.x,SOUTH.size.y)
    _south.set_shader_parameter("world_area",extent)
    _south.set_shader_parameter("play_area",extent)
    _south.set_shader_parameter("district",ImageTexture.create_from_image(_woods))
    _south.set_shader_parameter("road_profile",Packed.texture(ROOT+"belag-sued.png",0,false))
    _south.set_shader_parameter("woodland",true)
    _south.set_shader_parameter("ortho",Packed.texture(ROOT+"wald.jpg"))
    var ground:=PlaneMesh.new()
    ground.size=SOUTH.size
    ground.subdivide_width=31
    ground.subdivide_depth=39
    var field:=MeshInstance3D.new()
    field.layers=SURFACE_LAYER
    field.mesh=ground
    field.material_override=_south
    field.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    var center:=SOUTH.get_center()
    field.position=Vector3(center.x,0.,center.y)
    add_child(field)
    var body:=StaticBody3D.new()
    var box:=CollisionShape3D.new()
    var shape:=BoxShape3D.new()
    shape.size=Vector3(SOUTH.size.x,.4,SOUTH.size.y)
    box.shape=shape
    body.position=field.position-Vector3.UP*.2
    body.add_child(box)
    add_child(body)

func _detail_material(kind: String) -> ShaderMaterial:
    var mat := ShaderMaterial.new()
    if kind == "curb":
        mat.shader = CurbShader
        mat.set_shader_parameter("mineral", _terrain.get_shader_parameter("sidewalk"))
        mat.set_shader_parameter("chips", _terrain.get_shader_parameter("asphalt_n"))
    else:
        if kind == "paint":
            mat.shader = PaintShader
        else:
            mat.shader = IronShader
            mat.set_shader_parameter("is_grate", kind == "grate")
        mat.set_shader_parameter("grain_map", _terrain.get_shader_parameter("asphalt_n"))
    mat.set_shader_parameter("stain_map", _terrain.get_shader_parameter("relief"))
    _materials.append(mat)
    return mat

# Die Parkwinkel folgen denselben geprüften Längsparkplätzen wie der
# Verkehr. Auch wenn ein Auto wegfährt, bleibt seine Markierung sichtbar.
func _parking() -> Dictionary:
    var paint := {}
    const NETWORK := "res://content/verkehr/netz.cars"
    if not FileAccess.file_exists(NETWORK):
        return paint
    var cars := Packed.new(NETWORK)
    for spot in cars.header.parked:
        var center := Vector2(spot.x,spot.z)
        var along := Vector2(sin(spot.yaw),cos(spot.yaw))
        var inside := Vector2(along.y,-along.x)
        var tile := (center/128.).floor()*128.+Vector2(64.,64.)
        var marks: PackedFloat32Array = paint.get(tile,PackedFloat32Array())
        var seed := fposmod(center.x*1.73+center.y*.77,1.)
        for side: float in [-1.,1.]:
            var corner := center+along*(2.84*side)+inside*1.06
            if surface_at(Vector3(corner.x,0.,corner.y))!="asphalt":
                continue
            # Zwei nicht überlappende Striche je Ecke, im Instanzformat
            # der übrigen Fahrbahnmarkierungen aus boden-profile.mjs.
            for axis: Vector2 in [along*side,inside]:
                var len_m := .63 if axis==inside else .78
                var pos := corner-tile-axis*(len_m*.5+(.05 if axis==inside else -.05))
                marks.append_array(PackedFloat32Array([
                    axis.x*len_m,0.,-axis.y*.1,pos.x,0.,1.,0.,.0035,
                    axis.y*len_m,0.,axis.x*.1,pos.y,seed,-1.,len_m,.1
                ]))
        if not marks.is_empty():
            paint[tile]=marks
    return paint

func _street() -> void:
    var stream := Packed.new(ROOT + "strassen.bin")
    for group in stream.header.groups:
        var kind: String = group.kind
        var arrays := []
        arrays.resize(Mesh.ARRAY_MAX)
        for field in [Mesh.ARRAY_VERTEX, Mesh.ARRAY_NORMAL, Mesh.ARRAY_TEX_UV, Mesh.ARRAY_INDEX]:
            arrays[field] = stream.next()
        var section:=Footprint.urban(kind,arrays[Mesh.ARRAY_VERTEX])
        var shape := ArrayMesh.new()
        shape.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
        shape.surface_set_material(0, _detail_material(kind))
        var detail := Node3D.new()
        detail.name = kind
        add_child(detail)
        var extra := _parking() if kind=="paint" else {}
        if kind=="paint" and not FileAccess.file_exists(ROOT+"strassenprofil.bin"):
            var woods:=Packed.new(ROOT+"wald.bin")
            for tile in woods.header.paint:
                extra[Vector2(tile[0],tile[1])]=woods.next()
        var chunks: Array = group.chunks.duplicate(true)
        for chunk in chunks:
            var tile_key := Vector2(chunk[0],chunk[1])
            if extra.has(tile_key):
                chunk.append(extra[tile_key])
                extra.erase(tile_key)
        for tile_key in extra:
            chunks.append([tile_key.x,tile_key.y,0,extra[tile_key]])
        for chunk in chunks:
            var data: PackedFloat32Array = stream.next() if chunk[2]>0 else PackedFloat32Array()
            if chunk.size()>3:
                data.append_array(chunk[3])
            var instances := MultiMesh.new()
            instances.mesh = shape
            instances.transform_format = MultiMesh.TRANSFORM_3D
            instances.use_custom_data = true
            instances.instance_count = data.size() >> 4
            instances.buffer = data
            if section:
                footprint.add(chunk,section,data)
            var tile := MultiMeshInstance3D.new()
            tile.multimesh = instances
            tile.position = Vector3(chunk[0], 0.0, chunk[1])
            tile.visibility_range_end = 210.0 if kind == "paint" else 148.0 if kind == "curb" else 122.0
            tile.visibility_range_end_margin = 11.0
            if kind != "curb":
                tile.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
            detail.add_child(tile)
    assert(stream.done())

func after_rain(on: bool) -> void:
    _aftermath=on
    if on:
        _wet=maxf(.79,_wet)
    else:
        _wet=.0

func set_ripples(points: PackedVector4Array) -> void:
    _terrain.set_shader_parameter("footsteps",points)
    _south.set_shader_parameter("footsteps",points)

func retained_water() -> float:
    return clampf(_wet,0.,1.)

func reflection_needed() -> bool:
    return _wet>.232

func set_reflection(image: Texture2D, projection: Projection, weight: float) -> void:
    if _image!=image:
        _image=image
        _terrain.set_shader_parameter("street_mirror",image)
        _south.set_shader_parameter("street_mirror",image)
    _south.set_shader_parameter("street_projection",projection)
    _south.set_shader_parameter("street_weight",weight)
    _terrain.set_shader_parameter("street_projection",projection)
    _terrain.set_shader_parameter("street_weight",weight)

func tick(dt: float, _camera_position: Vector3, player_position: Vector3, rain: float, daylight: float) -> void:
    _depth_profile()
    var rain_now := clampf(rain, 0.0, 1.0)
    # Beim Laden einer Regenszene darf der Boden bereits nass sein. Beim
    # Wetterwechsel beginnt der Regen schneller, als der Stein trocknet.
    if _wet < 0.0:
        _wet = rain_now
    # Beim Wechsel in eine Regenwetter-Vorgabe ist die sofortige Benetzung
    # vom langsameren Füllen und Verdunsten tiefer Mulden getrennt.
    _wet = maxf(_wet, rain_now * 0.71)
    if _aftermath:
        _wet=maxf(_wet,.748)
    _wet = move_toward(_wet, rain_now, dt * (0.32 if rain_now > _wet else 0.057))
    _terrain.set_shader_parameter("walker", player_position)
    _terrain.set_shader_parameter("wetness", _wet)
    _terrain.set_shader_parameter("rain", rain_now)
    _terrain.set_shader_parameter("daylight", clampf(daylight, 0.0, 1.0))
    _south.set_shader_parameter("walker",player_position)
    _south.set_shader_parameter("wetness",_wet)
    _south.set_shader_parameter("rain",rain_now)
    _south.set_shader_parameter("daylight",daylight)
    for mat in _materials:
        mat.set_shader_parameter("wetness", _wet)

## Unter einem Brückendeck ist "water" korrekt. An der Spielfigur haben
## die separat erkannten Brücken und Treppen Vorrang vor dieser Abfrage.
func has_opening(p: Vector3) -> bool:
    for poly in _openings:
        if Geometry2D.is_point_in_polygon(Vector2(p.x,p.z),poly):
            return true
    return false

# Die beiden Seitenstreifen liegen gedreht unter dem Nordstreifen. +1 ist
# jeweils ein echter Nachbarpixel über der Grenze für den linearen Filter.
func _outer_texel(p: Vector2) -> Vector2:
    if p.y<_area.position.y:
        return p-_world.position+Vector2.ONE
    var right:=p.x>=_area.end.x
    var x:=_area.end.x if right else _world.position.x
    return Vector2(p.y-_area.position.y+1.+(_area.size.y+2. if right else .0),
        p.x-x+_area.position.y-_world.position.y+3.)

func _linear_field(image: Image,texel: Vector2) -> Color:
    var xy:=texel-Vector2(.5,.5)
    var base:=Vector2i(xy.floor()).clamp(Vector2i.ZERO,image.get_size()-Vector2i(2,2))
    var f:=(xy-Vector2(base)).clamp(Vector2.ZERO,Vector2.ONE)
    var a:=image.get_pixelv(base).lerp(image.get_pixelv(base+Vector2i.RIGHT),f.x)
    var b:=image.get_pixelv(base+Vector2i.DOWN).lerp(image.get_pixelv(base+Vector2i.ONE),f.x)
    return a.lerp(b,f.y)

# Signed distance to the nearest kerb on the inner-city atlas. Negative
# values are on the carriageway. The taxi uses the same edge as the shader.
func kerb_distance(p: Vector3) -> float:
    var xz:=Vector2(p.x,p.z)
    if not _area.has_point(xz) or not _field:
        return -INF
    var field:=_linear_field(_field,(xz-_area.position)/_area.size*Vector2(_field.get_size()))
    return (field.r*255.-128.)/16.

func surface_at(p: Vector3) -> String:
    var xz := Vector2(p.x, p.z)
    if Geometry2D.is_point_in_polygon(xz, _main):
        for i in _islands.size():
            if Geometry2D.is_point_in_polygon(xz, _islands[i]):
                return "grass" if i == 0 else "sidewalk"
        return "water"
    if SOUTH.has_point(xz):
        var pixel:=Vector2i((xz-SOUTH.position)/SOUTH.size*Vector2(_woods.get_size()))
        var ground:=_woods.get_pixelv(pixel.clamp(Vector2i.ZERO,_woods.get_size()-Vector2i.ONE))
        if ground.r<.502:
            return "asphalt"
        return "gravel" if ground.g>.77 else ("grass" if ground.g>.46 else "sidewalk")
    var field: Color
    if _area.has_point(xz):
        field=_linear_field(_field,(xz-_area.position)/_area.size*Vector2(_field.get_size()))
    elif _world.has_point(xz):
        field=_linear_field(_edge,_outer_texel(xz))
        field.a=1.
    else:
        return "sidewalk"
    if field.r * 255.0 < 128.0:
        return "asphalt"
    if field.g > 0.393:
        return "grass" if field.g < 0.635 else "gravel"
    if p.x > 372.0 and p.x < 702.0 and p.z > -331.0 and p.z < -108.0:
        return "cobble"
    var bank := field.a * 15.0
    if bank < 13.7:
        return "cobble" if bank < 1.39 or bank > 5.89 else "sidewalk"
    if p.z < -550.0 and p.z > -742.0 and p.x > 210.0 and p.x < 853.0:
        return "sidewalk"
    return "cobble" if field.g > 0.126 else "sidewalk"
