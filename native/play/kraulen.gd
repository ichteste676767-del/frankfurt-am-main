extends RefCounted
## Add after player.advance() and cat.step(). No changes to either root,
## the locomotion sampler, collision, clocks, input or the cat's pose.
const Human = preload("res://humans/human.gd")
const Arm = preload("res://play/kraulen_arm.gd")
const DURATION := 4.8
const TOUCH := 1.30
const LIFT := 3.51
const RECOVER := 3.76
const CAT_OFFSET := Vector3(-.29,.0,.59)
const CAT_YAW := -1.78

var _right: Arm
var _left: Arm
var _actor := 0
var _last := INF
var _bind: Array[Basis] = []
var _shoes: Array[Transform3D] = []
var _floor := Vector2.ZERO
var _arrival: Array[Transform3D] = []
var _exit := -1.
var _last_focus := Vector3.ZERO
var _last_spot := Vector3.ZERO
var _last_offset := Vector3.ZERO

func _begin(h: Human) -> void:
    _actor = h.get_instance_id()
    _right = Arm.new(h,true)
    _left = Arm.new(h,false)
    _bind.clear()
    for inverse in h.model.inverse:
        _bind.append(inverse.basis.orthonormalized().transposed())
    _exit = -1.
    _arrival.clear()
    if h.hold and h.hold.weight>.05:
        _arrival.assign(h.matrices)
    _shoes.clear()

# The first frame can still be a running stride. Let the player take
# that last step before pinning an ankle or sampling the pavement.
func _land(h: Human, t: float) -> void:
    var p := h.matrices
    if not _arrival.is_empty() and t<.27:
        var w := smoothstep(.0,.27,t)
        for j in p.size():
            var parent := h._arm_parent[j]
            p[j].basis = _arrival[j].basis.slerp(p[j].basis,w)
            p[j].origin = p[parent]*h._arm_offset[j] if parent>=0 else _arrival[j].origin.lerp(p[j].origin,w)
    if t>.275 and not _shoes.is_empty():
        return
    _shoes.clear()
    for side in 2:
        var foot: int = h.slots.LeftFoot if side==0 else h.slots.RightFoot
        _shoes.append(h.matrices[foot])
        _shoes.append(h.matrices[foot+1])
        _floor[side] = h.hold.sole_y(p,side) if h.hold else .0
    if absf(_floor.x-_floor.y)<.037:
        _floor = Vector2.ONE*(minf(_floor.x,_floor.y)+.001)

