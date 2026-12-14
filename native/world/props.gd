extends RefCounted

const Packed = preload("res://packed.gd")
const FORMATS = [Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT, Mesh.ARRAY_FORMAT_CUSTOM1_SHIFT, Mesh.ARRAY_FORMAT_CUSTOM2_SHIFT, Mesh.ARRAY_FORMAT_CUSTOM3_SHIFT]

static func mesh(data, s: Dictionary) -> ArrayMesh:
    return upload(decode(data,s))

# CPU-only stage. Large interiors can unpack the arrays on the worker
# pool before the main thread builds one rendering resource at a time.
static func decode(data, s: Dictionary) -> Array:
    var geo := []
    geo.resize(Mesh.ARRAY_MAX)
    geo[Mesh.ARRAY_VERTEX] = data.next()
    geo[Mesh.ARRAY_NORMAL] = data.next()
    if s.uv:
        geo[Mesh.ARRAY_TEX_UV] = data.next()
    if s.rgba:
        geo[Mesh.ARRAY_COLOR] = data.next()
    geo[Mesh.ARRAY_INDEX] = data.next()
    var flags := 0
    var extra: Array = s.get("custom",[])
    for j in extra.size():
        geo[Mesh.ARRAY_CUSTOM0+j] = data.next()
        flags |= Mesh.ARRAY_CUSTOM_RGBA_FLOAT << FORMATS[j]
    return [geo,flags]

static func upload(batch: Array) -> ArrayMesh:
    var obj := ArrayMesh.new()
    obj.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,batch[0],[],{},batch[1])
    return obj

static func container(root: Node3D,h: Dictionary) -> Node3D:
    var group := Node3D.new()
    group.name = h.id
    root.add_child(group)
    group.position = Vector3(h.origin[0],0.,h.origin[1])
    group.set_meta("details",h)
    return group

static func part(group: Node3D,s: Dictionary,surface: ArrayMesh,material: Material) -> void:
    var item := MeshInstance3D.new()
    item.name = str(s.key)
    item.mesh = surface
    item.material_override = material
    item.visibility_range_end = s.distance
    item.visibility_range_end_margin = minf(12.,s.distance*.14)
    item.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if s.get("shadow",not (s.key in ["glass","water","lamp","asphalt"] or s.get("detail",false))) else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    group.add_child(item)

static func build(root: Node3D,path: String,material_for: Callable,collision := true) -> Node3D:
    var data := Packed.new(path)
    var h := data.header
    var group := container(root,h)
    for s in h.surfaces:
        part(group,s,mesh(data,s),material_for.call(s))
    if h.count > 0:
        var faces: PackedVector3Array = data.next()
        if collision:
            var body := wall(group)
            var tri := ConcavePolygonShape3D.new()
            tri.backface_collision = true
            tri.set_faces(faces)
            shape(body,tri,Vector3.ZERO)
    assert(data.done())
    return group

static func wall(parent: Node3D) -> StaticBody3D:
    var body := StaticBody3D.new()
    body.collision_layer = 1
    body.collision_mask = 1
    parent.add_child(body)
    return body

static func shape(body: PhysicsBody3D,geom: Shape3D,where: Vector3,yaw := .0) -> CollisionShape3D:
    var obj := CollisionShape3D.new()
    obj.shape = geom
    obj.position = where
    obj.rotation.y = yaw
    body.add_child(obj)
    return obj

static func box(body: PhysicsBody3D,at: Vector3,size: Vector3,yaw := .0) -> CollisionShape3D:
    var geo := BoxShape3D.new()
    geo.size = size
    return shape(body,geo,at,yaw)

static func box_mesh(parent: Node3D,p: Vector3,size: Vector3,material: Material,yaw := .0) -> MeshInstance3D:
    var cuboid := BoxMesh.new()
    cuboid.size = size
    var item := MeshInstance3D.new()
    item.position = p
    item.rotation.y = yaw
    item.mesh = cuboid
    item.material_override = material
    parent.add_child(item)
    return item
