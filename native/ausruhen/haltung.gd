extends RefCounted
## Metric constraints on the live, dressed player. The calibrated neutral
## take supplies bone frames, limb lengths, shoe pitch and both palm axes.
const Actor=preload("res://humans/swimmer.gd")
const Palm=preload("res://play/marktleute_hand.gd")
const Flat=preload("res://wohnung/wohnung.gd")
const Bath=preload("res://ausruhen/wasser.gd")
var selected:=0
var jessi:=false
var spot:=""
var seat:=Vector3.ZERO
var down:=.0
var lie:=.0
var rest:=.0
var sleep:=.0
var wake:=.0
var stretch:=.0
var tap:=.0
var wash:=.0
var wash_face:=.0
var bath:=.0
var neutral:Array[Transform3D]=[]
var sit:Array[Transform3D]=[]
var hands:Array[Palm]=[]
var ankle:=PackedFloat32Array()
var water:=Bath.new()

func _reference(h:Actor,clip:Dictionary) -> Array[Transform3D]:
    var out:Array[Transform3D]=[]
    for i in h.matrices.size():
        var q:Vector4=clip.q[i]
        out.append(Transform3D(Basis(Quaternion(q.x,q.y,q.z,q.w).normalized()),clip.p[i]))
    return out

func setup(h:Actor,where:String) -> void:
    jessi=h.person_id=="jessi"
    spot=where
    neutral=_reference(h,h.model.clips.stand)
    sit=_reference(h,h.model.clips.sit)
    var before:=h.matrices.duplicate()
    h.matrices.assign(neutral)
    for i in 2:
        hands.append(Palm.new(h,i==1))
        var leg:int=h.slots.LeftUpLeg if i==0 else h.slots.RightUpLeg
        var sole:=h.hold.sole_y(neutral,i) if h.hold else .0
        ankle.append(neutral[leg+2].origin.y-sole)
    h.matrices.assign(before)
    water.reset()
    wash_face=.0

func clear() -> void:
    neutral.clear()
    sit.clear()
    hands.clear()
    ankle.clear()

func eyes(h:Actor,depth:float) -> void:
    var after:=smoothstep(.681,.761,wake)*(1.-smoothstep(.766,.813,wake))
    var closed:=maxf(maxf(depth,wash_face),after*.74)
    if closed<.001 or not h.parts.has("face"): return
    var face:MeshInstance3D=h.parts.face
    var e:Vector4=face.get_instance_shader_parameter("expression")
    e.z=maxf(e.z,closed)
    face.set_instance_shader_parameter("expression",e)
    face.set_blend_shape_value(0,e.z)

# Interpolate orientations but reconstruct every articulated position from
# its parent. Directly mixing the two spines loses centimetres mid-roll.
func _recline(h:Actor,u:float,bend:float,twist:float,roll:float) -> void:
    var pose:=h.matrices
    var pelvis:=pose[0].origin
    # The lumbar curve rises over the orange bolster before flattening
    # onto the two white pillows. The longer jacket needs more clearance.
    var bent:=Basis.from_euler(Vector3(bend+(.254 if jessi else .388),twist,roll))
    var upper:=Basis.from_euler(Vector3(bend-(.215 if jessi else .298),twist*.86,roll))
    var weight:=smoothstep(.0,1.,u)
    for j in h.slots.LeftUpLeg:
        var target:=bent if j<2 else (bent.slerp(upper,.66) if j==2 else upper)
        var basis:=sit[j].basis.slerp(target*neutral[j].basis,weight)
        if j==0:
            pose[0]=Transform3D(basis,pelvis)
        else:
            var parent:int=h._arm_parent[j]
            if parent<0: continue
            pose[j]=Transform3D(basis,pose[parent]*h._arm_offset[j])
    # Additional skinning joints are outside the main limb chains.
    for name in ["BustL","BustR","JiggleL","JiggleR"]:
        if not h.slots.has(name): continue
        var j:int=h.slots[name]
        var parent:int=3 if name.begins_with("Bust") else 0
        pose[j]=pose[parent]*neutral[parent].affine_inverse()*neutral[j]

func _look(h:Actor,angles:Vector3,w:float) -> void:
    var pose:=h.matrices
    var neck:=Basis.from_euler(angles*Vector3(.80,.51,.61))
    if spot=="bed":
        neck=Basis.from_euler(Vector3(angles.x-.274,angles.y*.55,angles.z*.51))
    var orient:=Basis.from_euler(angles)
    if spot=="bed":
        # Turn towards the window around the reclining neck, not world Y.
        var pitch:=Basis(Vector3.RIGHT,angles.x)
        orient=pitch*Basis(Vector3.UP,angles.y)*Basis(Vector3.BACK,angles.z)
    pose[4].basis=pose[4].basis.slerp(neck*neutral[4].basis,w)
    pose[5].origin=pose[4]*h._arm_offset[5]
    pose[5].basis=pose[5].basis.slerp(orient*neutral[5].basis,w)

