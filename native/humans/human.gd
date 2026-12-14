extends Node3D
## Metres, +Z forward. Pose sampling uses corrected motion-capture curves.
## Each body uses its own bind transforms. The instances in the near and far
## sets share exactly the same live skeleton, including during a transition.
const Model = preload("res://humans/model.gd")
const Silhouette=preload("res://humans/silhouette.gd")
const Hold = preload("res://humans/hold.gd")
const Stand=preload("res://humans/standfuss.gd")
const IdleLoop=preload("res://humans/leerlauf.gd")
const BodyMotion=preload("res://humans/koerpergang.gd")
const Posture=preload("res://humans/haltung.gd")
const ExpressionLayer=preload("res://humans/ausdruck.gd")
var street_posture: Posture
var street_actor:=false
var street_close:=false
var _hull:=Silhouette.JOINTS
var stand: Stand
var _human_idle_loop: IdleLoop
var body_motion: BodyMotion
var hold: Hold
const BOX := AABB(Vector3(-2,-.77,-2.5),Vector3(4.,3.55,5.))
var bounds:=BOX
var model: Model
var person_id: String
var height: float
var skeleton: RID
var parts: Dictionary
var matrices: Array[Transform3D]
var slots: Dictionary
var impact_pose: RefCounted
var clip := "stand"
var elapsed := 0.
var rate := 1.
var clock := 0.
var current: Dictionary
var _fade_duration := 0.
var _fade_start := 0.
var _old: Array[Transform3D]
var _prev: Array[Transform3D]
var _arm_parent:=PackedInt32Array()
var _arm_offset:=PackedVector3Array()
var _incoming: Array[Quaternion]
var _history: Array[Transform3D]
var _angular:=PackedVector3Array()
var _sample_dt:=.0
var _full_body:=false
var _quality := -1
var _wet := 0.
var _pose_clock := 0.
var _force_pose := true
var _facial_clock := 0.
var _portrait_override: Material
var _expression: ExpressionLayer
var _previous_head := Vector3.INF
var _hair_velocity := Vector3.ZERO
var _hair_offset := Vector3.ZERO
var hair_motion: RefCounted
var _eyes := Vector2.ZERO
var _vergence:=.0
var _look := Vector2.ZERO
var attention:=Vector3.INF
var street_attention:=Vector3.INF
var _attention_mix:=.0
var _focus:=Vector3.INF
var _turn := 0.
var _mood := Vector3.ZERO
var _mouth := 0.
var _phase := 0.
var _tint := Vector3.ONE
var _jeans := Vector3.ONE
var look_yaw := 0.
var look_pitch := 0.
var lean := 0.
var smile := 0.
var fear := 0.
var anger := 0.
var speak := 0.
var wetness := 0.
var lock_pose := false
var carrying:=.0
var left_loaded:=false
var finish_step:=.0
var _severed:=false
var _wound: MeshInstance3D
var _right_arm:=[]
var done: bool:
    get:
        return not current.loop and elapsed >= current.duration

func setup(id: String, quality := 0, individuality := 0.0) -> void:
    person_id = id
    model = Model.acquire(id,quality < 2)
    height = model.height
    if street_actor and model.silhouette.available():
        bounds=_hull.grow(Silhouette.PAD)
    _phase = fposmod(hash(id)*.000031+individuality*17.73,31.0)
    _create_skeleton()
    set_detail(quality)
    current = model.clips.stand
    elapsed = fmod(_phase,current.duration)
    _sample()
    _face(.02)

func locomotion(dt: float, velocity: Vector3, yaw_rate: float, desired: Vector3,walking: bool) -> void:
    if not hold and walking and not OS.has_environment("ASTRA_NO_HOLD"):
        hold=Hold.new()
        hold.setup(self,hash(_phase))
        hold.controlled=body_motion!=null
        if not OS.has_environment("ASTRA_NO_FOOT_LOCK"):
            stand=Stand.new()
    if hold:
        hold.step(dt,velocity,yaw_rate,desired,walking)

func _create_skeleton() -> void:
    skeleton = RenderingServer.skeleton_create()
    var count: int = model.bones.size()
    RenderingServer.skeleton_allocate_data(skeleton,count,false)
    matrices.resize(count)
    _prev.resize(count)
    for j in count:
        slots[model.bones[j]] = j

