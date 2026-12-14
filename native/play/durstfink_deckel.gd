extends RefCounted
## Kronkorken on the window ledge, viewed from above. Both sides use
## the same launch point, drag, rebounds and equal-mass collisions.
const LANE:=Vector2(708,176)
const START:=Vector2(49,88)
const GOAL:=Vector2(573,88)
const R:=12.
const DRAG:=660.
const DT:=1./180.
const STOP:=13.
const AIM:=0
const POWER:=1
const ROLL:=2
const WAIT:=3
const DONE:=4
var mode:=AIM
var pos: Array[Vector2]=[]
var vel: Array[Vector2]=[]
var angle:=0.
var strength:=.5
var t:=.0
var remain:=.0
var result:=[0,0]
var hit:=false
var rng:=RandomNumberGenerator.new()
var words:=""
var mark:=-1.

func start() -> void:
    mode=AIM
    pos.clear()
    vel.clear()
    angle=.0
    strength=.5
    remain=.0
    result=[0,0]
    t=.0
    mark=-1.
    hit=false
    words="Dein Deckel ist gelb. Triff den Bierfilz oder schubs Horst runter!"

static func points(at: Vector2) -> int:
    var d:=at.distance_to(GOAL)
    if d<=19.: return 3
    if d<=42.: return 2
    if d<=68.: return 1
    return 0

static func speed(power: float) -> float:
    return lerpf(495.,1080.,power)

func adjust(dir: float) -> void:
    if mode==AIM:
        angle=clampf(angle+dir*.0275,-.88,.88)

func press() -> void:
    if mode==AIM:
        mode=POWER
        t=.0
        strength=.0
        words="Noch mal drücken, sobald die Kraft stimmt."
    elif mode==POWER:
        mark=strength
        _shoot(Vector2.RIGHT.rotated(angle)*speed(strength))

func _shoot(v: Vector2) -> void:
    # Don't start on a returned cap, even after a hard bank shot.
    var origin:=START
    for attempt in 14:
        var blocked:=false
        for p in pos:
            if p.distance_squared_to(origin)<4.*R*R:
                blocked=true
                break
        if not blocked: break
        origin=Vector2(24.+floorf(attempt/6.)*26.,18.+(attempt%6)*27.)
    pos.append(origin)
    vel.append(v)
    mode=ROLL
    remain=.0
    t=.0
    words="Horst schnippt …" if pos.size()%2==0 else "Der läuft …"
    hit=true

func _horst() -> void:
    var aim:=GOAL+Vector2(rng.randf_range(-32.,35.),rng.randf_range(-42.,42.))
    for i in range(0,pos.size(),2):
        if points(pos[i])>=2 and rng.randf()<.68:
            aim=pos[i]+Vector2(0.,rng.randf_range(-12.,12.))
            break
    var impulse:=sqrt(2.*DRAG*START.distance_to(aim))
    _shoot(START.direction_to(aim)*impulse)

func _advance() -> bool:
    var rolling:=false
    for i in pos.size():
        var v:=vel[i]
        var p:=pos[i]+v*DT
        for axis in 2:
            var x:=clampf(p[axis],R,LANE[axis]-R)
            if x!=p[axis]:
                p[axis]=x
                hit=hit or absf(v[axis])>100.
                v[axis]*=-.71
        pos[i]=p
        vel[i]=v.move_toward(Vector2.ZERO,DRAG*DT) if v.length_squared()>STOP*STOP else Vector2.ZERO
    for i in pos.size():
        for j in i:
            var diff:=pos[i]-pos[j]
            if diff.length_squared()>=4.*R*R: continue
            var normal:=diff.normalized() if not diff.is_zero_approx() else Vector2.RIGHT
            var separate:=normal*(R-.5*diff.length()+.01)
            pos[i]+=separate
            pos[j]-=separate
            var approach:=(vel[j]-vel[i]).dot(normal)
            if approach>.0:
                hit=hit or approach>75.
                var push:=.89*approach*normal
                vel[i]+=push
                vel[j]-=push
        rolling=rolling or vel[i]!=Vector2.ZERO
    return rolling

func tick(dt: float) -> void:
    t+=dt
    if mode==POWER:
        strength=1.-absf(1.-fposmod(t*1.21,2.))
    elif mode==WAIT and t>=.84:
        _horst()
    elif mode==ROLL:
        remain+=minf(dt,.12)
        while remain>=DT:
            remain-=DT
            if _advance(): continue
            result=[0,0]
            for i in pos.size():
                result[i%2]+=points(pos[i])
            t=.0
            if pos.size()==6:
                mode=DONE
                words=["„Bei dir hat’s halt gezogen.“","„Gleichstand! Lass bloß die Fensterbank in Ruhe.“","„Ei, jetzt bin ich meinen Heimvorteil los!“"][1+signi(result[0]-result[1])]
            elif pos.size()%2==1:
                mode=WAIT
                words="Horst peilt die Mitte an."
            else:
                mode=AIM
                words="Du bist dran. Was am Schluss noch auf dem Filz liegt, zählt."
            break
