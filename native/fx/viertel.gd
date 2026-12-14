extends Node3D
# The probe captures physical buildings and the local sky. Keep out animated
# actors, water and contact surfaces, so their reflections never get stuck.
const PERSON:=1<<15
const WATER:=1<<19
const CONTACT:=1<<17
const PLAYER:=(1<<10)|(1<<11)
const MIRRORS:=(1<<20)-1-PERSON-WATER-CONTACT-PLAYER
var probe: ReflectionProbe
var _ready_in:=.0
var _last:=Vector3.INF
var _key:=Vector3.INF
var _time:=0.
var _level:=0

func quality(level: int) -> void:
    if OS.has_environment("ASTRA_NO_PROBES") or DisplayServer.get_name()=="headless":
        return
    _level=level
    # The measured irradiance field and analytic glass already cover
    # everyday views. Reserve the six-view local capture for the top preset.
    if level<3:
        if is_instance_valid(probe):
            probe.queue_free()
            probe=null
        _last=Vector3.INF
        return
    if not probe:
        probe=ReflectionProbe.new()
        probe.name="Straßenbild"
        probe.update_mode=ReflectionProbe.UPDATE_ONCE
        probe.max_distance=268.
        probe.size=Vector3(98.,51.,98.)
        probe.blend_distance=17.
        probe.box_projection=true
        probe.ambient_mode=ReflectionProbe.AMBIENT_DISABLED
        probe.cull_mask=MIRRORS
        probe.mesh_lod_threshold=3.56
        probe.intensity=1.07
        probe.visible=false
        add_child(probe)
    probe.enable_shadows=level>=3

func tick(dt: float,where: Vector3,weather,refresh:=false) -> void:
    if not probe:
        return
    _time+=dt
    var anchor:=where
    anchor.y=clampf(anchor.y,0.,22.)
    var key:=Vector3(weather.hours,weather.rain,weather.cover)
    var distance:=_last.distance_to(anchor)
    if _last.is_finite() and not refresh:
        if distance< (11.8 if _level>1 else 19.) and _key.distance_to(key)<.21:
            return
        if distance<35. and _time<.78:
            return
    _time=.0
    _last=anchor
    _key=key
    probe.origin_offset=Vector3(.0,-8.,.0)
    # Moving by a small amount also invalidates the probe on a weather change.
    probe.position=anchor+Vector3(.0,10.03+.003*weather.hours,.0)
    probe.visible=true
