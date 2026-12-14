extends Node3D
const Packed = preload("res://packed.gd")
const Props = preload("res://world/props.gd")
const DIR := "res://content/strasse/"
const PLAZA := "res://content/platz/"
const CELL := 68.
const WHITE := Color(1.,.844,.63)
const WARM := Color(1.,.726,.433)
const SHAPES := {
    "str":[.096,2.4], "weg":[.118,2.36], "gas":[.147,3.], "ampel":[.13,2.6], "mast":[.128,3.], "licht":[.138,3.],
    "korb":[.25,1.04], "poller":[.11,.88], "bank":[2.155,.917,.665], "beet":[1.68,.735,.624],
    "rad":[1.851,1.034,.594], "buegel":[.852,.81,.099], "kasten":[.525,1.12,.431], "plan":[.96,2.093,.138]
}
var batches := {}
var cells := {}
var lamps: Array[OmniLight3D] = []
var points := {}
var mats := {}
var solid := ShaderMaterial.new()
var glow := ShaderMaterial.new()
var shade := ShaderMaterial.new()
var kultur := ShaderMaterial.new()
var lettering := ShaderMaterial.new()
var prev := Vector3.INF
var elapsed := 0.
var previous_weather := Vector3.INF
var photocell := .0
var last_light := -1.
var count := 0
var drawn := 0

func _material(key: String) -> ShaderMaterial:
    if key in mats:
        return mats[key]
    var folder := DIR if key in ["kasten","gas"] else PLAZA
    var m := ShaderMaterial.new()
    m.shader = preload("res://world/platz_scan.gdshader")
    m.set_shader_parameter("leaves",key=="laub")
    m.set_shader_parameter("pigment",Packed.texture(folder+key+".webp"))
    m.set_shader_parameter("finish",Packed.texture(folder+key+"_p.webp"))
    mats[key] = m
    return m

func _add_model(key: String, mesh: ArrayMesh, mat: Material, start: float, end: float, cast: bool) -> void:
    var mm := MultiMesh.new()
    mm.transform_format = MultiMesh.TRANSFORM_3D
    mm.use_custom_data = true
    mm.mesh = mesh
    var node := MultiMeshInstance3D.new()
    node.name = key
    node.multimesh = mm
    node.material_override = mat
    node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if cast else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    node.visible = false
    add_child(node)
    if not batches.has(key):
        batches[key] = []
    batches[key].append({"node":node,"mm":mm,"near":start*start,"far":end*end,"list":[]})

func _cell(p: Vector3) -> Vector2i:
    return Vector2i(floori(p.x/CELL),floori(p.z/CELL))

func _instance(key: String,t: Transform3D,custom := Color()) -> void:
    var c := _cell(t.origin)
    if not cells.has(c):
        cells[c] = []
    cells[c].append([batches[key],t,custom])

func _build(body: StaticBody3D, p: Dictionary, shapes: Dictionary) -> void:
    var key: String = p.kind
    var at := Vector3(p.x,0.,p.z)
    var t := Transform3D(Basis(Vector3.UP,p.yaw),at)
    var c := Color(0.,0.,p.variant if key=="ampel" else 0.,1.)
    if p.has("uv"):
        c.r = p.uv[0]
        c.g = p.uv[1]
    var size: Array = SHAPES[key]
    var w: float = size[0]
    var h: float = size[1]
    var d: float = size[2] if size.size()>2 else w*2.
    var round_post := size.size()==2
    # Each immovable object keeps its own instance, name, pose and query ID.
    # Equal survey dimensions share immutable geometry within this street set.
    if not shapes.has(key):
        if round_post:
            var cyl := CylinderShape3D.new()
            cyl.radius = w
            cyl.height = h
            shapes[key] = cyl
        else:
            var box := BoxShape3D.new()
            box.size = Vector3(w,h,d)
            shapes[key] = box
    Props.shape(body,shapes[key],at+Vector3.UP*h*.5,0. if round_post else p.yaw)
    if round_post:
        w *= 2.
    var shade_scale := Vector3(w*1.53+.47,1.,d*1.43+.58)
    _instance("schatten",t.scaled_local(shade_scale),Color(0,0,0,.49 if key!="rad" else .28))
    match key:
        "rad":
            key += str(int(p.variant))
        "beet":
            t = t.scaled_local(Vector3(1.,.992+p.seed*.18,1.))
        "kasten":
            if p.seed>.58:
                _instance("plakat",t)
        "weg":
            var y := 2.827
            for b in p.blades:
                _instance("blatt",Transform3D(Basis(Vector3.UP,b.a),at+Vector3.UP*y),Color(b.uv[0],b.uv[1],0.,1.))
                y -= .281
        "mast","gas","licht":
            var warm := key=="gas"
            var tint := WARM if warm else WHITE
            var bulb := t*Vector3(0,6.724,1.807) if key=="mast" else at+Vector3.UP*(3.32 if warm else 5.029)
            if warm:
                _instance("glas",t)
            _instance("schein",Transform3D(Basis.IDENTITY,bulb),Color(tint.r,tint.g,tint.b,1.86 if warm else 2.44))
            var cell := _cell(bulb)
            if not points.has(cell):
                points[cell] = []
            points[cell].append([bulb-Vector3.UP*.28,tint,bulb.y*2.15,bulb.y*.567])
    _instance(key,t,c)

