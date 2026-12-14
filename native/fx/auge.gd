extends RefCounted

# Meter daylight on the path rather than averaging the last screen.
# Moving actors, UI, illuminated shop signs and the player's jacket do not
# enter the reading. EV is a logarithmic quantity, so interpolate it directly.
const INTERIORS = preload("res://klang/stadt.gd").SHOPS
var ev:=.0
var goal:=.0
var indoors:=.0
var _next:=.0
var _fresh:=true
var _enabled:=not OS.has_environment("ASTRA_NO_ADAPTION")

func reset() -> void:
    _fresh=true
    _next=.0

static func room(p: Vector3,hosts: Array) -> float:
    if p.z< -488. and p.z> -659. and p.x>136. and p.x<322. and p.y<1.6:
        return smoothstep(.16,2.77,1.58-p.y)
    for shop in hosts:
        if not INTERIORS.has(shop.id):
            continue
        var offset: Vector3=p-shop.door
        var extent: Vector2=INTERIORS[shop.id]
        var depth: float=-offset.dot(shop.facing)
        if depth<-.38 or depth>extent.y+.23 or absf(offset.y)>3.92:
            continue
        if absf(offset.dot(Vector3.UP.cross(shop.facing)))<extent.x:
            return smoothstep(-.38,1.63,depth)
    return 0.

func _meter(game) -> float:
    var weather=game.city.weather
    var c: Camera3D=game.camera
    var p:=c.global_position
    var forward:=-c.global_basis.z
    var center: Vector3=game.player.global_position+Vector3.UP*1.52
    var q:=p+forward*3.1
    var field=game.city.irradiance
    var sky: float=field.openness(p)*.45+field.openness(q)*.34+field.openness(center)*.21
    indoors=room(p,game.service.hosts)*.72+room(center,game.service.hosts)*.28
    var day: float=weather.daylight
    var cloudy: float=weather.cover
    if day<.1:
        return .055*(1.-sky)-.135*indoors
    # Short shape-independent sun tests in the static collision layer. This
    # includes overhangs missed by screen-space shading behind the camera.
    var direct: Vector3=weather.sun.global_basis.z
    var sun:=.0
    if cloudy<.98:
        var space:=c.get_world_3d().direct_space_state
        for probe: Vector3 in [p,center,q]:
            var ray:=PhysicsRayQueryParameters3D.create(probe,probe+direct*124.,1)
            ray.hit_from_inside=true
            if space.intersect_ray(ray).is_empty():
                sun+=1./3.
    var near_sun:=smoothstep(.72,.996,forward.dot(direct))
    var skyward:=smoothstep(.15,.83,forward.y)
    var shade: float=1.-sun*(1.-cloudy)
    var adaption:=.29*shade+.32*(1.-sky)-.129
    # Keep detail on light fabric and skin facing direct midday sun.
    # Low-angle light is already reduced by the weather system.
    var direct_ev:=smoothstep(1.86,4.14,weather.sun.light_energy)*sun
    adaption-=direct_ev*(.24+.16*smoothstep(.15,.83,-forward.dot(direct)))
    adaption+=.12*cloudy-.112*near_sun*(1.-cloudy)-.235*skyward
    var interior:=lerpf(-.094,.452,day)
    return clampf(lerpf(adaption*day,interior,indoors),-.56,.68)

func tick(dt: float,game,snap:=false) -> void:
    if not _enabled:
        return
    _next-=dt
    if _fresh or snap or _next<=.0:
        goal=_meter(game)
        _next=.167
        if snap or _fresh:
            ev=goal
            _fresh=false
    var speed:=3.7 if goal<ev else 1.37
    ev=lerpf(ev,goal,1.-exp(-dt*speed))
    var weather=game.city.weather
    weather.env.tonemap_exposure=weather.base_exposure*pow(2.,ev)
