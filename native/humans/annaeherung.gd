extends RefCounted

## At street distance a looping stride gives way to the tracked walk.
## Compare the feet now and eight capture frames later. The same stance
## occurs twice per stride, with opposite velocities and opposite support.
## Use the bank's existing shortlist once, only on the distance boundary.
const Hold=preload("res://humans/hold.gd")
const DURATION:=.212
const HORIZON:=.133
var _elapsed:=.0
var _clip: String
var _near: bool

static func _feet(p: PackedVector3Array,offset: int,h: Hold) -> Vector4:
    var left:=p[offset+h._ids[16]]-p[offset]
    var right:=p[offset+h._ids[20]]-p[offset]
    return Vector4(left.x,left.z,right.x,right.z)/h._scale

static func _phase(p: PackedVector3Array,n: int,bones: int,frame: float,h: Hold) -> Vector4:
    var i:=floori(frame)
    return _feet(p,(i%n)*bones,h).lerp(_feet(p,((i+1)%n)*bones,h),frame-i)

static func _approach(a,h: Hold,speed: float,dt: float) -> void:
    var bank:=h._bank
    var v:=Vector2(.0,speed/h._scale)
    var wish:=h._last_wish
    var yaw:=h._last_yaw
    # On a sharp turn, a sidestep or a stop, keep the full trajectory
    # match HOLD selected. Its heading takes priority over loop phase.
    if absf(v.y-wish.length())>.37 or absf(yaw)>.86 or absf(wish.x)>.43:
        return
    var first:=bank._cell(v.lerp(wish,.62),yaw,0)
    var n: int=a.current.count
    var p: PackedVector3Array=a.current.p
    var bones:=p.size()/n
    var f: float=(a.elapsed+dt*a.rate)*n/a.current.duration
    var feet:=_phase(p,n,bones,f,h)
    var future:=_phase(p,n,bones,f+HORIZON*a.rate*n/a.current.duration,h)
    var b:=floori(f)%n*bones
    var pose:=Vector4(p[b+h._ids[16]].y-p[b].y,p[b+h._ids[20]].y-p[b].y,
        p[b+h._ids[9]].z-p[b].z,p[b+h._ids[13]].z-p[b].z)/h._scale
    var best:=INF
    var picked:=-1
    for i in bank.count:
        var k:=bank.index[first+i]
        if k<0 or bank.motion[k].w<14.:
            continue
        var score:=bank.feet[k].distance_squared_to(feet)
        if score>=best:
            continue
        score+=1.38*bank.feet[k+8].distance_squared_to(future)
        score+=.24*bank.pose[k].distance_squared_to(pose)
        var now:=bank.motion[k]
        score+=.14*Vector2(now.x,now.y).distance_squared_to(v)
        score+=.09*bank.ahead[k].distance_squared_to(Vector4(v.x,v.y,wish.x,wish.y))
        score+=.16*bank.heading[k].distance_squared_to(Vector2(.20*yaw,.55*yaw))
        if score<best:
            best=score
            picked=k
    if picked>=0:
        h.frame=float(picked)
        h._end=h.frame+bank.motion[picked].w
        h._last_start=picked
        h.rate=clampf(v.y/maxf(.25,bank.motion[picked].z),.77,1.31)

static func _recede(a,h: Hold) -> void:
    var bank:=h._bank
    var left: Vector3=a.matrices[h._ids[16]].origin-a.matrices[0].origin
    var right: Vector3=a.matrices[h._ids[20]].origin-a.matrices[0].origin
    var feet:=Vector4(left.x,left.z,right.x,right.z)/h._scale
    var future:=bank.feet[roundi(minf(h._end,h.frame+HORIZON*bank.hz*h.rate))]
    if h._old>=.0:
        var old:=bank.feet[roundi(minf(h._old_end,h._old+HORIZON*bank.hz*h._old_rate))]
        future=old.lerp(future,smoothstep(.0,h._duration,h._blend+HORIZON))
    var n: int=a.current.count
    var p: PackedVector3Array=a.current.p
    var bones:=p.size()/n
    var next: float=HORIZON*a.rate*n/a.current.duration
    var best:=INF
    var picked:=0
    for i in n:
        var score:=feet.distance_squared_to(_feet(p,i*bones,h))
        if score>=best:
            continue
        score+=future.distance_squared_to(_phase(p,n,bones,i+next,h))
        if score<best:
            best=score
            picked=i
    # HOLD still has full weight in the last displayed pose. Synchronise
    # the invisible loop before it carries any weight, without re-playing it.
    a.elapsed=float(picked)*a.current.duration/n

func begin(a,nearby: bool,dt: float,speed: float) -> bool:
    var h: Hold=a.hold
    if dt>.068 or speed<.56 or not a.current.loop or a.current.speed<=.0:
        return false
    if a.lock_pose or a.clock<a._fade_start+a._fade_duration or a.finish_step>.0:
        return false
    _clip=a.clip
    _near=nearby
    if nearby:
        return not h or h.weight<=.0
    if not h or not h._ground or h.weight<.999 or h.frame<.0:
        return false
    _recede(a,h)
    return true

func active(a) -> bool:
    return a.clip==_clip and not a.lock_pose and a.finish_step<=.0

# While the distance blend is running the walker still has ground contact.
# Give shoulders, chest and hands time to finish their swing. HOLD tapers
# its existing two-bone support solve with the changing weight.
func blend(a,dt: float,speed: float) -> bool:
    var h: Hold=a.hold
    if not h or not h._ground or h.frame<.0:
        return false
    if _near and _elapsed==.0:
        _approach(a,h,speed,dt)
    _elapsed+=dt
    var u:=minf(1.,_elapsed/DURATION)
    h.weight=u if _near else 1.-u
    if h.weight<=.0:
        h.reset()
    return u<1.
