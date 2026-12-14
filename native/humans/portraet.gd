extends RefCounted

# Optional compact PN-triangle patch from tools/native/portraet.mjs.
# The body keeps its exact index order and all lower detail levels.
const Packed=preload("res://packed.gd")
const CHANNELS=[Mesh.ARRAY_VERTEX,Mesh.ARRAY_NORMAL,Mesh.ARRAY_TEX_UV,Mesh.ARRAY_COLOR,
        Mesh.ARRAY_BONES,Mesh.ARRAY_WEIGHTS,Mesh.ARRAY_CUSTOM0,Mesh.ARRAY_CUSTOM1]
const FIBRES=[Mesh.ARRAY_VERTEX,Mesh.ARRAY_NORMAL,Mesh.ARRAY_COLOR,Mesh.ARRAY_INDEX,
        Mesh.ARRAY_BONES,Mesh.ARRAY_WEIGHTS,Mesh.ARRAY_CUSTOM0,Mesh.ARRAY_CUSTOM1]
# Local white balance for the exposed scan only. Compare the two upper
# cheeks in the photograph to visible skin below the jaw and at the temples.
# W is the contribution of the scan's short beard to the surface relief.
const SCAN={
    "kaan":Vector4(1.047,.968,.888,1.),
    "jessi":Vector4(.965,.902,.926,.0),
    "banker":Vector4(.972,.929,.892,.0),
    "rentner":Vector4(1.018,.946,.956,.0),
    "student":Vector4(.962,.942,.903,.0),
    "bau":Vector4(1.045,.953,.922,.3),
    "fan":Vector4(1.012,.938,.923,.75),
    "hoodie":Vector4(.899,.753,.689,.52),
    "tourist":Vector4(.988,.878,.949,.0),
    "leder":Vector4(1.084,1.036,1.029,.92),
    "brille":Vector4(1.049,1.011,.965,.0),
    "buero":Vector4(1.044,1.014,.99,.0),
    "oma":Vector4(1.002,.963,.952,.0),
    "studentin":Vector4(.978,.916,.876,.0),
    "jogger":Vector4(1.044,.879,.911,.0),
    "pulli":Vector4(.983,.923,.901,.0),
    "gruen":Vector4(.994,.908,.866,.0),
    "cop_m":Vector4(1.026,.981,.965,.0),
    "cop_f":Vector4(1.052,1.003,.982,.0),
    "bouncer":Vector4(1.046,.981,.95,1.)
}
var _source
var ready:=false
var _hair:=false
var _collar:=false

# Preserve the twelve shared expression targets exactly. One additional
# four-byte attribute carries the dominant local muscle at each point for
# a fractional left/right correction. The actual sculpt is important here:
# eyelid, lashes, meniscus and the visible eyeball must close as one unit.
static func accents(arrays: Array,shapes: Array[Array],lip: Vector3) -> PackedByteArray:
    var rest: PackedVector3Array=arrays[Mesh.ARRAY_VERTEX]
    var feature: PackedFloat32Array=arrays[Mesh.ARRAY_CUSTOM1]
    var shut: PackedVector3Array=shapes[0][Mesh.ARRAY_VERTEX]
    var smile: PackedVector3Array=shapes[1][Mesh.ARRAY_VERTEX]
    var jaw: PackedVector3Array=shapes[2][Mesh.ARRAY_VERTEX]
    var brow: PackedVector3Array=shapes[3][Mesh.ARRAY_VERTEX]
    var uv: PackedFloat32Array=arrays[Mesh.ARRAY_CUSTOM0]
    var centre:=(lip.x+lip.y)*.5
    var width:=maxf(.001,(lip.y-lip.x)*.5)
    var packed:=PackedByteArray()
    packed.resize(rest.size()*4)
    for i in rest.size():
        var k:=4*i
        var base:=rest[i]
        if feature[k]==5.:
            packed[k+3]=4 if jaw[i].y==base.y else 5
            continue
        # A rounded vowel lifts the lower lip near the corners independently
        # of the chin. Store its actual travel in the fourth byte on these
        # points. The rolled edge inside the mouth shares the same correction.
        var lip_lift:=0
        if (feature[k]==.0 or feature[k]==4.) and jaw[i].y<base.y:
            var x:=absf(uv[k]-centre)/width
            var y:=absf(uv[k+1]-lip.z)/width
            if x<1.24 and y<.66:
                var weight:=smoothstep(.27,1.04,x)*(1.-smoothstep(1.04,1.24,x))
                weight*=1.-smoothstep(.22,.66,y)
                if feature[k]==4.:
                    weight*=smoothstep(.62,.96,feature[k+1])
                lip_lift=clampi(roundi((base.y-jaw[i].y)*10000.*weight),0,247)
        var motion:=shut[i]-base
        var slot:=1
        if motion.length_squared()<.0000000025:
            var lift:=brow[i]-base
            motion=smile[i]-base
            slot=2
            if lift.length_squared()>motion.length_squared():
                motion=lift
                slot=3
            if motion.length_squared()<.0000000025 and lip_lift==0:
                continue
        # 0.1 mm resolution. The upper lash tips can sweep over 16 mm
        # down on closing. Reserve more of the vertical range below zero.
        packed[k]=clampi(128+roundi(motion.x*10000.),0,255)
        packed[k+1]=clampi(176+roundi(motion.y*10000.),0,255)
        packed[k+2]=clampi(128+roundi(motion.z*10000.),0,255)
        packed[k+3]=8+lip_lift if lip_lift>0 else slot
    return packed

