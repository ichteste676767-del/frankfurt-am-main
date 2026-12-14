extends RefCounted

const Shoe=preload("res://rad/koerper/sohle.gd")
const Grip=preload("res://rad/koerper/griff.gd")
var side:float
var grip:Grip
var shoe:Shoe
var thigh:int
var arm:int
var hip:Vector3
var clavicle:Vector3
var collar:Vector3
var leg:Vector2
var reach:Vector2
var leg_axis:Basis
var shin_axis:Basis
var arm_axis:Basis
var fore_axis:Basis
var fore_to_hand:Basis
var shoulder:Basis
var knee_pole:=Vector3.BACK
var swivel:=.0
var orbit:=.0
var arm_error:=.0
var leg_error:=.0

# The longitudinal axis of a scanned limb is only approximately its
# exported X axis. In particular a few cm of elbow offset are visible
# through the sleeves at deep flexion if this correction is omitted.
static func _axis(rest: Array[Transform3D],j: int) -> Basis:
    var direction:=rest[j].origin.direction_to(rest[j+1].origin)
    return Basis(Quaternion((rest[j].basis.transposed()*direction).normalized(),Vector3.RIGHT))

func _init(id: String,slots: Dictionary,rest: Array[Transform3D],i: int) -> void:
    var prefix:="Left" if i==0 else "Right"
    side=1. if i==0 else -1.
    thigh=slots[prefix+"UpLeg"]
    arm=slots[prefix+"Arm"]
    hip=rest[0].inverse()*rest[thigh].origin
    clavicle=rest[3].inverse()*rest[arm-1].origin
    collar=rest[arm-1].inverse()*rest[arm].origin
    shoulder=rest[3].basis.transposed()*rest[arm-1].basis
    leg=Vector2(rest[thigh].origin.distance_to(rest[thigh+1].origin),rest[thigh+1].origin.distance_to(rest[thigh+2].origin))
    reach=Vector2(rest[arm].origin.distance_to(rest[arm+1].origin),rest[arm+1].origin.distance_to(rest[arm+2].origin))
    leg_axis=_axis(rest,thigh)
    shin_axis=_axis(rest,thigh+1)
    arm_axis=_axis(rest,arm)
    fore_axis=_axis(rest,arm+1)
    fore_to_hand=rest[arm+2].basis.transposed()*rest[arm+1].basis
    shoe=Shoe.new(id,i,rest[thigh+2],rest[thigh+3])
    grip=Grip.new(rest,arm+2,side)

func clearance(pelvis: Transform3D,reserve: float) -> float:
    var delta:=pelvis*hip-shoe.target.origin
    var radius:=leg.x+leg.y-reserve
    return sqrt(maxf(.0,radius*radius-delta.x*delta.x-delta.z*delta.z))-delta.y

# Both segments turn about the same hinge normal, even on a deeply
# folded leg at top dead centre. This also keeps knee texture facing
# forward instead of twisting the thigh around the hip-ankle line.
static func _hinge(pose: Array[Transform3D],j: int,tip: Transform3D,pole: Vector3,
        lengths: Vector2,first: Basis,last: Basis) -> float:
    var start:=pose[j].origin
    var delta:=tip.origin-start
    var distance:=maxf(delta.length(),.00001)
    var axis:=delta/distance
    var d:=clampf(distance,absf(lengths.x-lengths.y)+.001,lengths.x+lengths.y-.00015)
    var along:=(lengths.x*lengths.x-lengths.y*lengths.y+d*d)/(2.*d)
    var normal:=axis.cross(pole).normalized()
    if normal.length_squared()<.5:
        normal=axis.cross(Vector3.UP if absf(axis.y)<.8 else Vector3.RIGHT).normalized()
    var upper:=axis*along+normal.cross(axis)*sqrt(maxf(.0,lengths.x*lengths.x-along*along))
    var lower:=axis*d-upper
    var a:=upper/lengths.x
    var b:=lower/lengths.y
    pose[j].basis=Basis(a,normal.cross(a),normal)*first
    pose[j+1]=Transform3D(Basis(b,normal.cross(b),normal)*last,start+upper)
    pose[j+2]=Transform3D(tip.basis,start+axis*d)
    return absf(distance-d)