func apply(player, cat, elapsed: float) -> void:
    var h: Human = player.avatar
    if elapsed<.0 or elapsed>=DURATION:
        _last = INF
        return
    if _actor!=h.get_instance_id() or elapsed<_last:
        _begin(h)
    elif _last<RECOVER and elapsed>=RECOVER and elapsed-_last>.052:
        _exit = _last
    _last = elapsed
    if elapsed==.0:
        return
    var t := elapsed
    # The host can skip to the recovery at 3.76 on an interruption.
    # Unwind an incomplete dip, or lift from the current stroke position.
    var stroke_time := t
    var breathing_time := t
    if _exit>=.0:
        var progress := clampf((elapsed-RECOVER)/(DURATION-RECOVER),.0,1.)
        # If the palm was already lifting, continue from its current
        # height. Replaying the beginning of the lift would tap the coat.
        if _exit<TOUCH:
            t = _exit*(1.-progress*progress*(2.-progress))
        else:
            t = lerpf(maxf(LIFT,_exit),DURATION,progress)
        stroke_time = _exit
        breathing_time = _exit+elapsed-RECOVER
    _land(h,elapsed)
    var scale_body := h.height/1.82
    var short_stride := h.person_id=="jessi"
    var p := h.matrices
    var local := h.global_transform.affine_inverse()
    var cat_frame: Transform3D = local*cat.global_transform
    var look_at_cat: Vector3 = local*cat.head_position()
    if _exit>=.0:
        look_at_cat = _last_focus.lerp(look_at_cat,smoothstep(RECOVER,4.14,elapsed))
    else:
        _last_focus = look_at_cat
    # A jog can carry the capsule beyond the point used to stage the
    # animal. Transfer weight towards the *settled* cat once its final
    # turn is nearly over. Never stretch an arm to make up the distance.
    var offset := cat_frame.origin-CAT_OFFSET
    offset.y = .0
    if _exit>=.0:
        offset = _last_offset
    else:
        _last_offset = offset
    offset = offset.limit_length(.29)*smoothstep(.62,1.04,t)*(1.-smoothstep(3.71,4.27,t))
    var lean := clampf((offset.z-.31*offset.x)*3.95,.0,1.)
    var close := smoothstep(.0,.26,-offset.z)
    var across := smoothstep(.024,.14,offset.x)*(1.-close)
    var stretch := smoothstep(.032,.27,maxf(.0,-offset.x)+maxf(.0,offset.z))
    # The eyes lead the centre of mass, the hips follow the hinge.
    # Set the left foot before taking the weight off the right heel.
    var look := smoothstep(.0,.43,t)*(1.-smoothstep(4.10,4.78,t))
    var step := smoothstep(.21,.67,t)*(1.-smoothstep(4.14,4.61,t))
    var brace := smoothstep(.20,.93,t)*(1.-smoothstep(3.97,4.57,t))
    var down := smoothstep(.13,1.12,t)*(1.-smoothstep(3.69,4.66,t))
    var hinge := smoothstep(.055,1.05,t)*(1.-smoothstep(3.81,4.74,t))
    var reach := smoothstep(.28,TOUCH,t)*(1.-smoothstep(LIFT,4.45,t))
    var on_fur := smoothstep(.97,TOUCH,t)*(1.-smoothstep(LIFT,3.83,t))
    var sweep := smoothstep(1.32,2.13,stroke_time)-.96*smoothstep(2.13,2.72,stroke_time)+.84*smoothstep(2.74,LIFT,stroke_time)
    var sway := (sweep-.48)*on_fur
    var shift := smoothstep(.0,.34,t)*(1.-smoothstep(.38,.85,t))+smoothstep(3.89,4.26,t)*(1.-smoothstep(4.41,4.78,t))
    var lift := smoothstep(.47,1.07,t)*(1.-smoothstep(3.71,4.22,t))
    var breath := sin(3.4*breathing_time-.28)*down
    var settle := smoothstep(.74,1.06,t)*(1.-smoothstep(1.06,1.41,t))
    var hips := p[0]
    var torso := p[3]
    _foot(h,0,step,.0,down)
    _foot(h,1,.0,lift*(1.+.69*lean),down)
    var centre := Vector3(-.030+.023*sway,.464+.005*breath-.013*settle,-.092+.012*sway)*scale_body
    # The shorter shin needs a shallower squat. Get the remaining
    # reach from the back and shoulder instead of folding the knee.
    if short_stride:
        centre.y += .038-.011*stretch
        centre.z += .059*stretch
    centre += Vector3(.33*offset.x,-.019*lean,.56*offset.z)
    var root := hips.origin.lerp(centre,down)
    root.x = lerpf(root.x,-.093*scale_body,shift)
    root.z -= .04*4.*down*(1.-down)
    p[0].basis = hips.basis.slerp(Basis.from_euler(Vector3(.19,.084,.052))*_bind[0],down)
    # Lower both hip joints together if an almost straight leg reaches
    # its limit while stepping. A planted sole never gets pulled upwards.
    for j in [h.slots.LeftUpLeg,h.slots.RightUpLeg]:
        var socket := p[0].basis*h._arm_offset[j]
        var d := root+socket-p[j+2].origin
        var span := h._arm_offset[j+1].length()+h._arm_offset[j+2].length()
        root.y -= maxf(.0,d.y-sqrt(maxf(.0,span*span-d.x*d.x-d.z*d.z)))
    p[0].origin = root
    _leg(h,h.slots.LeftUpLeg,Vector3(.46,.0,1.),maxf(step,hinge))
    _leg(h,h.slots.RightUpLeg,Vector3(-.21+.19*close-.51*across,.0,1.),hinge)
    var angle := (1.194 if short_stride else 1.14)+.025*breath+.055*on_fur+.18*lean
    var turn := .093+.19*sway+.75*offset.x
    var bank := .126-.053*sway-.86*offset.x
    _joint(h,1,0,Basis.from_euler(Vector3((.812 if short_stride else .73)+.132*lean,.043,.071-.86*offset.x)),hinge)
    _joint(h,2,1,Basis.from_euler(Vector3((1.055 if short_stride else .97)+.17*lean,.067,bank)),hinge)
    var chest := Basis.from_euler(Vector3(angle,turn,bank))
    _joint(h,3,2,chest,hinge)
    # Additional skinning joints on Jessi follow their original parents.
    if h.slots.has("BustL"):
        var chest_move := p[3]*torso.affine_inverse()
        var pelvis_move := p[0]*hips.affine_inverse()
        for j in [h.slots.BustL,h.slots.BustR]:
            p[j] = chest_move*p[j]
        for j in [h.slots.JiggleL,h.slots.JiggleR]:
            p[j] = pelvis_move*p[j]
    var nod := smoothstep(1.09,1.43,t)*(1.-smoothstep(1.44,1.94,t))
    _watch(h,look_at_cat,look,hinge,sway,on_fur,nod)
    _collar(h,h.slots.LeftShoulder,chest*Basis(Vector3.UP,-.27),hinge)
    _collar(h,h.slots.RightShoulder,chest*Basis(Vector3.UP,.97+.26*sway),hinge)
    # Brace the heel of the other hand on the raised knee until the
    # legs take the load again. The jeans have different thicknesses.
    var support := p[h.slots.LeftLeg].origin+Vector3(.012,.053 if short_stride else .0705,-.009)
    _left.place(h,support,Vector3(-.27,-.32,1.),Vector3(-.16,-1.,.0),
            Vector3(.84,-.32,-.87),brace,.41,.28 if short_stride else .20)
    # On the return stroke reduce pressure and open the fingers.
    # Roll onto the pads crossing the high point above the hind legs.
    var unload := smoothstep(2.04,2.34,stroke_time)*(1.-smoothstep(2.46,2.79,stroke_time))
    var coat := _coat(cat.motion.pose,lerpf(.041,-.095,sweep))
    var waiting := CAT_OFFSET+Basis(Vector3.UP,CAT_YAW)*coat
    var spot := waiting.lerp(cat_frame*coat,smoothstep(.53,1.03,t))
    spot.y += .0008*unload+.006*smoothstep(.48,.97,sweep)*(1.-.86*unload)-.002
    if _exit>=.0:
        spot = _last_spot
    else:
        _last_spot = spot
    var along := Vector3(-.076+.14*sweep,-.22-.022*unload,1.)
    var over := smoothstep(.0,.119,offset.x)
    var clearance := .82+(.53 if short_stride else -.11)*close
    var pole := Vector3(-.88-.36*sweep,-.28,-.73+clearance*over)
    _right.place(h,spot,along,Vector3(.032-.058*sweep,-1.,.0),
            pole,reach,.73,.28+.10*unload+.135*smoothstep(.58,.98,sweep))
    for j in p.size():
        RenderingServer.skeleton_bone_set_transform(h.skeleton,j,p[j]*h.model.inverse[j])

