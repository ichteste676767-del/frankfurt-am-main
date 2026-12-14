extends RefCounted

# Displacement in the performer's stage frame. Differentiate the *off-axis*
# animated attachment, so spins, braking and changes of direction contribute
# without measuring angular velocity from wrapped Euler angles.
var anchor:=Vector3.INF
var velocity:=Vector3.ZERO
var offset:=Vector3.ZERO
var speed:=Vector3.ZERO
var output:=Vector3.ZERO
var output_rate:=Vector3.ZERO
var omega: float
var damping: float
var limit: float
var response: Vector3
var initial:=true

func _init(hz: float,zeta: float,travel: float,axes: Vector3) -> void:
    omega=TAU*hz
    damping=zeta
    limit=travel
    response=axes

func reset(point: Vector3) -> void:
    anchor=point
    velocity=Vector3.ZERO
    offset=Vector3.ZERO
    speed=Vector3.ZERO
    output=Vector3.ZERO
    output_rate=Vector3.ZERO
    initial=true

func integrate(point: Vector3,h: float) -> void:
    if h<=0.:
        return
    if not anchor.is_finite() or anchor.distance_squared_to(point)>.09 or h>.1:
        reset(point)
        return
    var next:=(point-anchor)/h
    anchor=point
    if initial:
        velocity=next
        initial=false
    var acceleration:=((next-velocity)/h).limit_length(52.)
    velocity=next
    # Inertial forcing in the translating frame. Increasing stiffness and
    # damping near the soft stop keep the response small on sharp accents.
    var strain:=minf(2.,offset.length_squared()/(limit*limit))
    var k:=omega*omega*(1.+strain*.48)
    var c:=2.*omega*damping*(1.+strain*.46)
    speed-=(acceleration*response+k*offset+c*speed)*h
    offset+=speed*h
    var r:=offset.length()/limit
    var soft:=offset*(tanh(r)/r if r>.00001 else 1.)
    var before:=output
    output=output.lerp(soft,1.-exp(-h*51.))
    output_rate=(output-before)/h

# The pose clock includes a fractional fixed step. Present the spring at
# that same instant. Never feed an extrapolated position back into the mass.
func sample(fraction: float) -> Vector3:
    return (output+output_rate*clampf(fraction,.0,1./120.)).limit_length(limit)