func pedal(pose: Array[Transform3D],t:float) -> void:
    var j:=thigh
    pose[j].origin=pose[0]*hip
    var target:=shoe.target
    var toe:=shoe.toe
    if t<.16:
        var old:=pose[j+2].inverse()*pose[j+3]
        toe=old.interpolate_with(toe,smoothstep(.0,.16,t))
    # The ankle travels from straight below to behind and above the hip.
    # Use a transported lateral axis so the knee never flips as the
    # extension axis passes through the usual forward pole.
    if orbit>.0:
        var axis:=pose[j].origin.direction_to(target.origin)
        var lateral:=Vector3.RIGHT.slide(axis).normalized()
        var pole:=axis.cross(lateral)*cos(swivel)+lateral*sin(swivel)
        knee_pole=knee_pole.lerp(pole,orbit)
    leg_error=_hinge(pose,j,target,knee_pole,leg,leg_axis,shin_axis)
    pose[j+3]=pose[j+2]*toe

func bars(pose: Array[Transform3D],opening: float,flare: float) -> void:
    var j:=arm
    var pivot:=pose[3]*clavicle
    var old_hand:=pose[j+2]
    var before:=pose[j].basis.y
    var upper_old:=pose[j]
    var lower_old:=pose[j+1]
    var w:=grip.weight
    var through:=pose[3].basis*shoulder
    var turn:=Basis(Vector3.UP,-side*opening)
    var desired:=turn*through
    if w<1.:
        desired=pose[j-1].basis.slerp(desired,smoothstep(.0,.68,w))
    var span:=desired*collar
    var aim:=grip.goal.origin-pivot
    var radius:=reach.x+reach.y-.017
    # Roll the shoulder blade around the chest before the elbow locks.
    # This is most visible at full steering lock on the far grip.
    if (span-aim).length_squared()>radius*radius:
        var a:=span.length()
        var b:=aim.length()
        var limit:=acos(clampf((a*a+b*b-radius*radius)/maxf(.00001,2.*a*b),-1.,1.))
        var add:=clampf(span.angle_to(aim)-limit,.0,.98)
        var axis:=span.cross(aim).normalized()
        if axis.length_squared()>.5:
            desired=Basis(axis,add)*desired
            span=desired*collar
    pose[j-1]=Transform3D(desired,pivot)
    pose[j].origin=pivot+span
    var pole:=Vector3(side*flare,-.88,-1.)
    if w<1.:
        var source:=(lower_old.origin-upper_old.origin).slide(upper_old.origin.direction_to(old_hand.origin))
        if source.length_squared()>.00001:
            before=source.normalized()
        pole=before.lerp(pole,w)
    arm_error=_hinge(pose,j,grip.goal,pole,reach,arm_axis,fore_axis)
    # Share pronation between cuff and wrist. Only twist about the solved
    # ulna, leaving the elbow and palm anchors intact.
    var fore:=pose[j+1]
    var axis:=fore.origin.direction_to(pose[j+2].origin)
    var target:=grip.goal.basis*fore_to_hand
    var change:=(target*fore.basis.transposed()).orthonormalized().get_rotation_quaternion()
    var twist:=wrapf(2.*atan2(axis.dot(Vector3(change.x,change.y,change.z)),change.w),-PI,PI)
    pose[j+1].basis=Basis(axis,twist*.62)*fore.basis
    if w<.6:
        var roll_in:=smoothstep(.0,.6,w)
        _roll_in(pose,j,upper_old,lower_old,roll_in)
        _roll_in(pose,j+1,lower_old,old_hand,roll_in)
    grip.wrap(pose,old_hand)

static func _roll_in(pose:Array[Transform3D],j:int,a:Transform3D,b:Transform3D,w:float) -> void:
    var heading:=pose[j].origin.direction_to(pose[j+1].origin)
    var follow:=Basis(Quaternion(a.origin.direction_to(b.origin),heading))*a.basis
    pose[j].basis=follow.slerp(pose[j].basis,w)

# Amount of forward flexion still needed to keep the far hand reachable.
# This is a planar circle intersection about the lumbar joint. Leave
# radius for the elbow and clavicle, especially on the smaller scans.
func lean(chest:Transform3D,pivot:Vector3) -> float:
    var a:=chest*clavicle-pivot
    var b:=grip.goal.origin-pivot
    var radius:=reach.x+reach.y+collar.length()-.048
    if a.distance_squared_to(b)<=radius*radius:
        return .0
    var parallel:=Vector2(a.y,a.z).length()*Vector2(b.y,b.z).length()
    var limit:=acos(clampf((a.length_squared()+b.length_squared()-2.*a.x*b.x-radius*radius) /
        maxf(.001,2.*parallel),-1.,1.))
    return clampf(atan2(b.z,b.y)-atan2(a.z,a.y)-limit,.0,.36)