# Bembel's withers, waist and hips sway and arch independently. Follow
# the skin weights sampled on the crest, in the cat's bind coordinates.
static func _coat(skin: Array[Transform3D], z: float) -> Vector3:
    var ridge := Vector3(.0,.297+.006*smoothstep(-.058,.047,z),z)
    var hips := 1.-smoothstep(-.160,-.024,z)
    var chest := smoothstep(-.044,.092,z)
    return (skin[0]*ridge)*hips+(skin[1]*ridge)*(1.-hips-chest)+(skin[2]*ridge)*chest

func _joint(h: Human, j: int, parent: int, rotation: Basis, weight: float) -> void:
    var p := h.matrices
    p[j].origin = p[parent]*h._arm_offset[j]
    p[j].basis = p[j].basis.slerp(rotation*_bind[j],weight)

func _collar(h: Human, j: int, rotation: Basis, weight: float) -> void:
    var p := h.matrices
    _joint(h,j,h.slots.Spine,rotation,weight)
    var delta := p[j]*h._arm_offset[j+1]-p[j+1].origin
    for i in range(j+1,j+19):
        p[i].origin += delta

func _watch(h: Human, focus: Vector3, weight: float, hinge: float, sway: float, touch: float, nod: float) -> void:
    var p := h.matrices
    var neck := p[3]*h._arm_offset[4]
    var level := Basis(Vector3.RIGHT,.76*hinge)
    var dir := level.transposed()*(focus-neck)
    var yaw := clampf(atan2(dir.x,dir.z)*.78+.22*sway,-.84,.84)
    var pitch := clampf(-atan2(dir.y,Vector2(dir.x,dir.z).length())*.79,-.38,.52)
    var gaze := level*Basis.from_euler(Vector3(pitch+.069*nod,yaw,-.084+.044*sway))
    _joint(h,4,3,Basis(Vector3.RIGHT,1.02*hinge).slerp(gaze,.48),weight)
    _joint(h,5,4,gaze,weight)
    if not h.parts.has("face"):
        return
    # advance() has already sampled a blink and mouth pose. Keep those
    # values but match the shader's eye and face frames to the new head.
    var face: MeshInstance3D = h.parts.face
    var head := (p[5].basis*_bind[5].transposed()).orthonormalized()
    var q := head.get_rotation_quaternion()
    face.set_instance_shader_parameter("head_frame",Vector4(q.x,q.y,q.z,q.w))
    var target := head.transposed()*(focus-p[5]*h.model.eye_center)
    var eyes := Vector2(atan2(target.x,target.z),-atan2(target.y,Vector2(target.x,target.z).length()))
    eyes = h._eyes.lerp(eyes.limit_length(.32),weight)
    face.set_instance_shader_parameter("expression",Vector4(eyes.x,eyes.y,face.get_blend_shape_value(0),h._mouth))
    face.set_blend_shape_value(1,lerpf(face.get_blend_shape_value(1),.59,touch*.8+weight*.2))

