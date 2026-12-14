extends RefCounted

## The walking animator remains parked, down to its in-progress transitions and
## foot locks. Pose the player's real skin on its own calibrated skeleton, then
## put back the exact matrices, blend shapes and per-instance face parameters.
const Remote=preload("res://linse/stativ.gd")
const Hand=preload("res://play/kraulen_arm.gd")
const Actor=preload("res://humans/human.gd")
const POSES:=["Porträt","V-Zeichen","Gude!","Aloha","Oh weh","Da lang!"]
const EXPRESSIONS:=["Lächeln","Lachkrampf","Kussmund","Erwischt!","Skepsis","Schmollmund","Zwinkern"]
const PARAMETERS:=[&"expression",&"mimic",&"vergence",&"head_frame",&"accent"]
# Smile, jaw, eyebrow lift, squint. Lip purse, compressed lips, frown, asymmetry.
const FACE:=[
    Vector4(.58,.061,.14,.12), Vector4(.96,.32,.27,.39),
    Vector4(.099,.066,.26,.13), Vector4(.01,.48,.97,.0),
    Vector4(.34,.0,.46,.21), Vector4(.0,.015,.057,.22), Vector4(.72,.087,.27,.078)]
const LIPS:=[
    Vector4(.0,.0,.0,.05), Vector4(.0,.0,.0,.02),
    Vector4(.99,.16,.0,.0), Vector4(.86,.0,.0,.0),
    Vector4(.0,.37,.31,.32), Vector4(.56,.58,.82,.09), Vector4(.0,.03,.0,.0)]
# Body yaw, inclination of shoulders, head tilt and deliberate chin angle.
const BODY:=[
    Vector4(.315,-.053,.052,.007), Vector4(.32,-.13,-.184,.058),
    Vector4(.205,.033,.151,-.016), Vector4(.42,.027,-.116,.109),
    Vector4(.28,-.04,.21,.159), Vector4(.072,-.089,-.09,-.063)]
var actor: Actor
var _hand: Hand
var _remote: Remote
var _face: MeshInstance3D
var _original: Transform3D
var _prior: Array[Transform3D]
var _base: Array[Transform3D]
var _features: Array=[]
var _curves:=PackedFloat32Array()
var _right:=[]
var _shape:=FACE[0] as Vector4
var _lips:=LIPS[0] as Vector4
var _body:=BODY[0] as Vector4
var _wrist:=Vector3.ZERO
var _gesture:=.0
var _fingers:=Vector4.ZERO
var _roll:=.0
var _palm:=.0
var _wink:=.0
var _shaka:=.0
var _clock:=.0
var _scale:=1.

func take(hero: Actor) -> void:
    actor=hero
    _face=actor.parts.face
    _scale=actor.height/1.82
    _original=actor.transform
    _prior=actor.matrices.duplicate()
    for channel in PARAMETERS: _features.append(_face.get_instance_shader_parameter(channel))
    for j in _face.get_blend_shape_count(): _curves.append(_face.get_blend_shape_value(j))
    # One neutral sample. No cyclic shifting of the feet on the pavement.
    var rest: Dictionary=actor.model.clips.stand
    for j in actor.matrices.size():
        var q: Vector4=rest.q[j]
        _base.append(Transform3D(Basis(Quaternion(q.x,q.y,q.z,q.w).normalized()),rest.p[j]))
    actor.matrices.assign(_base)
    _hand=Hand.new(actor,false)
    actor.matrices.assign(_prior)
    var fingers: Array[int]=[]
    for i in actor.model.bones.size():
        if actor.model.bones[i].begins_with("RightFinger"): fingers.append(i)
    _right=[actor.slots.RightArm,actor.slots.RightForeArm,actor.slots.RightHand,fingers]

func restore() -> void:
    if not is_instance_valid(actor) or not is_instance_valid(_face): return
    actor.transform=_original
    actor.matrices.assign(_prior)
    _upload()
    for i in PARAMETERS.size(): _face.set_instance_shader_parameter(PARAMETERS[i],_features[i])
    for i in _curves.size(): _face.set_blend_shape_value(i,_curves[i])
    actor.reset_physics_interpolation()

func _upload() -> void:
    for j in actor.matrices.size():
        RenderingServer.skeleton_bone_set_transform(actor.skeleton,j,actor.matrices[j]*actor.model.inverse[j])

func _around(b: Basis,p: Vector3) -> Transform3D:
    return Transform3D(b,p-b*p)

