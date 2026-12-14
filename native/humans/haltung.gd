extends RefCounted

## Street pedestrians only. The gait and foot solver already own the pelvis
## and everything below it. Work in the actor's +X left, +Z forward space.
var weight := .0
var _bones: Dictionary
var _count: int
var _talk: Dictionary
var _phase: float
var _reach: float
var _lead: float
var _speed := .0
var _drive := .0
var _walk := .0
var _bag := false
var _turn := .0
var _bend := .0
var _forward: Vector3
var _pass := .0
var _gesture := .0
var _gesture_time := .0
var _side := 1.

func _init(slots: Dictionary,model,phase: float) -> void:
    _bones=slots
    _count=model.bones.size()
    _talk=model.clips.get("talk",{})
    _phase=phase
    _reach=.091+.062*cos(phase*2.)
    _lead=.032*sin(phase)
    _forward=model.inverse[slots.Head].basis.z.normalized()

# Do not retain the pedestrian or their partner. In particular a pair can
# split, turn into a stationary conversation, or leave the active set.
func prepare(p,dt: float,bag: bool) -> void:
    var pace: float=p.motion.length()
    var enabled: bool=p.in_view and p.quality<2 and not (p.busy or p.flee_time>.0 or p.avatar.lock_pose)
    var target: float=(1.-smoothstep(8.,16.,p.camera_distance)) if enabled else .0
    if target<=.0:
        weight=.0
        _gesture=.0
        _speed=pace
        _pass=.0
        _turn=.0
        _bend=.0
        _drive=.0
        _walk=.0
        return
    if weight<=.0:
        _speed=pace
    weight=minf(target,weight+dt*4.)
    _bag=bag
    var walking := smoothstep(.16,.88,pace)*(1.-smoothstep(1.86,2.52,pace))
    var swinging: bool=p.avatar.clip in ["walk","quickwalk","stroll","confident","oldwalk"]
    var constrained: bool=p.avatar.clip in ["phone","text","phonewalk","textwalk","photo","arms_crossed","hands_hips","think","g_pockets"]
    _walk=lerpf(_walk,walking if swinging else .0,1.-exp(-dt*11.))
    # A short forward lean at push-off, release the chest on braking.
    _drive=lerpf(_drive,clampf((pace-_speed)*.104,-.047,.063),1.-exp(-dt*10.))
    _speed=lerpf(_speed,pace,1.-exp(-dt*4.2))
    var steering:=.0
    if not constrained and p.rest<=.0 and p.crossing<=.0 and p.course.length_squared()>.04:
        var bend:=angle_difference(p.rotation.y,atan2(p.course.x,p.course.y))
        steering=smoothstep(.15,.55,absf(bend))
    _bend=lerpf(_bend,steering,1.-exp(-dt*(13. if steering>_bend else 5.4)))
    var look:float=lerpf(p.gaze.x,p.avatar.look_yaw,_bend)
    _turn=lerpf(_turn,.0 if constrained else clampf(look,-.77,.77),1.-exp(-dt*(4.8+3.1*_bend)))
    _pass=lerpf(_pass,.0 if constrained else p.shoulder,1.-exp(-dt*(9. if absf(p.shoulder)>.01 else 5.3)))
    var emphasis := .0
    if swinging and p.partner and p.talking>.1 and p.rest<=.0 and p.crossing<=.0 and maxf(p.falling_back,p.partner.falling_back)<.18 and not _talk.is_empty():
        var lead=p.partner if p.follows else p
        var age: float=lead.turn_length-lead.talk_turn
        var side: float=1. if p.facing.cross(p.partner.pos-p.pos)<.0 else -1.
        if bag: side=-1.
        if p.avatar.carrying>.01: side=1.
        if _gesture<.01:
            _side=side
        if _side==side and not (bag and p.avatar.carrying>.01):
            var onset := .12+.15*(1.+cos(_phase))
            emphasis=smoothstep(onset,onset+.52,age)*smoothstep(.15,.83,lead.talk_turn)
            if emphasis>.0:
                # Replay a phrase from this body's own conversational take.
                # Follow the same arm until its gesture has been released.
                var sample_at := 1.15+.18*sin(_phase)+age*.81
                _gesture_time=sample_at if _gesture<.01 else lerpf(_gesture_time+dt*.81,sample_at,1.-exp(-dt*4.))
                # The two speaking takes lower their hands at different
                # times. Release a resting wrist back into the walk.
                var track: PackedVector3Array=_talk.p
                var frame: int=mini(_talk.count-1,floori((_gesture_time+.13)*_talk.count/_talk.duration))
                var hand: int=_bones.LeftHand if side>.0 else _bones.RightHand
                var rise := track[frame*_count+hand].y-track[frame*_count].y
                emphasis*=smoothstep(.043,.16,rise)
    _gesture=lerpf(_gesture,emphasis,1.-exp(-dt*9.))

