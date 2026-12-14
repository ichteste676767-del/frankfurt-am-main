extends Node3D
## Pro Figur ein Paar Ohrringe. Die Aufhängung sitzt an der Kopfpose, der
## freie Teil schwingt in Weltkoordinaten nach. Kein Eingriff ins Skelett.
const Human=preload("res://humans/human.gd")
const Face=preload("res://humans/face.gdshader")
# Ohrläppchen links und rechts am jeweiligen Ruhemodell, Radius, Metall,
# eingefasster Stein, Lippenfarbe. Die Köpfe sind nicht spiegelsymmetrisch.
const FITS:={
    "Livia":[Vector3(-.074,.034,.026),Vector3(.082,.036,.035),.025,"ecc275","cf2454","ae2044"],
    "Rana":[Vector3(-.070,.033,.031),Vector3(.070,.035,.010),.018,"d6dfe4","43c7be","a94649"],
    "Nela":[Vector3(-.088,.023,.002),Vector3(.089,.026,.008),.021,"f3c997","f68232","b1372c"],
    "Mira":[Vector3(-.089,.029,.010),Vector3(.091,.030,.016),.019,"f6d4a0","9f123e","921139"],
    "Sina":[Vector3(-.073,.025,.016),Vector3(.074,.026,.013),.021,"e4e6f4","8c61ab","871d4b"]
}
# Die vorhandene Lippenmaske bewegt sich mit den Mundformen. Nur die
# individuelle Materialinstanz bekommt Farbe, kein zweiter Geometriepass.
const FINISH:="""
        float gloss_mask=smoothstep(.04,.77,lip);
        float relief_value=clamp(dot(color,weights)*3.3,.51,1.67);
        color=mix(color,lip_color.rgb*relief_value,.56*gloss_mask);
        color*=1.-.19*orbit*smoothstep(.07,.61,lid);
        rough=mix(rough,.31,gloss_mask);
"""
static var _variant: Shader
var actor: Human
var _bind: Array
var _applied:=false
var _last:=-1.
var _previous:=Vector3.INF
var _speed:=Vector3.ZERO
var _angle:=Vector2.ZERO
var _spin:=Vector2.ZERO
var _rings: Array[MeshInstance3D]=[]

static func attach(to: Human,identity: String) -> void:
    if not FITS.has(identity):
        return
    var style:=preload("res://play/nachtleben_stil.gd").new()
    style.actor=to
    style.name="Creolen"
    to.add_child(style)
    style._build(FITS[identity])
    style._process(.0)

func _makeup() -> void:
    if _applied or not actor.parts.has("face"):
        return
    _applied=true
    var face: MeshInstance3D=actor.parts.face
    var original: ShaderMaterial=face.get_active_material(0)
    if not original or original.shader!=Face or face.material_override:
        return
    if not _variant:
        var code:=Face.code
        var token:="rough=mix(rough,.39,lip);"
        if code.count(token)!=1 or code.count("uniform vec4 iris_left;")!=1:
            return
        _variant=Shader.new()
        _variant.code=code.replace("uniform vec4 iris_left;","uniform vec4 iris_left;\nuniform vec4 lip_color : source_color;").replace(token,FINISH)
    var mat:=ShaderMaterial.new()
    mat.shader=_variant
    for key in ["diffuse_map","neck_map","portrait","skin_detail","scan_balance","span","iris_bias","iris_centre","iris_left","iris_right"]:
        mat.set_shader_parameter(key,original.get_shader_parameter(key))
    mat.set_shader_parameter("lip_color",Color(_bind[5]))
    face.material_override=mat

func _build(look: Array) -> void:
    _bind=look
    var radius: float=look[2]
    var hoop:=TorusMesh.new()
    hoop.outer_radius=radius
    hoop.inner_radius=radius-.0031
    hoop.rings=26
    hoop.ring_segments=6
    var bead:=SphereMesh.new()
    bead.radius=.0045
    bead.height=.012
    bead.rings=5
    bead.radial_segments=8
    var source:=SurfaceTool.new()
    source.begin(Mesh.PRIMITIVE_TRIANGLES)
    var center:=Vector3.DOWN*(radius-.002)
    for item in [[hoop,Basis(Vector3.RIGHT,PI*.5),center,look[3]],[bead,Basis.IDENTITY,Vector3.ZERO,look[3]],[bead,Basis.IDENTITY,center*2.,look[4]]]:
        var arrays: Array=item[0].get_mesh_arrays()
        source.set_color(Color(item[3]).srgb_to_linear())
        for j in arrays[Mesh.ARRAY_INDEX]:
            source.set_normal(item[1]*arrays[Mesh.ARRAY_NORMAL][j])
            source.add_vertex(item[2]+item[1]*arrays[Mesh.ARRAY_VERTEX][j])
    var mat:=StandardMaterial3D.new()
    mat.vertex_color_use_as_albedo=true
    mat.metallic=.63
    mat.roughness=.21
    mat.cull_mode=BaseMaterial3D.CULL_DISABLED
    source.set_material(mat)
    var mesh:=source.commit()
    for side in 2:
        var ring:=MeshInstance3D.new()
        ring.layers=1<<15
        ring.mesh=mesh
        ring.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
        ring.visibility_range_end=10.
        add_child(ring)
        _rings.append(ring)

func _process(_dt: float) -> void:
    visible=actor._quality<2 and not actor._severed
    if not visible or _last==actor.clock:
        return
    _makeup()
    var dt:=actor.clock-_last
    _last=actor.clock
    var joint:=actor.joint_local("Head")
    var pose: Basis=(joint.basis*actor.model.inverse[actor.slots.Head].basis).orthonormalized()
    var head:=actor.to_global(joint.origin)
    var delta:=head-_previous
    if dt>.12 or dt<.0001 or not delta.is_finite() or delta.length_squared()>.045:
        _angle=Vector2.ZERO
        _spin=Vector2.ZERO
        _speed=Vector3.ZERO
    else:
        var filtered:=_speed.lerp(delta/dt,1.-exp(-dt*25.))
        var accel:=actor.global_basis.inverse()*((filtered-_speed)/dt)
        _speed=filtered
        var demand:=Vector2(accel.z,-accel.x).limit_length(10.)*.052
        var steps:=ceili(dt*120.)
        var h:=dt/steps
        for i in steps:
            _spin+=((demand-_angle)*342.-_spin*10.)*h
            _angle=(_angle+_spin*h).limit_length(.61)
    _previous=head
    for i in 2:
        var side:=1. if i else -1.
        var position_at:=joint.origin+pose*Vector3(_bind[i])
        var axis:=Basis.from_euler(Vector3(_angle.x,pose.get_euler().y+side*.54,_angle.y))
        _rings[i].transform=Transform3D(axis,position_at)
