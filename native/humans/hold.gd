extends RefCounted

## Feed local planar velocities in m/s (+Z forward, +X left) and a signed
## yaw rate in rad/s. Apply after the base animation but before look and IK.
## Do not retain the actor. A player can replace their model during a scene.
const Bank = preload("res://humans/hold_bank.gd")
static var _shared: Bank
var _bank: Bank
var _ids := PackedInt32Array()
var _parent := PackedInt32Array()
var _offset := PackedVector3Array()
var _joint := PackedInt32Array()
var _anchor := PackedInt32Array()
var _relaxed: Array[Transform3D]
var _running: Array[Transform3D]
var _work: Array[Transform3D]
var _heel := PackedVector3Array()
var _arch := PackedVector3Array()
var _ball := PackedVector3Array()
var _toe := PackedVector3Array()
var _angle: Array[Basis]
var _edges: Array[PackedVector4Array]
var _scale := 1.
var _height := .0
var _variation := 0

var weight := 0.
var contacts := Vector2.ZERO
var toes := Vector2.ZERO
var frame := -1.
var rate := 1.
var matches := 0
var _last_start := -1
var _ground := false
var _end := 0.
var _old := -1.
var _old_rate := 1.
var _old_end := 0.
var _blend := 0.
var _duration := .145
var _next_query := .0
var _stopped := .0
var _last_wish := Vector2.ZERO
var _last_yaw := 0.
var controlled:=false

static func release() -> void:
    _shared = null

func reset() -> void:
    weight = 0.
    contacts = Vector2.ZERO
    toes = Vector2.ZERO
    _last_start = -1
    _ground = false
    frame = -1.
    rate = 1.
    _old = -1.
    _next_query = 0.
    _stopped = 0.
    _last_wish = Vector2.ZERO
    _last_yaw = 0.

static func _reference(clip: Dictionary, j: int) -> Transform3D:
    var q: Vector4 = clip.q[j]
    return Transform3D(Basis(Quaternion(q.x,q.y,q.z,q.w).normalized()),clip.p[j])

static func _xyz(a: Array) -> Vector3:
    return Vector3(a[0],a[1],a[2])

func setup(actor, variation_key: int = -1) -> void:
    reset()
    if not _shared:
        _shared = Bank.new()
    _bank = _shared
    var model = actor.model
    var bones: PackedStringArray = model.bones
    var base: Dictionary = model.clips.stand
    var run: Dictionary = model.clips.run
    # Physics query counts and worker timing can change ObjectIDs from one
    # start to the next. Human passes a key derived from the actor's phase.
    var key := variation_key if variation_key >= 0 else int(actor.get_instance_id())
    _variation = key % 1021 if actor.person_id not in ["kaan","jessi"] else 0
    _ids.clear()
    _parent = PackedInt32Array(_bank.header.parents)
    _offset.clear()
    _work.resize(bones.size())
    for i in _bank.width:
        var j := bones.find(_bank.header.bones[i])
        assert(j >= 0)
        _ids.append(j)
        var offset := Vector3.ZERO
        if i > 0:
            var parent := _reference(base,_ids[_parent[i]])
            offset = parent.inverse() * _reference(base,j).origin
        _offset.append(offset)
    # The game stores scale in the inverse bind. These are the already-scaled
    # model-space offsets, including left/right differences and leg lengths.
    _scale = (_offset[15].length()+_offset[16].length())/.855
    _joint.clear()
    _anchor.clear()
    _relaxed.clear()
    _running.clear()
    for j in bones.size():
        if j in _ids:
            continue
        var bone := bones[j]
        var root := _ids[0]
        if bone.begins_with("LeftFinger"):
            root = _ids[9]
        elif bone.begins_with("RightFinger"):
            root = _ids[13]
        elif bone.begins_with("Bust"):
            root = _ids[3]
        _joint.append(j)
        _anchor.append(root)
        _relaxed.append(_reference(base,root).inverse()*_reference(base,j))
        _running.append(_reference(run,root).inverse()*_reference(run,j))
    _heel.clear()
    _arch.clear()
    _ball.clear()
    _toe.clear()
    _angle.clear()
    _edges.clear()
    _height = 0.
    for shoe in _bank.header.shoes[actor.person_id]:
        _height += shoe.height*.5
        _heel.append(_xyz(shoe.heel))
        _arch.append(_xyz(shoe.arch))
        _ball.append(_xyz(shoe.ball))
        _toe.append(_xyz(shoe.toe))
        _angle.append(Basis(Vector3.BACK,-shoe.pitch))
        var vertices := PackedVector4Array()
        for v in shoe.get("edge",[]):
            var w: float = v[6]
            vertices.append(Vector4(v[0],v[1],v[2],1.)*(1.-w))
            vertices.append(Vector4(v[3],v[4],v[5],1.)*w)
        _edges.append(vertices)

func selected_take() -> String:
    return _bank.take(floori(frame)) if _bank else ""

func heel_at(poses: Array[Transform3D], side: int) -> Vector3:
    return poses[_ids[16+4*side]]*_heel[side]