# The stadium uses the two arm chains. Street actors also blend the spine
# and legs, e.g. when going from a two-handed photo to a walking stride.
func blend_arms(full_body:=false) -> void:
    _full_body=full_body
    _arm_parent.resize(matrices.size())
    _arm_parent.fill(-1)
    _arm_offset.resize(matrices.size())
    _incoming.resize(matrices.size())
    if full_body:
        # Hips, three spine joints, neck, head. The sampled positions
        # and the HOLD stream use this same parent-before-child order.
        for j in range(1,6):
            _arm_parent[j]=j-1
        for side: String in ["Left","Right"]:
            _arm_parent[slots[side+"Shoulder"]]=slots.Spine
            var thigh: int=slots[side+"UpLeg"]
            _arm_parent[thigh]=0
            for j in range(thigh+1,thigh+4):
                _arm_parent[j]=j-1
    for side: String in ["Left","Right"]:
        var arm: int=slots[side+"Arm"]
        var hand: int=slots[side+"Hand"]
        _arm_parent[arm]=slots[side+"Shoulder"]
        _arm_parent[arm+1]=arm
        _arm_parent[hand]=arm+1
        for i in 5:
            var finger: int=slots[side+"Finger"+str(i)]
            _arm_parent[finger]=hand
            _arm_parent[finger+1]=finger
            _arm_parent[finger+2]=finger+1
    # Read each length from this actor's calibrated standing pose. Sampling
    # positions directly between adjacent running frames loses up to 6 mm.
    var rest: Dictionary=model.clips.stand
    for j in _arm_parent.size():
        var parent:=_arm_parent[j]
        if parent>=0:
            var q: Vector4=rest.q[parent]
            var basis:=Basis(Quaternion(q.x,q.y,q.z,q.w).normalized())
            _arm_offset[j]=basis.transposed()*(rest.p[j]-rest.p[parent])

func _exit_tree() -> void:
    if skeleton.is_valid():
        for p in parts.values():
            if is_instance_valid(p):
                RenderingServer.instance_attach_skeleton(p.get_instance(),RID())
        RenderingServer.free_rid(skeleton)
        skeleton = RID()

func _show(part: String, active: bool) -> void:
    var compact:=street_actor and active and model.silhouette.mid.has(part)
    var middle:=compact and _quality==1 and not street_close
    var desired: ArrayMesh=model.silhouette.mid[part] if middle else model.meshes.get(part)
    if not parts.has(part):
        if not active or not model.meshes.has(part):
            return
        var item := MeshInstance3D.new()
        item.name = part
        item.mesh = desired
        item.skeleton = NodePath()
        item.layers = 1 << 15
        item.custom_aabb = bounds
        item.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if part != "hair" else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
        add_child(item)
        RenderingServer.instance_attach_skeleton(item.get_instance(),skeleton)
        parts[part] = item
        model.personalize(item,part,_phase)
        if part == "body":
            variation(_tint,_jeans)
        if part in ["body","hair","face"]:
            item.set_instance_shader_parameter("wet",wetness)
    elif compact:
        var item: MeshInstance3D=parts[part]
        if item.mesh!=desired and (item.mesh==model.meshes[part] or item.mesh==model.silhouette.mid[part]):
            # Only geometry changes. Keep the actor, material override,
            # live pose, facial expression and individual shader parameters.
            var weights:=PackedFloat32Array()
            for i in item.get_blend_shape_count():
                weights.append(item.get_blend_shape_value(i))
            item.mesh=desired
            RenderingServer.instance_attach_skeleton(item.get_instance(),skeleton)
            for i in weights.size():
                item.set_blend_shape_value(i,weights[i])
    if compact and part=="body":
        # Godot measures LOD from the near side of the instance box. Keep
        # the established full-detail radius despite the tighter bounds.
        parts[part].lod_bias=1. if middle else 1.66
    parts[part].visible = active

