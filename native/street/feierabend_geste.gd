extends "res://humans/human.gd"
## Only the passing crowd uses these gestures. Project a real world
## reference into the current stride after HOLD, chest turn and head aim.
## This runs before skinning, so sleeves, cuffs and hands stay together.
const Hand=preload("res://play/marktleute_hand.gd")
var landmark:=Vector3.INF
var signal_friend:=false
var _arm: Hand
var _weight:=.0
var _side:=.0
var _at: Vector3
var _hello:=false
var _start:=.0
var _street:=false
var share_with:=Vector3.INF
var screen_bind:=Basis.IDENTITY
var reading:=false
var _offer:=.0
var _lean_in:=.0
var _receiver: Vector3

func gesture(dt: float,free: bool) -> void:
    _street=free
    if not free or _quality>1:
        _weight=.0
        _offer=.0
        _lean_in=.0
        return
    var offer:=share_with.is_finite() and clip=="text"
    if offer:
        _receiver=share_with
    _offer=move_toward(_offer,1. if offer else .0,dt*(1.73 if offer else 3.42))
    _lean_in=move_toward(_lean_in,1. if reading else .0,dt*1.72)
    var possible:=landmark.is_finite() and carrying<.05
    if possible:
        var aim:=to_local(landmark)
        if _weight<=.0:
            _side=signf(aim.x) if absf(aim.x)>.15 and not left_loaded else -1.
            _start=clock
            _hello=signal_friend
        possible=aim.z>-.06 and (aim.x*_side>-.21 or _hello) and signal_friend==_hello
        if possible:
            _at=landmark
    _weight=move_toward(_weight,1. if possible else .0,dt*(1.81 if possible else 2.67))

func adjust_pose(pose: Array[Transform3D]) -> void:
    if _street and _quality<2 and _full_body and hold and hold.weight>.0 and hold.weight<1.:
        # During a turn away from a phone the HOLD fade interpolates two
        # very different grips. Use the same calibrated offsets as the
        # captured arm, otherwise a fingertip can shorten by 7 mm mid-fade.
        for i in 2:
            var start: int=slots.RightFinger0 if i else slots.LeftFinger0
            for j in range(start,start+15):
                pose[j].origin=pose[_arm_parent[j]]*_arm_offset[j]
    if _offer>.0 and not left_loaded:
        _screen(pose,smoothstep(.0,1.,_offer))
    if _lean_in>.0:
        var bend:=Basis(Vector3.RIGHT,.168*smoothstep(.0,1.,_lean_in))
        var pivot:=pose[slots.Spine02].origin
        var lean_in:=Transform3D(bend,pivot-bend*pivot)
        for j in range(slots.Spine01,slots.LeftUpLeg):
            pose[j]=lean_in*pose[j]
    if _weight<=.0:
        return
    # HOLD and Haltung have both rotated this chain. Restore an exact
    # rotation before taking the hand frame and before wrist slerp.
    var wrist: int=slots.LeftHand if _side>.0 else slots.RightHand
    pose[wrist].basis=pose[wrist].basis.orthonormalized()
    if not _arm or _arm.direction!=-_side:
        _arm=Hand.new(self,_side<.0)
        _arm.base=_arm.base.orthonormalized()
    var shoulder:=pose[_arm.chain[0]].origin
    var age:=clock-_start
    var amount:=smoothstep(.0,1.,_weight)
    var inward:=Vector3(-_side*.48,-.88,.0)
    var point:=to_local(_at)-shoulder
    var forward:=Vector3(_side*maxf(.08,_side*point.x),clampf(point.y,-.35*point.length(),.46*point.length()),maxf(.28,point.z)).normalized()
    var palm:=shoulder+forward*(_arm._reach+.018+.021*cos(age*6.8))
    if _hello:
        # A quick answering wave, free of the time and leg motion in a
        # whole-body take. The elbow stays substantially below the wrist.
        var beat:=sin(age*11.3)
        palm=shoulder+Vector3(_side*(.138+.055*beat),.194+.018*cos(age*6.),.252)*height*.58
        inward=Vector3(-_side*.18,.0,1.)
        forward=Vector3(_side*.41*beat,1.,.092)
    _arm.reach(self,palm,forward,inward,amount)
    if _quality==0:
        _fingers(pose,forward.normalized(),inward.normalized(),amount)

# Tilt the real display between both faces. Keep the captured phone grip
# rigid as the forearm reaches out. Phone.sync reads these same knuckles.
func _screen(pose: Array[Transform3D],w: float) -> void:
    if _right_arm.is_empty():
        var fingers: Array[int]=[]
        for j in range(slots.RightFinger0,slots.RightFinger42+1):
            fingers.append(j)
        _right_arm=[slots.RightArm,slots.RightForeArm,slots.RightHand,fingers]
    var other:=to_local(_receiver)
    var wrist: Transform3D=pose[slots.RightHand]
    var shoulder: Vector3=pose[slots.RightArm].origin
    var goal:=Vector3(clampf(other.x*.36,-.319,.024),shoulder.y-.088,shoulder.z+.29)
    var elbow: Vector3=pose[slots.RightForeArm].origin-shoulder
    var before:=elbow.slide(shoulder.direction_to(wrist.origin)).normalized()
    _chain(_right_arm,wrist.origin.lerp(goal,w),before.lerp(Vector3(-.72,-1.,-.39),w))
    var end: Transform3D=pose[slots.RightHand]
    var normal:=wrist.basis*screen_bind*Vector3.FORWARD
    var bisector:=end.origin.direction_to(other)+end.origin.direction_to(pose[slots.Head].origin)
    var turn:=Quaternion(normal.normalized(),bisector.normalized())
    var frame:=Basis(Quaternion.IDENTITY.slerp(turn,w))*wrist.basis
    var change:=Transform3D(frame,end.origin)*end.affine_inverse()
    for j in range(slots.RightHand,slots.RightFinger42+1):
        pose[j]=change*pose[j]

# Open the fingers on a wave, or leave just the index extended. The base
# pose may come from pockets or a loose walking fist. Rotate each segment
# about its own knuckle, keeping that model's measured segment lengths.
func _fingers(pose: Array[Transform3D],forward: Vector3,inward: Vector3,amount: float) -> void:
    var first: int=_arm.chain[3][3]
    var span:=pose[first+9].origin.direction_to(pose[first].origin)
    for finger in 4:
        var index:=first+finger*3
        var mid:=pose[index+1].origin
        var base:=pose[index].origin
        var width:=(1.34-finger)*(.115 if _hello else .035)
        var curl:=.0 if _hello or finger==0 else .82+.063*finger
        for phalanx in 2:
            var j:=index+phalanx
            var previous:=mid-base if phalanx==0 else pose[j+1].origin-mid
            var bend:=curl*(1.+phalanx*.87)
            var aim:=(forward*cos(bend)+inward*sin(bend)+span*width).normalized()
            var spin:=Basis(Quaternion.IDENTITY.slerp(Quaternion(previous.normalized(),aim),amount*.96))
            pose[j].basis=spin*pose[j].basis
            pose[j+1].origin=pose[j].origin+spin*previous
            if phalanx==1:
                pose[j+1].basis=spin*pose[j+1].basis