func toe_at(poses: Array[Transform3D], side: int) -> Vector3:
    return poses[_ids[17+4*side]]*_toe[side]

func sole_y(poses: Array[Transform3D], side: int) -> float:
    var foot := poses[_ids[16+4*side]]
    var lowest := minf(minf(heel_at(poses,side).y,toe_at(poses,side).y),
        minf((foot*_arch[side]).y,(foot*_ball[side]).y))
    var toe := poses[_ids[17+4*side]]
    var a := Vector4(foot.basis.x.y,foot.basis.y.y,foot.basis.z.y,foot.origin.y)
    var b := Vector4(toe.basis.x.y,toe.basis.y.y,toe.basis.z.y,toe.origin.y)
    var vertices := _edges[side]
    for i in range(0,vertices.size(),2):
        lowest = minf(lowest,a.dot(vertices[i])+b.dot(vertices[i+1]))
    return lowest

func step(dt: float, local_velocity: Vector3, yaw_rate: float, local_wish: Vector3, ground: bool) -> void:
    if not _bank:
        return
    _ground = ground
    var v := Vector2(local_velocity.x,local_velocity.z)/_scale
    var wish := Vector2(local_wish.x,local_wish.z)/_scale
    var yaw := clampf(yaw_rate,-2.85,2.85)
    if absf(yaw) < .09:
        yaw = 0.
    var active := v.length_squared()>.004 or wish.length_squared()>.004 or absf(yaw)>.14
    _stopped = 0. if active else _stopped+dt
    var release_at:=.185 if controlled else .36
    if not ground or (not active and (frame < 0. or _stopped>release_at)):
        var release_speed:=2.46 if controlled else 3.75
        weight = move_toward(weight,0.,dt*(9.6 if not ground else release_speed))
        if weight <= .0001:
            reset()
            return
    else:
        weight = move_toward(weight,1.,dt*6.75)
    if frame >= 0.:
        frame = minf(_end,frame+dt*_bank.hz*rate)
    if _old >= 0.:
        _old = minf(_old_end,_old+dt*_bank.hz*_old_rate)
        _blend += dt
        if _blend >= _duration:
            _old = -1.
    if not ground or (controlled and not active and _stopped>release_at):
        return
    _next_query -= dt
    var changed := wish.distance_squared_to(_last_wish)>.56 or absf(yaw-_last_yaw)>.72
    if frame < 0. or (_old<0. and (_end-frame<12. or _next_query<=.0 or changed)):
        _last_wish = wish
        _last_yaw = yaw
        _next_query = .109
        var f := roundi(frame)
        # A walking character is already a stride into the push-off when
        # the initial blend completes. Query the speed at that moment,
        # otherwise the nearest pose is often the crouch of a sprint.
        var query:=v
        var goal:=wish
        if f<0 and v.length_squared()<.37 and absf(yaw)<.41 and absf(wish.x)<.21:
            if wish.y>1.12 and wish.y<2.1:
                query=wish*.79
            elif controlled and wish.y>2.65:
                # Jogging and sprinting share the first 200 ms of push.
                # Predict at least 1.25 m/s over this interval, using the
                # launch cell's 24% look-ahead and the current velocity.
                goal.y=maxf(goal.y,(1.25/_scale-.76*v.y)/.24)
        var next := _bank.choose(f,query,goal,yaw,_variation,_last_start)
        if next >= 0 and next != f:
            if frame >= 0.:
                _old = frame
                _old_rate = rate
                _old_end = _end
                _blend = 0.
                _duration = lerpf(.184,.113,smoothstep(.35,4.7,v.length()))
                # Abrupt heading changes can request a lateral pose in the
                # middle of a sprint. Leave time to finish the swing leg.
                if absf(yaw)>1.65 and v.length()>2.35:
                    _duration = maxf(_duration,.18)
                if wish.is_zero_approx():
                    _duration = maxf(_duration,.138)
            _last_start = next
            frame = float(next)
            _end = frame+_bank.motion[next].w
            matches += 1
    if frame < 0.:
        return
    var m := _bank.motion[floori(frame)]
    var tempo := 1.
    if m.z > .25 and v.length()>.24:
        tempo = clampf(v.length()/m.z,.77,1.31)
    elif controlled and not active and m.z>.33:
        tempo=.32
    elif absf(yaw) > .25:
        var original := absf(_bank.heading[floori(frame)].x)*5.
        tempo = clampf(absf(yaw)/maxf(.27,original),.80,1.30)
    rate = lerpf(rate,tempo,1.-exp(-dt*20.))

static func _between(a: Vector4,b: Vector4,u: float) -> Vector4:
    return a.lerp(-b if a.dot(b)<0. else b,u).normalized()

