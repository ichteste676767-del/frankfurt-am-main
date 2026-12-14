extends "res://humans/human.gd"
## Extra layer on the existing mocap, after foot placement, before skinning.
## Poses and props are in the actor frame. The left hand owns the bag,
## leaving the right hand free to wave, phone, indicate or take a ticket.
const Item=preload("res://hbf/pendler/gepaeck.gd")
const Station=preload("res://hbf/lage.gd")
var item: Item
var prop:=""
var pull:=.0
var sip:=.0
var reading:=.0
var embrace:=.0
var reach:=.0
var wave:=.0
var partner_at:=Vector3(.0,.0,.395)
var point_to:=Vector3.INF
var point_weight:=.0
var _left:=[]
var _right:=[]
var _rest: Array[Transform3D]
var _legs: Array[Array]

func equip(what: String,color: Color) -> void:
    prop=what
    _left=_arm("Left")
    _right=_arm("Right")
    for side in ["Left","Right"]:
        _legs.append([slots[side+"UpLeg"],slots[side+"Leg"],slots[side+"Foot"],[slots[side+"ToeBase"]]])
    _rest=matrices.duplicate()
    # Use one coherent reference for the wrist and all five fingers.
    var neutral: Dictionary=model.clips.stand
    for j in matrices.size():
        var q: Vector4=neutral.q[j]
        _rest[j]=Transform3D(Basis(Quaternion(q.x,q.y,q.z,q.w).normalized()),neutral.p[j])
    if what!="":
        item=Item.new()
        item.name=what
        add_child(item)
        item.fit(what,color)
    left_loaded=prop in ["roll","business","flower","map"]
    if prop=="coffee":
        var take: Dictionary=model.clips.drink
        for j in range(slots.RightHand,slots.LeftUpLeg):
            var q: Vector4=take.q[j]
            _rest[j]=Transform3D(Basis(Quaternion(q.x,q.y,q.z,q.w).normalized()),take.p[j])
    if prop in ["roll","business"]:
        Posture.new(slots,model,_phase)._grip(_rest,1.)

func _arm(side: String) -> Array:
    var fingers: Array[int]=[]
    var hand: int=slots[side+"Hand"]
    for i in range(hand+1,hand+16):
        fingers.append(i)
    return [slots[side+"Arm"],slots[side+"ForeArm"],hand,fingers]

# The body scale, shoulder motion and even the slope of the ramp can vary.
# Solve to the centre of the grip. If the reach limit is met, return the
# true achieved position so the handle stays in the hand, even in a turn.
func _hold(arm: Array,goal: Vector3,turn: Basis,offset: Vector3,pole: Vector3) -> Vector3:
    var wrist: int=arm[2]
    _chain(arm,goal-turn*offset,pole)
    var end:=matrices[wrist].origin
    var transform_at:=Transform3D(turn,end-turn*_rest[wrist].origin)
    for j in range(wrist,wrist+16):
        matrices[j]=transform_at*_rest[j]
    return end+turn*offset

func _roll() -> void:
    var pivot:=matrices[slots.Hips].origin
    var x:=.334+.55*pivot.x+.009*sin(clock*1.52+_phase)
    var z:=-.017-.176*pull
    var frame:=Basis(Vector3.RIGHT,.375*pull)
    var axle:=Vector3(x+.069,.04,z)
    axle.z-=frame.y.z*.92
    var passenger:=get_parent() as Node3D
    var root_x:=passenger.position.x
    var step: Vector3=passenger.basis*(scale*axle)
    var slope:=(Station.floor_y(root_x+step.x)-Station.floor_y(root_x))/scale.y
    # Roll onto one wheel pair while towing. Tilt the case back upright on
    # braking. The lower wheel pair, not the centre of the case, is planted.
    var ground:=.04+slope+.143*frame.y.z
    var hand:=Vector3(x,ground+height*.462*frame.y.y,z)
    var grip:=_rest[slots.LeftFinger21].origin-_rest[slots.LeftHand].origin+Vector3(-.017,.02,.0)
    var reached:=_hold(_left,hand,Basis(Vector3.RIGHT,.2*pull),grip,Vector3(.17,-.1,-.98))
    var rise:=(reached.y-ground)/maxf(.6,.919*frame.y.y)
    frame=frame.scaled_local(Vector3(1.,rise,1.))
    item.transform=Transform3D(frame,reached-frame*Vector3(-.069,.919,.0))

