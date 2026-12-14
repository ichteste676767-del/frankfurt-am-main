extends RefCounted

## Street people only. One selection at dress time and one hook for changes
## of detail. Every layer follows the actor's existing live skin palette.
const Packed=preload("res://packed.gd")
const Frames=preload("res://humans/annaeherung_brille.gd")
const ROOT="res://content/vielfalt/"
const KEY=&"vielfalt"
const CHANNELS=[Mesh.ARRAY_VERTEX,Mesh.ARRAY_NORMAL,Mesh.ARRAY_TEX_UV,Mesh.ARRAY_COLOR,
        Mesh.ARRAY_TEX_UV2,Mesh.ARRAY_INDEX,Mesh.ARRAY_BONES,Mesh.ARRAY_WEIGHTS]
const DISTANT=[Mesh.ARRAY_VERTEX,Mesh.ARRAY_NORMAL,Mesh.ARRAY_TEX_UV,Mesh.ARRAY_INDEX,
        Mesh.ARRAY_BONES,Mesh.ARRAY_WEIGHTS,Mesh.ARRAY_CUSTOM0]
const DISTANT_SHADER=preload("res://humans/vielfalt_fern.gdshader")
static var _book: Dictionary
static var _read:=false
static var _cache: Dictionary
static var _thread: ShaderMaterial

static func catalog() -> Dictionary:
    if not _read:
        _read=true
        if FileAccess.file_exists(ROOT+"katalog.json"):
            var records: Variant=JSON.parse_string(FileAccess.get_file_as_string(ROOT+"katalog.json"))
            if records is Dictionary:
                _book=records
                Frames.include_frames(_book,DISTANT)
    return _book

static func _cached(key: String) -> Resource:
    var ref: WeakRef=_cache.get(key)
    return ref.get_ref() if ref else null

# BPTC colour maps include their full mip chain. The two UV layouts are
# unrelated. Never reuse the close-up atlas on the low polygon mesh.
static func _map(path: String,length: int) -> ImageTexture:
    var existing:=_cached(path) as ImageTexture
    if existing:
        return existing
    var file:=FileAccess.open(path,FileAccess.READ)
    if not file or file.get_32()!=0x315646 or file.get_32()!=length:
        return null
    var side:=file.get_32()
    var size:=file.get_32()
    if side not in [512,1024]:
        return null
    var check:=0
    var n:=side
    while n>0:
        var w:=(n+3)>>2
        check+=16*w*w
        n>>=1
    if check!=size:
        return null
    var data:=file.get_buffer(file.get_length()-file.get_position()).decompress(size,FileAccess.COMPRESSION_ZSTD)
    if data.size()!=size:
        return null
    var pic:=Image.create_from_data(side,side,true,Image.FORMAT_BPTC_RGBA,data)
    if not pic or pic.is_empty():
        return null
    if DisplayServer.get_name()!="headless" and not OS.has_feature("bptc") and pic.decompress()!=OK:
        return null
    var texture:=ImageTexture.create_from_image(pic)
    _cache[path]=weakref(texture)
    return texture

static func _mesh(path: String,info: Dictionary,silhouette=null) -> ArrayMesh:
    var existing:=_cached(path) as ArrayMesh
    if existing:
        return existing
    var glasses:=Frames.frame_for(path,info) if path.ends_with("f.schnitt") else {}
    # A glasses-only look previously shared the plain street scan.
    # Read its original packed arrays once, without a GPU readback.
    var plain: bool=not glasses.is_empty() and glasses.entry.look[3]==0
    var source: String="res://content/people/"+info.n+"/far.meshbin" if plain else path
    if not FileAccess.file_exists(source):
        return null
    var data:=Packed.new(source)
    var h:=data.header
    var merged: bool=plain or h.get("v",0)==2
    if plain:
        if not h.uv or h.color or h.custom!=["_part"] or h.points!=glasses.entry.base:
            return null
    elif (not merged and h.get("v")!=1) or h.get("id")!=info.n or h.get("body")!=info.surfaces.body.length or h.get("far")!=info.surfaces.far.length:
        return null
    var a:=[]
    a.resize(Mesh.ARRAY_MAX)
    for channel in (DISTANT if merged else CHANNELS):
        a[channel]=data.next()
    if not data.done() or a[Mesh.ARRAY_VERTEX].size()!=h.points or a[Mesh.ARRAY_INDEX].size()!=(h.faces if plain else h.tri)*3:
        return null
    var mesh:=ArrayMesh.new()
    if merged:
        if not glasses.is_empty():
            Frames.append_frame(glasses,a,DISTANT)
        if silhouette and silhouette.available():
            preload("res://humans/annaeherung_atlas.gd").project(info,a)
        var flags:=Mesh.ARRAY_CUSTOM_RGBA_FLOAT<<Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT
        var levels: Dictionary=silhouette.distant(a) if silhouette else {}
        mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,a,[],levels,flags)
        mesh.set_meta(KEY,true)
    elif not _thread:
        _thread=ShaderMaterial.new()
        _thread.shader=preload("res://humans/vielfalt.gdshader")
        _thread.set_shader_parameter("fibres",Packed.texture("res://content/garderobe/faden.png"))
    if not merged:
        mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,a)
        mesh.surface_set_material(0,_thread)
    _cache[path]=weakref(mesh)
    return mesh

