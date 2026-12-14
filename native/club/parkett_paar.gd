extends RefCounted
## Paired motion on top of the human rigs. Only the displayed pose changes.
## HOLD, facial expression, clip transitions and the player's body all keep
## their unedited sample for the next tick.
const Human=preload("res://humans/human.gd")
const TURN:=1
const FOLLOW:=2
const WAVE:=3
const FLIRT:=4
const SLOW:=5
var _arms:=[]
var _legs: Dictionary={}
var _shoes: Dictionary={}
var joined:=.0
var distance:=.0

func _bind(a: Human) -> void:
    # All arm chains use the same ordering, but some rigs carry two
    # extra clothing bones before the thighs. Never borrow leg slot indices.
    var lower: Array=[]
    for side: String in ["Left","Right"]:
        var s:=a.slots
        lower.append([s[side+"UpLeg"],s[side+"Leg"],s[side+"Foot"],[s[side+"ToeBase"]]])
        if _arms.size()==2:
            continue
        var fingers: Array[int]=[]
        for j in a.model.bones.size():
            if a.model.bones[j].begins_with(side+"Finger"):
                fingers.append(j)
        _arms.append([s[side+"Arm"],s[side+"ForeArm"],s[side+"Hand"],fingers])
    _legs[a.slots.LeftUpLeg]=lower

# The next transition can start from the displayed hands and hips, even
# on an early release. Suppress velocity extrapolation for the final IK pose.
static func release_pose(a: Human) -> void:
    a._prev.assign(a.matrices)
    a._sample_dt=.0

static func envelope(t: float,start: float,rise: float,hold: float,end: float) -> float:
    return smoothstep(start,rise,t)*(1.-smoothstep(hold,end,t))

static func turn(t: float) -> float:
    var p:=smoothstep(.17,.855,t)
    # A small counter-movement to wind up, a held axis, then the heel settles.
    return TAU*p-.155*envelope(t,.0,.13,.18,.32)+.096*envelope(t,.74,.87,.88,1.)

func _upload(a: Human) -> void:
    for j in a.matrices.size():
        RenderingServer.skeleton_bone_set_transform(a.skeleton,j,a.matrices[j]*a.model.inverse[j])

# Replant the feet after translating the pelvis. On a turn the dancer pushes
# off, transfers weight to the ball of one foot, and folds the trailing knee.
func _sway(a: Human,beat: float,mix: float,spin: float,slow: float,lift: float,mirror: float,whisper: float) -> void:
    var m:=a.matrices
    var pelvis:=m[0].origin
    var rhythm:=sin(beat*PI)
    var swing:=sin(beat*PI*.5+.14)
    var bend:=.5+.5*cos(TAU*beat-.24)
    var shift:=Vector3(.059*swing*mirror*(1.-spin),-.023*bend-.018*spin,.018*rhythm+.023*slow)
    var speaking:=maxf(.0,whisper*mirror)
    var listening:=maxf(.0,-whisper*mirror)
    shift+=Vector3(.028,.0,.029)*absf(whisper)
    var lower:=Basis(Vector3.UP,mirror*(.115*swing-.17*spin)*mix)
    var upper:=Basis.from_euler(Vector3((.038*slow+.031*cos(beat*PI)),-mirror*(.088*swing+.09*spin),mirror*(-.074*rhythm+.047*lift))*mix)
    upper=Basis.from_euler(Vector3(.163*speaking+.049*listening,-.138*speaking,.071*listening))*upper
    var delta:=shift*mix
    var spine:=m[1].origin
    var anchor:=pelvis+lower*(spine-pelvis)
    for j in range(a.slots.LeftUpLeg):
        var rot:=lower if j<2 else upper
        m[j].origin=anchor+rot*(m[j].origin-spine)+delta
        m[j].basis=rot*m[j].basis
    if absf(whisper)>.001:
        var tilt:=Basis.from_euler(Vector3(-.106*speaking-.041*listening,.29*listening-.16*speaking,-.098*listening))
        var neck:=m[4].origin
        m[4].basis=Basis.IDENTITY.slerp(tilt,.34)*m[4].basis
        m[5].origin=neck+tilt*(m[5].origin-neck)
        m[5].basis=tilt*m[5].basis
    for j in range(a.slots.RightToeBase+1,m.size()):
        m[j].origin=pelvis+lower*(m[j].origin-pelvis)+delta
        m[j].basis=lower*m[j].basis
    var legs: Array=_legs[a.slots.LeftUpLeg]
    if not _shoes.has(a.person_id):
        var cal:=Human.Hold.new()
        cal.setup(a,0)
        _shoes[a.person_id]=cal
    var shoe: Human.Hold=_shoes[a.person_id]
    for i in 2:
        var chain: Array=legs[i]
        var thigh: int=chain[0]
        var foot: int=chain[2]
        var toe:=foot+1
        var transform: Transform3D=m[foot]
        var tip: Transform3D=transform.affine_inverse()*m[toe]
        var sign_: float=1. if i==0 else -1.
        var floating:=sign_==mirror
        var place:=transform.origin
        if floating:
            place+=Vector3(-sign_*.032,.115,-.135)*spin
        else:
            place=place.lerp(Vector3(.0,place.y+.014,-.044),spin)
        var up:=maxf(.0,mirror*sign_*swing)
        var tap:=up*up*mix*(1.-spin)
        place+=Vector3(sign_*.052,.037,.048)*tap
        var roll: float=(.36 if floating else .082)*spin+.162*tap
        var angle:=Basis(Vector3.RIGHT,roll)*transform.basis
        # Measure the actual shoe (heel, welt, ball and toe) at the new
        # pitch. The same movement needs different clearance in heels.
        m[foot]=Transform3D(angle,place)
        m[toe]=m[foot]*tip
        var clearance:=.001+.021*tap+(.067*spin if floating else .0)
        place.y+=mix*(clearance-shoe.sole_y(m,i))
        m[foot]=transform
        m[toe]=transform*tip
        # Move the whole leg before solving. Moving just the hip would
        # change the thigh length seen by the two-bone solver.
        for j in range(thigh,toe+1):
            m[j].origin=pelvis+lower*(m[j].origin-pelvis)+delta
            m[j].basis=lower*m[j].basis
        a._chain(chain,place,Vector3(sign_*.26,.0,1.))
        m[foot].basis=angle
        m[toe]=m[foot]*tip

