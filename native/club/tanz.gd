extends Node3D
const Packed=preload("res://packed.gd")
const Portrait=preload("res://club/portraet.gd")
const Spring=preload("res://club/feder.gd")
const H:=1./120.
const LINKS=["BustL","BustR","JiggleL","JiggleR","Head","LeftHand","RightHand"]
const FABRIC=[Color("b41345"),Color("029492"),Color("7337ba"),Color("6d1737")]
# Natural frequency, damping and travel differ for the four fitted costumes.
const FITS:=[
    [2.26,.39,.042,2.52,.38,.057],
    [2.14,.42,.045,2.32,.37,.062],
    [2.51,.44,.038,2.63,.40,.051],
    [2.43,.46,.039,2.45,.38,.059]
]
var mark:=Vector3.ZERO
var _heels:=.0
var _foot_height:=Vector2.ZERO
var _face: MeshInstance3D
var _portrait: Portrait
var _phase:=.0
var skeleton: RID
var positions: PackedVector3Array
var rotations: PackedVector4Array
var inverse: Array[Transform3D]=[]
var pose: Array[Transform3D]=[]
var joints: Dictionary
var elements: Array[MeshInstance3D]=[]
var springs: Array[Spring]=[]
var anchors:=PackedInt32Array()
var frames: int
var count: int
var duration: float
var elapsed:=0.
var remainder:=0.
var gratitude:=.0
var teasing:=false
var speech:=.0
var active:=true
var dynamic:=true

var _model: Dictionary

func setup(person: String,index: int,solo:=false,assets=null,source=null) -> void:
    if assets==null:
        assets=preload("res://club/vorladen.gd").new()
    name=person.capitalize()
    _phase=index*1.79
    var file: Packed
    if source:
        _model=source._model
        _portrait=source._portrait
    else:
        file=assets.take(person)
        _model=file.header
        file.skip(2) # Original animation replaced by the selected score.
    var hd:=_model
    var where: Array=hd.stage
    mark=Vector3(where[0],where[1],where[2])
    frames=int(hd.count)
    count=hd.bones.size()
    duration=hd.duration
    var private_dance:=solo or index==3
    var score: Packed=assets.take(person+("_solo" if private_dance else "_revue"))
    assert(score.header.bones==hd.bones and score.header.count==hd.count and score.header.solo==private_dance)
    positions=score.next()
    rotations=score.next()
    assert(score.done() and positions.size()==frames*count and rotations.size()==frames*count)
    if private_dance:
        mark=Vector3.ZERO
    skeleton=RenderingServer.skeleton_create()
    RenderingServer.skeleton_allocate_data(skeleton,count,false)
    for i in count:
        var v: Array=score.header.rest[i]
        joints[hd.bones[i]]=i
        inverse.append(Transform3D(Basis(Quaternion(v[3],v[4],v[5],v[6]).normalized()),Vector3(v[0],v[1],v[2])).inverse())
        pose.append(Transform3D.IDENTITY)
    var ankle: Array=hd.rest[joints.LeftFoot]
    var toe: Array=hd.rest[joints.LeftToeBase]
    _foot_height=Vector2(ankle[1],hd.rest[joints.RightFoot][1])
    _heels=maxf(.0,minf(float(ankle[1])-.091,float(toe[1])-.043))
    for link in LINKS:
        anchors.append(joints[link])
    # Left/right anchors accelerate independently as the hip and shoulders
    # roll. Stiffness is tuned to the support of each performer's costume.
    var fit: Array=FITS[index]
    for factor: float in [1.,1.029]:
        springs.append(Spring.new(fit[0]*factor,fit[1],fit[2],Vector3(.68,1.04,.69)))
    for factor: float in [.976,1.]:
        springs.append(Spring.new(fit[3]*factor,fit[4],fit[5],Vector3(.78,1.11,.76)))
    springs.append(Spring.new(1.76,.46,.113,Vector3(.95,.36,.83)))
    for wrist in 2:
        springs.append(Spring.new(3.35,.61,.015,Vector3(.46,.51,.46)))
    if source:
        # Share geometry and texture data only. Each room has its own pose,
        # expression, costume colour and springs.
        for original: MeshInstance3D in source.elements:
            var item:=_attach(original.mesh,original.name)
            if original.name=="suit":
                item.material_override=original.get_active_material(0).duplicate()
    else:
        _build_model(file,assets,person,index)
    seek([.0,4.266666667,20.266666667,0.][index])