func _foot(h: Human, side: int, step: float, rise: float, down: float) -> void:
    var j: int = h.slots.LeftFoot if side==0 else h.slots.RightFoot
    var p := h.matrices
    var shoe := _shoes[2*side]
    var toe := _shoes[2*side+1]
    var planted := maxf(step,smoothstep(.0,.38,down))
    var arc := 4.*step*(1.-step)
    var turn := Basis(Vector3.UP,.16*step)
    var foot := p[j].interpolate_with(shoe,planted)
    foot.origin = foot.origin.lerp(Vector3(.19,shoe.origin.y,.193),step)
    foot.basis = turn*foot.basis
    var toes := turn*p[j+1].basis.slerp(toe.basis,planted)
    var ball := foot*h._arm_offset[j+1]
    var roll := Basis((foot.basis*_bind[j].transposed()).x.normalized(),rise*(.31 if h.person_id=="jessi" else .27)+arc*(.096-.18*step))
    p[j] = Transform3D(roll*foot.basis,ball+roll*(foot.origin-ball))
    p[j+1] = Transform3D(toes,ball)
    var correction := .0
    if h.hold:
        var lowest := h.hold.sole_y(p,side)
        correction = (_floor[side]-lowest)*planted
        if not _arrival.is_empty() and _last<.28:
            correction = maxf(correction,-.002-lowest)
    p[j].origin.y += arc*.055+correction
    p[j+1].origin.y += arc*.055+correction

func _leg(h: Human, j: int, pole: Vector3, weight: float) -> void:
    var p := h.matrices
    var thigh := p[j].basis*h._arm_offset[j+1]
    var shin := p[j+1].basis*h._arm_offset[j+2]
    var top := p[0]*h._arm_offset[j]
    var span := p[j+2].origin-top
    var length := span.length()
    var axis := span/length
    var u := h._arm_offset[j+1].length()
    var v := h._arm_offset[j+2].length()
    var advance := (u*u-v*v+length*length)/(2.*length)
    var front := pole.slide(axis).normalized()
    var old := thigh.slide((thigh+shin).normalized()).slide(axis)
    var bend := old.lerp(front*.12,smoothstep(.0,.39,weight)).normalized()
    if bend.is_zero_approx():
        bend = front
    var upper := axis*advance+bend*sqrt(maxf(.0,u*u-advance*advance))
    var lower := span-upper
    var hinge := bend.cross(axis).normalized()
    p[j].origin = top
    p[j+1].origin = top+upper
    _bend(h,j,thigh,upper,hinge,weight)
    _bend(h,j+1,shin,lower,hinge,weight)

func _bend(h: Human, j: int, source: Vector3, bone: Vector3, hinge: Vector3, weight: float) -> void:
    var p := h.matrices
    var from := _bind[j]*h._arm_offset[j+1]
    var target := Arm._frame(bone,hinge)*Arm._frame(from,Vector3.RIGHT).transposed()*_bind[j]
    var swing := Basis(Quaternion(source.normalized(),bone.normalized()))*p[j].basis
    p[j].basis = swing.slerp(target,weight)
