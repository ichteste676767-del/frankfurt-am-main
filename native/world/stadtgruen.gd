extends RefCounted
## Unterwuchs der Außenbezirke und Bepflanzung der vorhandenen Baumroste.
## Unveränderliche Felder im Archiv, ein zusammenhängender Puffer pro Art.
const Packed = preload("res://packed.gd")
const Props = preload("res://world/props.gd")
const PlantShader = preload("res://world/stadtgruen.gdshader")
const Detail = preload("res://fx/mirror.gd").FINE_DETAIL
const FILE = "res://content/baum/stadtgruen.bin"
const STEP = 5.0

class Layer:
    var offsets: PackedInt32Array
    var grid: Rect2i
    var transforms: PackedFloat32Array
    var instances: MultiMesh
    var material: ShaderMaterial
    var cell: float
    var far: float
    var triangles: int
    var soft: bool

    func select(eye: Vector3) -> void:
        # Die nächste Auswahl erfolgt nach fünf Metern in beliebiger
        # Richtung. Schon jetzt den kompletten Bereich bis dahin halten.
        var radius := far+STEP+.01
        var reach := radius*radius-eye.y*eye.y
        if reach <= .0:
            instances.visible_instance_count=0
            return
        var limit := sqrt(reach)
        var data := PackedFloat32Array()
        var first:=maxi(grid.position.y,floori((eye.z-limit)/cell))
        var end:=mini(grid.end.y,floori((eye.z+limit)/cell)+1)
        for j in range(first,end):
            var dz:=eye.z-clampf(eye.z,j*cell,(j+1)*cell)
            var w:=sqrt(maxf(.0,reach-dz*dz))
            var left:=maxi(grid.position.x,floori((eye.x-w)/cell))
            var right:=mini(grid.end.x,floori((eye.x+w)/cell)+1)
            if left>=right:
                continue
            var row:=(j-grid.position.y)*grid.size.x-grid.position.x
            var a:=offsets[row+left]
            var b:=offsets[row+right]
            if b>a:
                data.append_array(transforms.slice(a,b))
        var count := floori(data.size()/12.)
        if count>instances.instance_count:
            instances.instance_count=nearest_po2(count)
        if count>0:
            data.resize(instances.instance_count*12)
            instances.buffer=data
            var half:=limit+cell+5.
            instances.custom_aabb=AABB(Vector3(eye.x-half,-.3,eye.z-half),Vector3(half*2.,12.,half*2.))
        instances.visible_instance_count=count

var _layers: Array[Layer]=[]
var flexible: Array[ShaderMaterial]=[]
var pruned: Dictionary[Vector2,int]={}
var _eye:=Vector3.INF
var _walker:=Vector3.INF

func read_transitions(data: Packed) -> Dictionary:
    var moves: Dictionary
    for key in data.header.moves:
        var sprigs: PackedInt32Array=data.next()
        var blades: PackedInt32Array=data.next()
        moves[key]={"sprigs":sprigs.to_byte_array(),"blades":blades.to_byte_array()}
    return moves

func setup(forest: Node3D, data: Packed) -> void:
    for entry in data.header.pruned:
        pruned[Vector2(entry[0],entry[1])]=int(entry[2])
    forest.stats.zeil=pruned.size()
    var total:=0
    for row in data.header.layers:
        var layer:=Layer.new()
        layer.cell=row.cell
        layer.far=row.end
        layer.triangles=row.triangles
        var wood: bool=row.key in ["strauch","hain","hecke","ahorn"]
        layer.soft=not wood and row.key!="streu" and row.key!="scheibe"
        var material:=ShaderMaterial.new()
        material.shader=PlantShader
        material.set_shader_parameter("pigment",forest._texture(row.texture))
        material.set_shader_parameter("distance_band",Vector2(row.start,row.end))
        material.set_shader_parameter("wood",wood)
        material.set_shader_parameter("litter",row.key=="streu")
        material.set_shader_parameter("collar",row.key=="scheibe")
        forest._materials["stadtgruen_"+row.key]=material
        layer.material=material
        if layer.soft:
            flexible.append(material)
        var geometry:=Props.mesh(data,{"uv":true,"rgba":true})
        geometry.surface_set_material(0,material)
        layer.grid=Rect2i(row.x0,row.z0,row.stride,row.rows)
        layer.offsets=data.next()
        assert(layer.offsets.size()==layer.grid.get_area()+1)
        layer.transforms=data.next()
        assert(layer.transforms.size()==row.count*12)
        total+=int(row.count)
        layer.instances=MultiMesh.new()
        layer.instances.transform_format=MultiMesh.TRANSFORM_3D
        layer.instances.mesh=geometry
        var item:=MultiMeshInstance3D.new()
        item.name="Stadtgruen_"+row.key
        item.multimesh=layer.instances
        item.layers=Detail
        item.gi_mode=GeometryInstance3D.GI_MODE_DISABLED
        if not wood:
            item.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
        forest.add_child(item)
        _layers.append(layer)
    assert(data.done())
    forest.stats.stadtgruen=total

func tick(eye: Vector3, walker: Vector3) -> void:
    if _eye.distance_squared_to(eye)>STEP*STEP:
        _eye=eye
        for layer in _layers:
            layer.select(eye)
    if _walker.distance_squared_to(walker)>.0016:
        _walker=walker
        for material in flexible:
            material.set_shader_parameter("walker",walker)
