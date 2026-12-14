extends "res://humans/human.gd"
## Lotte. The captured standing clip supplies the small involuntary shifts.
## We plant the feet, transfer weight, lean towards the coming note and fit
## both arms to a pair of ballistic mallet paths on that same skeleton.
const Palm=preload("res://play/marktleute_hand.gd")
const Rig=preload("res://musikant/instrument.gd")
const Score=preload("res://musikant/partitur.gd")
const RADIUS:=.024
const DECK:=.025
var prop: Rig
var grips: Array[Palm]=[]
var tips: Array[Vector3]=[Vector3.ZERO,Vector3.ZERO]
var shafts: Array[Vector3]=[Vector3.BACK,Vector3.BACK]
var _anchors: Array[Transform3D]=[]
var _toes: Array[Transform3D]=[]
var _limbs: Array[Array]=[]
var _drive:=.0
var _turn_to:=.0
var _invite:=.0
var _movement:=.0
var _next:=Vector3.ZERO
var _nod:=.0
var _ack:=.0
var _eye:=Vector3.ZERO
var _lift: Array[float]=[.0,.0]
var _ready_for_music:=false
var _bridge:=1.
var _old_tips: Array[Vector3]=[]
var _old_shafts: Array[Vector3]=[]
var bow:=.0

static func rim(index: float) -> Vector3:
    var x:=(index-4.5)*.099
    return Vector3(x,1.041,.59-.48*x*x)

func place(instrument: Rig) -> void:
    name="Lotte"
    prop=instrument
    setup("oma",0,.163)
    variation(Vector3(.5,1.29,1.16),Vector3(.68,.77,.94))
    position.y=DECK
    seek(.0)
    for i in 2:
        var right:=i==0
        grips.append(Palm.new(self,right))
        var s: String="Right" if right else "Left"
        var foot:=joint_local(s+"Foot")
        foot.origin.x= -.131 if right else .13
        foot.origin.z+=.044 if right else -.058
        _anchors.append(foot)
        _toes.append(joint_local(s+"Foot").affine_inverse()*joint_local(s+"ToeBase"))
        _limbs.append([slots[s+"UpLeg"],slots[s+"Leg"],slots[s+"Foot"],[slots[s+"ToeBase"]]])
    _ready_for_music=true

func respond(amount: float) -> void:
    _ack=maxf(_ack,amount)

func change_phrase() -> void:
    _old_tips.assign(tips)
    _old_shafts.assign(shafts)
    _bridge=.0

func _arc(i: int,t: float,pair: Array[Vector3]) -> void:
    var a:=pair[0]
    var b:=pair[1]
    var since:=maxf(.0,t-a.x)
    var until:=maxf(.0,b.x-t)
    var duration:=maxf(.061,b.x-a.x)
    var side:=1. if i==1 else -1.
    # Contact is the endpoint, not the midpoint of a smoothstep: a fast
    # elastic rebound reads very differently from hovering above a neck.
    var u:=clampf(since/duration,.0,1.)
    var rest:=smoothstep(.42,.98,duration)
    var flight:=4.*u*(1.-u)
    var height:=clampf(duration*.49,.054,.191)*flight*lerpf(a.z,b.z,u)
    var release:=1.-exp(-since*16.)
    var prepare:=clampf(until/.216,.0,1.)
    var waiting:=release*prepare
    var idle:=.117+.021*sin(_drive*TAU+side*.83)+.013*sin(_drive*PI*.53)
    var up:=idle*waiting+.091*sin(PI*prepare)*release*b.z+.086*exp(-since*7.)*release*prepare*a.z
    _lift[i]=lerpf(height,up,rest)
    var regular:=smoothstep(.073,.93,u)
    var home:=4.5+side*(2.45+.32*sin(_drive*1.6+side))
    var drift:=lerpf(a.y,home,smoothstep(.04,.39,since))
    var target:=lerpf(drift,b.y,1.-smoothstep(.018,.39,until))
    var bottle:=lerpf(lerpf(a.y,b.y,regular),target,rest)
    var p:=rim(bottle)
    p.y+=RADIUS+_lift[i]
    p.z-=.18*_lift[i]+rest*waiting*.09
    if bow>.0:
        # A little fan of both sticks after the final chord.
        p+=Vector3(side*.081,.139,-.04)*bow
        _lift[i]+=.087*bow
    tips[i]=p
    # The tip moves much further than the knuckles. The wrist hinges up on
    # the return stroke, the elbow leads the next stroke laterally.
    var inwards:=clampf((p.x-side*.268)*1.41,-.49,.49)
    shafts[i]=Vector3(inwards,-.234+_lift[i]*3.56,.95).normalized()