func _case() -> void:
    var wrist:=matrices[slots.LeftHand].origin
    var hip:=matrices[0].origin
    var swing:=clampf(wrist.z*.61,-.165,.17)
    var hand:=Vector3(.324+.56*hip.x,height*.458+.13*absf(swing),-.024+swing)
    var grip:=_rest[slots.LeftFinger21].origin-_rest[slots.LeftHand].origin+Vector3(-.021,.02,.0)
    var frame:=Basis(Vector3.RIGHT,-swing*.96)
    var reached:=_hold(_left,hand,frame,grip,Vector3(.39,-.1,-.86))
    item.transform=Transform3D(frame,reached)

func _flowers() -> void:
    var shoulder:=matrices[slots.LeftArm].origin
    var open:=.142*embrace
    var hand:=shoulder+Vector3(.077+open,-.28+.11*embrace,.241+.018*sin(clock*3.1)+.167*embrace)
    var grip:=_rest[slots.LeftFinger2].origin-_rest[slots.LeftHand].origin+Vector3(-.039,-.005,.0)
    var axis:=Basis(Vector3.RIGHT,-1.23)*Basis(Vector3.UP,-.14)
    var reached:=_hold(_left,hand,axis,grip,Vector3(.46,-1.,-.51))
    # Clear both faces as she puts her arm around her friend.
    var tilt:=Basis.from_euler(Vector3(.19+.1*pull,-.19,-.29-open+.048*sin(clock*2.6)))
    item.transform=Transform3D(tilt,reached)

func _coffee() -> void:
    var turn:=Basis(Vector3.RIGHT,-.81*sip)
    var grip:=_rest[slots.RightFinger2].origin.lerp(_rest[slots.RightFinger21].origin,.7)
    var offset:=grip-_rest[slots.RightHand].origin+Vector3(.009,.004,-.027)
    var rest:=matrices[slots.RightArm].origin+Vector3(.039,-.234,.321)
    var lip:=matrices[slots.Head].origin+Vector3(-.011,.008,.113)
    var center:=rest.lerp(lip-turn*Vector3(.0,.08,-.034),sip)
    center.z+=.099*sin(PI*sip)
    var at:=_hold(_right,center,turn,offset,Vector3(-.66,-1.,-.58))
    item.transform=Transform3D(turn,at)

func _map() -> void:
    var frame:=Basis(Vector3.RIGHT,.04+.59*reading)*Basis(Vector3.UP,1.33*(1.-reading))
    var center:=matrices[slots.Spine].origin+Vector3(.326*(1.-reading),-.493+.46*reading,.035+.362*reading)
    var hold:=Vector3(.18*reading,lerpf(.127,-.056,reading),.0)
    var grip:=_rest[slots.LeftFinger2].origin-_rest[slots.LeftHand].origin+Vector3(-.015,.0,.0)
    var at:=_hold(_left,center+frame*hold,Basis(Vector3.RIGHT,-1.42*reading),grip,Vector3(.6,-1.,-.4))
    item.transform=Transform3D(frame,at-frame*hold)
    if reading>.01:
        var goal:=item.transform*Vector3(-.177,-.065,.0)-Vector3(.01,-.015,.068)
        _chain(_right,matrices[slots.RightHand].origin.lerp(goal,reading),Vector3(-.67,-1.,-.6))

func _rucksack() -> void:
    var spine:=matrices[slots.Spine]
    var rot:=(spine.basis*model.inverse[slots.Spine].basis).orthonormalized()
    var distance:=.176 if prop=="bag" else .162
    var at:=spine.origin+rot*Vector3(.0,-.078,-distance)
    var swing:=sin(elapsed*TAU/maxf(.1,duration()))*pull
    var roll:=Basis(Vector3.BACK,swing*.031)
    item.transform=Transform3D(rot*roll,at+rot.y*absf(swing)*.008)

func _hand_turn(arm: Array,frame: Basis,weight: float) -> void:
    var wrist: int=arm[2]
    var before:=matrices[wrist].basis.orthonormalized()
    var after:=before.slerp((frame*_rest[wrist].basis).orthonormalized(),weight)
    var delta:=(after*before.transposed()).orthonormalized()
    var centre:=matrices[wrist].origin
    var transform_at:=Transform3D(delta,centre-delta*centre)
    for j in range(wrist,wrist+16):
        matrices[j]=transform_at*matrices[j]