# Two independently sampled torsos may bow forward at the same instant.
# Limit the horizontal approach at eye height, pivoting from the hips.
# This also covers a whisper while the incoming clip is still blending.
func _give_space(a: Human,away: Vector3,amount: float) -> void:
    var m:=a.matrices
    var local:=a.global_basis.inverse()*away
    var hip:=m[0].origin
    var eyes:=m[5]*a.model.eye_center-hip
    var along:=eyes.dot(local)
    var radius:=Vector2(along,eyes.y).length()
    var angle:=asin(clampf((along+amount)/radius,-1.,1.))-atan2(along,eyes.y)
    var tip:=Basis(Vector3.UP.cross(local).normalized(),angle)
    for j in range(1,a.slots.LeftUpLeg):
        m[j].origin=hip+tip*(m[j].origin-hip)
        m[j].basis=tip*m[j].basis

# Keep hand and fingers rigid as the forearm reaches the moving target.
# For the last few centimetres orient the middle knuckle into the clasp.
func _arm(a: Human,index: int,target: Vector3,pole: Vector3,w: float,tip:=Vector3.INF) -> void:
    if w<.001:
        return
    var ids: Array=_arms[index]
    var hand: int=ids[2]
    var m:=a.matrices
    var wrist:=m[hand].origin
    var from:=m[ids[0]].origin
    var old_bend: Vector3=(m[ids[1]].origin-from).slide(from.direction_to(wrist))
    if old_bend.length_squared()>.0001 and w<.997:
        pole=old_bend.normalized().lerp(pole,smoothstep(.0,.85,w))
    a._chain(ids,wrist.lerp(target,w),pole)
    if not tip.is_finite():
        return
    var pivot:=m[hand].origin
    var finger: Vector3=m[hand+7].origin-pivot
    var aim: Vector3=tip-pivot
    if aim.length_squared()<.0001 or finger.length_squared()<.0001:
        return
    var arc:=Quaternion(finger.normalized(),aim.normalized())
    var swivel:=Basis(Quaternion.IDENTITY.slerp(arc,w))
    m[hand].basis=swivel*m[hand].basis
    for f in ids[3]:
        m[f].origin=pivot+swivel*(m[f].origin-pivot)
        m[f].basis=swivel*m[f].basis

