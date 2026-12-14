extends Node3D
const Pack = preload("res://packed.gd")
const Props = preload("res://world/props.gd")
const ROOT = "res://content/landmarks/"
const ALTSTADT = "res://content/altstadt/"
const SHADE = preload("res://world/monument.gdshader")
const SURFACES := {"stone":1,"plaster":2,"slate":3,"asphalt":4,"glass":5,"lamp":6,"water":7}
const ROUGH := {"stone":.85,"plaster":.886,"slate":.78,"asphalt":.87,"glass":.1,"paint":.625,"metal":.48}
const METAL := {"slate":.028,"paint":.088,"metal":.735,"water":.32}
var _minute := -1
var _weather: Node
var places := {}
var materials := {}
var _light := Vector2(-1.,-1.)

func setup() -> void:
    if get_parent() and "weather" in get_parent():
        _weather = get_parent().weather
    var dressed:=true
    for skin in ["beschlaege.jpg","relief.jpg","maserung.png","stuben.webp"]:
        dressed=dressed and FileAccess.file_exists(ALTSTADT+skin)
    var entries: Array = JSON.parse_string(FileAccess.get_file_as_string(ROOT+"areas.json"))
    for id in entries:
        var old_town: bool = dressed and id in ["roemer","ostzeile"] and FileAccess.file_exists(ALTSTADT+id+".area")
        var group := Props.build(self,(ALTSTADT if old_town else ROOT)+id+".area",_material,id != "oper")
        places[id] = group
        if old_town:
            _occlude(group)
        if id == "steg":
            _footbridge(group.get_meta("details").landmark)
        if id == "oper":
            for line in group.get_meta("details").landmark.get("texts",[]):
                _letter(line)

# The town hall and six taverns have solid backs. Keep the occlusion planes
# inside the buildings so a reveal, a side street and a roofline remain open.
func _occlude(group: Node3D) -> void:
    if DisplayServer.get_name()=="headless":
        return
    var vertices:=PackedVector3Array()
    var indices:=PackedInt32Array()
    for wall in group.get_meta("details").screens:
        var a:=Vector3(wall[0],wall[1],wall[2])
        var b:=Vector3(wall[3],wall[4],wall[5])
        var up:=Vector3.UP*float(wall[6])
        var i:=vertices.size()
        vertices.append_array(PackedVector3Array([a,a+up,b+up,b]))
        indices.append_array(PackedInt32Array([i,i+1,i+2,i,i+2,i+3]))
    var walls:=ArrayOccluder3D.new()
    walls.set_arrays(vertices,indices)
    var instance:=OccluderInstance3D.new()
    instance.occluder=walls
    group.add_child(instance)

func _finish(key: String) -> Material:
    var id: String="altstadt_"+key
    if materials.has(id):
        return materials[id]
    var material:=ShaderMaterial.new()
    material.shader=preload("res://altstadt/fassung.gdshader")
    material.set_shader_parameter("rough",ROUGH.get(key,.7))
    material.set_shader_parameter("metalness",METAL.get(key,.0))
    material.set_shader_parameter("surface",int(SURFACES.get(key,0)))
    if DisplayServer.get_name()=="headless":
        materials[id]=material
        return material
    material.set_shader_parameter("grain",Pack.texture(ALTSTADT+"maserung.png"))
    if key in ["stone","plaster"]:
        material.set_shader_parameter("finish",Pack.texture(ROOT+key+".jpg"))
        material.set_shader_parameter("tooling",Pack.texture(ROOT+key+"_n.jpg"))
        material.set_shader_parameter("ashlar",Pack.texture(ROOT+"stone.jpg"))
    materials[id]=material
    return material

func _material(s: Dictionary) -> Material:
    var key: String = s.key
    if s.get("altstadt",false):
        return _finish(key)
    if materials.has(key):
        return materials[key]
    var material := ShaderMaterial.new()
    if key=="beschlag":
        material.shader=preload("res://altstadt/beschlag.gdshader")
        if DisplayServer.get_name()!="headless":
            material.set_shader_parameter("finish",Pack.texture(ALTSTADT+"beschlaege.jpg"))
            material.set_shader_parameter("relief",Pack.texture(ALTSTADT+"relief.jpg"))
        materials[key]=material
        return material
    material.shader = SHADE
    var which := int(SURFACES.get(key,0))
    material.set_shader_parameter("rough",s.get("rough",ROUGH.get(key,.7)))
    material.set_shader_parameter("metalness",s.get("metal",METAL.get(key,.0)))
    if which >= 1 and which <= 4:
        material.set_shader_parameter("diffuse_map",Pack.texture(ROOT+key+".jpg"))
        material.set_shader_parameter("normal_map",Pack.texture(ROOT+key+"_n.jpg"))
    if s.get("mall",false):
        material.set_shader_parameter("tint",Vector3(s.color[0],s.color[1],s.color[2]))
        if s.glazed:
            which = 5
        elif s.glow > 0.:
            material.set_shader_parameter("neon",s.glow)
            which = 6
    elif which == 6:
        material.set_shader_parameter("neon",1.94)
    if key=="glass" and DisplayServer.get_name()!="headless" and FileAccess.file_exists(ALTSTADT+"stuben.webp"):
        material.set_shader_parameter("gaststuben",Pack.texture(ALTSTADT+"stuben.webp"))
        material.set_shader_parameter("has_gaststuben",true)
    material.set_shader_parameter("surface",which)
    materials[key] = material
    return material