static func _keep(p,path: String,item: Resource) -> void:
    if p is Node:
        var owner: Node=p.get_parent()
        if owner and owner.has_method("keep_clothes"):
            owner.keep_clothes(path,item)

static func _fabric(p,state: Dictionary,far: bool) -> void:
    if state.fabric=="o":
        return
    var actor=p.avatar
    var part: String="far" if far else "body"
    if not actor.parts.has(part):
        return
    if state.has(part):
        return
    var path: String=ROOT+p.person_id+"_"+state.fabric+("f" if far else "n")+".tuch"
    var tex:=_map(path,int(actor.model.info.surfaces[part].length))
    if not tex:
        return
    _keep(p,path,tex)
    if far:
        # Keep the street director's individual dyes and sewn masks.
        p._far_clothing()
        p._far_mat.set_shader_parameter("diffuse_map",tex)
        state.far=true
    else:
        var body: MeshInstance3D=actor.parts.body
        if body.material_override:
            return
        var mat:=_cached(path+"#") as ShaderMaterial
        if not mat:
            mat=actor.model.materials.body.duplicate()
            mat.set_shader_parameter("diffuse_map",tex)
            _cache[path+"#"]=weakref(mat)
        body.material_override=mat
        state.body=mat

static func _layer(p,state: Dictionary,far: bool) -> void:
    var actor=p.avatar
    var item: MeshInstance3D=actor.parts.get(KEY)
    var mesh: ArrayMesh
    if far and state.has("combined"):
        if item:
            item.hide()
        return
    if state.look[3 if far else 1]>0:
        var path: String=ROOT+p.person_id+"_"+str(state.slot)+("f" if far else "n")+".schnitt"
        mesh=_mesh(path,actor.model.info,actor.model.silhouette)
        if mesh:
            _keep(p,path,mesh)
    if far and mesh and mesh.has_meta(KEY):
        # One draw at street distance. Keep all original bones, UVs and
        # material zones. Store only this person's material override.
        p._far_clothing()
        var tex: Texture2D=p._far_mat.get_shader_parameter("diffuse_map")
        var coat:=ShaderMaterial.new()
        coat.shader=DISTANT_SHADER
        coat.set_shader_parameter("far_portrait",p._far_mat.get_shader_parameter("far_portrait"))
        coat.set_shader_parameter("diffuse_map",tex)
        coat.set_shader_parameter("top_tint",p._top)
        coat.set_shader_parameter("bottom_tint",p._bottom)
        coat.set_shader_parameter("thread_tint",state.tint)
        p._far_mat=coat
        actor.parts.far.mesh=mesh
        actor.parts.far.material_override=coat
        RenderingServer.instance_attach_skeleton(actor.parts.far.get_instance(),actor.skeleton)
        state.combined=true
        mesh=null
    elif far and actor.model.silhouette.scan and actor.parts.far.mesh!=actor.model.silhouette.scan:
        actor.parts.far.mesh=actor.model.silhouette.scan
        RenderingServer.instance_attach_skeleton(actor.parts.far.get_instance(),actor.skeleton)
    if not mesh:
        if item:
            item.hide()
        return
    if not item:
        item=MeshInstance3D.new()
        item.name="Vielfalt"
        item.skeleton=NodePath()
        item.layers=1<<15
        item.custom_aabb=actor.bounds
        actor.add_child(item)
        # Human detaches all its registered parts before freeing the RID.
        actor.parts[KEY]=item
    item.mesh=mesh
    item.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF if far else GeometryInstance3D.SHADOW_CASTING_SETTING_ON
    RenderingServer.instance_attach_skeleton(item.get_instance(),actor.skeleton)
    item.set_instance_shader_parameter("thread_tint",state.tint)
    item.show()