func setup() -> void:
    solid.shader = preload("res://world/strasse.gdshader")
    solid.set_shader_parameter("druck",Packed.texture(DIR+"druck.png"))
    solid.set_shader_parameter("patina",Packed.texture(PLAZA+"patina.webp"))
    glow.shader = preload("res://world/strasse_licht.gdshader")
    shade.shader = preload("res://world/strasse_schatten.gdshader")
    var area := Packed.new(DIR+"raum.area")
    for s in area.header.surfaces:
        var key: String = s.key
        var mat := _material(key) if s.get("scan",false) else solid
        if key=="schatten":
            mat = shade
        elif key=="schein":
            mat = glow
        _add_model(key,Props.mesh(area,s),mat,s.limit,s.distance,s.cast)
    assert(area.done())
    # Same PBR scans as the neighbouring plaza. Share the authored assets.
    var stock := Packed.new(PLAZA+"mobiliar.area")
    for s in stock.header.surfaces:
        if s.id not in ["bank","kasten","laub"]:
            break
        _add_model("bank" if s.id=="bank" else "beet",Props.mesh(stock,s),_material(s.key),0.,78.,true)
    # Jolt rebuilds a live compound when a shape is appended. Keep exactly
    # the surveyed order, and enter the physics space just once, complete.
    var body := StaticBody3D.new()
    body.collision_layer = 1
    body.collision_mask = 1
    var shapes: Dictionary={}
    for p in area.header.items:
        _build(body,p,shapes)
        count += 1
    for p in Packed.new("res://content/boden/wald.bin").header.items:
        _build(body,p,shapes)
    add_child(body)
    # Alle Anbauten sitzen über Kopfhöhe oder direkt auf bestehenden
    # Masten. Sie teilen deren Standort und benötigen keine neue Kollision.
    kultur.shader = preload("res://world/strassenleben.gdshader")
    if FileAccess.file_exists(DIR+"kultur.area"):
        var mounts := Packed.new(DIR+"kultur.area")
        kultur.set_shader_parameter("atlas",Packed.texture(DIR+"kultur.png"))
        for s in mounts.header.surfaces:
            _add_model(s.key,Props.mesh(mounts,s),kultur,s.limit,s.distance,s.cast)
        assert(mounts.done())
        for p in mounts.header.mounts:
            var t := Transform3D(Basis(Vector3.UP,p[3]),Vector3(p[1],0.,p[2]))
            _instance(p[0],t,Color(p[4],p[5],0.,1.))
    _install_lettering()
    for i in 10:
        var lamp := OmniLight3D.new()
        lamp.visible = false
        lamp.omni_attenuation = 1.29
        lamp.light_specular = .85
        lamp.light_volumetric_fog_energy = .41
        lamp.light_bake_mode = Light3D.BAKE_DISABLED
        lamps.append(lamp)
        add_child(lamp)

