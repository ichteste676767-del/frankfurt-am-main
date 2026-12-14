extends RefCounted

## Hold the near grip, load the near foot, then pass the trailing leg
## behind and over the rack. A reversible path, including the toe pivot.
const Limb=preload("res://rad/koerper/seite.gd")

static func swing(t:float) -> float:
    return smoothstep(.16,.53,t)*(1.-smoothstep(.53,.87,t))

static func foot(s:Limb,pose:Array[Transform3D],end:Transform3D,t:float,side:float,anchor:Vector3) -> Transform3D:
    var start:=s.shoe.patch(pose[s.thigh+2])
    s.knee_pole=pose[s.thigh].basis.y.lerp(s.knee_pole,smoothstep(.0,.43,t))
    if anchor.is_finite():
        start.origin=anchor
    if s.side==side:
        # Begin the longer forward step earlier when mounting from a
        # narrow parking spot behind the rack.
        var long_step:=smoothstep(.56,.82,start.origin.distance_to(end.origin))
        var depart:=lerpf(.094,.018,long_step) if anchor.is_finite() else .018
        var w:=smoothstep(depart,.296,t)
        var arc:=sin(PI*w)
        var push:=.57*swing(t) if side>0. else .0
        var stance:=start.interpolate_with(end,w)
        stance.origin+=Vector3(side*.016,.089,.147)*arc
        stance.basis*=Basis(Vector3.RIGHT,.16*arc)
        return s.shoe.push_off(stance,push)
    if t<.285 or t>.952:
        return start if t<.285 else end
    var u:=clampf((t-.285)/.667,.0,1.)
    var x:=u*6.
    var j:=mini(5,floori(x))
    var p:=[start.origin,start.origin,Vector3(side*.493,.371,-.391),
        Vector3(side*.379,.863,-.706),Vector3(-side*.031,.963,-.790),
        Vector3(-side*.390,.756,-.572),Vector3(-side*.335,.312+end.origin.y*.52,-.193),end.origin,end.origin]
    p[0]=p[2]
    p[8]=p[6]
    var track:Vector3=p[j+1].cubic_interpolate(p[j+2],p[j],p[j+3],x-j)
    var w:=smoothstep(.0,1.,u)
    var arc:=sin(PI*u)
    var facing:=start.basis.slerp(end.basis,w)
    var raised:=Basis.from_euler(Vector3(1.01,-side*.41,-side*.27))
    s.swivel=-side*1.795*smoothstep(.119,.528,u)*(1.-smoothstep(.555,.97,u))
    s.orbit=smoothstep(.0,.145,u)*(1.-smoothstep(.765,.98,u))
    return Transform3D(facing.slerp(raised,arc),track)
