extends Node3D
## Optionaler Datensatz für den bestehenden Main. Brücken, Kräne und
## Beschläge nutzen den Wasserspiegel des einzigen Main-Gitters.
const Pack=preload("res://packed.gd")
const ROOT:="res://content/osthafen/"
const FILES:=["main.json","boden.bin","banks.bin","flow.png","kai.bin","plan.png"]
const COLORS:=[Color("ffdaa2"),Color("56ffc0"),Color("ff4634"),Color("ffae61")]
const RANGES:=[10.4,6.8,6.8,5.1]
const POWER:=[2.5,1.56,1.3,1.47]
static var active:=_available()

var _paint:=ShaderMaterial.new()
var _climate:=Vector2(-1.,-1.)
var _sources:=PackedVector4Array()
var _lamps: Array[OmniLight3D]=[]
var _eye:=Vector3.INF
var _plain_day:=true
var spans: Array=[]

static func _available() -> bool:
    if OS.get_environment("ASTRA_NO_OSTHAFEN")=="1" or not FileAccess.file_exists(ROOT+"ready.json"):
        return false
    var data: Variant=JSON.parse_string(FileAccess.get_file_as_string(ROOT+"ready.json"))
    if not data is Dictionary or data.get("version")!=1:
        return false
    for part in FILES:
        if not FileAccess.file_exists(ROOT+part):
            return false
    return true

static func file(original: String) -> String:
    return ROOT+original.get_file() if active else original

func setup(grain: Texture2D) -> Array:
    var pack:=Pack.new(ROOT+"kai.bin")
    var h:=pack.header
    spans=h.spans
    _paint.shader=preload("res://river/osthafen.gdshader")
    _paint.set_shader_parameter("grain",grain)
    for record in h.chunks:
        var arrays: Array=[]
        arrays.resize(Mesh.ARRAY_MAX)
        for key in [Mesh.ARRAY_VERTEX,Mesh.ARRAY_NORMAL,Mesh.ARRAY_TEX_UV,Mesh.ARRAY_COLOR,Mesh.ARRAY_INDEX]:
            arrays[key]=pack.next()
        var mesh:=ArrayMesh.new()
        mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
        var part:=MeshInstance3D.new()
        part.name=record.name
        part.mesh=mesh
        part.material_override=_paint
        part.visibility_range_end=196. if record.detail else 1820.
        part.visibility_range_end_margin=12. if record.detail else 54.
        if record.detail:
            part.layers=1<<16
            part.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
        add_child(part)
    var body:=StaticBody3D.new()
    body.name="Brücken und Fender"
    body.collision_layer=1
    body.collision_mask=1
    var solid:=ConcavePolygonShape3D.new()
    solid.backface_collision=true
    solid.set_faces(pack.next())
    assert(pack.done())
    var shape:=CollisionShape3D.new()
    shape.shape=solid
    body.add_child(shape)
    add_child(body)
    for row in h.lights:
        var p: Array=row[0]
        _sources.append(Vector4(p[0],p[1],p[2],row[1]))
    # Four short-range lights shared between the bridge spans and ladders.
    # Their emissive housings remain visible beyond the range of direct light.
    for i in 4:
        var lamp:=OmniLight3D.new()
        lamp.shadow_enabled=false
        lamp.light_specular=.61
        lamp.hide()
        add_child(lamp)
        _lamps.append(lamp)
    return h.exits

func tick(eye: Vector3,rain: float,day: float) -> void:
    var state:=Vector2(rain,day)
    var change:=state!=_climate
    if change:
        _paint.set_shader_parameter("climate",state)
        _climate=state
    var night:=1.-smoothstep(.17,.91,day)
    if night<.015 or eye.x<2060. or eye.z< -325. or eye.z>405. or eye.y>74.:
        if not _plain_day:
            for lamp in _lamps:
                lamp.hide()
            _plain_day=true
        return
    if not _plain_day and not change and _eye.distance_squared_to(eye)<2.25:
        return
    _plain_day=false
    _eye=eye
    var closest: Array[Vector4]=[]
    var dist: Array[float]=[]
    for s in _sources:
        var d:=eye.distance_squared_to(Vector3(s.x,s.y,s.z))
        if d>68.*68.:
            continue
        var k:=dist.bsearch(d)
        if k>=_lamps.size():
            continue
        dist.insert(k,d)
        closest.insert(k,s)
        if closest.size()>_lamps.size():
            closest.pop_back()
            dist.pop_back()
    for i in _lamps.size():
        var lamp:=_lamps[i]
        lamp.visible=i<closest.size()
        if lamp.visible:
            var s:=closest[i]
            var kind:=int(s.w)
            lamp.position=Vector3(s.x,s.y,s.z)
            lamp.light_color=COLORS[kind]
            lamp.omni_range=RANGES[kind]
            lamp.light_energy=POWER[kind]*night*(1.-smoothstep(42.,68.,sqrt(dist[i])))