func sever() -> void:
    if _severed:
        return
    _severed=true
    for layer in ["face","hair"]:
        if parts.has(layer):
            parts[layer].hide()
    _wound=MeshInstance3D.new()
    var cap:=SphereMesh.new()
    cap.radius=.073
    cap.height=.046
    cap.radial_segments=16
    cap.rings=6
    var arrays:=cap.get_mesh_arrays()
    var points: PackedVector3Array=arrays[Mesh.ARRAY_VERTEX]
    var shades:=PackedColorArray()
    for i in points.size():
        var point:=points[i]
        var noise:=sin(point.x*236.+point.z*93.)*cos(point.z*187.-point.x*58.)
        points[i]=point*Vector3(1.+.10*noise,1.+.38*noise,1.08)
        shades.append(Color("37070b").lerp(Color("991f1c"),.45+.37*noise))
    arrays[Mesh.ARRAY_VERTEX]=points
    arrays[Mesh.ARRAY_COLOR]=shades
    var surface:=ArrayMesh.new()
    surface.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
    var stain:=StandardMaterial3D.new()
    stain.vertex_color_use_as_albedo=true
    stain.roughness=.38
    surface.surface_set_material(0,stain)
    _wound.mesh=surface
    _wound.layers=1<<15
    add_child(_wound)
    _apply_cut()

# Change only the instance palette. The same cast mesh may be in use
# across town, including a different level of detail on a second actor.
func _apply_cut() -> void:
    var at:=matrices[slots.neck].origin.lerp(matrices[slots.Head].origin,.28)
    var cut:=Transform3D(Basis.from_scale(Vector3.ONE*.002),at)
    RenderingServer.skeleton_bone_set_transform(skeleton,slots.Head,cut*model.inverse[slots.Head])
    _wound.position=at
    _wound.basis=(matrices[slots.neck].basis*model.inverse[slots.neck].basis).orthonormalized()

func set_detail(level: int,close_mesh:=false) -> void:
    var focus:=street_actor and level==1 and close_mesh
    if level == _quality:
        if focus!=street_close:
            street_close=focus
            _show("body",true)
            _show("face",not _severed)
        return
    street_close=focus
    _quality = level
    _sample_dt=.0
    _previous_head=Vector3.INF
    _facial_clock=.0
    if level < 2 and not model.high:
        model.detail()
    if level<2 and not _expression:
        _expression=ExpressionLayer.new(_phase)
    if level>=2:
        _expression=null
        _eyes=Vector2.ZERO
        _vergence=.0
        _attention_mix=.0
    _show("body",level < 2)
    # The historical "crown" atlas contains hands and fingers.
    _show("crown",level < 2)
    _show("face",level < 2 and not _severed)
    _show("hair",level == 0 and not _severed)
    _show("far",level == 2)
    visible = level < 3
    _force_pose=true

func variation(top: Vector3,bottom: Vector3) -> void:
    _tint = top
    _jeans = bottom
    if parts.has("body"):
        parts.body.set_instance_shader_parameter("top_tint",top)
        parts.body.set_instance_shader_parameter("bottom_tint",bottom)

func natural_speed(which: String) -> float:
    return float(model.clips[which].speed) if model.clips.has(which) else 0.

func duration(which: String = "") -> float:
    return float(model.clips[which].duration) if model.clips.has(which) else float(current.duration)

func play(which: String, fade := .23, tempo := 1., reset := false) -> void:
    rate = tempo
    if clip == which and not reset:
        return
    if _human_idle_loop:
        _human_idle_loop.active=false
    if not model.clips.has(which):
        which = "stand"
    var before := current
    clip = which
    impact_pose=null
    current = model.clips[which]
    if not reset and before.speed > 0. and current.speed > 0.:
        elapsed = (elapsed / before.duration) * current.duration
    else:
        elapsed = 0.
    _fade_start = clock
    _fade_duration = fade
    if fade > .0:
        _old = _prev.duplicate()
        # Convert the outgoing pose once, from leaves to root. Keep the
        # last complete pose available if another clip interrupts the fade.
        var momentum := _sample_dt>.001 and _sample_dt<.072 and not lock_pose and fade>.11
        if momentum:
            _angular.resize(_arm_parent.size())
        else:
            _angular.clear()
        for j in range(_arm_parent.size()-1,-1,-1):
            var parent:=_arm_parent[j]
            if parent>=0:
                _old[j].basis=(_old[parent].basis.transposed()*_old[j].basis).orthonormalized()
                # Carry the outgoing angular velocity in parent space.
                # A wrist can keep swinging as a gesture is interrupted.
                # Foot placement on the other hand belongs to HOLD and IK.
                if momentum and j<slots.LeftUpLeg:
                    var earlier:=_history[parent].basis.transposed()*_history[j].basis
                    var change:=(_old[j].basis*earlier.transposed()).orthonormalized().get_rotation_quaternion()
                    var velocity:=Vector3(change.x,change.y,change.z)*(2./_sample_dt)*signf(change.w)
                    _angular[j]=velocity.limit_length(7.5)
    _force_pose=true

