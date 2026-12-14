extends RefCounted
## Die Haltung stammt aus der Greifbewegung der jeweiligen Figur. Den Wert
## gibt es auf dem Mesh erst bei der Auflösung, auch von hinten keine Vorschau.
const Human=preload("res://humans/human.gd")
var actor: Human
var paper: MeshInstance3D
var rank: Label3D
var _arm: Array
var _hand: Basis
var _grip: Array[Transform3D]=[]
var _start:=.0
var _reveal:=INF
var _twitch:=false

func _sheet(tint: Color,width: float,height: float,d: float) -> MeshInstance3D:
    var rect:=QuadMesh.new()
    rect.size=Vector2(width,height)
    var mat:=StandardMaterial3D.new()
    mat.albedo_color=tint
    mat.cull_mode=BaseMaterial3D.CULL_DISABLED
    mat.roughness=.68
    rect.material=mat
    var item:=MeshInstance3D.new()
    item.mesh=rect
    item.position.z=d
    item.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    item.layers=1<<15
    return item

func deal(a: Human,nervous: bool) -> void:
    discard()
    if a._quality>1 or not a.model.clips.has("text") or a.impact_pose or a.carrying>.01:
        return
    actor=a
    _twitch=nervous
    _start=a.clock
    _reveal=INF
    paper=_sheet(Color("ffefcc"),.069,.098,.0)
    paper.hide()
    a.add_child(paper)
    paper.add_child(_sheet(Color("981a37"),.061,.09,.0005))
    var diamond:=_sheet(Color("e5c57f"),.03,.03,.001)
    diamond.rotation.z=PI*.25
    paper.add_child(diamond)
    rank=Label3D.new()
    rank.font_size=64
    rank.pixel_size=.00085
    rank.outline_size=0
    rank.modulate=Color("761327")
    rank.position=Vector3(.0,.004,-.001)
    rank.rotation.y=PI
    rank.layers=1<<15
    rank.hide()
    paper.add_child(rank)
    var take: Dictionary=a.model.clips.text
    var frame:=floori(minf(.93,take.duration*.65)*take.count/take.duration)
    var at:=frame*a.matrices.size()
    var fingers: Array[int]=[]
    var hand: int=a.slots.RightHand
    var q: Vector4=take.q[at+hand]
    _hand=Basis(Quaternion(q.x,q.y,q.z,q.w).normalized())
    var wrist:=Transform3D(_hand,take.p[at+hand]).affine_inverse()
    _grip.clear()
    for i in a.model.bones.size():
        if a.model.bones[i].begins_with("RightFinger"):
            q=take.q[at+i]
            fingers.append(i)
            _grip.append(wrist*Transform3D(Basis(Quaternion(q.x,q.y,q.z,q.w).normalized()),take.p[at+i]))
    _arm=[a.slots.RightArm,a.slots.RightForeArm,hand,fingers]
    resume()

func resume() -> void:
    if is_instance_valid(actor) and is_instance_valid(paper) and not actor.impact_pose:
        actor.impact_pose=self

func reveal(letter: String) -> void:
    if not is_instance_valid(paper):
        return
    _reveal=actor.clock
    rank.text=letter
    rank.show()
    resume()

func discard() -> void:
    if is_instance_valid(actor) and actor.impact_pose==self:
        actor.impact_pose=null
    if is_instance_valid(paper):
        paper.hide()
        paper.queue_free()
    actor=null
    paper=null
    rank=null

func apply(pose: Array[Transform3D],_time: float) -> bool:
    if not is_instance_valid(paper):
        return false
    var t:=actor.clock-_start
    var amount:=smoothstep(.0,.42,t)
    var turn:=smoothstep(.04,.53,actor.clock-_reveal)
    var wobble:=(.026 if _twitch else .004)*sin(t*16.3)*exp(-t*.94)
    var shoulder: Vector3=pose[_arm[0]].origin
    var eye:=pose[actor.slots.Head].origin
    var reach:=Vector3(shoulder.x*.77,eye.y-.30+.092*turn+.014*sin(3.9*t),eye.z+.263+.051*turn)
    var hand: int=_arm[2]
    actor._chain(_arm,pose[hand].origin.lerp(reach,amount),Vector3(-.85,-1.,-.24))
    var tilt:=Basis(Vector3.RIGHT,-.39-.33*turn)*Basis(Vector3.UP,wobble)
    var previous:=pose[hand]
    pose[hand].basis=previous.basis.slerp(tilt*_hand,amount).orthonormalized()
    var old:=previous.affine_inverse()
    for i in _grip.size():
        var j: int=_arm[3][i]
        pose[j]=pose[hand]*(old*pose[j]).interpolate_with(_grip[i],amount)
    var thumb: Vector3=pose[actor.slots.RightFinger2].origin
    var grip:=thumb.lerp(pose[actor.slots.RightFinger21].origin,.43)
    var basis_at:=tilt*Basis(Vector3.RIGHT,.76)*Basis(Vector3.UP,PI*turn)
    paper.transform=Transform3D(basis_at,grip+basis_at.y*.024-tilt.z*.009)
    paper.visible=amount>.61
    return true
