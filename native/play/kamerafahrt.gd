extends RefCounted
## The right shoulder clears a trunk later than the walker. Keep the
## heading under player control and let the lens travel towards the centre
## of the walker’s track before shortening the arm. A pan across a post,
## on the other hand, needs room to pass in front of it.

const LEAD:=.36 # Seconds of warning for the largest obstruction.
const PAD:=.038 # Additional clearance behind the swept sphere, metres.
enum Bypass { NONE, SHOULDER, HEIGHT }
var _last:=Vector3.INF
var _right:=Vector3.ZERO
var _pitch:=.0
var _last_turn:=.0
var _last_tilt:=.0
var _slide:=Vector2.ZERO
var _dip:=Vector2.ZERO
var _shorten:=Vector2.ZERO

func clear() -> void:
    _last=Vector3.INF
    _last_turn=.0
    _last_tilt=.0
    _slide=Vector2.ZERO
    _dip=Vector2.ZERO
    _shorten=Vector2.ZERO

func tucked() -> bool:
    return _slide.x>.001 or _dip.x>.001

# Exact critically damped step. x is displacement, y its velocity.
func damp(state: Vector2, goal: float, rate: float, dt: float) -> Vector2:
    var gap:=state.x-goal
    var delta:=(state.y+rate*gap)*dt
    var fade:=exp(-rate*dt)
    return Vector2(goal+(gap+delta)*fade,(state.y-rate*delta)*fade)

func _cast(space: PhysicsDirectSpaceState3D,probe: PhysicsShapeQueryParameters3D,
        origin: Vector3, arm: Vector3) -> float:
    probe.transform=Transform3D(Basis.IDENTITY,origin)
    probe.motion=arm
    var hit:=space.cast_motion(probe)
    return hit[0] if hit.size() else 1.

# Find a clear offset within one eighth of the available travel. Leave
# some space for the actor's swinging arms and the next step.
func _fit(space: PhysicsDirectSpaceState3D,probe: PhysicsShapeQueryParameters3D,
        p: Vector3, arm: Vector3, offset: Vector3, bias: float) -> float:
    if bias>.0 and _cast(space,probe,p,arm-offset*bias)>=1.:
        return bias
    var low:=bias
    var high:=1.
    for i in 3:
        var mid:=(low+high)*.5
        if _cast(space,probe,p,arm-offset*mid)>=1.:
            high=mid
        else:
            low=mid
    return minf(1.,high+.168)

func _offset(state: Vector2, goal: float, rate: float, first: bool, dt: float) -> Vector2:
    if first:
        return Vector2(goal,.0)
    var value:=damp(state,goal,rate if goal>.0 else 8.5,dt)
    return Vector2.ZERO if goal==.0 and value.x<.0001 else value

func _reach(length: float, hit: float, forecast: float, dt: float) -> float:
    # Slow the approach for a large change in scale. Keep a little
    # braking distance while the obstacle is still getting closer.
    var rate:=clampf(42./maxf(.1,forecast),11.2,17.) if forecast>_shorten.x else 18.
    var goal:=forecast+clampf((forecast-_shorten.x)*.36,.0,.194)
    _shorten=damp(_shorten,goal,rate,dt)
    # The forecast is only for easing. The current physical sweep is final.
    var hard:=length*(1.-hit)
    if hard>_shorten.x:
        _shorten=Vector2(hard,.0)
    elif _shorten.x<.0001 and forecast==.0:
        _shorten=Vector2.ZERO
    return maxf(.035,length-_shorten.x-PAD)