func seek(t: float) -> void:
    elapsed = clampf(t,0.,current.duration)
    _fade_duration = 0.
    _sample()

func joint_local(bone: String) -> Transform3D:
    return matrices[slots[bone]]

func joint(bone: String) -> Vector3:
    return global_transform * matrices[slots[bone]].origin

func eyes_world() -> Vector3:
    return global_transform*(matrices[5]*model.eye_center)

func advance(dt: float,present_now:=false) -> void:
    clock += dt
    if not lock_pose:
        elapsed += dt*rate
        if current.loop:
            elapsed = fposmod(elapsed,current.duration)
        else:
            elapsed = clampf(elapsed,0.,current.duration)
    if _quality > 2:
        return
    _pose_clock += dt
    if not _force_pose and not present_now and (_quality == 2 and _pose_clock < .050 or _quality == 1 and _pose_clock < .025):
        return
    var changed:=_force_pose
    _force_pose=false
    var step := minf(_pose_clock,.1)
    _pose_clock = 0.
    var desired:=Vector2(clampf(look_yaw,-.92,.92),clampf(look_pitch,-.48,.48))
    if _expression and (attention.is_finite() or street_attention.is_finite()):
        desired=Vector2.ZERO
    _look = _look.lerp(desired,1.-exp(-step*7.7))
    _turn = lerpf(_turn,clampf(lean,-.17,.17),1.-exp(-step*7.2))
    if _expression:
        _prepare_expression(step)
    _sample(step)
    if _quality < 2:
        # Reserve full-rate eye, lip and brow updates for the near actors.
        _facial_clock+=step
        if _quality==0 or changed or _facial_clock>=.064:
            _face(_facial_clock)
            _facial_clock=.0
    if _quality==0 and parts.has("hair"):
        _strands(step)
    if absf(_wet-wetness) > .015:
        _wet = wetness
        for part in ["body","face","hair"]:
            if parts.has(part):
                parts[part].set_instance_shader_parameter("wet",wetness)
        if street_actor and parts.has("far"):
            parts.far.set_instance_shader_parameter("wet",wetness)

func voice_time(id: String="",position: float=-1.) -> void:
    if _expression:
        _expression.voice_time(id,position)

func _prepare_expression(dt: float) -> void:
    _focus=attention if attention.is_finite() else street_attention
    var engaged := _focus.is_finite() and is_inside_tree() and not _severed
    _attention_mix=move_toward(_attention_mix,1. if engaged else .0,dt*6.8)
    _focus=to_local(_focus) if engaged else Vector3.INF
    # A directed conversation can deliberately go silent during a talk
    # take. Crowd clips without a speaking director still supply a voice.
    var voice:=clampf(speak,.0,1.)
    if not engaged and (clip.begins_with("talk") or clip=="laugh"):
        voice=maxf(voice,.72)
    var happy:=smile+(.34 if clip=="laugh" else .075 if clip=="talk" else .0)
    var t:=clock+_phase
    happy*=.85+.14*sin(2.9*t)+.07*sin(5.1*t)
    var feeling:=Vector3(happy,fear,anger).clamp(Vector3.ZERO,Vector3.ONE)
    _mood=_mood.lerp(feeling,1.-exp(-dt*5.1))
    var bearing:=atan2(_focus.x,_focus.z) if engaged else .0
    _expression.prepare(dt,clock,voice,_attention_mix,clip,_mood,bearing)