# The performer's ankle-to-toe distance differs from each character's shoe.
# A long shoe can otherwise lever the pelvis up several centimetres on toe-off.
# Absorb the difference with the knee, keeping both segment lengths, the
# recorded ankle rotation and the horizontal trajectory of the foot intact.
func _raise_ankle(poses: Array[Transform3D], side: int, rise: float) -> void:
    if rise < .0001:
        return
    var i := 14+side*4
    var a := _ids[i]
    var b := _ids[i+1]
    var c := _ids[i+2]
    var hip := poses[a].origin
    var knee := poses[b].origin
    var ankle := poses[c].origin
    var end := ankle + Vector3.UP*rise
    var thigh := knee-hip
    var shin := ankle-knee
    var axis := end-hip
    var length := axis.length()
    if length <= .02 or length >= thigh.length()+shin.length():
        return
    axis /= length
    var pole := thigh.slide((ankle-hip).normalized())
    var front := poses[a].basis.y.slide(axis).normalized()
    pole = (front*.012+pole.slide(axis)).normalized() if pole.dot(front)>0. else front
    var along := (length*length+thigh.length_squared()-shin.length_squared())/(2.*length)
    var joint := hip+axis*along+pole*sqrt(maxf(0.,thigh.length_squared()-along*along))
    poses[a].basis = Basis(Quaternion(thigh.normalized(),(joint-hip).normalized()))*poses[a].basis
    poses[b].basis = Basis(Quaternion(shin.normalized(),(end-joint).normalized()))*poses[b].basis
    poses[b].origin = joint
    poses[c].origin = end
    poses[_ids[i+3]].origin.y += rise

func apply(poses: Array[Transform3D]) -> void:
    if weight<=.0001 or frame<0.:
        return
    var a := floori(frame)
    var b := mini(a+1,int(_end))
    var u := frame-float(a)
    var root := _bank.root[a].lerp(_bank.root[b],u)
    var pressure := _bank.support[a].lerp(_bank.support[b],u)
    var old_a := floori(_old)
    var old_b := mini(old_a+1,int(_old_end))
    var old_u := _old-float(old_a)
    var t := 1.
    if _old >= 0.:
        t = smoothstep(0.,_duration,_blend)
        root = _bank.root[old_a].lerp(_bank.root[old_b],old_u).lerp(root,t)
        pressure = _bank.support[old_a].lerp(_bank.support[old_b],old_u).lerp(pressure,t)
    contacts = Vector2(pressure.x,pressure.y)
    toes = Vector2(pressure.z,pressure.w)
    var output := poses if weight >= .99999 else _work
    var q := _bank.q
    var count := _bank.width
    for i in count:
        var v := _between(q[a*count+i],q[b*count+i],u)
        if _old >= 0.:
            var old := _between(q[old_a*count+i],q[old_b*count+i],old_u)
            v = _between(old,v,t)
        var basis := Basis(Quaternion(v.x,v.y,v.z,v.w))
        if i==16 or i==17:
            basis *= _angle[0]
        elif i==20 or i==21:
            basis *= _angle[1]
        var pos := Vector3(root.x,0.,root.z)*_scale if i == 0 else output[_ids[_parent[i]]]*_offset[i]
        output[_ids[i]] = Transform3D(basis,pos)
    var left := .002-sole_y(output,0)
    var right := .002-sole_y(output,1)
    var support := maxf(left,right)
    var measured := root.y*_scale*.855+_height
    var airborne := (1.-smoothstep(.03,.78,maxf(contacts.x,contacts.y)))*smoothstep(1.38,2.24,root.w)
    var excess := clampf(support-measured-.004,0.,.079)
    var correction := excess*smoothstep(.001,.012,excess)*smoothstep(.72,2.25,root.w)
    var lift := lerpf(support-correction,maxf(support-correction,measured),airborne)
    for j in _ids:
        output[j].origin.y += lift
    if correction>.0001:
        _raise_ankle(output,0,left-lift)
        _raise_ankle(output,1,right-lift)
    # HOLD tracks the wrist but no fingers. Use the character's own relaxed
    # and running grips, reconstructed relative to each moving hand.
    var grip := smoothstep(1.62,3.8,root.w)
    for i in _joint.size():
        var local := _relaxed[i] if grip<=.001 else _running[i] if grip>=.999 else _relaxed[i].interpolate_with(_running[i],grip)
        output[_joint[i]] = output[_anchor[i]]*local
    if weight < .99999:
        _fade_base(poses,output,smoothstep(.0,1.,weight))

func _fade_base(poses: Array[Transform3D], output: Array[Transform3D], w: float) -> void:
    # Blending absolute elbow/knee positions shortens the limbs during a
    # large change of pose. Blend rotations first and reconnect the chain.
    var base: Array[Transform3D] = poses.duplicate()
    for i in _ids.size():
        var j := _ids[i]
        poses[j] = base[j].interpolate_with(output[j],w)
        if i > 0:
            var parent := _ids[_parent[i]]
            var offset := base[parent].inverse()*base[j].origin
            poses[j].origin = poses[parent]*offset.lerp(_offset[i],w)
    for i in _joint.size():
        var j := _joint[i]
        var parent := _anchor[i]
        var before := base[parent].inverse()*base[j]
        var after := output[parent].inverse()*output[j]
        poses[j] = poses[parent]*before.interpolate_with(after,w)
    if _ground:
        var sink := minf(sole_y(poses,0),sole_y(poses,1))
        if sink < 0.:
            for j in poses.size():
                poses[j].origin.y -= sink
