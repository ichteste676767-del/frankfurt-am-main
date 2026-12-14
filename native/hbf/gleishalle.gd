extends Node3D
## Middle shed of Frankfurt (Main) Hbf. Local coordinates, +X towards the
## city. Geometry, instances, interaction space and contact map are produced
## together by tools/native/hbf-gleishalle.mjs.
const Pack = preload("res://packed.gd")
const Props = preload("res://world/props.gd")
const ROOT := "res://content/hbf/gleishalle/"
const LAYOUT := {"uv":true, "rgba":true, "custom":["finish"]}
const DETAIL := preload("res://fx/mirror.gd").FINE_DETAIL
var statistics: Dictionary
var forecourt
var _weather: Node
var _shell := ShaderMaterial.new()
var _glass := ShaderMaterial.new()
var _ground := ShaderMaterial.new()
var _air := ShaderMaterial.new()
var _volume := MeshInstance3D.new()
var _pools: Array[OmniLight3D] = []
var _frame := Transform3D.IDENTITY
var _last := Vector4.INF
var _lamp_position := Vector3.INF
var _lamp_state := Vector3.INF
var _quality := -1
var _nose := -420.
var _station: Node

func _batch(mesh: ArrayMesh, row: Dictionary) -> GeometryInstance3D:
    if row.instances == null:
        var piece := MeshInstance3D.new()
        piece.mesh = mesh
        return piece
    var mm := MultiMesh.new()
    mm.transform_format = MultiMesh.TRANSFORM_3D
    mm.mesh = mesh
    mm.instance_count = row.instances.size()
    for i in mm.instance_count:
        var v: Array = row.instances[i]
        var p := Vector3(v[0],v[3] if v.size()>3 else .0,v[1])
        mm.set_instance_transform(i,Transform3D(Basis(Vector3.UP,v[2] if v.size()>2 else .0),p))
    var group := MultiMeshInstance3D.new()
    group.multimesh = mm
    return group

func setup(game) -> void:
    if not statistics.is_empty():
        return
    if game and "city" in game and game.city:
        _weather = game.city.weather
    if get_parent() and "train" in get_parent():
        _station = get_parent()
    _shell.shader = preload("res://hbf/gleisbau/eisen.gdshader")
    _ground.shader = preload("res://hbf/gleisbau/platten.gdshader")
    _glass.shader = preload("res://hbf/gleisbau/glas.gdshader")
    var signs := Pack.texture(ROOT+"schrift.png")
    _shell.set_shader_parameter("prints",signs)
    _glass.set_shader_parameter("signs",signs)
    _ground.set_shader_parameter("footprints",Pack.texture(ROOT+"kontakt.png"))
    _ground.set_shader_parameter("gravel",Pack.texture("res://content/boden/gravel.jpg"))
    # The proxy only bounds the back faces; opaque depth terminates each
    # light path. Keep the effect out of mirrors and out of the street.
    _air.shader = preload("res://hbf/gleisbau/streulicht.gdshader")
    _air.render_priority = -6
    var bounds := BoxMesh.new()
    bounds.size = Vector3(166.,32.,52.86)
    _volume.mesh = bounds
    _volume.position = Vector3(-139.11,16.56,.0)
    _volume.material_override = _air
    _volume.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    _volume.layers = 1<<17
    _volume.name = "Streulicht"
    add_child(_volume)
    var dirt := Pack.texture("res://content/vorplatz/patina.png")
    _frame = global_transform if is_inside_tree() else transform
    for m in [_shell,_ground,_glass,_air]:
        if m != _air:
            m.set_shader_parameter("patina",dirt)
        m.set_shader_parameter("hall_inverse",_frame.affine_inverse())
    var data := Pack.new(ROOT+"halle.pack")
    statistics = data.header
    var rect: Array = statistics.sign
    _glass.set_shader_parameter("station_name",Vector4(rect[0],rect[1],rect[2],rect[3]))
    for row in statistics.surfaces:
        var mesh: ArrayMesh = forecourt.mesh(data,row) if forecourt else Props.mesh(data,LAYOUT)
        var part := _batch(mesh,row)
        part.name = row.name
        part.material_override = _glass if row.key=="glas" else (_ground if row.key=="boden" else _shell)
        # The city already casts the shadow of the complete outer shell.
        # Avoid rendering all the trusses into every directional cascade.
        part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
        if row.distance > 0.:
            part.layers = DETAIL
            part.visibility_range_end = row.distance
            part.visibility_range_end_margin = 4.
        add_child(part)
    assert(data.done())
    if forecourt:
        forecourt.seal(self,_shell,false)
    var walls := Props.wall(self)
    walls.name = "Bahnsteige"
    var safety := Props.wall(self)
    safety.name = "Bahnsteigkanten"
    # Camera queries use only layer 1. People also collide with layer 4.
    # The two door-width openings are closed by Hauptbahnhof._guard.
    safety.collision_layer = 4
    safety.collision_mask = 0
    for row in statistics.collision:
        var shape := Props.box(walls if row[7]==1 else safety,
            Vector3(row[1],row[2],row[3]),Vector3(row[4],row[5],row[6]))
        shape.name = str(row[0])+"_"+str(shape.get_index())
    # Only the small set close to the camera is ever active. Analytic light
    # on the architecture extends to the last bay, even on the fast preset.
    for z: float in [-16.67,-1.30,13.08]:
        for i in 12:
            _pool(Vector3(-72.375-14.375*i,5.08,z),false)
    for z: float in [-21.74,-9.41,5.78,20.87]:
        _pool(Vector3(-61.35,6.52,z),true)
    if _weather:
        tick(.0,Vector3.ZERO,_weather.daylight,_weather.rain)
    else:
        tick(.0,Vector3.ZERO,1.,.0)