func _sample(dt:=.0) -> void:
    var count: int = model.bones.size()
    var n: int = current.count
    var f: float = elapsed / current.duration * (n if current.loop else n-1)
    var q: PackedVector4Array = current.q
    var p: PackedVector3Array = current.p
    if body_motion and clip=="stand" and _full_body:
        if not _human_idle_loop:
            _human_idle_loop=IdleLoop.new()
        f=_human_idle_loop.frame(self,dt,f,n)
        if _human_idle_loop.returning:
            n=IdleLoop.COUNT
            q=_human_idle_loop.q
            p=_human_idle_loop.p
    var a := mini(floori(f),n-1)
    var u := clampf(f-a,0.,1.)
    var b := (a+1)%n if current.loop else mini(a+1,n-1)
    var qa := a * count
    var qb := b * count
    var age := clock-_fade_start
    var blend := 1. if _fade_duration <= 0. else smoothstep(0.,_fade_duration,age)
    # The outgoing coefficient of smoothstep is (1-u)^2*(1+2u).
    # Cancel its last factor to taper angular momentum as t*(1-u)^2.
    var carry := .0
    if blend<.9999 and not _angular.is_empty():
        carry=.5*age/(1.+2.*age/_fade_duration)
    _sample_dt=.0
    if _quality<2 and _full_body:
        if _history.is_empty():
            _history.resize(count)
        var oldest:=_history
        _history=_prev
        _prev=oldest
        _sample_dt=dt
    var linked:=not _arm_parent.is_empty()
    for j in count:
        var left := q[qa+j]
        var right := q[qb+j]
        if left.dot(right) < 0.:
            right = -right
        var v := left.lerp(right,u).normalized()
        var rotation_at:=Quaternion(v.x,v.y,v.z,v.w)
        var parent:=_arm_parent[j] if linked else -1
        var point:=matrices[parent]*_arm_offset[j] if parent>=0 else p[qa+j].lerp(p[qb+j],u)
        var t:=Transform3D(Basis(rotation_at),point)
        if blend < .9999:
            if linked:
                _incoming[j]=rotation_at
            if parent>=0:
                # Interpolating two opposite world-space positions can
                # collapse a forearm at mid-fade. Rebuild from its elbow.
                var local:=(_incoming[parent].inverse()*rotation_at).normalized()
                var previous:=_old[j].basis.get_rotation_quaternion()
                if carry>.0 and _angular[j].length_squared()>.0004:
                    var v0:=_angular[j]*carry
                    previous=(Quaternion(v0.x,v0.y,v0.z,1.)*previous).normalized()
                t.basis=matrices[parent].basis*Basis(previous.slerp(local,blend).normalized())
            else:
                t = _old[j].interpolate_with(t,blend)
        matrices[j] = t
    # Keep one unmodified source pose for transitions and foot placement
    # before the following layers alter the displayed skeleton.
    _prev.assign(matrices)
    var tilt_weight:=1.
    if hold and hold.weight>.0:
        hold.apply(matrices)
        if finish_step>.0:
            _handover(smoothstep(.0,1.,finish_step))
        tilt_weight=1.-hold.weight*.8
        if stand and hold._ground and _quality<2 and is_inside_tree():
            stand.apply(matrices,hold,global_transform,clock)
            var stopping:=finish_step>.0 or (body_motion and body_motion.ready and clip=="stand")
            stand.settle(matrices,_prev,hold,global_transform,stopping and hold._stopped>.0)
    elif stand and body_motion and body_motion.ready and is_inside_tree():
        stand.support(matrices,hold,global_transform,clock)
    elif stand and stand.last.is_finite():
        stand.clear()
    if body_motion and (body_motion.ready or body_motion.ground_contact.crossing) and hold and is_inside_tree():
        body_motion.ground_contact.place(hold,matrices,global_transform,get_world_3d().direct_space_state,dt,stand)
    if absf(_turn) > .001:
        var tilt := Basis(Vector3.BACK,_turn*tilt_weight)
        var hip := matrices[0].origin
        var first_leg: int=slots.LeftUpLeg
        var last_leg: int=slots.RightToeBase
        for j in range(1,count):
            if j >= first_leg and j <= last_leg:
                continue
            matrices[j] = Transform3D(tilt*matrices[j].basis, hip+tilt*(matrices[j].origin-hip))
    var gaze := _look
    if street_posture and street_posture.weight>.001:
        gaze+=street_posture.apply(matrices,carrying)
    if body_motion and parts.has("body"):
        if body_motion.hands and not body_motion.ready:
            body_motion.hands.release(self,dt)
        if body_motion.ready:
            gaze+=body_motion.apply(matrices,slots,_attention_mix>.01)
            body_motion.jacket.advance(self,dt)
        else:
            body_motion.jacket.rest(parts.body)
    _orient(gaze,dt)
    adjust_pose(matrices)
    if body_motion and body_motion.jump.pending:
        body_motion.jump.apply(self)
    if impact_pose and not impact_pose.apply(matrices,elapsed/maxf(.01,rate)):
        impact_pose=null
    if carrying>.002:
        _carry()
    var inverse_bind:=model.inverse
    var tight:=bounds!=BOX
    var hull:=Silhouette.JOINTS
    for j in count:
        var bone:=matrices[j]
        if tight:
            hull=hull.expand(bone.origin)
        RenderingServer.skeleton_bone_set_transform(skeleton,j,bone*inverse_bind[j])
    # Arms, luggage gestures and prone poses can exceed an upright box.
    # Update before drawing, not on the slower neighbourhood tick.
    if tight and not _hull.encloses(hull):
        _hull=hull.grow(.085)
        bounds=_hull.grow(Silhouette.PAD)
        for part in parts.values():
            part.custom_aabb=bounds
    if _severed:
        _apply_cut()

