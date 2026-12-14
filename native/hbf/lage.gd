extends RefCounted
## The local X axis points from the end of the trainshed to the forecourt.
## The station survey uses the stone facade's origin, 8.51 m off the
## middle doorway. All pedestrian and train coordinates use the doorway.
const YAW:=atan2(.52,.855)
const AXES:=Basis(Vector3.UP,YAW)
const FRAME:=Transform3D(AXES,Vector3(-849.,.0,144.6)+AXES*Vector3(.0,.0,-8.51))
const TOWARD_CITY:=YAW+PI*.5
const RAIL:=3.68
const STOP:=-77.5
const PLATFORM:=.92
const DOOR:=Vector3(-86.,PLATFORM,.0)

static func local(p: Vector3) -> Vector3:
    return AXES.transposed()*(p-FRAME.origin)

static func covered(p: Vector3) -> bool:
    if p.x> -833. or p.x< -1080. or p.z<105. or p.z>302.:
        return false
    var u:=local(p)
    return u.x<.42 and u.x> -239.08 and u.y>-.36 and u.y<10. and absf(u.z)<(17.16 if u.x> -55.94 else 26.77)

static func shelter(p: Vector3) -> float:
    return smoothstep(.0,2.38,.42-local(p).x) if covered(p) else .0

static func floor_y(x: float) -> float:
    return PLATFORM*clampf((-x-48.)/8.,.0,1.)
