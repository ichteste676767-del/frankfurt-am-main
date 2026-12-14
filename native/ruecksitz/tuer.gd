extends RefCounted
## Only the opening changes on the cab. The fleet still owns the other
## 98% of the body and all paint, wet glass and per-instance uniforms.
const Packed=preload("res://packed.gd")
const Car=preload("res://ruecksitz/wagen17.gd")
const FIELDS:=[Mesh.ARRAY_VERTEX,Mesh.ARRAY_NORMAL,Mesh.ARRAY_TEX_UV,Mesh.ARRAY_TEX_UV2,Mesh.ARRAY_COLOR]
var _hinge:=Vector3.ZERO
var _open:=ArrayMesh.new()
var _closed:=ArrayMesh.new()
var _leaf:=ArrayMesh.new()
var _pane:=ArrayMesh.new()
var _window: MeshInstance3D
var _stock: Mesh
var _door: MeshInstance3D

func _read(data: Packed) -> Array:
    var fields:=[]
    fields.resize(Mesh.ARRAY_MAX)
    for k: int in FIELDS: fields[k]=data.next()
    fields[Mesh.ARRAY_INDEX]=data.next()
    return fields

# The fleet's solid rear-view mirror is a separate island in its trim.
# Skip just its triangles on the two local shells. Keep the indices in
# the source order until *both* cuts have been applied.
func _mirror(src: Array) -> PackedInt32Array:
    var housing:=AABB(Vector3(-.097,1.269,.463),Vector3(.194,.071,.034))
    var points: PackedVector3Array=src[Mesh.ARRAY_VERTEX]
    var indices: PackedInt32Array=src[Mesh.ARRAY_INDEX]
    var skip:=PackedInt32Array()
    for i in range(0,indices.size(),3):
        if housing.has_point(points[indices[i]]) and housing.has_point(points[indices[i+1]]) and housing.has_point(points[indices[i+2]]):
            skip.append(i)
    return skip

func _cut(indices: PackedInt32Array,omit: PackedInt32Array) -> PackedInt32Array:
    var retained:=PackedInt32Array()
    var start:=0
    for offset in omit:
        if offset>start: retained.append_array(indices.slice(start,offset))
        start=offset+3
    retained.append_array(indices.slice(start))
    return retained

func _prepare() -> void:
    var patch:=Packed.new("res://content/ruecksitz/tuer.cars")
    var h: Array=patch.header.hinge
    _hinge=Vector3(h[0],h[1],h[2])
    for i in 2:
        var src:=_stock.surface_get_arrays(i)
        # Godot supplies generated tangents on readback. Regenerate them
        # for the new topology together with the cut edge.
        src[Mesh.ARRAY_TANGENT]=null
        var omit: PackedInt32Array=patch.next()
        var seal:=_read(patch)
        var first: int=src[Mesh.ARRAY_VERTEX].size()
        var edge: PackedInt32Array=seal[Mesh.ARRAY_INDEX]
        var indices: PackedInt32Array=src[Mesh.ARRAY_INDEX]
        if i==0:
            var old:=_mirror(src)
            src[Mesh.ARRAY_INDEX]=_cut(indices,old)
            omit.append_array(old)
            omit.sort()
        _closed.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,src)
        _closed.surface_set_material(i,_stock.surface_get_material(i))
        var retained:=_cut(indices,omit)
        for j in edge: retained.append(first+j)
        src[Mesh.ARRAY_INDEX]=retained
        for k: int in FIELDS: src[k].append_array(seal[k])
        _open.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,src)
        _open.surface_set_material(i,_stock.surface_get_material(i))
        var mesh:=_leaf if i==0 else _pane
        mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,_read(patch))
        mesh.surface_set_material(0,_stock.surface_get_material(i))
    assert(patch.done())

func close(car: Car) -> void:
    if is_instance_valid(_door):
        _door.hide()
        _door.queue_free()
    _door=null
    _window=null
    if car.body and car.body.mesh in [_open,_closed]:
        car.body.mesh=_stock

func set_angle(car: Car,radians: float,lowered: float) -> void:
    if car.level!=0 or not car.body:
        if _door: close(car)
        return
    if _open.get_surface_count()==0:
        _stock=car.body.mesh
        _prepare()
    if radians<=.0001 and lowered<.0001:
        if _door: close(car)
        if car.body.mesh!=_closed: car.body.mesh=_closed
        return
    if not is_instance_valid(_door):
        car.body.mesh=_open
        _door=MeshInstance3D.new()
        _door.name="Fondtür"
        _door.mesh=_leaf
        car.body.add_child(_door)
        _window=MeshInstance3D.new()
        _window.name="Seitenscheibe"
        _window.mesh=_pane
        _door.add_child(_window)
        for part: MeshInstance3D in [_door,_window]:
            part.set_instance_shader_parameter("paint",car.body.get_instance_shader_parameter("paint"))
            part.set_instance_shader_parameter("fade",1.)
    for part: MeshInstance3D in [_door,_window]:
        part.set_instance_shader_parameter("lights",car.shown_lights)
        part.set_instance_shader_parameter("suspension",car.shown_suspension)
    # The slanted glass descends along a curved guide into the door skin.
    var rim:=Vector3(-.669,1.378,-.616)
    var slide:=Basis(Vector3.BACK,.302*lowered)
    _window.transform=Transform3D(slide,rim-slide*rim+Vector3(-.177,-.438,.0)*lowered)
    _window.visible=lowered<.986
    var tilt:=Basis(Vector3.UP,radians)
    _door.transform=Transform3D(tilt,_hinge-tilt*_hinge)
