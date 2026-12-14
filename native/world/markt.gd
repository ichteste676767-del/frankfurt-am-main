extends Node3D
const Pack = preload("res://packed.gd")
const Props = preload("res://world/props.gd")
const DIR := "res://content/markt/"
var mats: Dictionary
var lights: Array[OmniLight3D]
var data: Dictionary
var _prev := Vector2(-1.,-1.)

func setup() -> void:
    data = JSON.parse_string(FileAccess.get_file_as_string(DIR+"market.json"))
    for id in data.zones:
        Props.build(self,DIR+id+".area",_mat)
    var body := Props.wall(self)
    for row in data.solids:
        var s := CylinderShape3D.new()
        s.radius = row[2]
        s.height = 1.15 if row[2]>.5 else .816
        Props.shape(body,s,Vector3(row[0],s.height*.5,row[1]))
    for r in data.parasols:
        var s := CylinderShape3D.new()
        s.radius = r[2]
        s.height = minf(.21,r[4]-r[3])
        Props.shape(body,s,Vector3(r[0],r[3]+.276,r[1]))
    for row in data.lamps:
        var lamp := OmniLight3D.new()
        lamp.position = Vector3(row.hx,row.hy,row.hz)
        lamp.light_color = Color(.996,.715,.407)
        lamp.light_energy = .0
        lamp.omni_range = row.range
        lamp.omni_attenuation = 1.61
        lamp.distance_fade_enabled = true
        lamp.distance_fade_begin = 28.
        lamp.distance_fade_length = 12.
        lamp.light_bake_mode = Light3D.BAKE_DISABLED
        lamp.light_specular = .45
        lamp.set_meta("power",row.power*.0695)
        add_child(lamp)
        lights.append(lamp)

func _mat(s: Dictionary) -> Material:
    var k: String = s.key
    if mats.has(k):
        return mats[k]
    if k == "glass" or k == "jets":
        var glass := StandardMaterial3D.new()
        glass.albedo_color = Color(.77,.922,.957,.47 if k == "jets" else .28)
        glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
        glass.metallic = .184
        glass.roughness = .065
        glass.cull_mode = BaseMaterial3D.CULL_DISABLED
        glass.metallic_specular = .82
        mats[k] = glass
        return glass
    var m := ShaderMaterial.new()
    m.shader = preload("res://world/markt.gdshader")
    m.set_shader_parameter("quarter",k=="huhn")
    m.set_shader_parameter("flutter",k=="flag")
    if k == "flag" and mats.has("roemer"):
        m.set_shader_parameter("signs",mats.roemer.get_shader_parameter("signs"))
    else:
        m.set_shader_parameter("signs",Pack.texture(DIR+k+".png"))
    var district = get_parent()
    if district.sectors.has("landmarks"):
        var stone: Material = district.sectors.landmarks.materials.stone
        m.set_shader_parameter("stone",stone.get_shader_parameter("diffuse_map"))
        m.set_shader_parameter("stone_n",stone.get_shader_parameter("normal_map"))
    if district.sectors.has("hauser"):
        for channel in ["rooms","shops"]:
            m.set_shader_parameter(channel,district.sectors.hauser.texture_atlas(channel))
    mats[k] = m
    return m

func tick(_dt: float,cam: Vector3,_player: Vector3,rain: float,daylight: float) -> void:
    var u := Vector2(rain,daylight)
    if _prev.distance_squared_to(u) > .00001:
        _prev = u
        for mat in mats.values():
            if mat is ShaderMaterial:
                mat.set_shader_parameter("lamps",1.-daylight)
                mat.set_shader_parameter("wet",rain)
    for l in lights:
        l.visible = daylight<.87 and l.global_position.distance_squared_to(cam) < 1690.
        if l.visible:
            l.light_energy = float(l.get_meta("power")) * smoothstep(.13,.96,1.-daylight)
