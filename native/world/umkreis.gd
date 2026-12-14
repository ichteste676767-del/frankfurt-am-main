extends Node3D
## Außerhalb des Innenstadtmodells. Pro Block bleibt die Silhouette im
## Speicher, Fassaden und genaue Dachlinien werden beim Annähern geladen.
## Ein unabhängiger Kollisionskörper bleibt bei beiden Ansichten gleich.
const Pack=preload("res://packed.gd")
const Props=preload("res://world/props.gd")
const ROOT:="res://content/umkreis/"
const LAYOUT:={"uv":true,"rgba":true}
const FULL_AT:=538.
const DROP_AT:=681.
const HALF_TILE:=130.
class Block:
    var wall: MeshInstance3D
    var shell: ArrayMesh
    var src: String
    var center: Vector2
    var near:=false
    var wanted:=false
    var order:=INF

var stats: Dictionary
var _tiles: Array[Block]=[]
var _queue: Array[Block]=[]
var _mat:=ShaderMaterial.new()
var _last:=Vector2.INF
var _wet_day:=Vector2.INF
var _job:=-1
var _current: Block
var _result: Array=[]
var _above:=false
var full_count:=0

func setup() -> void:
    if not stats.is_empty() or OS.get_environment("ASTRA_NO_UMKREIS")=="1":
        return
    var houses:=get_node_or_null("../hauser")
    if not houses:
        return
    _mat.shader=preload("res://world/umkreis.gdshader")
    for channel in ["facades","layout_map","weathering"]:
        _mat.set_shader_parameter(channel,houses.texture_atlas(channel))
    var file:=Pack.new(ROOT+"viertel.pack")
    stats=file.header.stats
    for row in file.header.rows:
        var item:=MeshInstance3D.new()
        item.name="Kataster_%d_%d_%d" % [row.x,row.z,get_child_count()]
        item.position=Vector3(row.x,0.,row.z)
        item.mesh=Props.mesh(file,LAYOUT)
        item.material_override=_mat
        item.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
        item.visibility_range_end=3250. if row.h>=43. else 1550.
        item.visibility_range_end_margin=75.
        add_child(item)
        if row.filename!="":
            var b:=Block.new()
            b.wall=item
            b.shell=item.mesh
            b.center=Vector2(row.x,row.z)
            b.src=ROOT+row.filename
            _tiles.append(b)
        if int(row.collision)>0:
            var body:=Props.wall(self)
            body.position=item.position
            var shape:=ConcavePolygonShape3D.new()
            shape.backface_collision=true
            shape.set_faces(file.next())
            Props.shape(body,shape,Vector3.ZERO)
    assert(file.done())

# No renderer handles, scene objects, or shared mutable geometry on the job.
static func _decode(src: String,out: Array) -> void:
    var data:=Pack.new(src)
    var arrays: Array=[]
    arrays.resize(Mesh.ARRAY_MAX)
    for k in [Mesh.ARRAY_VERTEX,Mesh.ARRAY_NORMAL,Mesh.ARRAY_TEX_UV,Mesh.ARRAY_COLOR,Mesh.ARRAY_INDEX]:
        arrays[k]=data.next()
    assert(data.done())
    out.append(arrays)

func _select(eye: Vector2,above: bool) -> void:
    _last=eye
    _above=above
    _queue.clear()
    for b in _tiles:
        var edge:=((eye-b.center).abs()-Vector2.ONE*HALF_TILE).max(Vector2.ZERO)
        b.order=edge.length_squared()
        var reach:=DROP_AT if b.near else FULL_AT
        b.wanted=not above and b.order<reach*reach
        if b.wanted and not b.near and b!=_current:
            _queue.append(b)
        if not b.wanted and b.near:
            b.wall.mesh=b.shell
            b.wall.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
            b.near=false
            full_count-=1
    _queue.sort_custom(func(a: Block,b: Block): return a.order>b.order)

func _stream() -> void:
    if _job>=0:
        if not WorkerThreadPool.is_task_completed(_job):
            return
        WorkerThreadPool.wait_for_task_completion(_job)
        _job=-1
        if _current.wanted and not _result.is_empty():
            var mesh:=ArrayMesh.new()
            mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,_result[0])
            _current.wall.mesh=mesh
            _current.wall.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_ON
            _current.near=true
            full_count+=1
        _result.clear()
        _current=null
    if not _queue.is_empty():
        _current=_queue.pop_back()
        _job=WorkerThreadPool.add_task(_decode.bind(_current.src,_result),false,"Frankfurt Stadtrand")

func tick(_dt: float,cam: Vector3,_player: Vector3,rain: float,daylight: float) -> void:
    if stats.is_empty():
        return
    var climate:=Vector2(rain,daylight)
    if _wet_day.distance_squared_to(climate)>.000001:
        _mat.set_shader_parameter("wet_day",climate)
        _wet_day=climate
    var eye:=Vector2(cam.x,cam.z)
    if eye.distance_squared_to(_last)>484. or _above!=(cam.y>104.):
        _select(eye,cam.y>104.)
    if _job>=0 or not _queue.is_empty():
        _stream()

func _exit_tree() -> void:
    if _job>=0:
        WorkerThreadPool.wait_for_task_completion(_job)
        _job=-1
    _result.clear()
    _queue.clear()
    _current=null