func _handover(w: float) -> void:
    # Keep HOLD's moving pelvis and both legs. Register the incoming take at
    # the lowest spine joint so the torso stays attached throughout the turn.
    var offset:=matrices[1].origin-_prev[1].origin
    if w>.9999:
        for j in range(1,slots.LeftUpLeg):
            matrices[j]=_prev[j]
            matrices[j].origin+=offset
        return
    # Convert leaves to local space first. The reverse order avoids
    # duplicating the skeleton on every frame of the handover.
    for j in range(slots.LeftUpLeg-1,1,-1):
        var parent:=_arm_parent[j]
        if parent<0:
            var target:=_prev[j]
            target.origin+=offset
            matrices[j]=matrices[j].interpolate_with(target,w)
            continue
        var a:=matrices[parent].basis.transposed()*matrices[j].basis
        var b:=_prev[parent].basis.transposed()*_prev[j].basis
        matrices[j]=Transform3D(a.slerp(b,w),_arm_offset[j])
    matrices[1].basis=matrices[1].basis.slerp(_prev[1].basis,w)
    for j in range(2,slots.LeftUpLeg):
        var parent:=_arm_parent[j]
        if parent>=0:
            matrices[j]=matrices[parent]*matrices[j]

func _orient(gaze: Vector2,dt: float) -> void:
    var roll := .0
    var tracked := false
    var yaw := .0
    if _expression and not lock_pose and not impact_pose and not _severed:
        var amount := 1.-carrying*.84
        if hold:
            amount*=1.-hold.weight*(1.-finish_step)
        _expression.torso(matrices,slots,amount)
        _expression.hands(matrices,slots,left_loaded,carrying)
        tracked=_focus.is_finite()
        if _attention_mix>.001 or _expression.tracking:
            var correction := Vector2.ZERO
            if tracked:
                var axis: Vector3=(matrices[5].basis*model.inverse[5].basis.z).normalized()
                var desired: Vector3=(matrices[5]*model.eye_center).direction_to(_focus)
                yaw=atan2(axis.x,axis.z)
                var dx:=angle_difference(yaw,atan2(desired.x,desired.z))
                if absf(dx)>2.6 and absf(look_yaw)>.2:
                    dx=absf(dx)*signf(look_yaw)
                var dy:=asin(clampf(axis.y,-1.,1.))-asin(clampf(desired.y,-1.,1.))
                correction=Vector2(clampf(dx,-.86,.86)*.77,clampf(dy,-.53,.53)*.72)
            gaze=gaze*(1.-_attention_mix)+_expression.aim(dt,correction,clock)
        gaze.y+=_expression.nod
        roll=_expression.tilt
        if _attention_mix>.001:
            roll+=_expression.balance(matrices[5].basis*model.inverse[5].basis,_attention_mix)
    if gaze.length_squared()+roll*roll>.000001:
        var swivel:=Basis.from_euler(Vector3(gaze.y,yaw+gaze.x,roll))*Basis(Vector3.UP,-yaw)
        var neck:=Basis(Quaternion.IDENTITY.slerp(swivel.get_rotation_quaternion(),.39))
        var pivot := matrices[4].origin
        matrices[4].basis = neck * matrices[4].basis
        matrices[5].origin = pivot + neck*(matrices[5].origin - pivot)
        matrices[5].basis = swivel * matrices[5].basis
    if tracked:
        var viewing: Basis=(matrices[5].basis*model.inverse[5].basis).orthonormalized()
        _expression.fixation(viewing,_focus-matrices[5]*model.eye_center,clock)

