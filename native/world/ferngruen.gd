extends RefCounted
## Editorfrei vorbereitete Fernansichten der 16 Baumformen. Ein Material
## und ein Mesh für alle Standorte. Keine zusätzlichen Schattenkameras.
const Pack=preload("res://packed.gd")
const ROOT:="res://content/ferngruen/"
const TREE_SHADER=preload("res://world/ferngruen.gdshader")
const CELL:=448.
const END:=1980.
const PAD:=26.

var enabled:=false
var forms:=PackedColorArray()
var mesh: QuadMesh
var border: Pack
var _tiles: Array[MultiMeshInstance3D]=[]
var _long_shadows:=false

func setup(forest: Node3D) -> void:
    if OS.get_environment("ASTRA_NO_FERNGRUEN")=="1" or not FileAccess.file_exists(ROOT+"arten.bin"):
        return
    var source:=FileAccess.open(ROOT+"arten.bin",FileAccess.READ)
    var n:=source.get_32()
    var header: Dictionary=JSON.parse_string(source.get_buffer(n).get_string_from_utf8())
    assert(header.version==1 and header.count==384 and header.trees.size()==16)
    var stride:=int(header.stride)
    var count:=int(header.count)
    var pixels:=source.get_buffer(source.get_length()-source.get_position()).decompress(stride*count,FileAccess.COMPRESSION_ZSTD)
    assert(pixels.size()==stride*count)
    var views: Array[Image]=[]
    for i in count:
        var pic:=Image.create_from_data(header.width,header.height,true,Image.FORMAT_RGBA8,pixels.slice(i*stride,(i+1)*stride))
        views.append(pic)
    var crowns:=Texture2DArray.new()
    if crowns.create_from_images(views)!=OK:
        push_warning("Keine Texturgruppe für die Fernkronen. Nutze das räumliche Ersatzmodell.")
        return
    for i in header.trees.size():
        var spec: Array=header.trees[i]
        forms.append(Color(spec[0],spec[1],spec[2],i+spec[3]*.5))
    var material:=ShaderMaterial.new()
    material.shader=TREE_SHADER
    material.set_shader_parameter("crowns",crowns)
    forest._materials.ferngruen=material
    forest._leaf_materials.append(material)
    mesh=QuadMesh.new()
    mesh.size=Vector2.ONE
    mesh.material=material
    forest._meshes.ferngruen=mesh
    forest.stats.fern_atlas=pixels.size()
    enabled=true
    if FileAccess.file_exists(ROOT+"haine.bin"):
        border=Pack.new(ROOT+"haine.bin")

func fringe(forest: Node3D,points: PackedVector4Array,properties: PackedVector4Array) -> void:
    if not border:
        return
    # Weitere, im Gelände verortete Kronen haben im Nahbereich dieselben
    # räumlichen Stufen wie die Stadtbäume. Die Gehflächen bleiben frei.
    var sites: PackedVector4Array=border.next()
    var sizes: PackedVector4Array=border.next()
    assert(sites.size()==sizes.size() and sites.size()==int(border.header.count))
    points.append_array(sites)
    properties.append_array(sizes)
    forest.stats.fern_edge=sites.size()
    forest.stats.fern_groves=int(border.header.distant)
    for cell in border.header.cells:
        var buffer: PackedFloat32Array=border.next()
        var data:=MultiMesh.new()
        data.transform_format=MultiMesh.TRANSFORM_3D
        data.use_custom_data=true
        data.mesh=mesh
        data.instance_count=buffer.size()>>4
        data.buffer=buffer
        var item:=MultiMeshInstance3D.new()
        item.name="Baumsaum_%s_%s"%[cell[0],cell[1]]
        item.multimesh=data
        item.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
        forest.add_child(item)
        bound(item,cell[0],cell[1],border.header.step)
    assert(border.done())
    border=null

func bound(item: MultiMeshInstance3D,x: int,z: int,step:=CELL) -> void:
    if step==CELL:
        _tiles.append(item)
    item.gi_mode=GeometryInstance3D.GI_MODE_DISABLED
    item.visibility_range_end=END+step*.708+PAD+17.
    item.visibility_range_end_margin=12.
    item.multimesh.custom_aabb=AABB(Vector3(x*step-PAD,-12.,z*step-PAD),Vector3(step+PAD*2.,54.,step+PAD*2.))

func tower_shadows(sun: DirectionalLight3D) -> void:
    # Nur vom Aussichtsturm reichen die vorhandenen Sonnenkaskaden
    # weit über die 3D-Bäume hinaus. Der Horizont selbst wirft nie Schatten.
    var show:=sun.directional_shadow_max_distance>=300. and sun.shadow_enabled and sun.visible and sun.light_energy>.2
    if show==_long_shadows:
        return
    _long_shadows=show
    var mode:=GeometryInstance3D.SHADOW_CASTING_SETTING_ON if show else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    for item in _tiles:
        item.cast_shadow=mode
