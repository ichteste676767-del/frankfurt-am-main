extends RefCounted

## In-place steering can rotate the bicycle under the same loaded foot.
## Lock its ball to the pavement, then take a short recovery step before
## the pedal can catch the heel. No raycast or terrain dependency.
var _fixed:=false
var _point:=Vector3.ZERO
var _facing:=Vector3.BACK
var _step:=1.
var load:=.0
var lift:=.0

func clear() -> void:
    _fixed=false
    _step=1.
    lift=.0
    load=.0

func place(dt:float,frame:Transform3D,road:Basis,stop:float,t:float) -> Transform3D:
    var rest:=Transform3D(road*Basis(Vector3.UP,.23),road*Vector3(.302,.001,-.034))
    var wanted:=frame*rest
    lift=.0
    load=smoothstep(.72,.985,stop)
    if stop<.72 or t<.24:
        clear()
        return rest
    if not _fixed or _point.distance_squared_to(wanted.origin)>.32*.32:
        _point=wanted.origin
        _facing=wanted.basis.z
        _fixed=stop>.955 and t>=.98
        _step=1.
        return rest
    # Subtract large world coordinates before rotating into bike space.
    var local:=road.transposed()*(frame.basis.transposed()*(_point-frame.origin))
    var delta:=_facing.signed_angle_to(wanted.basis.z,wanted.basis.y)
    var away:=Vector2(local.x-.302,local.z+.034)
    if _step>=1. and (away.length_squared()>.103*.103 or local.x<.259 or absf(delta)>.415):
        _step=.0
    if _step<1.:
        _step=minf(1.,_step+dt*5.2)
        if _step>=1.:
            _point=wanted.origin
            _facing=wanted.basis.z
            return rest
    var u:=smoothstep(.0,1.,_step) if _step<1. else .0
    var hold:=(1.-u)*load
    lift=sin(PI*u)*.059*load
    rest.origin+=road*Vector3(away.x*hold+lift*.43,lift,away.y*hold)
    rest.basis=road*Basis(Vector3.UP,.23-delta*hold)*Basis(Vector3.RIGHT,lift*2.7)
    return rest
