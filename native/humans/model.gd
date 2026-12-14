extends RefCounted

const Packed = preload("res://packed.gd")
const Silhouette = preload("res://humans/silhouette.gd")
const Portrait = preload("res://humans/portraet.gd")
const ROOT = "res://content/people/"
const FORMAT = [Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT, Mesh.ARRAY_FORMAT_CUSTOM1_SHIFT, Mesh.ARRAY_FORMAT_CUSTOM2_SHIFT, Mesh.ARRAY_FORMAT_CUSTOM3_SHIFT]
var directory: String
var silhouette: Silhouette
var info: Dictionary
var clips: Dictionary
var meshes: Dictionary
var materials: Dictionary
var images: Dictionary
var salon: Dictionary
var inverse: Array[Transform3D]
var bones: PackedStringArray
var height: float
var eye_center := Vector3.ZERO
var eye_span := .064
var _iris_bias := Vector2(.17,.17)
var _iris_centre := Vector2.ZERO
var high := false
static var cast: Dictionary
static var _skin_detail: ImageTexture
static var _fibre_detail: ImageTexture
var _portrait_image: Image
static var _portrait_job:=-1
static var _next_portrait: Dictionary

static func acquire(id: String, close := true):
    if not cast.has(id):
        var model = load("res://humans/model.gd").new()
        model._read(id)
        cast[id] = model
    if close and not cast[id].high:
        cast[id].detail()
    return cast[id]

# One PNG ahead of the main thread. The worker owns just its result
# dictionary until joined. Meshes, materials and texture creation retain
# their normal main-thread order, including for previously cached actors.
static func _decode_portrait(id: String,result: Dictionary) -> void:
    var pic:=Packed.image(ROOT+id+"/portrait.png")
    Packed.prepare(pic)
    result[id]=pic

static func _join_portrait() -> void:
    if _portrait_job>=0:
        WorkerThreadPool.wait_for_task_completion(_portrait_job)
        _portrait_job=-1

static func warmup(names: Array,index: int) -> void:
    _join_portrait()
    var id: String=names[index]
    var ready: Image=_next_portrait.get(id)
    _next_portrait={}
    if index+1<names.size():
        var next: String=names[index+1]
        if not cast.has(next) or not cast[next].high:
            _portrait_job=WorkerThreadPool.add_task(_decode_portrait.bind(next,_next_portrait),true,"Portrait "+next)
    var model=acquire(id,false)
    if not model.high:
        model._portrait_image=ready
        model.detail()
        model._portrait_image=null

static func release() -> void:
    _join_portrait()
    _next_portrait.clear()
    cast.clear()
    _skin_detail=null
    _fibre_detail=null

# The same scan can appear in the street twice. Keep one shared material,
# and vary the pigment on the individual actor only. Phase is stable across
# changes of detail, posture, lighting and location.
func personalize(item: MeshInstance3D,part: String,phase: float) -> void:
    if part not in ["face","hair"]:
        return
    var hues:=Vector3.ZERO
    if info.n not in ["kaan","jessi"]:
        hues=Vector3(sin(phase*6.37),cos(phase*1.93),sin(phase*3.11))
    item.set_instance_shader_parameter("character",hues)

static func _tile(path: String) -> ImageTexture:
    var image:=Image.new()
    if FileAccess.file_exists(path):
        var data:=FileAccess.get_file_as_bytes(path)
        if data.size()==256*256*4:
            image=Image.create_from_data(256,256,false,Image.FORMAT_RGBA8,data)
            image.generate_mipmaps()
    if image.is_empty():
        image=Image.create_empty(1,1,false,Image.FORMAT_RGBA8)
        image.fill(Color(.5,.5,.5,.5))
    return ImageTexture.create_from_image(image)

static func _xyz(a: Array,i: int) -> Vector3:
    return Vector3(a[i],a[i+1],a[i+2])

