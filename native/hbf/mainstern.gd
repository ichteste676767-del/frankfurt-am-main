extends Node3D
## MS 71. The host moves this node along +X and supplies train-local positions.
## The two door pairs open on the -Z side. The seated animation uses HIP as
## the actual pelvis joint, while all three walking marks are at floor height.
const Pack = preload("res://packed.gd")
const Props = preload("res://world/props.gd")
const DETAIL := preload("res://fx/mirror.gd").FINE_DETAIL
const ROOT := "res://content/hbf/mainstern/"
const HIP := Vector3(-12.60,1.491,-.94)
const STAND := Vector3(-12.15,.92,-.94)
const AISLE := Vector3(-12.15,.92,.0)
const EXIT := Vector3(-8.5,.92,.0)
const BACK_EXIT := Vector3(-21.5,.92,.0)
const DOORS := [EXIT.x,BACK_EXIT.x]
const LENGTH := 148.
const LIGHT_COLOUR := Color(1.,.853,.674)
var statistics: Dictionary
var _shell := ShaderMaterial.new()
var _glass := ShaderMaterial.new()
var _panels: Array[Node3D] = []
var _cars: Array[Node3D] = []
var _casters: Array[MeshInstance3D] = []
var _lights: Array[OmniLight3D] = []
var _thresholds: Array[SpotLight3D] = []
var _running_light: SpotLight3D
var _lock: AnimatableBody3D
var _last := Vector3.INF
var _climate := Vector2.INF
var _motion := .0

func setup(_game) -> void:
    if not statistics.is_empty():
        return
    _shell.shader = preload("res://hbf/ms71/lack.gdshader")
    _glass.shader = preload("res://hbf/ms71/fenster.gdshader")
    _shell.set_shader_parameter("graphics",Pack.texture(ROOT+"schrift.png"))
    var grain := Pack.texture(ROOT+"stoff.png")
    for mat in [_glass,_shell]:
        mat.set_shader_parameter("samples",grain)
    for i in 6:
        var car := Node3D.new()
        car.name = "Wagen%02d"%(i+1)
        if i==5:
            car.rotation.y = PI
            car.position.x = -LENGTH
        elif i>0:
            car.position.x = -25.10-(i-1)*24.55
        add_child(car)
        _cars.append(car)
    for side in ["Links","Rechts"]:
        var door := Node3D.new()
        door.name = "Tuer"+side
        _cars[0].add_child(door)
        _panels.append(door)
    var data := Pack.new(ROOT+"zug.pack")
    statistics = data.header
    for row in statistics.surfaces:
        var key: String = row.key
        var geo := Props.mesh(data,row)
        if key.begins_with("Mitte"):
            for i in range(1,5):
                _add_part(_cars[i],geo,row,i)
        elif key.begins_with("Heck"):
            _add_part(_cars[5],geo,row,5)
        elif key.ends_with("Links") or key.ends_with("Rechts"):
            _add_part(_panels[0 if key.ends_with("Links") else 1],geo,row,0)
        else:
            _add_part(_cars[0],geo,row,0)
    assert(data.done())
    _walls()
    for x: float in [-8.783,-12.576,-16.511,-21.03]:
        var light := OmniLight3D.new()
        light.position = Vector3(x,3.027,.0)
        light.light_color = LIGHT_COLOUR
        light.light_energy = .66
        light.light_specular = .41
        light.light_volumetric_fog_energy = .01
        light.omni_range = 2.826
        light.omni_attenuation = 1.37
        light.distance_fade_enabled = true
        light.distance_fade_begin = 9.
        light.distance_fade_length = 4.
        light.shadow_enabled = false
        add_child(light)
        _lights.append(light)
    for x: float in DOORS:
        var spot := SpotLight3D.new()
        spot.position = Vector3(x,3.151,-1.286)
        spot.rotation.x = deg_to_rad(-68.)
        spot.spot_angle = 33.
        spot.spot_range = 3.263
        spot.light_color = LIGHT_COLOUR
        _focus(spot)
        _thresholds.append(spot)
    _running_light = SpotLight3D.new()
    _running_light.position = Vector3(.0,1.705,.0)
    _running_light.rotation = Vector3(-.194,-PI*.5,.0)
    _running_light.spot_angle = 36.
    _running_light.spot_range = 6.71
    _running_light.light_color = Color(.872,.962,1.)
    _focus(_running_light)
    pose(.0,.0,.0)
    tick(.0,HIP,.7,.0)

func _focus(light: SpotLight3D) -> void:
    light.light_specular = .164
    light.light_volumetric_fog_energy = .046
    light.light_bake_mode = Light3D.BAKE_DISABLED
    light.shadow_enabled = false
    light.spot_angle_attenuation = 1.24
    light.distance_fade_enabled = true
    light.distance_fade_begin = 11.
    light.distance_fade_length = 4.
    add_child(light)

