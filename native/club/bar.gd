extends Node3D
## A short service gesture layered on the native player's existing pose.
## The glass is owned by the room, so changing avatar never reparents it.
const Human=preload("res://humans/human.gd")
var sip:=-1.
var arm: Array=[]
var body_id:=""
var liquid: StandardMaterial3D
var staff_speed:=.0
var staff_serving:=.0

func _piece(mesh: PrimitiveMesh,color: Color,rough: float,y: float,metal:=.0) -> void:
    var material:=StandardMaterial3D.new()
    material.albedo_color=color
    material.roughness=rough
    material.metallic=metal
    if color.a<.99:
        material.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
        material.cull_mode=BaseMaterial3D.CULL_DISABLED
    mesh.material=material
    var item:=MeshInstance3D.new()
    item.mesh=mesh
    item.position.y=y
    item.layers=1<<11
    item.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    add_child(item)

func _ready() -> void:
    var tumbler:=CylinderMesh.new()
    tumbler.top_radius=.037
    tumbler.bottom_radius=.031
    tumbler.height=.114
    tumbler.cap_top=false
    tumbler.radial_segments=24
    _piece(tumbler,Color(.86,.95,1.,.31),.092,.0)
    var juice:=CylinderMesh.new()
    juice.top_radius=.033
    juice.bottom_radius=.029
    juice.height=.075
    juice.radial_segments=24
    _piece(juice,Color("d57d27"),.16,-.01)
    liquid=juice.material
    var lip:=TorusMesh.new()
    lip.inner_radius=.035
    lip.outer_radius=.0375
    lip.rings=24
    lip.ring_segments=8
    _piece(lip,Color("f6dc9e"),.194,.057,.69)
    hide()

func serve(ink:=Color("d57d27")) -> void:
    liquid.albedo_color=ink
    sip=.0
    staff_serving=2.23

func reset() -> void:
    hide()
    sip=-1.
    staff_speed=.0
    staff_serving=.0

func service(dt: float,staff: Human,visitor: Vector3) -> void:
    staff_serving=maxf(.0,staff_serving-dt)
    var nearby:=visitor.x< -4.3 and visitor.z> -3. and visitor.z<5.85
    var dest:=clampf(visitor.z,-2.36,4.76) if nearby else 3.32+.46*sin(staff.clock*.38)
    var dz:=dest-staff.position.z
    var goal:=signf(dz)*minf(1.46,maxf(.0,absf(dz)-.19)*2.65)
    if not nearby and absf(dz)<.75:
        goal=.0
    var face:=atan2(.19,goal) if absf(goal)>.14 else PI*.5
    staff.rotation.y=lerp_angle(staff.rotation.y,face,1.-exp(-dt*9.))
    staff_speed=move_toward(staff_speed,goal,dt*4.33)
    staff.position.z=clampf(staff.position.z+staff_speed*dt,-2.4,4.8)
    if absf(staff_speed)>.18:
        staff.play("walk",.19,clampf(absf(staff_speed)/maxf(.6,staff.natural_speed("walk")),.51,1.27))
    elif staff_serving>.0:
        staff.play("nod",.22,.96)
    else:
        staff.play("stand",.29,.89)

func advance(dt: float,a: Human) -> void:
    if sip<.0:
        return
    sip+=dt
    if a.clip!="drink" or sip>=2.29:
        sip=-1.
        hide()
        return
    if body_id!=a.person_id:
        body_id=a.person_id
        var fingers: Array[int]=[]
        for j in a.model.bones.size():
            if a.model.bones[j].begins_with("RightFinger"):
                fingers.append(j)
        arm=[a.slots.RightArm,a.slots.RightForeArm,a.slots.RightHand,fingers]
    var fade:=smoothstep(.0,.32,sip)*(1.-smoothstep(2.02,2.29,sip))
    var rise:=smoothstep(.35,1.09,sip)*(1.-smoothstep(1.49,2.07,sip))
    var tilt:=.81*smoothstep(.86,1.32,sip)*(1.-smoothstep(1.45,1.75,sip))
    var turn:=Basis(Vector3.RIGHT,-tilt)
    var wrist:=a.joint_local("RightHand")
    var grip:=a.joint_local("RightFinger2").origin.lerp(a.joint_local("RightFinger21").origin,.82)
    var offset:=grip+Vector3(.003,.003,-.032)-wrist.origin
    var held:=wrist.origin+offset+Vector3(-.008,.015,.1)
    var lip:=a.joint_local("Head").origin+Vector3(-.012,.024,.115)
    var center:=held.lerp(lip-turn*Vector3(.0,.057,-.034),rise)
    center.z+=.091*sin(PI*rise)
    var desired:=wrist.origin.lerp(center-turn*offset,fade)
    # Use the player's own two-link solver. Keep a clean copy of its pose
    # for the next interpolation and for the immediate return to the street.
    var original: Array[Transform3D]=a.matrices.duplicate()
    a._chain(arm,desired,Vector3(-.8,-1.,-.37))
    var move:=Transform3D(turn*wrist.basis,a.matrices[arm[2]].origin)*wrist.affine_inverse()
    a.matrices[arm[2]]=move*wrist
    for j in arm[3]:
        a.matrices[j]=move*original[j]
    for j in range(a.matrices.size()):
        if j==arm[0] or j==arm[1] or j==arm[2] or j in arm[3]:
            RenderingServer.skeleton_bone_set_transform(a.skeleton,j,a.matrices[j]*a.model.inverse[j])
    var center_actual: Vector3=a.matrices[arm[2]].origin+turn*offset
    global_transform=a.global_transform*Transform3D(turn,center_actual)
    a.matrices=original
    visible=fade>.29