func tick(_dt: float, _cam: Vector3,_player: Vector3,rain: float,daylight: float) -> void:
    if _weather and materials.has("beschlag"):
        var minute:=floori(_weather.hours*60.)%720
        if _minute!=minute:
            _minute=minute
            var h:=TAU*minute/720.
            var m:=TAU*minute/60.
            materials.beschlag.set_shader_parameter("hands",Vector4(sin(h),-cos(h),sin(m),-cos(m)))
    var now := Vector2(rain,daylight)
    if _light.distance_squared_to(now) < .00001:
        return
    _light = now
    for m in materials.values():
        m.set_shader_parameter("lamps",1.-smoothstep(.06,.94,daylight))
        m.set_shader_parameter("wetness",rain)

func _letter(line: Dictionary) -> void:
    var text := Label3D.new()
    text.text = line.text
    text.position = Vector3(line.pos[0],line.pos[1],line.pos[2])
    text.rotation.y = line.yaw
    text.modulate = Color(line.color)
    text.pixel_size = line.h/92.
    text.font_size = 82
    text.outline_size = 0
    text.shaded = true
    text.alpha_cut = Label3D.ALPHA_CUT_DISCARD
    add_child(text)

func _footbridge(meta: Dictionary) -> void:
    var root := Node3D.new()
    root.name = "Eiserner Steg"
    root.position = Vector3(meta.a[0],0.,meta.a[1])
    root.rotation.y = atan2(meta.dir[0],meta.dir[1])
    add_child(root)
    var deck := Props.wall(root)
    deck.name = "Stegfläche"
    Props.box(deck,Vector3(0.,-.162,meta.len*.5),Vector3(meta.half*2.,.44,meta.len))
    for sign_x in [-1.,1.]:
        Props.box(deck,Vector3(meta.half*sign_x,.565,meta.len*.5),Vector3(.171,1.142,meta.len))
    var locks := BoxMesh.new()
    locks.size = Vector3(.018,.046,.041)
    var brass := StandardMaterial3D.new()
    brass.roughness = .33
    brass.metallic = .71
    brass.vertex_color_use_as_albedo = true
    locks.material = brass
    var hook := TorusMesh.new()
    hook.inner_radius = .0088
    hook.outer_radius = .0161
    hook.rings = 9
    hook.ring_segments = 5
    hook.material = brass
    var palette := [0xd6ac60ff,0xa48239ff,0xba925aff,0x9ca5aeff,0xa49d89ff,0x7d4942ff,0xa04d45ff,0x44567bff,0x37674eff,0x383634ff]
    var rng := RandomNumberGenerator.new()
    rng.seed = 6726
    for tile in 8:
        var chunk: float = (meta.s1-meta.s0)/8.
        var mid: float = meta.s0+(tile+.5)*chunk
        var transforms: Array[Transform3D] = []
        var colors: Array[Color] = []
        for sign_x in [-1.,1.]:
            for cluster in 16:
                var z := rng.randf_range(-chunk*.5,chunk*.5)
                for k in 2+int(21.*pow(rng.randf(),2.)):
                    var height := .965 if rng.randf()<.42 else rng.randf_range(.27,.905)
                    var p := Vector3((meta.half-rng.randf_range(.023,.055))*sign_x,height,z+rng.randf_range(-.37,.37))
                    var basis_at := Basis.from_euler(Vector3(rng.randf_range(-.4,.4),rng.randf_range(-.48,.48),rng.randf_range(-.22,.22)))
                    transforms.append(Transform3D(basis_at.scaled(Vector3.ONE*rng.randf_range(.78,1.24)),p))
                    colors.append(Color.hex(palette[int(pow(rng.randf(),1.42)*palette.size())%palette.size()]).srgb_to_linear())
        for mesh in [locks,hook]:
            var inst := MultiMesh.new()
            inst.transform_format = MultiMesh.TRANSFORM_3D
            inst.use_colors = true
            inst.mesh = mesh
            inst.instance_count = transforms.size()
            for j in transforms.size():
                var t := transforms[j]
                if mesh == hook:
                    t *= Transform3D(Basis(Vector3.BACK,PI*.5),Vector3(0.,.026,0.))
                inst.set_instance_transform(j,t)
                inst.set_instance_color(j,colors[j])
            var draw := MultiMeshInstance3D.new()
            draw.multimesh = inst
            draw.position.z = mid
            draw.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
            draw.visibility_range_end = 48. if mesh == locks else 22.
            draw.visibility_range_end_margin = 3.
            root.add_child(draw)