func travel(space: PhysicsDirectSpaceState3D,probe: PhysicsShapeQueryParameters3D,
        origin: Vector3, arm: Vector3, right: Vector3, pitch: float, previous: float, dt: float) -> Vector3:
    if _last.is_finite() and origin.distance_squared_to(_last)>1.:
        clear()
    var first:=not _last.is_finite()
    var velocity:=Vector3.ZERO
    var turn:=.0
    var tilt:=.0
    if not first and dt>.0001:
        velocity=((origin-_last)/dt).limit_length(6.)
        velocity.y=clampf(velocity.y,-1.,1.)
        turn=clampf(_right.signed_angle_to(right,Vector3.UP)/dt,-3.6,3.6)
        tilt=clampf((pitch-_pitch)/dt,-2.5,2.5)
    _last=origin
    _right=right
    _pitch=pitch

    # A single mouse impulse is poor evidence of a sustained orbit.
    # On a reversing stick turn the angular acceleration matters too.
    var accel:=.0
    var raw_turn:=turn
    if absf(_last_turn)<.0001:
        turn*=.24
    elif absf(turn)>.0001 and absf(turn-_last_turn)<dt*9.:
        accel=clampf((turn-_last_turn)/dt,-6.8,6.8)
    _last_turn=raw_turn
    var raw_tilt:=tilt
    if absf(_last_tilt)<.0001: tilt*=.48
    _last_tilt=raw_tilt

    var length:=arm.length()
    var shoulder:=right*arm.dot(right)
    var lift:=Vector3.UP*clampf(arm.y,-.355,.42)
    var crossing:=absf(velocity.dot(right))+absf(turn)*length
    var slides:=crossing<1.18 or _slide.x>.34
    var extent:=(velocity.length()+(absf(turn)+absf(tilt)+absf(accel)*LEAD*.5)*length)*LEAD
    var count:=clampi(ceili(extent/.385),2,11) if extent>.065 else 0
    var side_goal:=.0
    var dip_goal:=.0
    var shorten:=.0
    var current:=1.
    var bypass:=Bypass.NONE
    # More samples on a fast turn so a narrow obstacle cannot slip
    # between two predictions. An idle camera needs just its usual sweep.
    for i in count+1:
        var t:=LEAD*i/maxi(count,1)
        var p:=origin+velocity*t
        var angle:=(turn+accel*t*.5)*t
        var pole:=arm.rotated(right,tilt*t).rotated(Vector3.UP,angle)
        var fraction:=_cast(space,probe,p,pole)
        if i==0:
            current=fraction
        if fraction>=1.:
            # A sidestep and an orbit can cancel for an instant. If the
            # stick eases off, a post close to the actor can then sweep
            # the entire arm. Check that shorter arc too, only near the
            # actor and only as a warning, never as the hard limit.
            if i==count and absf(angle)>.2 and absf(velocity.dot(right))>.55:
                var inside:=pole.rotated(Vector3.UP,-angle*.23).limit_length(1.34)
                if _cast(space,probe,p,inside)<1. and _cast(space,probe,origin,p-origin)>=1.:
                    shorten=maxf(shorten,length-1.08)
            continue
        # A projected walker cannot continue through a tree or a wall.
        # Discard that imaginary view on the far side of the obstruction.
        if i>0 and velocity.length_squared()>.04 and _cast(space,probe,origin,p-origin)<1.:
            break
        var across:=shoulder.rotated(Vector3.UP,angle)
        if slides and _cast(space,probe,p,pole-across)>=1.:
            side_goal=_fit(space,probe,p,pole,across,side_goal)
            if i==0: bypass=Bypass.SHOULDER
        else:
            var drop:=Vector3.UP*clampf(pole.y,-.355,.42)
            var reach:=length
            if absf(drop.y)>.1:
                var room:=_cast(space,probe,p,pole-drop)
                if room>fraction+.003:
                    if drop.y*lift.y>.0:
                        dip_goal=_fit(space,probe,p,pole,drop,dip_goal) if room>=1. else 1.
                        if i==0: bypass=Bypass.HEIGHT
                    fraction=room
                    reach=(pole-drop).length()
            var loss:=reach*(1.-fraction)
            # A shallow corner does not warrant a close-up half a turn
            # before reaching it. Save the longest lead for a deep cut.
            loss-=maxf(.0,t-(.107+.063*loss))*12.
            shorten=maxf(shorten,loss)

    _slide=_offset(_slide,side_goal,11.,first,dt)
    _dip=_offset(_dip,dip_goal,14.,first,dt)
    if _slide.x>.0 or _dip.x>.0:
        var adjusted:=arm-shoulder*_slide.x-lift*_dip.x
        current=_cast(space,probe,origin,adjusted)
        if current*adjusted.length()<previous-.08 and bypass!=Bypass.NONE:
            # Keep the actual view clear even when the walker suddenly
            # changes direction or starts out right next to a wall.
            if bypass==Bypass.HEIGHT:
                _dip=Vector2(dip_goal,.0)
            else:
                _slide=Vector2(side_goal,.0)
            adjusted=arm-shoulder*_slide.x-lift*_dip.x
            current=_cast(space,probe,origin,adjusted)
        arm=adjusted
        length=arm.length()
    return arm.normalized()*_reach(length,current,shorten,dt)