func _build_model(file: Packed,assets,person: String,index: int) -> void:
    var hd:=_model
    var costume_mesh: Packed=assets.take(person+"_schnitt")
    assert(costume_mesh.header.bones==hd.bones and costume_mesh.header.name==person)
    var head: Packed=assets.take("portraet_"+person)
    _portrait=Portrait.new()
    for part in hd.surfaces:
        if part=="face":
            file.skip(7)
            _attach(_portrait.surface(head,assets,person),part)
            continue
        var mesh:=ArrayMesh.new()
        var a:=[]
        a.resize(Mesh.ARRAY_MAX)
        if part=="suit":
            file.skip(7) # The fitted costume replaces the entire surface.
            a[Mesh.ARRAY_VERTEX]=costume_mesh.next()
            a[Mesh.ARRAY_NORMAL]=costume_mesh.next()
            a[Mesh.ARRAY_WEIGHTS]=costume_mesh.next()
            a[Mesh.ARRAY_BONES]=costume_mesh.next()
            a[Mesh.ARRAY_TEX_UV]=costume_mesh.next()
            a[Mesh.ARRAY_INDEX]=costume_mesh.next()
            a[Mesh.ARRAY_CUSTOM0]=costume_mesh.next()
            assert(costume_mesh.done() and a[Mesh.ARRAY_VERTEX].size()==head.header.suit)
            a[Mesh.ARRAY_COLOR]=head.next()
        else:
            a[Mesh.ARRAY_VERTEX]=file.next()
            a[Mesh.ARRAY_NORMAL]=file.next()
            a[Mesh.ARRAY_TEX_UV]=file.next()
            a[Mesh.ARRAY_INDEX]=file.next()
            a[Mesh.ARRAY_BONES]=file.next()
            a[Mesh.ARRAY_WEIGHTS]=file.next()
            a[Mesh.ARRAY_CUSTOM0]=file.next()
        if part=="hair":
            a[Mesh.ARRAY_COLOR]=file.next()
            Portrait.hair(a,head)
        mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,a,[],{},Mesh.ARRAY_CUSTOM_RGBA_FLOAT<<Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT)
        var material:=ShaderMaterial.new()
        if part=="hair":
            material.shader=preload("res://club/straehnen.gdshader")
        else:
            material.shader=preload("res://club/revue.gdshader")
            material.set_shader_parameter("pores",assets.texture("portraet_poren"))
            material.set_shader_parameter("silk",FABRIC[index])
            material.set_shader_parameter("cut",index)
            material.set_shader_parameter("atlas",assets.texture(person+"_"+part))
        mesh.surface_set_material(0,material)
        _attach(mesh,part)
    assert(file.done())

func _attach(mesh: Mesh,part: String) -> MeshInstance3D:
    var item:=MeshInstance3D.new()
    item.name=part
    if part=="face":
        _face=item
    item.layers=1<<15
    item.mesh=mesh
    item.skeleton=NodePath()
    item.custom_aabb=AABB(Vector3(-1.85,-.18,-1.7),Vector3(3.7,2.77,3.55))
    add_child(item)
    elements.append(item)
    RenderingServer.instance_attach_skeleton(item.get_instance(),skeleton)
    return item

func _exit_tree() -> void:
    if skeleton.is_valid():
        for item in elements:
            RenderingServer.instance_attach_skeleton(item.get_instance(),RID())
        RenderingServer.free_rid(skeleton)
        skeleton=RID()

func _point(j: int,a: int,u: float) -> Vector3:
    var i:=a*count+j
    var n:=positions.size()
    return positions[i].cubic_interpolate(positions[(i+count)%n],positions[(i+n-count)%n],positions[(i+count*2)%n],u)

