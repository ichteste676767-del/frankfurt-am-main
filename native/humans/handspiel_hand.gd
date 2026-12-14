extends RefCounted

## The palm frame comes from this scan's knuckles. X points to the
## index finger, Y into the palm and Z down the middle of the hand.
var _index:Vector3
var _inward:Vector3
var _axis:Vector3
var _wrist:int
var _thigh:int
var _side:float
var _slim:bool
var _offset:PackedVector3Array
var _rest:Array[Quaternion]
var _running:Array[Quaternion]
var _follow:=Vector3.ZERO
var _grip:=.0
var _trail:=.0
var _space:=.0
var _upper:=Vector3.ZERO
var _lower:=Vector3.ZERO
var _upper_lag:=Vector3.ZERO
var _lower_lag:=Vector3.ZERO
var _last:Array[Basis]
var _previous:Array[Basis]
var _change:Array[Quaternion]
var _frame:=.0
var _moving:=false

static func _rotation(q:Vector4) -> Quaternion:
    return Quaternion(q.x,q.y,q.z,q.w).normalized()

static func _joint(clip:Dictionary,k:int,parent:int) -> Quaternion:
    return (_rotation(clip.q[parent]).inverse()*_rotation(clip.q[k])).normalized()

func _init(actor,left:bool) -> void:
    _wrist=actor.slots.LeftHand if left else actor.slots.RightHand
    _thigh=actor.slots.LeftUpLeg if left else actor.slots.RightUpLeg
    _slim=actor.person_id=="jessi"
    _side=1. if left else -1.
    _offset=actor._arm_offset
    _last.resize(18)
    _previous.resize(18)
    _change.resize(18)
    _axis=(_offset[_wrist+7]+_offset[_wrist+10]).normalized()
    _index=(_offset[_wrist+4]-_offset[_wrist+13]).slide(_axis).normalized()
    _inward=_axis.cross(_index)*_side
    # HOLD has no finger tracks. Choose the relaxed part of the idle,
    # away from the little squeeze on frame zero. Store joint rotations
    # relative to the preceding phalanx so the fingers keep their length.
    var idle:Dictionary=actor.model.clips.stand
    var base:=floori(idle.count*.38)*_offset.size()
    for i in 15:
        var k:=_wrist+i+1
        var parent:=_wrist if i%3==0 else k-1
        _rest.append(_joint(idle,base+k,base+parent))
        _running.append(_joint(actor.model.clips.run,k,parent))

func clear() -> void:
    _follow=Vector3.ZERO
    _grip=.0
    _trail=.0
    _space=.0
    _upper_lag=Vector3.ZERO
    _lower_lag=Vector3.ZERO
    _frame=.0
    _moving=false

# Exponential follow with a linearly moving target. Keep the same short
# delay at 30 and 60 Hz. The forearm follows the shoulder a little later.
func _arms(pose:Array[Transform3D],dt:float,weight:float,spin:float) -> void:
    var upper:=pose[_wrist-2]
    var elbow:=pose[_wrist-1]
    var wrist:=pose[_wrist]
    var a:=elbow.origin-upper.origin
    var b:=wrist.origin-elbow.origin
    if not _follow.is_zero_approx() and dt>.0001 and dt<.1:
        var u:=exp(-dt*86.)
        var v:=exp(-dt*65.)
        var turn:=Basis(Vector3.UP,-spin)
        # A change in heading carries the shoulder around the capsule.
        # Lag that turn, keeping the recorded rise and fall of the torso.
        var delta:=turn*(upper.origin+_upper)-elbow.origin
        _upper_lag=turn*_upper_lag*u+delta*((1.-u)/(86.*dt))
        _lower_lag=turn*_lower_lag*v+(turn*_lower-b)*((1.-v)/(65.*dt))
        var first:=Basis(Quaternion(a.normalized(),(a+_upper_lag*weight).normalized()))
        var joint:=upper.origin+first*a
        var second:=Basis(Quaternion(b.normalized(),(b+_lower_lag*weight).normalized()))
        pose[_wrist-2].basis=first*upper.basis
        pose[_wrist-1]=Transform3D(second*elbow.basis,joint)
        pose[_wrist]=Transform3D(second*wrist.basis,joint+second*b)
    _upper=a
    _lower=b