func _lead_hand(a: Human,index: int,goal: Vector3,axis: Vector3,w: float,release: float,twist: float,beat: float) -> void:
    var side:=1. if index==0 else -1.
    var shoulder: Vector3=a.matrices[_arms[index][0]].origin
    var high:=shoulder+Vector3(side*(.15-.18*twist),.357+.074*twist,.266-.191*twist)
    high+=Vector3(side*.053*cos(beat*PI),.049*sin(beat*PI),.0)
    var wrist:=a.to_local(goal-axis*.079)
    var knuckle:=a.to_local(goal)
    var pole:=Vector3(side*.84,-1.,-.51).lerp(Vector3(side,.15,-.43),release)
    _arm(a,index,wrist.lerp(high,release),pole,w,knuckle.lerp(high+Vector3(-side*.039,.071,.028),release))

func _free_hand(a: Human,index: int,other: Human,w: float,slow: float,beat: float,spin: float,cheer: float) -> void:
    var side:=1. if index==0 else -1.
    var shoulder: Vector3=a.matrices[_arms[index][0]].origin
    var goal:=shoulder+Vector3(side*(.147+.11*sin(beat*PI)),.127*cos(beat*PI)-.242,.29)
    goal=goal.lerp(shoulder+Vector3(-side*.037,-.22,.31),spin)
    goal=goal.lerp(shoulder+Vector3(side*(.252+.124*sin(beat*PI)),.377,.19),cheer)
    var at:=other.joint("LeftArm" if index==1 else "RightArm")
    var direction:=other.global_transform.basis.z
    var outside:=other.global_transform.basis.x*(-side)
    if index==1:
        # Support the outside of the sleeve from below. The opposite arm
        # rests above it, from shoulder to shoulder, rather than crossing it.
        at=at.lerp(other.joint("LeftForeArm"),.78)+outside*.073-Vector3.UP*.027
    else:
        at+=Vector3.UP*.008+direction*.052+outside*.084
    var rest:=a.to_local(at+direction*.075)
    goal=goal.lerp(rest,slow)
    var pole:=Vector3(side*.88,-1.+cheer*1.14,-.27)
    var tip:=goal+Vector3(side*.028,.07,.032)
    tip=tip.lerp(a.to_local(at),slow)
    _arm(a,index,goal,pole,w,tip if maxf(cheer,slow)>.01 else Vector3.INF)

func pose(a: Human,b: Human,beat: float,weight: float,action: int,t: float,both:=false,whisper:=.0) -> void:
    if not _legs.has(a.slots.LeftUpLeg):
        _bind(a)
    if not _legs.has(b.slots.LeftUpLeg):
        _bind(b)
    var slow:=envelope(t,.0,.24,.70,1.) if action==SLOW else .0
    var show:=envelope(t,.0,.21,.76,.98) if action==WAVE else .0
    var release:=envelope(t,.06,.25,.72,.94) if action in [TURN,FOLLOW] else show
    # Wind up for a single high five, meet on the accent, then let the
    # gesture travel out into the room. Keep it clear of both faces.
    var slap:=envelope(t,.13,.255,.305,.435) if action==WAVE else .0
    release*=1.-slap
    var spin:=envelope(t,.15,.32,.71,.88)
    var mine:=spin if both or action==FOLLOW else .0
    var theirs:=spin if both or action==TURN else .0
    var flourish:=release*(1.-show)
    _sway(a,beat,weight,mine,slow,show,1.,whisper*slow)
    _sway(b,beat-.086,weight,theirs,slow,show,-1.,whisper*slow)
    var forward:=b.global_position-a.global_position
    forward.y=.0
    forward=forward.normalized()
    var space: float=.237-(b.eyes_world()-a.eyes_world()).dot(forward)
    if space>.0:
        _give_space(a,-forward,space*.5)
        _give_space(b,forward,space*.5)
    var sa:=a.joint("LeftArm")
    var sb:=b.joint("RightArm")
    var side:=Vector3.UP.cross(forward).normalized()
    var contact:=sa.lerp(sb,.5)+side*(.096+.049*sin(beat*PI*.5)+.095*slow)
    contact+=Vector3.UP*(-.153+.053*sin(beat*PI)+.047*slow+.43*flourish+.208*show)
    contact+=(side*.052+Vector3.UP*.096)*slap
    _lead_hand(a,0,contact+side*.014,forward,weight,release,mine,beat)
    _lead_hand(b,1,contact-side*.014,-forward,weight,release,theirs,beat-.075)
    _free_hand(b,0,a,weight,slow,beat-.11,theirs,show)
    _free_hand(a,1,b,weight,slow,beat,mine,show)
    joined=weight*(1.-release)
    distance=a.joint("LeftFinger2").distance_to(b.joint("RightFinger2"))
    _upload(a)
    _upload(b)

