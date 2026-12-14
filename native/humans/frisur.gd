extends RefCounted

## Offline combs from tools/native/frisur.mjs. A cut belongs to the actor
## wearing it. Never mutate a shared model, material or skeleton in place.
const Pack=preload("res://packed.gd")
const Motion=preload("res://humans/frisurbewegung.gd")
const Cloth=preload("res://humans/stoff_lod.gd")
const ROOT="res://content/people/frisur/"
const CUTS={
    "kaan":["Taper Fade","Seitenscheitel","Locken","Kurzschnitt"],
    "jessi":["Hoher Dutt","Pferdeschwanz","Flechtzopf","Tiefer Knoten"]
}
const HAIR=[Mesh.ARRAY_VERTEX,Mesh.ARRAY_NORMAL,Mesh.ARRAY_COLOR,Mesh.ARRAY_INDEX,
        Mesh.ARRAY_BONES,Mesh.ARRAY_WEIGHTS,Mesh.ARRAY_CUSTOM0,Mesh.ARRAY_CUSTOM1]
const FLOATS=(Mesh.ARRAY_CUSTOM_RGBA_FLOAT<<Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT) | (Mesh.ARRAY_CUSTOM_RGBA_FLOAT<<Mesh.ARRAY_FORMAT_CUSTOM1_SHIFT)

static func names(id: String) -> PackedStringArray:
    return PackedStringArray(CUTS.get(id,[]))

# The back of the head is part of 'body', the front of the quiff part of
# 'face'. 'crown' is the hand atlas. Refit only the stationary scalp points
# in rest space, leaving everything below the hairline, bone weights, UVs,
# fabric LODs, shadows and the absolute facial animation targets intact.
static func _scalp(model,part: String,source: Pack) -> ArrayMesh:
    var original: ArrayMesh=model.meshes[part]
    var ids: PackedInt32Array=source.next()
    var p: PackedVector3Array=source.next()
    var n: PackedVector3Array=source.next()
    if ids.is_empty() or ids.size()!=p.size() or ids.size()!=n.size():
        return null
    var a:=original.surface_get_arrays(0)
    var shapes:=original.surface_get_blend_shape_arrays(0)
    var mesh:=ArrayMesh.new()
    mesh.blend_shape_mode=original.blend_shape_mode
    for i in shapes.size():
        mesh.add_blend_shape(original.get_blend_shape_name(i))
    var all: Array=[a]
    all.append_array(shapes)
    for target in all:
        var position: PackedVector3Array=target[Mesh.ARRAY_VERTEX]
        var normal: PackedVector3Array=target[Mesh.ARRAY_NORMAL]
        if ids[-1]>=position.size() or ids[0]<0:
            return null
        for i in ids.size():
            position[ids[i]]=p[i]
            normal[ids[i]]=n[i]
    var lods:=Cloth.levels(part,model.info)
    mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,a,shapes,lods,original.surface_get_format(0))
    mesh.surface_set_material(0,model.materials[part])
    return mesh

static func _build(model,look: int) -> Dictionary:
    var id: String=model.info.n
    var path:=ROOT+id+"_"+str(look)+".form"
    if not FileAccess.file_exists(path):
        return {}
    var pack:=Pack.new(path)
    var h:=pack.header
    var inputs: Dictionary=model.info.surfaces
    if h.get("version")!=1 or h.get("id")!=id or h.get("look")!=look or h.get("body")!=inputs.body.length or h.get("face")!=inputs.face.length or h.get("hair")!=inputs.hair.length:
        return {}
    var parts:={}
    for part in ["body","face"]:
        if part in h.get("patch",[]):
            var key: String=part+"_"+str(h.fit)
            if not model.salon.has(key):
                var change:=_scalp(model,part,pack)
                if not change:
                    return {}
                model.salon[key]=change
            else:
                pack.skip(3)
            parts[part]=model.salon[key]
    var arrays:=[]
    arrays.resize(Mesh.ARRAY_MAX)
    for channel in HAIR:
        arrays[channel]=pack.next()
    if not pack.done() or arrays[Mesh.ARRAY_VERTEX].size()!=int(h.points):
        return {}
    arrays[Mesh.ARRAY_TANGENT]=arrays[Mesh.ARRAY_CUSTOM1]
    var hair:=ArrayMesh.new()
    hair.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays,[],{},FLOATS)
    hair.surface_set_material(0,model.materials.hair)
    parts.hair=hair
    if h.get("path",[]).size()==8:
        var rest:=PackedVector3Array()
        for v in h.path:
            rest.append(Vector3(v[0],v[1],v[2]))
        parts.rest=rest
    return parts

static func apply(actor,look: int) -> bool:
    if not is_instance_valid(actor) or not "person_id" in actor or look<0 or look>=names(actor.person_id).size():
        return false
    var model=actor.model
    if not model or not actor.parts.has("hair"):
        return false
    if not model.salon.has(look):
        var built:=_build(model,look)
        if built.is_empty() and look!=0:
            return false
        model.salon[look]=built
    var parts: Dictionary=model.salon[look]
    var changed:=false
    for part in ["body","face","hair"]:
        var node: MeshInstance3D=actor.parts[part]
        var target: ArrayMesh=parts.get(part,model.meshes[part])
        if node.mesh==target:
            continue
        var pose:=PackedFloat32Array()
        for i in node.get_blend_shape_count():
            pose.push_back(node.get_blend_shape_value(i))
        node.mesh=target
        changed=true
        RenderingServer.instance_attach_skeleton(node.get_instance(),actor.skeleton)
        for i in pose.size():
            node.set_blend_shape_value(i,pose[i])
    if changed:
        actor.hair_motion=Motion.new(parts.rest,look==2) if parts.has("rest") else null
        if actor.hair_motion:
            actor.hair_motion.advance(actor,.0)
    return true