func _read(id: String) -> void:
    directory = ROOT + id + "/"
    info = JSON.parse_string(FileAccess.get_file_as_string(directory + "info.json"))
    bones = PackedStringArray(info.bones)
    height = info.height
    var m := Packed.new(directory + "motion.bank")
    var mv := m.header
    var raw: Array = info.inverse
    assert(bones == PackedStringArray(mv.bones))
    for j in bones.size():
        var p := 12*j
        var mat := Transform3D(_xyz(raw,p),_xyz(raw,p+3),_xyz(raw,p+6),_xyz(raw,p+9))
        # Static scale in the inverse-bind matrix keeps interpolation in SO(3).
        inverse.append(Transform3D(Basis.from_scale(_xyz(mv.scale,j*3)),Vector3.ZERO) * mat)
    for k in mv.clips:
        var c: Dictionary = mv.clips[k]
        c.count = int(c.count)
        c.p = m.next()
        c.q = m.next()
        assert(c.p.size() == bones.size()*c.count)
        assert(c.q.size() == c.p.size())
        clips[k] = c
    assert(m.done())
    silhouette=Silhouette.new(info)
    make_mesh("far")

# Mirror a recorded right-handed performance once per playable model. Swap
# the channels and reflect across the sagittal plane in *skin* space. Doing
# this on raw bone rotations would reverse the wrists and finger chains.
func cache_left_punch() -> void:
    if clips.has("punch_left") or not clips.has("punch"):
        return
    var source: Dictionary=clips.punch
    var result:=source.duplicate()
    var positions:=PackedVector3Array()
    var rotations:=PackedVector4Array()
    positions.resize(source.p.size())
    rotations.resize(source.q.size())
    var flip:=Basis.from_scale(Vector3(-1.,1.,1.))
    for j in bones.size():
        var name:=bones[j]
        var opposite:=bones.find(name.replace("Left","Right") if name.begins_with("Left") else name.replace("Right","Left"))
        if opposite<0:
            return
        var correction:=inverse[opposite].basis*flip*inverse[j].basis.inverse()
        for frame in int(source.count):
            var i:=int(frame)*bones.size()
            var q: Vector4=source.q[i+opposite]
            var b:=flip*Basis(Quaternion(q.x,q.y,q.z,q.w))*correction
            var r:=b.orthonormalized().get_rotation_quaternion()
            positions[i+j]=flip*source.p[i+opposite]
            rotations[i+j]=Vector4(r.x,r.y,r.z,r.w)
    result.p=positions
    result.q=rotations
    clips.punch_left=result

func detail() -> void:
    if high:
        return
    # This optional bake follows vertex order, including duplicated UV seams.
    # Upload it with the skinned mesh once and share it across the whole cast.
    var occlusion: Dictionary={}
    var path: String="res://content/gesicht/"+info.n+".vis"
    if FileAccess.file_exists(path):
        var bake:=Packed.new(path)
        if bake.header.get("face")==info.surfaces.face.points and bake.header.get("body")==info.surfaces.body.points:
            occlusion.face=bake.next()
            occlusion.body=bake.next()
            assert(bake.done())
    var portrait:=Portrait.new(info,occlusion)
    for part in ["body","crown","face","hair"]:
        if info.surfaces.has(part):
            make_mesh(part,occlusion.get(part),portrait)
    high = true

func texture(key: String) -> ImageTexture:
    if not images.has(key):
        if key=="portrait.png" and _portrait_image:
            images[key]=ImageTexture.create_from_image(_portrait_image)
        else:
            images[key]=Packed.texture(directory+key)
    return images[key]