func _expression(expression: int,ease: float) -> void:
    _shape=_shape.lerp(FACE[expression],ease)
    _lips=_lips.lerp(LIPS[expression],ease)
    _wink=lerpf(_wink,1. if expression==6 else .0,ease)

func remote(dt: float,heading: float,lens: Vector3,posture: int,expression: int,snap: bool,opening: bool) -> void:
    if not _remote: _remote=Remote.new()
    _clock+=dt
    _expression(expression,1. if snap else 1.-exp(-dt*12.7))
    _remote.play(actor,dt,heading,posture,snap)
    _remote.look(actor,lens)
    _mimic(actor.to_local(lens),opening)
    _upload()

# Returns the anatomical eye midpoint after spinal motion, before projection.
func pose(dt: float,heading: float,elevation: float,posture: int,expression: int,snap: bool) -> Vector3:
    _clock+=dt
    var ease:=1. if snap else 1.-exp(-dt*12.7)
    _body=_body.lerp(BODY[posture],ease)
    _expression(expression,ease)
    var bones:=actor.matrices
    bones.assign(_base)
    actor.rotation.y=heading+_body.x
    var breath:=sin(_clock*2.63)
    var chuckle:=smoothstep(.64,.99,_shape.x)
    var bounce:=.026*chuckle*sin(_clock*14.1)
    var trunk:=Basis.from_euler(Vector3(.026+.009*breath+bounce,-.038,_body.y+.008*sin(_clock*1.67)))
    var spine:=_around(trunk,bones[1].origin)
    for j in range(2,actor.slots.LeftUpLeg):
        bones[j]=spine*bones[j]
    var axis:=Basis.from_euler(Vector3(
        -elevation*.81+_body.w+bounce-.074*chuckle+.007*breath,
        -_body.x*.79+.12*_lips.w+.018*sin(_clock*1.43),
        _body.z+.019*sin(_clock*2.31)+.115*_lips.w))
    var old: Basis=(bones[5].basis*actor.model.inverse[5].basis).orthonormalized()
    var swivel:=axis*old.transposed()
    var neck:=Basis.IDENTITY.slerp(swivel,.43)
    bones[4].basis=neck*bones[4].basis
    bones[5].origin=bones[4].origin+neck*(bones[5].origin-bones[4].origin)
    bones[5].basis=swivel*bones[5].basis
    _free_hand(posture,ease)
    return actor.eyes_world()

# Rotate the clavicle before reaching. The elbow pole lives below the optical
# axis. Length clamping and the rigid finger transport come from the player rig.
func finish(lens: Vector3,opening: bool) -> void:
    var local:=actor.to_local(lens)
    var bones:=actor.matrices
    var arm: int=_right[0]
    var shoulder: int=actor.slots.RightShoulder
    var pivot:=bones[shoulder].origin
    var old:=pivot.direction_to(bones[arm].origin)
    var toward:=Vector3(-.72,.05+clampf(local.y-pivot.y,-.32,.42),.72).normalized()
    var raise:=_around(Basis(Quaternion(old,toward)),pivot)
    for j in range(shoulder,actor.slots.LeftUpLeg): bones[j]=raise*bones[j]
    var grip:=local+Vector3(-.055,-.159,.022)*_scale
    actor._chain(_right,grip,Vector3(-.61,-1.,-.12))
    _mimic(local,opening)
    _upload()