func _init(info: Dictionary, visibility: Dictionary) -> void:
    var path: String="res://content/people/portraet/"+info.n+".form"
    if visibility.size()!=2 or not FileAccess.file_exists(path):
        return
    _source=Packed.new(path)
    var h: Dictionary=_source.header
    ready=h.get("version")==1 and h.get("id")==info.n and h.get("face")==info.surfaces.face.length and h.get("body")==info.surfaces.body.length
    _hair=info.surfaces.has("hair") and h.get("hair")==info.surfaces.hair.length
    _collar=info.n in ["kaan","jessi"] and info.surfaces.body.custom==["aPart"]

func apply(part: String,arrays: Array,shapes: Array[Array]) -> void:
    if ready and part=="hair" and _hair:
        for channel in FIBRES:
            arrays[channel].append_array(_source.next())
        assert(_source.done())
        return
    if not ready or (part!="body" and part!="face"):
        return
    var ids: PackedInt32Array=_source.next()
    var normals: PackedVector3Array=_source.next()
    var lighting: PackedColorArray=_source.next()
    var normal: PackedVector3Array=arrays[Mesh.ARRAY_NORMAL]
    var color: PackedColorArray=arrays[Mesh.ARRAY_COLOR]
    for i in ids.size():
        normal[ids[i]]=normals[i]
        color[ids[i]]=lighting[i]
    if part=="body":
        if _collar:
            # Some of the long triangles between the clavicle and jaw share
            # one vertex with the jacket. The spare Z component marks that
            # region in rest space. The shader still tests the scan at each
            # pixel and gives any fitted garment precedence.
            var zone: PackedFloat32Array=arrays[Mesh.ARRAY_CUSTOM0]
            var points: PackedVector3Array=arrays[Mesh.ARRAY_VERTEX]
            for i in points.size():
                var vertex:=points[i]
                if vertex.y>.557 and vertex.y<.775 and absf(vertex.x)<.102 and absf(vertex.z)<.132:
                    zone[4*i+2]=1.
        return

    var diffuse: PackedVector2Array=arrays[Mesh.ARRAY_TEX_UV]
    for edit in _source.header.get("atlas",[]):
        diffuse[int(edit[0])]=Vector2(edit[1],edit[2])
    var atlas: PackedVector4Array=_source.next()
    var uv: PackedFloat32Array=arrays[Mesh.ARRAY_CUSTOM0]
    for i in ids.size():
        var k:=4*ids[i]
        uv[k]=atlas[i].x
        uv[k+1]=atlas[i].y
        uv[k+2]=atlas[i].z
    var offsets: PackedInt32Array=_source.next()
    var replacements: PackedInt32Array=_source.next()
    var indices: PackedInt32Array=arrays[Mesh.ARRAY_INDEX]
    for i in offsets.size():
        var k:=offsets[i]
        indices[k]=replacements[i*3]
        indices[k+1]=replacements[i*3+1]
        indices[k+2]=replacements[i*3+2]
    indices.append_array(_source.next())
    var start: int=arrays[Mesh.ARRAY_VERTEX].size()
    for channel in CHANNELS:
        arrays[channel].append_array(_source.next())
    assert(_source.header.has("hair") or _source.done())
    # All extra points are on the stationary outer rim. Append the same
    # absolute positions to each shape. Neck and head skin them as usual.
    var p: PackedVector3Array=arrays[Mesh.ARRAY_VERTEX].slice(start)
    var n: PackedVector3Array=normal.slice(start)
    for shape in shapes:
        var target: PackedVector3Array=shape[Mesh.ARRAY_NORMAL]
        for j in ids.size():
            target[ids[j]]=normals[j]
        target.append_array(n)
        shape[Mesh.ARRAY_VERTEX].append_array(p)