func apply(pose:Array[Transform3D],dt:float,speed:float,spin:float,exertion:float,weight:float,take:float) -> void:
    var before:=pose[_wrist].basis
    _arms(pose,dt,weight,spin)
    var wrist:=pose[_wrist]
    var elbow:=pose[_wrist-1].origin
    var fore:=elbow.direction_to(wrist.origin)
    if _follow.is_zero_approx():
        _follow=fore
    _follow=_follow.rotated(Vector3.UP,-spin).lerp(fore,1.-exp(-dt*(13. if _slim else 11.)))
    var lag:=(_follow-fore).slide(fore).limit_length(.43)
    var effort:=smoothstep(1.33,4.92,speed)
    var palm:=wrist.basis*_axis
    var thumb:=wrist.basis*_index
    var inward:=wrist.basis*_inward
    # Keep the twist of the captured forearm. The sprint take folds the
    # left hand over 50 degrees sideways. Soften large deviations relative
    # to the forearm, then let the wrist follow the change in direction.
    var flat:=Basis(Quaternion(palm,fore))
    var bend:=Vector2(fore.dot(thumb),fore.dot(inward))
    var relaxed:=Vector2(.137-.073*effort,.071+.026*effort)
    var diff:=bend-relaxed
    var angle:=relaxed+diff*((.73-.32*effort)/(1.+4.*diff.length_squared()))
    var aim:=(fore-flat*(thumb*angle.x+inward*angle.y)+lag*.17).normalized()
    var rotation:=Basis(Quaternion.IDENTITY.slerp(Quaternion(palm,aim),weight))
    pose[_wrist].basis=rotation*wrist.basis
    # Let the fingers close with effort and relax with a slight delay at
    # the end of each arm swing. The little finger and index lead/lag one
    # another on the way into or out of a grip.
    var fold:=1.-fore.dot(pose[_wrist-2].origin.direction_to(elbow))
    var tension:=.033+effort*(.64 if _slim else .70)+.11*fold+.041*exertion
    tension+=lag.dot(thumb)*.36+(.026 if _side<.0 else .0)
    _grip=lerpf(_grip,clampf(tension,.0,.96),1.-exp(-dt*13.))
    _trail=lerpf(_trail,_grip,1.-exp(-dt*16.))
    _fingers(pose,before,weight*take)
    _clearance(pose,dt,weight,take)
    var earlier:=_previous
    _previous=_last
    _last=earlier
    for i in 18:
        _last[i]=pose[_wrist-2+i].basis
    _moving=_frame>.0001 and dt<.085
    _frame=dt

func release(pose:Array[Transform3D],amount:float,first:bool,dt:float) -> void:
    # Continue the outgoing swing for one sample, then reduce its offset
    # relative to the moving target as the new gesture takes over.
    for i in 18:
        var k:=_wrist-2+i
        if first:
            var goal:=_last[i]
            if _moving and _frame>.0001 and dt<.085:
                var rate:=(_previous[i].transposed()*goal).orthonormalized().get_rotation_quaternion()
                goal*=Basis(Quaternion.IDENTITY.slerp(rate,minf(1.25,dt/_frame)))
            _change[i]=(pose[k].basis.transposed()*goal).orthonormalized().get_rotation_quaternion()
        pose[k].basis*=Basis(Quaternion.IDENTITY.slerp(_change[i],amount))
        if i>0:
            var parent:=_wrist if i>=3 and i%3==0 else k-1
            pose[k].origin=pose[parent]*_offset[k]
    _frame=.0

func _fingers(pose:Array[Transform3D],before:Basis,weight:float) -> void:
    var prior:=before
    var close:=.0
    for i in 15:
        var k:=_wrist+1+i
        var root:=i%3==0
        var parent:=_wrist if root else k-1
        if root:
            prior=before
            close=lerpf(_trail,_grip,i/12.)
        var old:=pose[k].basis
        var rotation:Basis
        if weight>=.9999:
            rotation=Basis(_rest[i].slerp(_running[i],close))
        else:
            var source:=(prior.transposed()*old).orthonormalized()
            rotation=source if weight<=.0001 else Basis(source.get_rotation_quaternion().slerp(_rest[i].slerp(_running[i],close),weight))
        pose[k]=pose[parent]*Transform3D(rotation,_offset[k])
        prior=old

func _clearance(pose:Array[Transform3D],dt:float,weight:float,take:float) -> void:
    var hip:=pose[0].origin
    var chest:=pose[3].origin
    var leg:=pose[_thigh].origin
    var knee:=pose[_thigh+1].origin
    var arm:=pose[_wrist-2].origin
    var lever:=pose[_wrist+7].origin-arm
    var opening:=lever.cross(Vector3.RIGHT*_side)
    var need:=.0
    # Check the palm, wrist and five pads against the moving jacket and
    # trouser leg. A soft margin starts the adjustment before contact.
    for i:int in [0,7,3,6,9,12,15]:
        var bone:=pose[_wrist+i]
        var point:=bone.origin
        var pad:=.038 if i==0 else .027
        if i!=0 and i!=7:
            point+=bone.basis.x*(.012 if _slim else .016)
            pad=.015 if i==3 else .009
        var torso:=Geometry3D.get_closest_point_to_segment(point,hip,chest)
        var d:=point-torso
        d.z=(d.z-(.018 if _slim else -.002))*1.16
        if d.y<.0: d.y*=1.7
        var cloth:=d.length()-(.169 if _slim else .196)
        # At a high knee the belt still follows the hips. The side seam
        # below it swings with the thigh.
        var pocket:=point-hip
        pocket.y+=.072
        pocket.z*=1.24
        var belt:=pocket.length()-(.170 if _slim else .193)
        var seam:=Geometry3D.get_closest_point_to_segment(point,leg,knee)
        var taper:=smoothstep(.035,.18,leg.y-point.y)
        var denim:=point.distance_to(seam)-(.091 if _slim else .104)+.012*taper
        # Leave room for the weight shift in the idle expression layer
        # and for the hem of the looser jacket.
        var ease:=(.003 if _slim else .008)*(1.-take)
        var gap:=minf(cloth,minf(denim,belt))-pad-ease
        if gap<.019:
            need=maxf(need,.004-gap if gap<-.011 else (.019-gap)*(.019-gap)/.06)
    var target:=clampf(need/maxf(.28,opening.length()),.0,.22)
    _space=maxf(target,lerpf(_space,target,1.-exp(-dt*14.)))
    if _space<.0001 or opening.length_squared()<.001:
        return
    var move:=Basis(opening.normalized(),_space*weight)
    var shift:=Transform3D(move,arm-move*arm)
    for k in range(_wrist-2,_wrist+16):
        pose[k]=shift*pose[k]