func perform(dt: float,t: float,right: Array[Vector3],left: Array[Vector3],
        listener: Vector3,duet: bool,rain: float) -> void:
    _drive=fposmod(t,Score.LENGTH)/Score.BEAT
    _arc(0,t,right)
    _arc(1,t,left)
    if _bridge<1.:
        _bridge=minf(1.,_bridge+dt/.182)
        var f:=smoothstep(.0,1.,_bridge)
        for i in 2:
            tips[i]=_old_tips[i].lerp(tips[i],f)+Vector3.UP*(.146*f*(1.-f))
            shafts[i]=_old_shafts[i].slerp(shafts[i],f)
    var next: Vector3=right[1] if right[1].x<=left[1].x else left[1]
    var t_shift:=clampf((next.x-t)*1.7,.0,1.)
    var aim:=(tips[0]+tips[1])*.5
    _next=aim.lerp(rim(next.y),(.58-.4*t_shift))
    _turn_to=lerpf(_turn_to,_next.x,1.-exp(-dt*9.))
    var in_front:=listener.is_finite() and to_local(listener).z>.1
    var glance:=fposmod(_drive+.4,8.)>5.63 or _ack>.12 or duet and fposmod(_drive,4.)>1.82
    _invite=move_toward(_invite,1. if in_front and glance else .0,dt*3.1)
    _ack=maxf(.0,_ack-dt*1.13)
    var focus:=to_global(Vector3(_turn_to,1.08,.83))
    if in_front: focus=focus.lerp(listener,_invite)
    _eye=focus if _eye.is_zero_approx() else _eye.lerp(focus,1.-exp(-dt*12.))
    attention=_eye
    smile=minf(1.,.24+.37*_invite+.27*_ack+.47*bow)
    _movement=sin(PI*_drive-.36)*.74+sin(PI*_drive*.5-1.6)*.26
    _nod=.5+.5*cos(TAU*_drive-.58)
    wetness=rain
    advance(dt)

func _feet() -> void:
    for i in 2:
        var ankle:=_anchors[i]
        var s:=-1. if i==0 else 1.
        var tap:=pow(maxf(.0,-cos(TAU*_drive+.21)),1.6)*(.109 if i==0 else .024)
        var pitch:=Basis(Vector3.RIGHT,tap)
        var front:=ankle*_toes[i].origin
        ankle.origin=front+pitch*(ankle.origin-front)
        ankle.basis=pitch*ankle.basis
        _chain(_limbs[i],ankle.origin,Vector3(.21*s,-.05,1.))
        var j: int=_limbs[i][2]
        matrices[j].basis=ankle.basis
        matrices[j+1]=matrices[j]*_toes[i]
        matrices[j+1].basis=Basis(Vector3.RIGHT,-tap)*matrices[j+1].basis

func _strike(i: int) -> void:
    var side:=-1. if i==0 else 1.
    var dir:=shafts[i]
    var tip:=tips[i]-Vector3.UP*DECK
    var wrist_angle:=clampf(dir.y*.41,-.13,.27)
    var fingers:=Vector3(dir.x*.29+side*.117,-.34+wrist_angle,.92).normalized()
    var palm:=Vector3(-side*.65,-.88,-.36).slide(fingers).normalized()
    var grip:=tip-dir*.219
    var knuckles:=grip-palm*.024
    var hand:=grips[i]
    hand.reach(self,knuckles,fingers,palm,1.,.72)
    var wrist:=matrices[hand.chain[2]].origin
    var sleeve:=matrices[hand.chain[1]].origin.direction_to(wrist)
    var axis_arm:=sleeve.lerp(fingers,.42).normalized()
    prop.cuffs[i].transform=Transform3D(Basis.looking_at(-axis_arm,Vector3.UP),wrist+Vector3.UP*DECK)
    # Keep both the length and the contact point of a stick when the arm
    # approaches full extension. Its butt protrudes behind the little finger.
    var stick: MeshInstance3D=prop.stocks[i]
    var shaft:=(tip-hand.palm-palm*.024).normalized()
    stick.transform=Transform3D(Basis.looking_at(-shaft,Vector3.UP),tips[i])
    # Two more phalanges wrap around the shaft. Rotate in the palm plane
    # about the actual hinges, keeping the bind-space bone lengths intact.
    var axis:=fingers.cross(palm).normalized()
    for finger in range(1,5):
        var mid: int=hand.chain[3][3*finger+1]
        var pivot:=matrices[mid].origin
        var fold:=Basis(axis,.52+.07*finger)
        matrices[mid].basis=fold*matrices[mid].basis
        matrices[mid+1].origin=pivot+fold*(matrices[mid+1].origin-pivot)
        matrices[mid+1].basis=Basis(axis,.98)*matrices[mid+1].basis

func adjust_pose(pose: Array[Transform3D]) -> void:
    if not _ready_for_music:
        return
    var hip:=pose[0].origin
    var target:=Vector3(-.011+.039*_movement+.079*_turn_to,.814-.014*_nod,.012)
    var shift:=target-hip
    var roll:=-.049*_movement-.067*_turn_to
    var tilt:=.139+.045*_nod-.057*_invite+.167*bow
    var yaw:=.51*_turn_to+.048*sin(_drive*PI)
    var turn:=Basis.from_euler(Vector3(tilt,yaw,roll))
    var top:=Transform3D(turn,target-turn*hip)
    for j in pose.size():
        if j==0 or j>=slots.LeftUpLeg and j<=slots.RightToeBase:
            pose[j].origin+=shift
        else:
            pose[j]=top*pose[j]
    # The torso follows the hands. Counter-rotate the head so gaze stays on
    # the player when she looks up, with a tiny nod after each downbeat.
    var nod:=Basis.from_euler(Vector3(-.112+.083*_nod-.048*_invite+.105*bow,-yaw*.58,-roll*.56))
    pose[5].basis=nod*pose[5].basis
    _feet()
    _strike(0)
    _strike(1)
    prop.cap.transform=Transform3D(pose[5].basis*model.inverse[5].basis,pose[5].origin+Vector3.UP*DECK)
    prop.chain.transform=Transform3D((pose[4].basis*model.inverse[4].basis).orthonormalized(),pose[4].origin+Vector3.UP*DECK)