func _make_material(part: String) -> Material:
    var key: String = {"body":"foto","face":"fotog","crown":"fotoh","far":"lod","hair":"fotoh"}[part]
    var desc: Dictionary = info.mats[key]
    var color: Texture2D = texture(desc.color) if part != "hair" else null
    if part == "far":
        var standard := StandardMaterial3D.new()
        standard.albedo_texture = color
        standard.roughness = 0.76
        standard.metallic_specular = 0.23
        standard.cull_mode = BaseMaterial3D.CULL_DISABLED
        standard.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
        return standard
    var mat := ShaderMaterial.new()
    mat.shader = load("res://humans/" + part + ".gdshader")
    if part != "hair":
        mat.set_shader_parameter("diffuse_map",color)
    if part in ["face","crown","body"]:
        if not _skin_detail:
            _skin_detail=_tile(ROOT+"portraet/haut.rgba")
        mat.set_shader_parameter("skin_detail",_skin_detail)
        if part!="crown": mat.set_shader_parameter("scan_balance",Portrait.SCAN.get(info.n,Vector4(1.,1.,1.,.0)))
    if part == "face":
        mat.set_shader_parameter("neck_map",texture(info.mats.foto.color))
        mat.set_shader_parameter("portrait",texture("portrait.png"))
        mat.set_shader_parameter("iris_bias",_iris_bias)
        mat.set_shader_parameter("iris_centre",_iris_centre)
        mat.set_shader_parameter("span",info.span)
        for j in 2:
            var v: Array = info.iris[j]
            mat.set_shader_parameter("iris_left" if j == 0 else "iris_right",Vector4(v[0],v[1],v[2],v[3]))
    elif part == "hair":
        if not _fibre_detail:
            _fibre_detail=_tile(ROOT+"frisur/fasern.rgba")
        mat.set_shader_parameter("fibre_detail",_fibre_detail)
        mat.set_shader_parameter("crowd",info.n not in ["kaan","jessi"])
        # Under these two cuts, the old solid scalp protrudes into the
        # guide curves. Lift only the free portion, in metres above the skin.
        if info.n=="gruen":
            mat.set_shader_parameter("loft",.0037)
        elif info.n=="cop_m":
            mat.set_shader_parameter("loft",.00215)
    elif part == "body":
        mat.set_shader_parameter("tailored","aCut" in info.surfaces.body.custom)
        for k in ["normal","rough"]:
            if desc.has(k):
                mat.set_shader_parameter(k+"_map",texture(desc[k]))
                mat.set_shader_parameter("use_"+k,true)
    return mat