func _install_lettering() -> void:
    if not FileAccess.file_exists(DIR+"schrift.area"):
        return
    var signs:=Packed.new(DIR+"schrift.area")
    lettering.shader=preload("res://world/leuchtreklame.gdshader")
    lettering.set_shader_parameter("sheet",Packed.texture(DIR+"schrift.png"))
    for surface in signs.header.surfaces:
        _add_model(surface.key,Props.mesh(signs,surface),lettering,surface.limit,surface.distance,surface.cast)
    assert(signs.done())
    var district:=get_parent()
    for row in signs.header.mounts:
        var wall:=Vector3(row[0],4.22,row[1])
        var basis:=Basis(Vector3.UP,row[2])
        var scale_factor: float=row[4]
        var t:=Transform3D(basis.scaled(Vector3.ONE*scale_factor),wall)
        _instance("reklame",t,Color(row[3]/16.,0.,0.,1.))
        if "street_glass" in district and district.street_glass.field:
            # Bounce from the sign onto its own wall, using the existing
            # bounded spot pool and never adding a light per mesh.
            var hue: Color=[Color("ff643f"),Color("ffb769"),Color("ff6c48"),Color("ffbd69"),
                Color("46d8cf"),Color("ffdfaf"),Color("ffb962"),Color("6bbdff"),
                Color("ff174a"),Color("ff2ba6"),Color("fc2041"),Color("ff4976"),
                Color("ff3122"),Color("b56cff"),Color("ff1e3c"),Color("44caff")][int(row[3])]
            district.street_glass.add_source(t*Vector3(0.,2.34,1.44),(-basis.z-Vector3.UP*.54).normalized(),hue,1.22)

# A narrow list per prototype keeps the same draw count across grid borders.
# Geometry is static between camera movements. Culling does not affect physics.
func _refresh(cam: Vector3) -> void:
    var ct := _cell(cam)
    for j in range(-3,4):
        for i in range(-3,4):
            for row in cells.get(ct+Vector2i(i,j),[]):
                var t: Transform3D = row[1]
                var dist := t.origin.distance_squared_to(cam)
                for b in row[0]:
                    if dist>=b.near and dist<b.far:
                        b.list.append(row)
    drawn = 0
    for group in batches.values():
        for b in group:
            var mm: MultiMesh = b.mm
            var n: int = b.list.size()
            b.node.visible = n>0
            if n==0:
                continue
            if mm.instance_count<n:
                mm.instance_count = maxi(4,ceili(n*1.25))
            for j in n:
                var row: Array = b.list[j]
                mm.set_instance_transform(j,row[1])
                mm.set_instance_custom_data(j,row[2])
            mm.visible_instance_count = n
            drawn += 1
            b.list.clear()

func _lights(cam: Vector3,amount: float) -> void:
    var near := []
    if amount>.001:
        var ct := _cell(cam)
        for j in range(-1,2):
            for i in range(-1,2):
                for p in points.get(ct+Vector2i(i,j),[]):
                    var dist := cam.distance_squared_to(p[0])
                    if dist<66.*66.:
                        near.append([dist,p])
    near.sort_custom(func(a,b):return a[0]<b[0])
    var limit := float(near[10][0]) if near.size()>10 else 66.*66.
    for i in lamps.size():
        var lamp := lamps[i]
        lamp.visible = i<near.size()
        if not lamp.visible:
            continue
        var p: Array = near[i][1]
        lamp.position = p[0]
        lamp.light_color = p[1]
        lamp.omni_range = p[2]
        lamp.light_energy = p[3]*1.47*amount*(1.-smoothstep(limit*.45,limit,near[i][0]))

func tick(dt: float,cam: Vector3,_player: Vector3,rain: float,daylight: float) -> void:
    elapsed = fposmod(elapsed+dt,44.)
    solid.set_shader_parameter("phase",elapsed)
    var night := maxf(photocell,1.-smoothstep(.07,.88,daylight))
    if previous_weather!=Vector3(rain,daylight,night):
        previous_weather = Vector3(rain,daylight,night)
        solid.set_shader_parameter("night",night)
        solid.set_shader_parameter("wet",rain)
        if lettering.shader:
            lettering.set_shader_parameter("illumination",night)
        kultur.set_shader_parameter("rain",rain)
        kultur.set_shader_parameter("daylight",daylight)
        glow.set_shader_parameter("amount",night*(1.+rain*.75))
        for m in mats.values():
            m.set_shader_parameter("wet",rain)
    var moved := prev.distance_squared_to(cam)>1.77
    if moved:
        prev = cam
        _refresh(cam)
    if moved or absf(last_light-night)>.002:
        last_light = night
        _lights(cam,night)