func _rotate(index: int, from: Vector3,to: Vector3) -> void:
    if from.length_squared() < .0000001 or to.length_squared() < .0000001:
        return
    var delta := Basis(Quaternion(from.normalized(),to.normalized()))
    matrices[index].basis = delta * matrices[index].basis

func _chain(ids: Array, goal: Vector3, pole: Vector3) -> void:
    var j: int = ids[0]
    var elbow: int = ids[1]
    var hand: int = ids[2]
    var a := matrices[j].origin
    var b := matrices[elbow].origin
    var c := matrices[hand].origin
    var len1 := (b-a).length()
    var len2 := (c-b).length()
    var dir := (goal-a).normalized()
    if dir.length_squared() < .1:
        return
    var d := clampf((goal-a).length(),absf(len1-len2)+.004,len1+len2-.002)
    var along := (len1*len1-len2*len2+d*d)/(.00001+2.*d)
    var side := sqrt(maxf(.0,len1*len1-along*along))
    var e := a+dir*along+pole.slide(dir).normalized()*side
    var dest := a+dir*d
    _rotate(j,b-a,e-a)
    _rotate(elbow,c-b,dest-e)
    matrices[elbow].origin = e
    var old := matrices[hand]
    _rotate(hand,c-b,dest-e)
    matrices[hand].origin = dest
    var move := matrices[hand]*old.affine_inverse()
    for finger in ids[3]:
        matrices[finger] = move*matrices[finger]

# Use the same length-preserving two-bone solve as swimming. Reach with
# the right hand, so a shopper can still hold their bag with the left.
func _carry() -> void:
    if _right_arm.is_empty():
        var fingers: Array[int]=[]
        for j in model.bones.size():
            if model.bones[j].begins_with("RightFinger"):
                fingers.append(j)
        _right_arm=[slots.RightArm,slots.RightForeArm,slots.RightHand,fingers]
    var shoulder:=matrices[slots.RightArm].origin
    var hand:=matrices[slots.RightHand].origin
    var head:=matrices[slots.Head].origin
    var grip:=Vector3(shoulder.x-.052,head.y-.193*height,head.z+.132)
    grip+=Vector3(.013*sin(clock*1.38+_phase),.012*sin(clock*2.83),.0)
    _chain(_right_arm,hand.lerp(grip,carrying),Vector3(-.44,-1.,-.66))

func adjust_pose(_pose: Array[Transform3D]) -> void:
    pass

func _strands(dt: float) -> void:
    # Track a point behind the ear, so rotation affects the longer fibres.
    # The difference from the filtered velocity vanishes at constant speed.
    var p: Vector3=matrices[5].origin-(matrices[5].basis*model.inverse[5].basis.z)*.083
    if not _previous_head.is_finite() or p.distance_squared_to(_previous_head)>.032 or dt>.085:
        _hair_velocity=Vector3.ZERO
        _hair_offset=Vector3.ZERO
    else:
        var velocity:=(p-_previous_head)/maxf(dt,.001)
        _hair_velocity=_hair_velocity.lerp(velocity,1.-exp(-dt*9.1))
        var target:=(_hair_velocity-velocity).limit_length(.94)*.025
        _hair_offset=_hair_offset.lerp(target,1.-exp(-dt*17.))
    _previous_head=p
    parts.hair.set_instance_shader_parameter("lag",_hair_offset)
    if hair_motion:
        hair_motion.advance(self,dt)

