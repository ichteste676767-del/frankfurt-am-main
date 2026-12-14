extends RefCounted
## The bike places the eyes behind the outstretched hands. Keep the
## original skinned fingers, forearms, sleeve material and trouser legs.
## A separate index list excludes the back of the rider's own head only
## for this camera. The complete figure stays visible in street mirrors.
const Body=preload("res://play/player.gd")
var _source:MeshInstance3D
var _arms:MeshInstance3D
var _cache:={}
var _rider
var _mask:=0
var _show:=false

func _mesh(human,original:ArrayMesh) -> ArrayMesh:
    if _cache.has(human.person_id): return _cache[human.person_id]
    var arrays:=original.surface_get_arrays(0)
    var bones:PackedInt32Array=arrays[Mesh.ARRAY_BONES]
    var weights:PackedFloat32Array=arrays[Mesh.ARRAY_WEIGHTS]
    var indices:PackedInt32Array=arrays[Mesh.ARRAY_INDEX]
    var count:int=arrays[Mesh.ARRAY_VERTEX].size()
    var allowed:=PackedByteArray()
    allowed.resize(human.model.bones.size())
    for side in ["Left","Right"]:
        for name_ in ["ForeArm","Hand","UpLeg","Leg","Foot","ToeBase"]:
            var index:int=human.slots.get(side+name_,-1)
            if index!=-1: allowed[index]=1
        # Drop the near shoulder, which would cross the eye plane.
    var use:=PackedByteArray()
    use.resize(count)
    var per:=bones.size()/count
    for i in count:
        var w:=.0
        for j in per:
            var k:=i*per+j
            if weights[k]>.0 and allowed[bones[k]]: w+=weights[k]
        use[i]=1 if w>.19 else 0
    var subset:=PackedInt32Array()
    subset.resize(indices.size())
    var end:=0
    for i in range(0,indices.size(),3):
        if not (use[indices[i]] and use[indices[i+1]] and use[indices[i+2]]): continue
        subset[end]=indices[i]
        subset[end+1]=indices[i+1]
        subset[end+2]=indices[i+2]
        end+=3
    subset.resize(end)
    var surface:=ArrayMesh.new()
    arrays[Mesh.ARRAY_INDEX]=subset
    surface.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays,[],{},original.surface_get_format(0))
    surface.surface_set_material(0,original.surface_get_material(0))
    _cache[human.person_id]=surface
    return surface

func update(rider,on:bool) -> void:
    if on==_show and (not on or _rider==rider):
        return
    release()
    if not on: return
    _rider=rider
    _source=rider.parts.body
    _mask=_source.layers
    _source.layers=Body.PLAYER_LAYER
    _arms=MeshInstance3D.new()
    _arms.name="Ärmel"
    _arms.mesh=_mesh(rider,_source.mesh)
    _arms.skeleton=NodePath()
    _arms.layers=Body.BODY_LAYER
    _arms.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    _arms.material_override=_source.material_override
    _arms.custom_aabb=_source.custom_aabb
    rider.add_child(_arms)
    RenderingServer.instance_attach_skeleton(_arms.get_instance(),rider.skeleton)
    for param in [&"top_tint",&"bottom_tint",&"wet"]:
        var value:Variant=_source.get_instance_shader_parameter(param)
        if value!=null: _arms.set_instance_shader_parameter(param,value)
    _show=true

func release() -> void:
    if is_instance_valid(_source): _source.layers=_mask
    if is_instance_valid(_arms):
        RenderingServer.instance_attach_skeleton(_arms.get_instance(),RID())
        _arms.hide()
        _arms.queue_free()
    _show=false
    _arms=null
    _rider=null
    _source=null
