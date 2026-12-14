extends RefCounted
## Physical fit for the 069 city bike. Its local +Z is forwards and +X
## is the rider's left. Angles in radians, positive steering to the left.
const RADIUS:=.342
const FRONT:=Vector3(.0,RADIUS,.562)
const REAR:=Vector3(.0,RADIUS,-.551)
const HUB:=Vector3(.0,.285,-.092)
const CRANK:=.166
const SADDLE:=Vector3(.0,.924,-.265)
const STEM:=Vector3(.0,1.055,.337)
const GRIP:=Vector3(.289,1.082,.271)
const FORK:=Vector3(.0,.957826,-.287348)
const PEDAL_WIDTH:=.162
const AXIS:=[1.,-1.]

static func handle(side: float,angle: float) -> Vector3:
    return STEM+(Vector3(side*GRIP.x,GRIP.y,GRIP.z)-STEM).rotated(FORK,angle)

# Phase zero has the left foot at the top. During a forward stroke
# that pedal moves forward first and returns towards the rear below.
static func pedal(side: float,phase: float) -> Vector3:
    return HUB+side*Vector3(PEDAL_WIDTH,CRANK*cos(phase),CRANK*sin(phase))

static func frame(p: Vector3,yaw: float,lean: float,pitch: float) -> Transform3D:
    return Transform3D(Basis(Vector3.UP,yaw)*Basis(Vector3.RIGHT,-pitch)*Basis(Vector3.BACK,-lean),p)