func _face(dt: float) -> void:
    if not _expression or _severed or not parts.has("face"):
        return
    var node: MeshInstance3D = parts.face
    # A character may acquire a personal makeup material after the head
    # has been built. Carry the scan calibration across exactly once.
    if node.material_override!=_portrait_override:
        _portrait_override=node.material_override
        if _portrait_override is ShaderMaterial:
            var source: ShaderMaterial=model.materials.face
            for key in ["skin_detail","iris_bias","iris_centre","span"]:
                _portrait_override.set_shader_parameter(key,source.get_shader_parameter(key))
    var t := clock+_phase
    # A blink closes faster than it opens. Jitter inside a repeating
    # window preserves phase continuity when a distant actor comes closer.
    var interval := 3.77+.86*sin(_phase*18.)
    var cycle:=floorf(t/interval)
    var seed:=sin(cycle*2.12+_phase)
    var phase := fposmod(t,interval)-.83-.51*seed
    var blink := smoothstep(.0,.062,phase)*(1.-smoothstep(.087,.205,phase))
    if seed > .74:
        blink += .86*smoothstep(.284,.347,phase)*(1.-smoothstep(.37,.491,phase))
    # Saccades precede head motion. In a conversation the line of sight
    # alternates between the eyes, with occasional glances at the mouth.
    var fixation:=floorf(t*1.81+.30*sin(2.5*t))
    var glance:=Vector2(sin(fixation*27.1)*.061,sin(fixation*6.903)*.028)
    var target_look:=glance+Vector2(look_yaw-_look.x,look_pitch-_look.y)*.66
    blink=_expression.eyelids(clock,blink)
    var contact:=smoothstep(.0,.38,_attention_mix) if _focus.is_finite() else _attention_mix*_attention_mix
    target_look=target_look.lerp(_expression.target_eye,contact)
    _eyes=_eyes.lerp(target_look.limit_length(.36),1.-exp(-dt*38.))
    # Both eyes converge on the same point. Use this model's actual pupil
    # separation and relax smoothly to a distant focus on target release.
    var convergence:=.0
    if _focus.is_finite():
        var distance:=_focus.distance_to(matrices[5]*model.eye_center)
        convergence=contact*atan2(.5*model.eye_span,maxf(.53,distance))
    _vergence=lerpf(_vergence,convergence,1.-exp(-dt*31.))
    _mouth=minf(.96,_expression.jaw+_mood.y*.16)
    var brow:=clampf(_mood.y*.61+.035*(1.+sin(t*1.2))+.42*_expression.emphasis+.22*_expression.response+.25*_expression.recognition,.0,1.)
    var warmth:=clampf(_mood.x+_expression.warmth,.0,1.)
    var squint:=(_mood.z*.37+warmth*.34+.046+.043*cos(t*2.47)+.32*maxf(.0,_eyes.y))*(1.-blink)
    node.set_instance_shader_parameter("expression",Vector4(_eyes.x,_eyes.y,blink,_mouth))
    node.set_instance_shader_parameter("vergence",_vergence)
    node.set_instance_shader_parameter("mimic",Vector4(brow,warmth,squint,_mood.z))
    var orientation: Quaternion=(matrices[5].basis*model.inverse[5].basis).orthonormalized().get_rotation_quaternion()
    node.set_instance_shader_parameter("head_frame",Vector4(orientation.x,orientation.y,orientation.z,orientation.w))
    node.set_instance_shader_parameter("accent",_expression.accents(blink,dt,brow,warmth))
    node.set_blend_shape_value(0,blink)
    node.set_blend_shape_value(1,warmth)
    node.set_blend_shape_value(2,_mouth)
    node.set_blend_shape_value(3,brow)
    node.set_blend_shape_value(4,squint)
    node.set_blend_shape_value(5,_expression.press)
    node.set_blend_shape_value(6,.48*_expression.round_lips)
    node.set_blend_shape_value(7,.47*_expression.round_lips*(1.-_mouth))
    node.set_blend_shape_value(8,_mood.z*.74)
    node.set_blend_shape_value(9,_mood.z*.33+_mood.y*.29)
    node.set_blend_shape_value(10,.47*_expression.stretch)
    node.set_blend_shape_value(11,.31*_expression.stretch+.14*_mouth)
