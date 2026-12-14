extends RefCounted

## Both playable stand takes are sampled at ~15 Hz with both feet in
## contact. The last pelvis position is 47–72 mm from the first one.
## Count keys back from the end. Reserve the final second for a weight
## transfer, keeping the recorded head turn at its original speed.
const LEAD:=33
const GLANCE:=14
const RETURN:=15
const CUT:=4
const SHIFT:=RETURN-CUT
const RATE:=2
const COUNT:=(RETURN+1)*RATE+1
var active:=false
var returning:=false
var _in_tail:=false
var p:=PackedVector3Array()
var q:=PackedVector4Array()

func frame(actor,dt:float,f:float,n:int) -> float:
    returning=false
    # Decide once, before the time shift starts. Entering or leaving a
    # fixed view mid-loop must not switch between two different poses.
    var entering:=not _in_tail and f>=n-LEAD
    _in_tail=f>=n-LEAD
    if dt<=.0 or (not _in_tail and f>=1.):
        active=false
    elif entering:
        # A body switch starts at the model's seeded phase. Jessi's first
        # displayed pose is already in the return, before any ground step.
        var free:bool=actor.clock<=dt or (actor.body_motion.ready and actor.body_motion.free_step)
        active=free and not actor.lock_pose and not actor.impact_pose and not actor.left_loaded \
            and actor.carrying<.002 and not actor.attention.is_finite() and actor.person_id in ["kaan","jessi"]
    if not active:
        return f
    # Continue through the wrap to the first moving key. A fresh start
    # uses the original first frame and keeps HOLD's initial footprint.
    var t:=f-n if _in_tail else f
    if t< -RETURN:
        # Borrow time from the quiet interval before the glance. Return
        # to capture speed before the performer starts turning their head.
        return f+SHIFT*smoothstep(-LEAD,-GLANCE-SHIFT,t)
    if p.is_empty():
        _bake(actor.current,actor.model.bones.size())
    returning=true
    return (t+RETURN)*RATE

static func _aligned(v:Vector4,to:Vector4) -> Vector4:
    return -v if v.dot(to)<.0 else v

func _bake(source:Dictionary,bones:int) -> void:
    # Keep key 0 for calibration and fresh starts. Rejoin at key 1 with
    # the velocity into key 2, skipping an initial knee kick on repeat.
    # Cubic Hermite in position and hemisphere-aligned 4D rotation
    # channels. Cache only the return, leaving the motion bank untouched.
    p.resize(COUNT*bones)
    q.resize(COUNT*bones)
    var positions:PackedVector3Array=source.p
    var rotations:PackedVector4Array=source.q
    var cut:int=(source.count-CUT)*bones
    for j in bones:
        var a:=positions[cut+j]
        var b:=positions[bones+j]
        var da:=a-positions[cut+j-bones]
        var db:=positions[2*bones+j]-b
        var x:=rotations[cut+j]
        var y:=_aligned(rotations[bones+j],x)
        var dx:=x-_aligned(rotations[cut+j-bones],x)
        var dy:=_aligned(rotations[2*bones+j],y)-y
        for i in COUNT:
            var u:=float(i)/(COUNT-1)
            var w:=u*u*(3.-2.*u)
            var left:=u*(1.-u)*(1.-u)*(RETURN+1)
            var right:=(u-1.)*u*u*(RETURN+1)
            p[i*bones+j]=a.lerp(b,w)+left*da+right*db
            q[i*bones+j]=(x.lerp(y,w)+left*dx+right*dy).normalized()