func _rotation(a: int,b: int,t: float,j: int) -> Basis:
    var q: PackedVector4Array=_talk.q
    var u := q[a+j]
    var v := q[b+j]
    var r := u.lerp(-v if u.dot(v)<.0 else v,t).normalized()
    return Basis(Quaternion(r.x,r.y,r.z,r.w))

static func _pivot(rotation: Basis,point: Vector3) -> Transform3D:
    return Transform3D(rotation,point-rotation*point)

# The upper arm, forearm and wrist can each have a different rotation. Carry
# the *actual* offsets to the next joint, so interpolating a long gesture
# never shortens a limb. Move all finger joints with the wrist.
func _arm(pose: Array[Transform3D],j: int,side: float,chest: Transform3D,swing: float,amount: float) -> void:
    var shoulder := chest*pose[j]
    var elbow := chest*pose[j+1]
    var wrist := chest*pose[j+2]
    var near := maxf(.0,side*_pass)
    var flex := minf(.0,swing*.39)-.025*_walk
    var roll := side*(.022*_walk-.052*near)
    var span := wrist.origin-shoulder.origin
    if _bag and side>.0:
        # Keep the cord below the shoulder, clear of the moving thigh.
        # Leave some swing for the carrier's damped pendulum.
        swing=clampf(atan2(span.z,-span.y)*.65-.05,-.36,.52)
        roll=clampf((.283+pose[0].origin.x-wrist.origin.x)*1.72,-.06,.22)
        flex=.0
    elif near>.01:
        swing+=near*clampf(atan2(span.z,-span.y)*.45+.063,-.12,.28)
    else:
        # A free arm trails the chest at push-off. Momentum carries it
        # forward as the feet stop, with a little extra flex at the elbow.
        swing+=2.44*_drive*_walk
        flex+=1.17*minf(.0,_drive)*_walk
    var upper := Basis.from_euler(Vector3(swing*amount,.0,roll*amount))*shoulder.basis
    var lower := Basis(Vector3.RIGHT,(swing+flex)*amount)
    var hand := lower*wrist.basis
    lower*=elbow.basis
    if side==_side and _gesture>.001:
        var w := _gesture*amount*_walk*(1.-near)*.81
        var frame: float=minf(_talk.count-1.01,_gesture_time*_talk.count/_talk.duration)
        var a := floori(frame)*_count
        var b := a+_count
        var t := frame-floorf(frame)
        # Blend each joint in its parent's space. A lifted, turned palm
        # can be almost 180 degrees from the walking wrist in model space.
        var anchor: Basis=pose[_bones.Spine].basis*_rotation(a,b,t,_bones.Spine).transposed()
        var arm_at := _rotation(a,b,t,j)
        var fore_at := _rotation(a,b,t,j+1)
        var wrist_at := _rotation(a,b,t,j+2)
        # Compounding chest, shoulder and wrist corrections can take a
        # valid pose just outside the unit-basis tolerance in a long walk.
        var bend := (upper.transposed()*lower).orthonormalized().slerp((arm_at.transposed()*fore_at).orthonormalized(),w)
        var palm := (lower.transposed()*hand).orthonormalized().slerp((fore_at.transposed()*wrist_at).orthonormalized(),w)
        upper=upper.orthonormalized().slerp((anchor*arm_at).orthonormalized(),w)
        lower=upper*bend
        hand=lower*palm
    var bent := shoulder.origin+upper*shoulder.basis.transposed()*(elbow.origin-shoulder.origin)
    var end := bent+lower*elbow.basis.transposed()*(wrist.origin-elbow.origin)
    pose[j]=Transform3D(upper,shoulder.origin)
    pose[j+1]=Transform3D(lower,bent)
    var move := Transform3D(hand,end)*pose[j+2].inverse()
    # Both hands have a wrist and five three-joint fingers in this rig.
    for k in range(j+2,j+18):
        pose[k]=move*pose[k]

