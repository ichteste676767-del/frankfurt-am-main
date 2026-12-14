extends MeshInstance3D
## A small handset, one draw call. Use a reference hand frame from the
## wearer's own clip and retain the grip through that actor's cross-fades.

const Human = preload("res://humans/human.gd")
const HOLD := ["text","textwalk","phone","phonewalk","photo"]
static var _device: ArrayMesh
var _bind := Basis.IDENTITY
var _last := ""

static func _panel(tool: SurfaceTool,center: Vector3,size: Vector2,r: float,c: Color,back := false) -> void:
    var rim := PackedVector3Array()
    for corner in 4:
        var side := Vector2(1. if corner==0 or corner==3 else -1., 1. if corner<2 else -1.)
        for k in 4:
            var v := side*(.5*size-Vector2.ONE*r)+Vector2.from_angle((corner+k/3.)*PI*.5)*r
            rim.append(center+Vector3(v.x,v.y,0.))
    tool.set_color(c)
    tool.set_normal(Vector3.BACK if back else Vector3.FORWARD)
    for k in rim.size():
        tool.add_vertex(center)
        tool.add_vertex(rim[k])
        tool.add_vertex(rim[k-1])

static func _mesh() -> ArrayMesh:
    if _device:
        return _device
    var m := SurfaceTool.new()
    m.begin(Mesh.PRIMITIVE_TRIANGLES)
    for j in 4:
        var z := -.0055+j*.00367
        _panel(m,Vector3(0.,0.,z),Vector2(.079,.156),.009,Color(.044,.048,.056),j>1)
    _panel(m,Vector3(0.,0.,-.0058),Vector2(.072,.148),.007,Color(.104,.169,.205))
    _panel(m,Vector3(.019,.052,.006),Vector2(.034,.04),.006,Color(.087,.09,.092),true)
    for offset in [Vector2(.012,.062),Vector2(.026,.052),Vector2(.012,.042)]:
        _panel(m,Vector3(offset.x,offset.y,.0068),Vector2(.012,.012),.006,Color(.006,.009,.013),true)
    var mat := StandardMaterial3D.new()
    mat.cull_mode=BaseMaterial3D.CULL_DISABLED
    mat.vertex_color_use_as_albedo=true
    mat.roughness=.28
    mat.metallic=.23
    m.set_material(mat)
    _device=m.commit()
    return _device

func _init() -> void:
    mesh = _mesh()
    cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

func sync(a: Human) -> void:
    visible = a.clip in HOLD
    if not visible:
        return
    if a.clip=="photo":
        var left := a.joint_local("LeftFinger2").origin
        var right := a.joint_local("RightFinger2").origin
        var across := (left-right).normalized()
        var normal := Vector3.UP.cross(across).normalized()
        var grip := right.lerp(a.joint_local("RightFinger21").origin,.41)
        transform=Transform3D(Basis(normal.cross(across),across,normal),grip+across*.065+normal*.007)
        return
    if a.clip!=_last:
        _last=a.clip
        var clip := a.current
        var frame := floori(minf(.93,float(clip.duration)*.65)*clip.count/clip.duration)
        var slot: int = frame*a.model.bones.size()+int(a.slots.RightHand)
        var q: Vector4=clip.q[slot]
        var rest := Transform3D(Basis(Quaternion(q.x,q.y,q.z,q.w).normalized()),clip.p[slot])
        var call := a.clip.begins_with("phone")
        var orientation := Basis(Vector3.UP,-PI*.5) if call else Basis(Vector3.RIGHT,.76)
        _bind=rest.basis.inverse()*orientation
    var basis_at := a.joint_local("RightHand").basis*_bind
    var finger := a.joint_local("RightFinger2").origin.lerp(a.joint_local("RightFinger21").origin,.43)
    transform=Transform3D(basis_at,finger-basis_at.z*.008+basis_at.x*.006)