func _hello() -> void:
    # Preserve the step below the waist. Gesture on the free side, in two
    # sweeps, even while the HOLD trajectory is still braking at the door.
    var sway:=sin(clock*10.4+_phase)
    var elbow:=Vector3(-.88,-1.,-.51)
    var at:=matrices[slots.RightArm].origin+Vector3(-.133+.066*sway,.222,.241)
    _chain(_right,matrices[slots.RightHand].origin.lerp(at,wave),elbow)
    var palm:=Basis(Vector3.BACK,-.44*sway)*Basis(Vector3.UP,-1.34)*Basis(Vector3.RIGHT,-2.83)
    _hand_turn(_right,palm,wave)

func _close_in() -> void:
    # Leave the soles planted. The sisters incline from the lower spine,
    # offset their heads and relax back from the shoulders after contact.
    var hip:=matrices[slots.Spine02].origin
    var rocking:=.018*sin(clock*3.47)
    var bend:=Basis.from_euler(Vector3((.145+rocking)*embrace,.066*embrace,-.105*embrace))
    var move:=Transform3D(bend,hip-bend*hip)
    for j in range(slots.Spine02,slots.LeftUpLeg):
        matrices[j]=move*matrices[j]
    var neck:=matrices[slots.neck].origin
    var lean_at:=Basis.from_euler(Vector3(-.075,-.48,-.17)*embrace)
    for j in [slots.neck,slots.Head]:
        matrices[j]=Transform3D(lean_at*matrices[j].basis,neck+lean_at*(matrices[j].origin-neck))

func _around() -> void:
    # The upper and lower arms take different paths around the far shoulder.
    # Aim *past* the partner, bend the elbow outward, rest the hand on the
    # back. The lower contact avoids the loaded backpack.
    for arm in [_left,_right]:
        if arm==_left and left_loaded:
            continue
        var side:=1. if arm==_left else -1.
        var lower:=prop=="flower"
        var shoulder:=matrices[arm[0]].origin
        var depth:=clampf(partner_at.z+(.051 if lower else .028),.317,.458)
        var offered:=shoulder+Vector3(side*.22,-.027,.325)
        var at:=Vector3(side*(.213 if lower else .139),height*(.659 if lower else .807),depth)
        var target:=offered.lerp(at,embrace)
        var wrist: int=arm[2]
        var elbow:=Vector3(.98*side,-.51 if lower else .06,.31)
        _chain(arm,matrices[wrist].origin.lerp(target,reach),elbow)
        var roll:=Basis(Vector3.BACK,-1.34*side)*Basis(Vector3.RIGHT,.04)
        _hand_turn(arm,roll,embrace)

func _ramp(passenger: Node3D) -> void:
    # Preserve the swing clearance from the motion capture. Add only the
    # height difference between the planted sole and the root's grade.
    var x:=passenger.position.x
    var up:=passenger.basis.transposed()*Vector3.BACK
    for leg in _legs:
        var shoe: int=leg[2]
        var toe: int=shoe+1
        var ankle:=matrices[shoe]
        var front:=matrices[toe]
        var sole:=ankle.origin.lerp(front.origin,.42)
        var foot_x:=x+(passenger.basis*(scale*sole)).x
        var lift:=(Station.floor_y(foot_x)-Station.floor_y(x))/scale.y
        var slope:=smoothstep(-56.2,-55.8,foot_x)*(1.-smoothstep(-48.2,-47.8,foot_x))
        var tilt:=Basis(up,-atan(.92/8.)*slope)
        _chain(leg,ankle.origin+Vector3.UP*lift,Vector3(.0,.0,1.))
        # Restore the captured ankle twist, then rotate onto the ramp.
        matrices[shoe].basis=tilt*ankle.basis
        matrices[toe]=Transform3D(tilt*front.basis,matrices[shoe].origin+tilt*(front.origin-ankle.origin))

func adjust_pose(_pose: Array[Transform3D]) -> void:
    if _left.is_empty():
        return
    var passenger:=get_parent() as Node3D
    if _quality<2 and passenger and passenger.position.x> -56.66 and passenger.position.x< -47.34:
        _ramp(passenger)
    if embrace>.001:
        _close_in()
    match prop:
        "roll": _roll()
        "business": _case()
        "coffee": _coffee()
        "flower": _flowers()
        "bag","guitar": _rucksack()
        "map": _map()
    if reach>.001:
        _around()
    elif wave>.005:
        _hello()
    elif point_weight>.01 and point_to.is_finite() and prop not in ["coffee","map"]:
        var root:=matrices[slots.RightArm].origin
        var direction:=root.direction_to(point_to)
        direction.y=clampf(direction.y+.061,-.19,.46)
        var at:=root+direction.normalized()*(height*.295)
        _chain(_right,matrices[slots.RightHand].origin.lerp(at,point_weight),Vector3(-.72,-.9,-.21))
