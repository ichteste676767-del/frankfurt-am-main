extends RefCounted
## Horst's window game. Sample the live crowd in a vertical plane through
## the centre of the shop window. No spawns, NPC control or cash stakes.
var origin:=Vector3.ZERO
var normal:=Vector3.BACK
var right:=Vector3.LEFT
var previous: Dictionary={}
var guess:=0
var result:=0
var delay:=.0
var left:=.0
var streak:=0
var best:=0
var correct:=0
var played:=0
var timeout:=false
var crossing:=Vector3.INF

func setup(mark: Dictionary) -> void:
    origin=mark.point
    normal=Vector3(sin(mark.yaw),.0,cos(mark.yaw))
    right=normal.cross(Vector3.UP)
    guess=0
    result=0
    timeout=false
    previous.clear()
    crossing=Vector3.INF

func start(side: int) -> void:
    guess=side
    result=0
    timeout=false
    left=18.
    delay=.0
    crossing=Vector3.INF
    previous.clear()

func aim() -> Vector3:
    return origin+normal*5.25+Vector3.UP*1.54

func sample(person,at: Vector3,next: Dictionary) -> float:
    var offset:=at-origin
    var distance:=offset.dot(normal)
    var x:=offset.dot(right)
    if distance<1.6 or distance>8.5 or absf(x)>3. or absf(offset.y)>.75: return INF
    next[person]=at
    if not previous.has(person): return INF
    var before: Vector3=previous[person]
    var last: float=(before-origin).dot(right)
    # Reject streaming jumps and pauses. A person already on the line on
    # the first sample does not count until they come back across.
    if signf(last)==signf(x) or last==.0 or absf(last-x)<.005: return INF
    if at.distance_squared_to(before)>.95: return INF
    return last/(last-x)

func resolve(at: Vector3,dir: int) -> void:
    crossing=at
    result=dir
    played+=1
    if result==guess:
        streak+=1
        correct+=1
        best=maxi(best,streak)
    else:
        streak=0
    previous.clear()

func tick(dt: float,venue,camera) -> void:
    if guess==0 or result!=0 or timeout: return
    left=maxf(0.,left-dt)
    if left<=.0:
        timeout=true
        previous.clear()
        return
    delay-=dt
    if delay>.0 or not venue.pedestrians: return
    delay=.069
    var next:={}
    var earliest:=INF
    var hit:=Vector3.INF
    var direction:=0
    for p in venue.pedestrians.nearby(origin,9.3):
        if not p.visible: continue
        var feet: Vector3=p.global_position
        var fraction:=sample(p,feet,next)
        if fraction>=earliest or not camera.is_position_in_frustum(feet+Vector3.UP*1.4): continue
        var before: Vector3=previous[p]
        direction=signi(roundi(1000.*right.dot(feet-before)))
        hit=before.lerp(feet,fraction)
        earliest=fraction
    if hit.is_finite(): resolve(hit,direction)
    else: previous=next