func _pool(p: Vector3, amber: bool) -> void:
    var lamp := OmniLight3D.new()
    lamp.name = "Licht_"+str(_pools.size())
    lamp.position = p
    lamp.visible = false
    lamp.light_bake_mode = Light3D.BAKE_DISABLED
    lamp.light_color = Color("ffcd94") if amber else Color("ffe6c4")
    lamp.light_size = .41
    lamp.light_specular = .45
    lamp.omni_range = 12.6 if amber else 10.1
    lamp.omni_attenuation = 1.09
    lamp.light_volumetric_fog_energy = .41
    _pools.append(lamp)
    add_child(lamp)

func tick(_dt: float, local_player: Vector3, daylight: float, rain: float) -> void:
    var frame := global_transform if is_inside_tree() else transform
    var moved := frame != _frame
    if moved:
        _frame = frame
        for mat in [_shell,_ground,_glass,_air]:
            mat.set_shader_parameter("hall_inverse",frame.affine_inverse())
    var hours: float = _weather.hours if _weather else 20.+31./60.
    var cover: float = _weather.cover if _weather else rain
    var state := Vector4(daylight,rain,hours,cover)
    # Hands advance with the simulation. Avoid re-uploading sky and
    # position parameters once per rendered frame when time is paused.
    if moved or state != _last:
        _last = state
        var sun := Vector3(-.72,.59,.36).normalized()
        if _weather and _weather.sun:
            sun = frame.basis.transposed()*_weather.sun.global_basis.z
        for mat in [_shell,_ground,_glass,_air]:
            mat.set_shader_parameter("sky",state)
            mat.set_shader_parameter("sun",sun)
    var nose: float = _station.train.position.x if _station and _station.train else -420.
    if nose != _nose:
        _nose = nose
        _ground.set_shader_parameter("nose",nose)
    var energy := Vector3(daylight,rain,cover)
    var quality: int = _weather.quality if _weather else 2
    if energy.distance_squared_to(_lamp_state)>.000025 or local_player.distance_squared_to(_lamp_position)>.16 or quality!=_quality:
        _lamp_position = local_player
        _lamp_state = energy
        _quality = quality
        _volume.visible = local_player.x< -49. and local_player.x> -208. and absf(local_player.z)<28. \
                and local_player.y<12. and daylight>.21 and cover<.923 and quality>0
        var power := lerpf(3.12,2.24,daylight)+rain*.32
        for lamp in _pools:
            var dist := local_player.distance_squared_to(lamp.position)
            var active := dist<29.*29.
            if lamp.visible != active:
                lamp.visible = active
            if active:
                lamp.light_energy = power*(1.-smoothstep(17.*17.,29.*29.,dist))