func _leg(h:Actor,side:int,goal:Vector3,pole:Vector3,aim:Basis,weight:float) -> void:
    var pose:=h.matrices
    var j:int=h.slots.LeftUpLeg if side==0 else h.slots.RightUpLeg
    var foot:=pose[j+2]
    var before:=(pose[j+1].origin-pose[j].origin).slide(pose[j].origin.direction_to(foot.origin)).normalized()
    var to:=foot.origin.lerp(goal,weight)
    var bend:=before.lerp(pole,weight)
    h._chain([j,j+1,j+2,[]],to,bend)
    var rotate:=foot.basis.slerp(aim*neutral[j+2].basis,weight)
    pose[j+2].basis=rotate
    pose[j+3]=pose[j+2]*neutral[j+2].affine_inverse()*neutral[j+3]

func _feet(h:Actor,weight:float) -> void:
    var origin:=h.global_position-Flat.ORIGIN
    var cushion:=spot=="sofa"
    for side in 2:
        var sign_x:=1. if side==0 else -1.
        var x:=sign_x*(.094 if jessi else .187)
        var z:=(.542 if side==0 else .474) if cushion else (.395 if side==0 else .336)
        if cushion:
            z+=rest*(.097 if side==0 else .084)
            x+=sign_x*.044*rest
            if jessi:
                # Tilt the right shoe across the ankle, with the other
                # heel remaining planted as her weight moves backwards.
                x=lerpf(x,.071 if side==0 else .143,rest)
                z-=.016*rest if side==0 else .0
        var base:=seat+Vector3(.0,.0,z) if cushion else seat+Vector3(z,.0,.0)
        var goal:=Vector3(x,ankle[side],(base-origin).dot(h.basis.z))
        var yaw:=sign_x*(.067 if jessi else .10)
        var pitch:=.0
        var roll:=.0
        var pole:=Vector3(sign_x*(.08 if jessi else .233),.0,1.)
        if cushion and jessi and side==1:
            goal.y+=rest*.066+.132*sin(rest*PI)
            roll=-.28*rest
            yaw=rest*.185
        if not cushion:
            # Sit on the higher edge with feet dangling. Fold the knees
            # successively, keeping the heels above the welt during pivot.
            var lift:=smoothstep(.0,.46,down)
            goal.y+=lift*(.128 if jessi else .116)
            pitch=.284*lift
            var later:=1.-side
            var up:=smoothstep(.0+later*.101,.262+later*.122,lie)
            var out:=smoothstep(.259+later*.167,.739+later*.221,lie)
            var heel:=(.817 if side==0 else .842) if jessi else (.795 if side==0 else .863)
            var long_leg:=side==(1 if jessi else 0)
            var legs:=.771 if jessi else .808
            var raised:=Vector3(sign_x*.151,.941+.062*later,.583-.138*later)
            goal=goal.lerp(raised,up)
            var long_z:=legs if long_leg else legs-.153+.083*stretch
            var relax:=Vector3(sign_x*(.141 if long_leg else .185),heel,long_z)
            goal=goal.lerp(relax,out)
            pitch=lerpf(pitch,-.364,up)
            pitch=lerpf(pitch,-1.296 if long_leg else -.991,out)
            yaw=lerpf(yaw,sign_x*.23,out)
            roll=sign_x*(.169 if long_leg else .372)*out
            pole=Vector3(sign_x*(.146+.44*out*(.42 if long_leg else 1.)),up,1.-up)
        _leg(h,side,goal,pole,Basis.from_euler(Vector3(pitch,yaw,roll)),weight)

func _sofa(h:Actor,weight:float,breath:float) -> void:
    var pose:=h.matrices
    var hip:=pose[0].origin
    var reach:=smoothstep(.01,.87,rest)
    var tilt:=(.008 if jessi else .045)-rest*.291+breath*.017
    var turn:=(.095 if jessi else -.097)*rest+.031*sin(h.clock*.423)
    var roll:=(.073 if jessi else -.07)*rest
    var rot:=Basis.from_euler(Vector3(tilt,turn,roll)*weight)
    for j in range(1,h.slots.LeftUpLeg):
        pose[j]=Transform3D(rot*pose[j].basis,hip+rot*(pose[j].origin-hip))
    for name in ["BustL","BustR"]:
        if not h.slots.has(name): continue
        var j:int=h.slots[name]
        pose[j]=Transform3D(rot*pose[j].basis,hip+rot*(pose[j].origin-hip))
    var glance:=.12*sin(.56*h.clock)+.164*sin(.293*h.clock+1.4)
    _look(h,Vector3(-.004-.138*rest+.022*breath,glance+turn,.046*breath+roll),weight)
    for side in 2:
        var s:=1. if side==0 else -1.
        var fingers:=Vector3(-.21*s,-.165,1.)
        var target:=Vector3((.114 if jessi else .161)*s,hip.y+.061,.226)
        var inward:=Vector3(-.14*s,-1.,-.1)
        if side==(0 if jessi else 1):
            # One arm goes out over the back cushion. Lift the elbow
            # before swinging the forearm, then let the fingers drape.
            var shelf:=Vector3(.578*s,.973,-.358)
            target=target.lerp(shelf,reach)
            target.y+=sin(PI*reach)*.224
            target.x+=s*sin(PI*reach)*.107
            fingers=fingers.lerp(Vector3(s,-.113,.46),reach)
            inward=inward.lerp(Vector3(-.18*s,-1.,.04),reach)
        else:
            target+=Vector3(-.027*s,.006,.026)*rest
        hands[side].reach(h,target,fingers,inward,weight,.061)
        if side==1 and not jessi: _support(h,side,Vector3(.02,-.181,-1.),reach*.784)