# Close the four fingers around the double cord. Use the line across the
# knuckles as flexion axis, so the curl follows pronation of the wrist.
func _grip(pose: Array[Transform3D],amount: float) -> void:
    var first: int=_bones.LeftFinger1
    var axis: Vector3=(pose[first].origin-pose[_bones.LeftFinger4].origin).normalized()
    var wrist: Vector3=pose[_bones.LeftHand].origin
    for i in range(first,first+12,3):
        # Some phone and turning takes already have a near-closed hand.
        var palm := (pose[i].origin-wrist).normalized()
        var finger := (pose[i+1].origin-pose[i].origin).normalized()
        var tip := (pose[i+2].origin-pose[i+1].origin).normalized()
        var base := Basis(axis,-.35*amount*smoothstep(.22,.80,palm.dot(finger)))
        var fold := Basis(axis,-.56*amount*smoothstep(.42,.81,finger.dot(tip)))
        var move := _pivot(base,pose[i].origin)
        pose[i].basis=base*pose[i].basis
        pose[i+1]=move*pose[i+1]
        pose[i+2]=_pivot(fold,pose[i+1].origin)*move*pose[i+2]
        pose[i+1].basis=fold*pose[i+1].basis

func apply(pose: Array[Transform3D],cover: float) -> Vector2:
    var amount := weight*(1.-.77*cover)
    # Contralateral swing is tied to measured foot separation, even when
    # HOLD changes take, stops halfway through a stride or sidesteps.
    var step: Vector3=pose[_bones.LeftFoot].origin-pose[_bones.RightFoot].origin
    var stride := clampf(step.z*1.72,-1.,1.)*_walk
    var support := clampf(-step.y*11.,-1.,1.)*_walk
    var pitch := (_drive+_lead*_walk)*amount
    var yaw := clampf((.235+.22*_bend)*_turn+.205*_pass+.048*stride,-.32,.32)*amount
    var roll := (.063*_pass-.024*support+(.032 if _bag else .0))*amount
    var chest := _pivot(Basis.from_euler(Vector3(pitch,yaw,roll)),pose[_bones.Spine02].origin)
    for j in range(_bones.Spine02,_bones.LeftArm):
        pose[j]=chest*pose[j]
    pose[_bones.RightShoulder]=chest*pose[_bones.RightShoulder]
    for j in range(_bones.RightFinger42+1,_bones.LeftUpLeg):
        pose[j]=chest*pose[j]
    _arm(pose,_bones.LeftArm,1.,chest,stride*_reach,amount)
    _arm(pose,_bones.RightArm,-1.,chest,-stride*(_reach+_lead),amount)
    if _bag:
        _grip(pose,weight)
    # Let the chest follow a glance without overshooting its target.
    var compensate:=.0
    if _bend>.001:
        # Some captures already look far into the bend. Do not stack a
        # second full head turn on top as the feet finish the manoeuvre.
        var axis:=pose[_bones.Head].basis*_forward
        compensate=clampf(atan2(axis.x,axis.z)-yaw,-.49,.49)*_bend*.72*amount
    return Vector2(-yaw*.91-compensate,-pitch*.75)
