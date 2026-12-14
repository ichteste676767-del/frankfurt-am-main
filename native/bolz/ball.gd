extends RefCounted
## Local metres. +Z points from the chalk spot to the Main. The same integration
## is used for preview, rolling passes and shots. No changes to the city clock.
const R:=.119
const POST:=.039
const W:=1.52
const H:=1.28
const LINE:=13.25
const DEPTH:=.91
const SPOT:=5.55
const DRAG:=.021
const ROLL:=1.87
const GRAVITY:=9.81
const BOUNCE:=1
const FRAME:=2
const NET:=4
const GOAL:=8
var p:=Vector3(.0,R,SPOT)
var v:=Vector3.ZERO
var spin:=Vector3.ZERO
var orientation:=Basis.IDENTITY
var hits:=0
var force:=.0
var wet:=.0
var in_net:=false
var _counted:=false
var net_hit:=Vector3.ZERO

static func flat(value: Vector3) -> Vector3:
    return Vector3(value.x,.0,value.z)

# Solve v dv/dx = -a - k v² for the initial speed of a ground pass.
static func pass_speed(distance: float,wetness: float,end:=1.45) -> float:
    var ratio:=ROLL*(1.-wetness*.18)/DRAG
    return sqrt(maxf(.0,(end*end+ratio)*exp(2.*DRAG*clampf(distance,.0,18.))-ratio))

func kick(velocity: Vector3,curve:=.0) -> void:
    v=velocity
    spin=Vector3.UP.cross(v)*(.47/R if v.y>.5 else 1./R)+Vector3.UP*curve

func _strike(normal: Vector3,restitution: float,kind: int) -> void:
    var inward: float=-normal.dot(v)
    if inward<=.0: return
    v+=normal*(inward*(1.+restitution))
    spin=spin*.37+normal.cross(v)*(.26/R)
    force=maxf(force,inward)
    hits|=kind

func _pipe(nearest: Vector3) -> void:
    var delta:=p-nearest
    var d:=delta.length()
    if d>=R+POST or d<.00001: return
    var direction:=delta/d
    p=nearest+direction*(R+POST)
    _strike(direction,.67,FRAME)

func _frame(last: Vector3) -> void:
    if absf(p.z-LINE)<R+POST and p.y<H+R+POST:
        _pipe(Vector3(clampf(p.x,-W,W),H,LINE))
        _pipe(Vector3(W if p.x>=.0 else -W,minf(H,p.y),LINE))
    if p.z<LINE-R or p.z>LINE+DEPTH+R+.22:
        in_net=false
        _counted=false
        return
    # Admit the centre at the opening. The ball can slide into the side
    # net during the few centimetres until the entire sphere has crossed.
    # Testing the end of a substep against the width loses grazing shots.
    if not in_net and last.z<=LINE and p.z>LINE:
        var cut:=last.lerp(p,(LINE-last.z)/maxf(.00001,p.z-last.z))
        if absf(cut.x)<W-R and cut.y<H-R:
            in_net=true
            _counted=false
    if in_net and not _counted and last.z<=LINE+R and p.z>LINE+R:
        _counted=true
        hits|=GOAL
    var depth:=clampf(DEPTH-.42*(p.y/H),.49,DEPTH)
    if in_net:
        var edge:=W-R
        if absf(p.x)>edge:
            p.x=signf(p.x)*edge
            _strike(Vector3.LEFT*signf(p.x),.22,NET)
        if p.y>H-R:
            p.y=H-R
            _strike(Vector3.DOWN,.22,NET)
        if p.z>LINE+depth-R+.055:
            p.z=LINE+depth-R+.055
            net_hit=p
            _strike(Vector3(.0,-.32,-1.).normalized(),.13,NET)
            v.x*=.24
            v.y*=.38
            v.z=minf(v.z,-.6)
        return
    if absf(p.x)>W+R or p.y>H+R: return
    if last.z>=LINE+depth+R and p.z<LINE+depth+R:
        _strike(Vector3.BACK,.29,NET)
        p.z=LINE+depth+R
    elif p.z>LINE and p.z<LINE+depth:
        if absf(last.x)>=W+R and absf(p.x)<W+R:
            p.x=signf(last.x)*(W+R)
            _strike(Vector3.RIGHT*signf(last.x),.26,NET)
        elif last.y>=H+R and p.y<H+R:
            p.y=H+R
            _strike(Vector3.UP,.27,NET)

func step(dt: float,rotate:=true) -> void:
    hits=0
    force=.0
    if v.is_zero_approx() and p.y<=R: return
    # Keep a sample shorter than a post diameter, even at full power.
    var n:=maxi(1,ceili(dt*maxf(60.,v.length()/.069)))
    var h:=dt/n
    for i in n:
        var last:=p
        var air:=p.y>R+.00001 or v.y>.0
        var a:=flat(v)
        if air:
            a+=Vector3.UP.cross(a)*(h*spin.y*.009)
            spin*=exp(-h*.33)
        a=a.move_toward(Vector3.ZERO,h*(DRAG*a.length_squared()+(.0 if air else ROLL*(1.-wet*.18))))
        p+=(a+flat(v))*(.5*h)
        v.x=a.x
        v.z=a.z
        if air:
            p.y+=h*(v.y-.5*h*GRAVITY)
            v.y-=GRAVITY*h
            if p.y<=R and v.y<.0:
                p.y=R
                if v.y<-.74:
                    hits|=BOUNCE
                    force=maxf(force,-v.y)
                    v.y*=-.585+wet*.065
                    v.x*=.871
                    v.z*=.871
                else:
                    v.y=.0
        else:
            p.y=R
            v.y=.0
            spin=Vector3.UP.cross(v)/R+Vector3.UP*move_toward(spin.y,.0,h*13.)
        if p.z>LINE-R-POST or in_net: _frame(last)
        if rotate and spin.length_squared()>.0001:
            orientation=Basis(spin.normalized(),h*spin.length())*orientation
    if rotate: orientation=orientation.orthonormalized()