func make_mesh(part: String,visibility: Variant=null,portrait: Portrait=null) -> void:
    var m := Packed.new(directory + part + ".meshbin")
    var h := m.header
    var a := []
    a.resize(Mesh.ARRAY_MAX)
    a[Mesh.ARRAY_VERTEX] = m.next()
    a[Mesh.ARRAY_NORMAL] = m.next()
    if h.uv:
        a[Mesh.ARRAY_TEX_UV] = m.next()
    if h.color:
        a[Mesh.ARRAY_COLOR] = m.next()
    elif visibility is PackedColorArray and visibility.size()==a[Mesh.ARRAY_VERTEX].size():
        a[Mesh.ARRAY_COLOR]=visibility
    a[Mesh.ARRAY_INDEX] = m.next()
    a[Mesh.ARRAY_BONES] = m.next()
    a[Mesh.ARRAY_WEIGHTS] = m.next()
    var flags := 0
    for j in h.custom.size():
        a[Mesh.ARRAY_CUSTOM0+j] = m.next()
        flags |= Mesh.ARRAY_CUSTOM_RGBA_FLOAT << FORMAT[j]
    var shapes: Array[Array] = []
    var mesh := ArrayMesh.new()
    var absolute: bool=h.get("absolute",false)
    mesh.blend_shape_mode = Mesh.BLEND_SHAPE_MODE_NORMALIZED if not h.shapes.is_empty() else Mesh.BLEND_SHAPE_MODE_RELATIVE
    for k in h.shapes:
        mesh.add_blend_shape(k)
        var s := []
        s.resize(Mesh.ARRAY_MAX)
        s[Mesh.ARRAY_VERTEX] = m.next()
        s[Mesh.ARRAY_NORMAL] = m.next()
        # Support an earlier local cache while switching to the new format.
        if not absolute:
            var points: PackedVector3Array=s[Mesh.ARRAY_VERTEX]
            var normals: PackedVector3Array=s[Mesh.ARRAY_NORMAL]
            var vertices: PackedVector3Array=a[Mesh.ARRAY_VERTEX]
            var directions: PackedVector3Array=a[Mesh.ARRAY_NORMAL]
            for i in points.size():
                points[i]+=vertices[i]
                normals[i]=(normals[i]+directions[i]).normalized()
            s[Mesh.ARRAY_VERTEX]=points
            s[Mesh.ARRAY_NORMAL]=normals
        shapes.append(s)
    assert(m.done())
    if portrait:
        portrait.apply(part,a,shapes)
    if part=="body" and info.n=="jessi":
        preload("res://humans/manschette.gd").fit(a,info,inverse)
    if part=="face" and not shapes.is_empty() and h.shapes[0]=="blink":
        # The eye patch shrinks with the moving lids. Store its actual
        # displacement in iris coordinates to keep the pupil round. ZW are
        # the portrait and collar masks on skin, unused on the eyeball.
        var feature: PackedFloat32Array=a[Mesh.ARRAY_CUSTOM1]
        var uv: PackedFloat32Array=a[Mesh.ARRAY_CUSTOM0]
        var rest: PackedVector3Array=a[Mesh.ARRAY_VERTEX]
        var shut: PackedVector3Array=shapes[0][Mesh.ARRAY_VERTEX]
        var squint: PackedVector3Array=shapes[h.shapes.find("squint")][Mesh.ARRAY_VERTEX] if "squint" in h.shapes else rest
        var units: float=1./(info.span*info.ratio)
        var best: Array[float]=[INF,INF]
        var middle: Array[float]=[INF,INF]
        var eyes: Array[Vector3]=[Vector3.ZERO,Vector3.ZERO]
        var inside:=Vector2(INF,INF)
        var outside:=Vector2(-INF,-INF)
        var lip:=Vector3(INF,-INF,.0)
        for i in rest.size():
            if feature[4*i]==4. and feature[4*i+1]==1.:
                # The last row of the oral cavity shares the lower lip.
                lip.x=minf(lip.x,uv[4*i])
                lip.y=maxf(lip.y,uv[4*i])
                if absf(feature[4*i+2])<.03:
                    lip.z=uv[4*i+1]
            if feature[4*i]>.5 and feature[4*i]<2.5:
                uv[4*i+2]=(squint[i].y-rest[i].y)*units
                uv[4*i+3]=(shut[i].y-rest[i].y)*units
                var eye:=roundi(feature[4*i])-1
                inside[eye]=minf(inside[eye],feature[4*i+1])
                outside[eye]=maxf(outside[eye],feature[4*i+1])
                var d:=Vector2(feature[4*i+1],feature[4*i+2]).length_squared()
                if d<best[eye]:
                    best[eye]=d
                    eyes[eye]=rest[i]
                # Centre the iris between this pair of lids, retaining
                # slight natural asymmetry and upper-lid overlap.
                var axis:=absf(feature[4*i+1])+absf(feature[4*i+3]-.5)
                if axis<middle[eye]:
                    middle[eye]=axis
                    _iris_bias[eye]=clampf(.029-.74*feature[4*i+2]/info.iris[eye][3],.09,.192)
        # Eye height and distance in front of the head joint differ across
        # scans. Keep the fixation origin in this model's local joint space.
        if best[0]<INF and best[1]<INF:
            eye_center=inverse[5]*((eyes[0]+eyes[1])*.5)
            eye_span=(inverse[5].basis*(eyes[0]-eyes[1])).length()
            # The tear duct extends the opening inward. Keep most of this
            # asymmetry while compensating for off-axis source photographs.
            _iris_centre=(inside+outside)*.128
        if h.shapes.size()==12 and h.custom.size()==2:
            a[Mesh.ARRAY_CUSTOM2]=Portrait.accents(a,shapes,lip)
            flags|=Mesh.ARRAY_CUSTOM_RGBA8_UNORM << Mesh.ARRAY_FORMAT_CUSTOM2_SHIFT
    if part=="hair":
        # The XYZ direction in each guide is the central difference at
        # the knot, W a positive radius. Use the same array as tangent to
        # let the skeletal pass turn it with the skinned normals.
        a[Mesh.ARRAY_TANGENT]=a[Mesh.ARRAY_CUSTOM1]
    var lods:=preload("res://humans/stoff_lod.gd").levels(part,info)
    mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,a,shapes,lods,flags)
    var material := _make_material(part)
    mesh.surface_set_material(0,material)
    materials[part] = material
    meshes[part] = mesh
    if part=="far" and silhouette.available():
        preload("res://humans/annaeherung_atlas.gd").project(info,a)
    silhouette.prepare(part,mesh,a,shapes,flags)