func _bed(h:Actor,w:float,breath:float) -> void:
    var recline:=smoothstep(.018,.956,lie)
    var turn:=sin(lie*PI)
    if lie>.00001:
        _recline(h,recline,-1.451+breath*.009,-.205*turn,turn*.121+breath*.009)
    var pitch:=lerpf(.18,-1.228+.118*stretch,recline)+breath*.014+.189*turn
    var gaze:=lerpf(-.317,-.274-.17*sleep-.376*stretch,recline)+.083*sin(h.clock*.411)*(1.-sleep)
    _look(h,Vector3(pitch,gaze,.046+.083*turn),w)
    var hip:=h.matrices[0].origin
    for side in 2:
        var s:=1. if side==0 else -1.
        var brace:=smoothstep(.0,.207,lie)*(1.-smoothstep(.493,.795,lie))
        var back:=smoothstep(.547,.998,lie)
        var arm:=Vector3(.133*s,hip.y+.069,.191)
        arm=arm.lerp(Vector3(.273*s,.724+.006*side,-.101),brace)
        var across:=side==(0 if jessi else 1)
        var target:=Vector3(.041*s,hip.y+.241+breath*.007,-.211) if across else Vector3(.102*s,hip.y+.151,-.016)
        if jessi: target.y-=.036
        target+=Vector3(s*.018,.014,.042 if across else .068)*stretch
        arm=arm.lerp(target,back)
        arm.y+=sin(PI*back)*(.216 if across else .112)
        var fingers:=Vector3(-.2*s,-.17,1.).lerp(Vector3(-.94*s,-.04,.274) if across else Vector3(-.75*s,-.178,.664),back)
        fingers=fingers.lerp(Vector3(.39*s,.028,.89),brace)
        hands[side].reach(h,arm,fingers,Vector3(-.11*s,-1.,-.061*brace),w,.045)
        _support(h,side,Vector3(.96*s,-.177,.22),back)

func _support(h:Actor,side:int,pole:Vector3,amount:float) -> void:
    if amount<.0001: return
    var ids:=hands[side].chain
    var pose:=h.matrices
    var a:=pose[ids[0]].origin
    var axis:=a.direction_to(pose[ids[2]].origin)
    var bend:=(pose[ids[1]].origin-a).slide(axis).normalized()
    var wrist:=pose[ids[2]]
    h._chain([ids[0],ids[1],ids[2],[]],wrist.origin,bend.lerp(pole,amount))
    pose[ids[2]]=wrist

func apply(h:Actor) -> void:
    var pose:=h.matrices
    if spot=="bath":
        water.apply(h,self)
        return
    var hip:=pose[0].origin
    if down<=.0:
        # The stand-up clip ends with the original 42 cm chair offset.
        # Strip it through the fade back to walking as well.
        if hip.z>.014:
            for i in pose.size(): pose[i].origin.z-=hip.z-.014
        return
    var surface:=.455-.016 if spot=="sofa" else .666
    var support:=surface+(.119 if jessi else .132)
    var seated:=smoothstep(.071,.873,down)
    var lock:=smoothstep(.0,.171,down)
    var finish:=smoothstep(.519,.974,down)
    var value:=lerpf(neutral[0].origin.y,support,seated)
    var position:=Vector3(hip.x*(1.-finish),value,minf(hip.z,.014)*(1.-lock))
    if spot=="bed":
        position.y=lerpf(value,.821 if jessi else .858,smoothstep(.096,.528,lie))+.006*sin(lie*PI)
    else:
        position.z+=rest*.028
    var shift:=position-hip
    for i in pose.size(): pose[i].origin+=shift
    stretch=smoothstep(.0,.371,wake)*(1.-smoothstep(.667,1.,wake))*smoothstep(.6,.991,lie)
    _feet(h,smoothstep(.0,.338,down))
    var breath:=sin(h.clock*(1.46 if jessi else 1.28)+.56*sin(h.clock*.237))
    if spot=="sofa": _sofa(h,finish,breath)
    else: _bed(h,finish,breath)