# Actor-space left palm. Build its frame from the metacarpals on each model,
# then bend each phalanx about its own pivot. No floating hands or scaled bones.
func _free_hand(posture: int,ease: float) -> void:
    var bones:=actor.matrices
    var eye:=bones[5]*actor.model.eye_center
    var offset:=Vector3(.32,-.43,.09)
    var roll:=-.096
    var palm:=.0
    var curl:=Vector4.ZERO
    var wave:=sin(_clock*7.7)
    match posture:
        1:
            offset=Vector3(.168,-.10,.081)
            roll=-.073
            curl=Vector4(.0,.0,1.,1.)
        2:
            offset=Vector3(.221+.026*wave,-.082,.071)
            roll=-.112+.363*wave
        3:
            offset=Vector3(.184,-.129,.087)
            roll=.93
            palm=2.86
            curl=Vector4(.88,.96,.96,.0)
        4:
            offset=Vector3(.117,.052,.056)
            roll=1.36
            palm=2.92
        5:
            offset=Vector3(.194,-.084,.041)
            roll=-.89
            palm=-.37
            curl=Vector4(.0,.91,.94,.97)
    _gesture=lerpf(_gesture,1. if posture else .0,ease)
    _fingers=_fingers.lerp(curl,ease)
    _shaka=lerpf(_shaka,1. if posture==3 else .0,ease)
    _wrist=_wrist.lerp(offset,ease)
    _roll=lerpf(_roll,roll,ease)
    _palm=lerpf(_palm,palm,ease)
    if _gesture<.003: return
    var destination:=Basis(Vector3.UP,-_body.x-.215)*Basis(Vector3.BACK,_roll)*Basis(Vector3.UP,_palm)*Basis(Vector3.RIGHT,-.074)
    var patch:=eye+_wrist*_scale+destination.y*.079*_scale
    _hand.place(actor,patch,destination.y,destination.z,Vector3(.96,-1.,-.12),_gesture,.091,.07)
    var fingers: Array=_hand.chain[3]
    for i in 4:
        var first: int=fingers[3*(i+1)]
        var bent:=_fingers[i]
        var splay: float=[.174,-.008,-.093,-.206][i]
        if i<2: splay+=.216*_fingers.z*(1. if i==0 else -1.)
        if i==3: splay-=.337*_shaka
        var direction:=destination*Basis(Vector3.BACK,splay)
        for k in 3:
            var id:=first+k
            var point:=bones[id].origin
            var aim:=point.direction_to(bones[id+1].origin) if k<2 else bones[id-1].origin.direction_to(point)
            var wanted:=direction*Vector3(.0,cos(bent*(1.11+k*1.12)),sin(bent*(1.11+k*1.12)))
            var rotation:=Basis.IDENTITY.slerp(Basis(Quaternion(aim,wanted.normalized())),_gesture)
            var twist:=_around(rotation,point)
            for m in range(k,3): bones[first+m]=twist*bones[first+m]
    # Thumb opposition. Carry the distal joint around the thenar pad in
    # front of the palm, without driving it through a folded index finger.
    var opposition:=minf(_fingers.z,_fingers.w)
    for k in 2:
        var id: int=fingers[k]
        var point:=bones[id].origin
        var aim:=point.direction_to(bones[id+1].origin)
        var spread:=Vector3(-.69-.39*_shaka,.63-.38*_shaka,.31)
        var closed:=Vector3(.22+.58*k,.77-.19*k,.86-.55*k)
        var wanted:=destination*spread.lerp(closed,opposition).normalized()
        var rotation:=Basis.IDENTITY.slerp(Basis(Quaternion(aim,wanted)),_gesture)
        var twist:=_around(rotation,point)
        for m in range(k,3): bones[fingers[m]]=twist*bones[fingers[m]]

func _mimic(lens: Vector3,opening: bool) -> void:
    var head:=actor.matrices[5]
    var frame: Basis=(head.basis*actor.model.inverse[5].basis).orthonormalized()
    var q:=frame.get_rotation_quaternion()
    var ray:=frame.transposed()*(lens-head*actor.model.eye_center)
    var gaze:=Vector2(atan2(ray.x,ray.z),-atan2(ray.y,Vector2(ray.x,ray.z).length())).limit_length(.34)
    var cycle:=fposmod(_clock+1.57,4.39)
    var blink:=.0 if opening else smoothstep(.0,.058,cycle)*(1.-smoothstep(.073,.178,cycle))
    blink=lerpf(blink,.48,_wink)
    var smile:=_shape.x
    var jaw:=_shape.y*(.94+.06*sin(_clock*8.83))
    var brow:=_shape.z+.013*sin(_clock*2.8)
    var squint:=_shape.w*(1.-blink)
    var anger:=_lips.z
    _face.set_instance_shader_parameter("expression",Vector4(gaze.x,gaze.y,blink,jaw))
    _face.set_instance_shader_parameter("mimic",Vector4(brow,smile,squint,anger))
    _face.set_instance_shader_parameter("vergence",atan2(.5*actor.model.eye_span,maxf(.53,ray.length())))
    _face.set_instance_shader_parameter("head_frame",Vector4(q.x,q.y,q.z,q.w))
    _face.set_instance_shader_parameter("accent",Vector4(.46*_wink,_lips.w*.8,-_lips.w,_lips.x-.53*_lips.y))
    var shapes:=[blink,smile,jaw,brow,squint,_lips.y,.61*_lips.x,.55*_lips.x*(1.-jaw),anger*.78,anger*.32,.13*smile,.11*jaw]
    for j in shapes.size(): _face.set_blend_shape_value(j,shapes[j])