func _add_part(parent: Node3D,geo: ArrayMesh,row: Dictionary,i: int) -> void:
    var key: String = row.key
    var item := MeshInstance3D.new()
    item.name = key
    item.mesh = geo
    item.material_override = _glass if key.ends_with("Glas") or key.begins_with("Scheibe") else _shell
    item.visibility_range_end = row.distance
    item.visibility_range_end_margin = minf(6.,row.distance*.08)
    if not row.shadow:
        item.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    else:
        _casters.append(item)
    if row.distance<140.:
        item.layers = DETAIL
    parent.add_child(item)
    item.set_instance_shader_parameter("coach",Vector3(_cars[i].position.x,-1. if i==5 else 1.,i))

func shelter(covered: bool) -> void:
    for item in _casters:
        item.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF if covered else GeometryInstance3D.SHADOW_CASTING_SETTING_ON

func _solid(id: String) -> AnimatableBody3D:
    var body := AnimatableBody3D.new()
    body.name = id
    body.sync_to_physics = false
    body.collision_layer = 1
    body.collision_mask = 0
    add_child(body)
    return body

func _walls() -> void:
    var hull := _solid("Fahrgastraum")
    Props.box(hull,Vector3(-15.025,.843,.0),Vector3(15.65,.154,2.656))
    Props.box(hull,Vector3(-15.025,3.563,.0),Vector3(15.65,.188,2.656))
    Props.box(hull,Vector3(-15.025,2.193,1.367),Vector3(15.65,2.554,.121))
    for ends: Vector2 in [Vector2(-22.85,-22.22),Vector2(-20.78,-9.22),Vector2(-7.78,-7.2)]:
        Props.box(hull,Vector3((ends.x+ends.y)*.5,2.193,-1.367),Vector3(ends.y-ends.x,2.554,.121))
    _lock = _solid("Tuersicherung")
    for x: float in DOORS:
        # Keep exactly one surface at platform level. The rail-to-sill
        # clearance is bridged for the character's grounded capsule.
        Props.box(hull,Vector3(x,.843,-1.456),Vector3(1.44,.154,.256))
        Props.box(hull,Vector3(x,3.367,-1.332),Vector3(1.44,.274,.215))
        Props.box(_lock,Vector3(x,2.076,-1.39),Vector3(1.44,2.308,.061))
    for x: float in [-22.882,-7.168]:
        Props.box(hull,Vector3(x,2.18,.0),Vector3(.126,2.64,2.652))
    for x: float in [-20.483,-9.514]:
        Props.box(hull,Vector3(x,3.31,.0),Vector3(.16,.504,1.233))
        for side in [-1,1]:
            Props.box(hull,Vector3(x,2.,side*.955),Vector3(.151,2.16,.692))
    for side in [-1,1]:
        Props.box(hull,Vector3(-14.982,3.161,side*1.013),Vector3(10.811,.548,.657))
        for i in 5:
            var x := -10.64-i*1.96
            Props.box(hull,Vector3(x-.109,1.287,side*.94),Vector3(.467,.734,.668))
            # The solid frame ends below the compressible upper cushion.
            Props.box(hull,Vector3(x-.21,1.86,side*.94),Vector3(.194,.436,.601))
            if i>0:
                Props.box(hull,Vector3(x+1.081,1.296,side*1.082),Vector3(.398,.752,.431))
    Props.box(hull,Vector3(-19.72,1.567,.968),Vector3(1.066,1.294,.663))

func pose(open: float,speed: float,travel: float) -> void:
    var d := clampf(open,.0,1.)
    _motion = smoothstep(.0,6.,absf(speed))
    var state := Vector3(position.x,fposmod(travel/.343,TAU),d)
    if state==_last:
        return
    _last = state
    for mat in [_shell,_glass]:
        mat.set_shader_parameter("journey",state)
    # First lift off the seals, then slide along the outside of the shell.
    var pop := .073*smoothstep(.0,.167,d)
    var slide := .763*smoothstep(.124,1.,d)
    _panels[0].position = Vector3(-slide,.0,-pop)
    _panels[1].position = Vector3(slide,.0,-pop)
    _lock.collision_layer = 0 if d>=.96 else 1
    for i in range(1,6):
        var leading := _cars[i].position.x+(24.7 if i==5 else .0)
        _cars[i].visible = position.x+leading> -239.

func tick(_dt: float,local_player: Vector3,daylight: float,rain: float) -> void:
    var weather := Vector2(daylight,rain)
    if weather.distance_squared_to(_climate)>.000001:
        _climate = weather
        for mat in [_shell,_glass]:
            mat.set_shader_parameter("climate",weather)
    for lamp in _lights:
        lamp.visible = local_player.distance_squared_to(lamp.position)<15.*15.
    var low := 1.-daylight
    for lamp in _thresholds:
        lamp.visible = _last.z>.051 and local_player.distance_squared_to(lamp.position)<15.*15.
        if lamp.visible:
            lamp.light_energy = (1.546+low*1.135)*smoothstep(.05,.81,_last.z)
    _running_light.visible = local_player.distance_squared_to(_running_light.position)<15.*15.
    if _running_light.visible:
        _running_light.light_energy = (.35+.74*low)*(1.+2.77*_motion)