func seek(t: float) -> void:
    elapsed=fposmod(t,duration)
    remainder=0.
    var frame:=elapsed*frames/duration
    for i in springs.size():
        springs[i].reset(_anchor_point(i,floori(frame),fmod(frame,1.)))
    display()

func _anchor_point(i: int,a: int,u: float) -> Vector3:
    var origin:=_point(anchors[i],a,u)
    # Measure acceleration at the outer fabric and hair, off the rotation
    # axis. A stationary turn then excites the springs without canned noise.
    if i<=4:
        var j:=anchors[i]
        var left:=rotations[a*count+j]
        var right:=rotations[((a+1)%frames)*count+j]
        var q:=left.lerp(-right if left.dot(right)<0. else right,u).normalized()
        var turn:=Basis(Quaternion(q.x,q.y,q.z,q.w))*inverse[j].basis
        if i==4:
            origin+=turn*Vector3(.0,.105,-.077)
        else:
            var offset:=Vector3(.0,.027,.037) if i<2 else Vector3(.012,.017,-.057)
            offset.x*=1. if i%2==0 else -1.
            origin+=turn*offset
    return origin

func stage_costume(index: int) -> void:
    var fabric: ShaderMaterial=elements[0].get_active_material(0)
    fabric.set_shader_parameter("silk",FABRIC[index])

func costume(index: int) -> void:
    var fabric: ShaderMaterial=elements[0].get_active_material(0)
    fabric.set_shader_parameter("silk",[Color("cc123e"),Color("efb752"),Color("742bbc")][index])

func advance(dt: float) -> void:
    gratitude=move_toward(gratitude,.0,dt*.41)
    if dt<=.0:
        return
    if dt>.25:
        seek(elapsed+dt if active else elapsed)
        return
    remainder+=dt
    while remainder+1e-9>=H:
        remainder-=H
        if active:
            elapsed=fposmod(elapsed+H,duration)
        var f:=elapsed*frames/duration
        var a:=floori(f)
        for i in springs.size():
            springs[i].integrate(_anchor_point(i,a,f-a),H)
    display()

func display() -> void:
    var f:=fposmod(elapsed+(remainder if active else 0.),duration)*frames/duration
    var a:=floori(f)
    var u:=f-a
    for j in count:
        var l:=rotations[a*count+j]
        var r:=rotations[((a+1)%frames)*count+j]
        var q:=l.lerp(-r if l.dot(r)<0. else r,u).normalized()
        pose[j]=Transform3D(Basis(Quaternion(q.x,q.y,q.z,q.w)),_point(j,a,u))
    if dynamic:
        for i in 4:
            var displacement:=springs[i].sample(remainder)
            var partner:=springs[i^1].sample(remainder)
            # A continuous garment slightly couples the pair while allowing
            # the loaded side to lag through each change of direction.
            var shift:=displacement.lerp(partner,.10)
            var slot:=anchors[i]
            var frame:=pose[slot].basis*inverse[slot].basis
            var local:=frame.transposed()*shift
            # Tilt the weighted region around its own support. The sign of
            # the pitch reverses between front and back of the torso.
            var pitch:=clampf(local.y*(1.9 if i>=2 else -1.6),-.085,.085)
            var tilt:=Basis(Vector3.RIGHT,pitch)*Basis(Vector3.BACK,clampf(local.x*1.1,-.055,.055))
            pose[slot].origin+=shift
            pose[slot].basis=frame*tilt*frame.transposed()*pose[slot].basis
    _head_pose(f/frames*TAU)
    for j in count:
        RenderingServer.skeleton_bone_set_transform(skeleton,j,pose[j]*inverse[j])
    elements[2].set_instance_shader_parameter("tail",springs[4].sample(remainder) if dynamic else Vector3.ZERO)
    elements[0].set_instance_shader_parameter("tail",springs[4].sample(remainder) if dynamic else Vector3.ZERO)
    elements[0].set_instance_shader_parameter("left_cuff",springs[5].sample(remainder) if dynamic else Vector3.ZERO)
    elements[0].set_instance_shader_parameter("right_cuff",springs[6].sample(remainder) if dynamic else Vector3.ZERO)
    _expression(f/frames*TAU)