# Authored street encounters call dress again immediately after joining
# the crowd. Return both meshes and proportions to the unmodified model.
static func _restore(p,state: Dictionary) -> void:
    var actor=p.avatar
    actor.scale=state.scale
    if actor.parts.has(KEY):
        var item: MeshInstance3D=actor.parts[KEY]
        RenderingServer.instance_attach_skeleton(item.get_instance(),RID())
        actor.parts.erase(KEY)
        item.free()
    if state.has("body") and actor.parts.body.material_override==state.body:
        actor.parts.body.material_override=null
    if actor.parts.has("far") and (state.has("combined") or actor.parts.far.mesh==actor.model.silhouette.scan):
        actor.parts.far.mesh=actor.model.meshes.far
        RenderingServer.instance_attach_skeleton(actor.parts.far.get_instance(),actor.skeleton)
        p._far_mat=null
        p._far_clothing()
    elif p._far_mat:
        p._far_mat.set_shader_parameter("diffuse_map",actor.model.materials.far.albedo_texture)
        p._far_mat.set_shader_parameter("top_tint",p._top)
        p._far_mat.set_shader_parameter("bottom_tint",p._bottom)
    p.set_meta(KEY,{})

# Choose once, before the first pose. Favour unused cuts of a repeated
# scan in this neighbourhood. No shared random stream, persistent history,
# or reselection when the camera changes sides of the street.
static func _selection(p,salt: int) -> Array:
    var cuts: Dictionary={}
    var fabrics: Dictionary={}
    var director: Node=p.get_parent()
    if director and "people" in director:
        for q in director.people:
            if q.person_id!=p.person_id or not q.has_meta(KEY):
                continue
            var other: Dictionary=q.get_meta(KEY)
            if other.is_empty():
                continue
            var d: float=q.pos.distance_squared_to(p.pos)
            if d<56.*56.:
                cuts[other.slot]=minf(d,cuts.get(other.slot,INF))
                fabrics[other.fabric]=minf(d,fabrics.get(other.fabric,INF))
    var best:=-INF
    var pick:=[]
    var step:=1+2*((salt>>6)%4)
    for i in 8:
        var slot:=(salt+i*step)%8
        var choices: String=_book[p.person_id][slot][0].get_slice(" ",0)
        var range_cut: float=cuts.get(slot,4000.)
        for k in choices.length():
            var fabric:=choices[((salt>>4)+k)%choices.length()]
            var range_fabric: float=fabrics.get(fabric,3600.)
            var score:=range_cut+minf(900.,range_fabric*.5)-i*44.-k*12.
            if score>best:
                best=score
                pick=[slot,fabric]
        if best>=4900.:
            break
    return pick

static func dress(p) -> void:
    if p.has_meta(KEY):
        var old: Dictionary=p.get_meta(KEY)
        if not old.is_empty():
            _restore(p,old)
        return
    if not catalog().has(p.person_id):
        return
    var salt:=absi(hash([p.uid,p.person_id,3643]))
    var pick:=_selection(p,salt)
    var slot: int=pick[0]
    var fabric: String=pick[1]
    var actor=p.avatar
    var look: Array=_book[p.person_id][slot]
    var build:=float((salt>>9)%101)/100.
    var width:=lerpf(.941,1.103,build)
    var depth:=lerpf(.928,1.123,build)+float((salt>>17)%39)*.001-.019
    var state:={"slot":slot,"fabric":fabric,"look":look,"scale":actor.scale,
                "tint":Vector3.ONE.lerp(p._top,.33),"level":-1}
    # The A/B route must visit exactly the same people when disabled.
    if OS.has_environment("ASTRA_NO_VIELFALT"):
        state.disabled=true
        p.set_meta(KEY,state)
        return
    p.set_meta(KEY,state)
    actor.scale*=Vector3(width,1.,depth)
    detail(p)

static func detail(p) -> void:
    if not p.has_meta(KEY) or p.quality>=3:
        return
    var state: Dictionary=p.get_meta(KEY)
    if state.is_empty() or state.has("disabled"):
        return
    var far: bool=p.quality==2
    if state.level==int(far):
        return
    _fabric(p,state,far)
    _layer(p,state,far)
    state.level=int(far)