func _head_pose(phase: float) -> void:
    # The takes include deep bows and turns. Only ease the chin up when
    # looking into the room. Keep every rotation relative to the baked take.
    if not is_inside_tree():
        return
    var camera:=get_viewport().get_camera_3d()
    if not camera:
        return
    var head: int=joints.Head
    var neck: int=joints.neck
    var facing:=pose[head].basis*inverse[head].basis
    var eye:=pose[head].origin+facing*Vector3(.0,.091,.077)
    var to_view:=eye.direction_to(to_local(camera.global_position))
    var front:=smoothstep(.48,.92,facing.z.dot(to_view))
    var look:=maxf(gratitude,.54+.32*sin(phase*3.+_phase-.6))
    var seated:=mark==Vector3.ZERO
    var lift:=.046 if seated else .072
    var target:=Vector3(to_view.x*.8,clampf(to_view.y+lift,-.12,.13),to_view.z).normalized()
    var weight:=front*(.38+.48*look)
    var swing:=Quaternion(facing.z.normalized(),target)
    var angle:=swing.get_angle()
    if angle<.0001:
        return
    var correction:=Quaternion.IDENTITY.slerp(swing,minf(weight,.28/angle))
    var response:=1.-gratitude
    var nod:=smoothstep(.0,.092,response)*(1.-smoothstep(.092,.24,response))
    var reply:=smoothstep(.0,.13,response)*(1.-smoothstep(.34,.81,response))*front
    if seated and teasing:
        correction=Quaternion(facing.y.normalized(),.105*sin(response*15.)*reply)*correction
    else:
        correction=Quaternion(facing.x.normalized(),.111*nod*front)*correction
    if seated:
        correction=Quaternion(facing.z.normalized(),(.107 if teasing else -.092)*reply)*correction
    var base:=Basis(Quaternion.IDENTITY.slerp(correction,.32))
    pose[head].origin=pose[neck].origin+base*(pose[head].origin-pose[neck].origin)
    pose[neck].basis=base*pose[neck].basis
    pose[head].basis=Basis(correction)*pose[head].basis

func _expression(phase: float) -> void:
    var t:=fposmod(elapsed+remainder+_phase,duration)
    var viewer:=Vector3.ZERO
    if is_inside_tree():
        var camera:=get_viewport().get_camera_3d()
        if camera:
            var head: int=joints.Head
            var gaze:=pose[head].basis*inverse[head].basis
            var offset:=to_local(camera.global_position)-pose[head].origin
            viewer=gaze.transposed()*offset-_portrait.center
    _portrait.play(_face,t,phase,_phase,viewer,gratitude,teasing,speech)

func joint_local(key: String) -> Vector3:
    return pose[joints[key]].origin

func stamp(contacts) -> void:
    # Feet travel within the baked pose. Follow the actual weight-bearing
    # location instead of leaving a round shadow at the stage origin.
    var ground:=joint("Hips")
    ground.y=global_position.y
    contacts.actor(self,ground,false,-_heels)
    # On a raised sole the ankle can be 21 cm above a planted toe. Use
    # the fitted shoe's bind height to anchor its two contact patches.
    for i in 2:
        var side: String="Left" if i==0 else "Right"
        var foot: int=joints[side+"Foot"]
        var ankle:=joint(side+"Foot")
        var toe:=joint(side+"ToeBase")
        var gap:=maxf(.0,pose[foot].origin.y-_foot_height[i]-.002)
        var firmness:=1.-smoothstep(.0,.059,gap)
        var step:=toe-ankle
        var heading:=atan2(step.x,step.z)
        var heel:=ankle.lerp(toe,.12)
        heel.y=ground.y+.009
        toe.y=heel.y
        contacts._stamp(heel,heading,.122+gap,.14+gap,firmness*.81,.0)
        contacts._stamp(toe,heading,.175+gap,.211+gap,firmness*.76,.0)

# Same contact-shadow interface as the moving people in the street.
var height:=1.77
func joint(key: String) -> Vector3:
    return global_transform*joint_local(key)
