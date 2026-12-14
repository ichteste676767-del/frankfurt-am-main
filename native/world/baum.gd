extends Node3D
# Lokale Laubbäume, Ufergehölz und Rasen. Die editorfreien Daten entstehen
# in tools/native/baum.mjs, stadtgruen.mjs und ferngruen.mjs.
const Archive = preload("res://packed.gd")
const Props = preload("res://world/props.gd")
const Stadtgruen = preload("res://world/stadtgruen.gd")
const Ferngruen = preload("res://world/ferngruen.gd")
const DATA = "res://content/baum/"
const CELL = 48.
const FAR_CELL = 320.
const NEAR_RADIUS = 128.
const SHADOW = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
const NO_SHADOW = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

# Ein Stellplatz für beide Ansichten. Der Schatten behält denselben
# räumlichen Aufbau, auch wenn die Kamera durch eine LOD-Grenze fährt.
class Crown extends Node3D:
    var visual := MeshInstance3D.new()
    var shadow := MeshInstance3D.new()
    var mesh: Mesh:
        get: return visual.mesh
        set(value): visual.mesh=value
    var layers: int:
        get: return visual.layers
        set(value):
            visual.layers=value
            shadow.layers=value
    var cast_shadow: GeometryInstance3D.ShadowCastingSetting:
        get: return shadow.cast_shadow

    func _init() -> void:
        visual.extra_cull_margin=.57
        visual.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
        shadow.extra_cull_margin=.57
        shadow.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
        shadow.gi_mode=GeometryInstance3D.GI_MODE_DISABLED
        add_child(visual)
        add_child(shadow)

class Plant:
    var tr: Transform3D
    var style: int
    var lod: int = 3
    var size: float
    var pit: String
    var paving: Transform3D
    var paving_detail: bool
    var crossing: bool
    var item: Crown
    var far_key: Vector3i
    var far_slot: int

    func guard_scale() -> float:
        return tr.basis.x.length()/paving.basis.x.length()

class Batch:
    var mesh: MultiMesh
    var shadow: MultiMesh
    var used: int
    var plants: Array[Plant] = []

var _textures: Dictionary
var _materials: Dictionary
var _shaders: Dictionary
var _meshes: Dictionary
var _cells: Dictionary
var _active: Dictionary
var _far: Dictionary
var _bushes: Array[Batch] = []
var _pits: Dictionary
var _reserve: Array[Crown] = []
var _last := Vector3.INF
var _weather := Vector2(-1.,-1.)
var _sun: DirectionalLight3D
var _sunlight := Vector4.ZERO
var _leaf_materials: Array[ShaderMaterial] = []
var _cross_materials: Array[ShaderMaterial] = []
var _cross_eye:=Vector3.INF
var _ground_slot: Dictionary[Plant,int] = {}
var _levels := [0,0,0]
var _stadtgruen := Stadtgruen.new()
var _ferngruen := Ferngruen.new()
var stats: Dictionary

func _texture(file: String) -> Texture2D:
    if not _textures.has(file):
        _textures[file] = Archive.texture(DATA+file)
    return _textures[file]

func _program(key: String) -> Shader:
    if not _shaders.has(key):
        var path:="laub" if key in ["blatt","wechsel"] else key
        var source := FileAccess.get_file_as_string("res://world/baum_"+path+".gdshader")
        var wind := FileAccess.get_file_as_string("res://world/baum_wind.gdshaderinc")
        # Bei den freistehenden Blättern steckt der Umriss im Netz.
        # Die deckenden Dreiecke benötigen im Tiefenpass keine Textur.
        if key=="blatt":
            wind="#define BAUM_KONTUR\n"+wind
        elif key=="wechsel":
            wind="#define BAUM_WECHSEL\n"+wind
        var shader := Shader.new()
        shader.code = source.replace("// BAUM_WIND",wind)
        _shaders[key] = shader
    return _shaders[key]

func _material(key: String, species: String, transition := false, crossing:=false) -> ShaderMaterial:
    var code := key+species if key in ["leaves","bark","schatten"] else key
    if transition:
        code += "_nah"
    if crossing:
        code += "_wechsel"
    if _materials.has(code):
        return _materials[code]
    var m := ShaderMaterial.new()
    if key == "bark":
        m.shader = _program("rinde")
        m.set_shader_parameter("bark",_texture("bark_"+species+".jpg"))
        m.set_shader_parameter("bark_normal",_texture("bark_"+species+"_nor.jpg"))
        m.set_shader_parameter("mature",_texture("alt.jpg"))
        m.set_shader_parameter("plane",species=="platane")
        m.set_shader_parameter("gain",{"platane":.925,"linde":.73,"kastanie":1.18,"ahorn":1.07}[species])
    elif key == "schatten":
        m.shader=preload("res://world/laubzeit_schatten.gdshader")
        m.set_shader_parameter("leaves",_texture("leaf_"+species+".png"))
    elif key == "soil":
        m.shader = _program("mulch")
        m.set_shader_parameter("gravel",_texture("kies.jpg"))
    elif key == "rost":
        m.shader=preload("res://world/stadtgruen_rost.gdshader")
        m.set_shader_parameter("gravel",_texture("kies.jpg"))
        m.set_shader_parameter("leaves",_texture("hero_leaves.jpg"))
    elif key in ["iron","grass","stone","meadow"]:
        m.shader = _program("boden")
        m.set_shader_parameter("gravel",_texture("kies.jpg"))
        m.set_shader_parameter("iron",key=="iron")
        m.set_shader_parameter("stone",key=="stone")
        m.set_shader_parameter("meadow",key=="meadow")
        if key in ["grass","meadow"]:
            _stadtgruen.flexible.append(m)
    else:
        if crossing:
            m.shader=_program("wechsel")
            m.set_shader_parameter("outer",key=="leaves")
            _cross_materials.append(m)
        else:
            m.shader = _program("blatt" if key in ["blades","fall"] else "laub")
        var path := "hero_leaves.jpg"
        if key == "leaves":
            path = "leaf_"+species+".png"
        elif key == "sprigs":
            path = "hero_sprigs.png"
        m.set_shader_parameter("leaves",_texture(path))
        m.set_shader_parameter("fallen",key=="fall")
        if transition:
            m.set_shader_parameter("morph_unit",Vector2(1./480.,1./160.) if key=="sprigs" else Vector2.ONE/800.)
        m.set_shader_parameter("coverage",.436 if key=="sprigs" else .459)
        m.set_shader_parameter("gain",{"leaves":1.34,"sprigs":1.433,"blades":1.47,"fall":1.}[key])
    _materials[code] = m
    return m

# Stamm, Äste und die durchbrochenen Blattgruppen der räumlichen
# Mittelstufe gemeinsam in nur einem Zeichenvorgang pro Lichtkaskade.
# Die Nullinsel ist im Atlas frei und markiert deckendes Holz.
func _shadow(key: String,species: String,wood: Array,leaves: Array) -> void:
    var a: Array=[]
    a.resize(Mesh.ARRAY_MAX)
    var trunk: PackedVector3Array=wood[Mesh.ARRAY_VERTEX]
    var uv:=PackedVector2Array()
    uv.resize(trunk.size())
    var indices: PackedInt32Array=leaves[Mesh.ARRAY_INDEX].duplicate()
    for i in indices.size():
        indices[i]+=trunk.size()
    a[Mesh.ARRAY_VERTEX]=trunk+leaves[Mesh.ARRAY_VERTEX]
    a[Mesh.ARRAY_NORMAL]=wood[Mesh.ARRAY_NORMAL]+leaves[Mesh.ARRAY_NORMAL]
    a[Mesh.ARRAY_TEX_UV]=uv+leaves[Mesh.ARRAY_TEX_UV]
    a[Mesh.ARRAY_INDEX]=wood[Mesh.ARRAY_INDEX]+indices
    var shadow:=ArrayMesh.new()
    shadow.resource_name=key.trim_suffix("_2")+"_schatten"
    shadow.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,a)
    shadow.surface_set_material(0,_material("schatten",species))
    _meshes[shadow.resource_name]=shadow

func _geometry(data: Archive, moves: Dictionary) -> void:
    var triangles := 0
    var vertices := 0
    var crossover: ArrayMesh
    for model in data.header.meshes:
        var mesh := ArrayMesh.new()
        mesh.resource_name = model.key
        # Die beiden Stufen folgen im Archiv unmittelbar aufeinander.
        # Nur im schmalen Übergangsbereich beide Sätze Blattgruppen binden.
        if model.key.begins_with("tree") and model.key.ends_with("_1"):
            crossover=ArrayMesh.new()
            crossover.resource_name=model.key.trim_suffix("_1")+"_wechsel"
        var distant:=ArrayMesh.new() if model.key.begins_with("bed") else null
        var wood: Array
        var targets: Dictionary=moves.get(model.key,{})
        for part in model.parts:
            var a := []
            a.resize(Mesh.ARRAY_MAX)
            a[Mesh.ARRAY_VERTEX] = data.next()
            a[Mesh.ARRAY_NORMAL] = data.next()
            a[Mesh.ARRAY_TEX_UV] = data.next()
            a[Mesh.ARRAY_COLOR] = data.next()
            a[Mesh.ARRAY_INDEX] = data.next()
            var index := mesh.get_surface_count()
            var morph: bool=targets.has(part.key) and targets[part.key].size()==4*part.n
            var flags:=0
            if morph:
                a[Mesh.ARRAY_CUSTOM0]=targets[part.key]
                flags=Mesh.ARRAY_CUSTOM_RGBA8_UNORM << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT
            mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,a,[],{},flags)
            var material:=_material(part.key,model.name,morph)
            mesh.surface_set_material(index,material)
            if model.key=="rost":
                var grid:=preload("res://world/laubzeit_rost.gd").mesh(a,material)
                if grid:
                    _meshes[grid.resource_name]=grid
            if model.key.begins_with("tree") and model.key.ends_with("_2"):
                if part.key=="bark":
                    wood=a
                elif part.key=="leaves":
                    _shadow(model.key,model.name,wood,a)
            if crossover and (model.key.ends_with("_1") or part.key=="leaves"):
                var middle:=crossover.get_surface_count()
                crossover.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,a)
                var mat:=material if part.key=="bark" else _material(part.key,model.name,false,true)
                crossover.surface_set_material(middle,mat)
            # Das Gras ist ab 75 m bereits vollständig im Boden. Die
            # Einfassung und das Falllaub bleiben auf größere Distanz.
            if distant and part.key!="meadow":
                distant.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,a)
                distant.surface_set_material(distant.get_surface_count()-1,material)
            triangles += int(part.count)
            vertices += int(part.n)
        _meshes[model.key] = mesh
        if crossover and model.key.ends_with("_2"):
            assert(crossover.get_surface_count()==3)
            _meshes[crossover.resource_name]=crossover
            crossover=null
        if distant:
            _meshes[model.key+"_fern"]=distant
    stats.vertices = stats.get("vertices",0)+vertices
    stats.triangles = stats.get("triangles",0)+triangles

func _multi(key: String, count: int, shadow: bool, far := .0, tile:=Vector3i.ZERO) -> MultiMesh:
    var item := MultiMeshInstance3D.new()
    var batch := MultiMesh.new()
    batch.transform_format = MultiMesh.TRANSFORM_3D
    batch.use_custom_data = key in ["rost","rost_schatten","ferngruen"]
    batch.mesh = _meshes[key]
    batch.instance_count = count
    item.multimesh = batch
    item.extra_cull_margin = .54
    item.cast_shadow = SHADOW if shadow else NO_SHADOW
    if key in ["rost","rost_schatten"]:
        item.layers=Stadtgruen.Detail
        if key=="rost_schatten":
            item.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
            item.gi_mode=GeometryInstance3D.GI_MODE_DISABLED
    elif key=="ferngruen":
        _ferngruen.bound(item,tile.x,tile.y)
    if far > .0:
        item.visibility_range_end = far
        item.visibility_range_end_margin = minf(47.,far*.085)
    add_child(item)
    return batch

func _place_far(mesh: MultiMesh, index: int, t: Plant) -> void:
    mesh.set_instance_transform(index,t.tr)
    if _ferngruen.enabled:
        mesh.set_instance_custom_data(index,_ferngruen.forms[t.style])

# Sichtbare Kronen belegen den vorderen Teil des Puffers. Bei einem
# LOD-Wechsel tauschen nur zwei Bäume den Platz, auch im dichten Stadtwald.
func _far_visibility(t: Plant, enabled: bool) -> void:
    var b: Batch = _far[t.far_key]
    var slot := b.used if enabled else b.used-1
    var other := b.plants[slot]
    other.far_slot = t.far_slot
    b.plants[t.far_slot] = other
    t.far_slot = slot
    b.plants[slot] = t
    if enabled:
        _place_far(b.mesh,slot,t)
        b.used += 1
    else:
        if other != t:
            _place_far(b.mesh,other.far_slot,other)
        b.used -= 1
    b.mesh.visible_instance_count = b.used

func _places() -> void:
    var data := Archive.new(DATA+"standorte.bin")
    var h := data.header
    assert(h.version == 1)
    var points: PackedVector4Array = data.next()
    var properties: PackedVector4Array = data.next()
    var bodies := {}
    var trunks: Dictionary[Vector2,CylinderShape3D]={}
    var colliders := 0
    var beds := {}
    for bed in h.get("beds",[]):
        beds[int(bed[0])] = bed
    assert(points.size() == int(h.trees+h.shrubs))
    var original_count:=points.size()
    _ferngruen.fringe(self,points,properties)
    var span:=Ferngruen.CELL if _ferngruen.enabled else FAR_CELL
    for i in points.size():
        var p := points[i]
        var q := properties[i]
        var t := Plant.new()
        var at := Vector3(p.x,0.,p.y)
        var basis := Basis(Vector3.UP,p.z).scaled_local(Vector3(p.w,q.x,p.w))
        t.tr = Transform3D(basis,at)
        t.style = int(q.y)
        t.size = clampf((p.w+q.x)*.5,.75,1.25)
        var index := Vector2i(floori(p.x/CELL),floori(p.y/CELL))
        if not _cells.has(index):
            _cells[index] = []
        _cells[index].append(t)
        if q.z <= .0:
            t.pit = ""
            continue
        t.pit = "pit" if q.w < .5 else "soil"
        t.paving = t.tr
        var street_tree: int=_stadtgruen.pruned.get(Vector2(p.x,p.y),-1) if i<original_count else -1
        if street_tree>=0:
            t.style=street_tree
            t.pit="rost"
            t.paving=Transform3D(Basis(Vector3.UP,p.z).scaled_local(Vector3(p.w,1.,p.w)),at)
            # Die äußere Scheibe folgt dem Pflaster, der Bügel dem
            # vorhandenen Stammradius, auch an den schmalen Ost-Reihen.
            var width:=minf(p.w,q.z/.391)
            var height:=clampf(q.x,.93,1.12)
            t.tr.basis=Basis(Vector3.UP,p.z).scaled_local(Vector3(width,height,width))
            t.size=clampf((width+height)*.5,.75,1.25)
        elif i<original_count and beds.has(i):
            var bed: Array = beds[i]
            t.pit = "bed%d"%int(bed[3])
            t.paving = Transform3D(Basis(Vector3.UP,bed[1]).scaled_local(Vector3(bed[2],1.,1.)),at)
        var k := Vector3i(floori(p.x/span),floori(p.y/span),0 if _ferngruen.enabled else t.style)
        t.far_key = k
        if not _far.has(k):
            _far[k] = Batch.new()
        _far[k].plants.append(t)
        if i>=original_count or (at.z<1224. and (at.x< -1122. or at.x>1232. or at.z< -957. or at.z>1216.)):
            continue
        # Der Wurzelanlauf ist niedriger als der Fuß des Spielers. Die
        # aufrechte Kollisionsform nutzt den Radius auf Brusthöhe.
        if not bodies.has(index):
            bodies[index] = StaticBody3D.new()
            bodies[index].collision_layer=1
            bodies[index].collision_mask=1
        var dims:=Vector2(q.z,minf(3.35,2.93*q.x))
        var trunk:=trunks.get(dims) as CylinderShape3D
        if not trunk:
            trunk=CylinderShape3D.new()
            trunk.radius=dims.x
            trunk.height=dims.y
            trunks[dims]=trunk
        Props.shape(bodies[index],trunk,at+Vector3.UP*(trunk.height*.5-.035))
        colliders += 1
    # Insert each completed compound into Jolt once, in survey order.
    for cell: StaticBody3D in bodies.values():
        add_child(cell)
    for k: Vector3i in _far:
        var b: Batch = _far[k]
        if _ferngruen.enabled:
            b.mesh = _multi("ferngruen",b.plants.size(),false,.0,k)
        else:
            b.mesh = _multi("tree%d_3"%k.z,b.plants.size(),false,380. if k.y>=4 else 610.)
            b.mesh.custom_aabb = AABB(Vector3(k.x*FAR_CELL-10.,-1.,k.y*FAR_CELL-10.),Vector3(FAR_CELL+20.,29.,FAR_CELL+20.))
        b.used = b.plants.size()
        for i in b.used:
            b.plants[i].far_slot = i
            _place_far(b.mesh,i,b.plants[i])
        b.mesh.visible_instance_count = b.used
    for i in 9:
        var b := Batch.new()
        b.mesh = _multi("bush%d_%d"%[floori(i/3.),i%3],32,i%3<2)
        b.mesh.visible_instance_count = 0
        _bushes.append(b)
    for key in ["soil","pit","bed0","bed1","bed0_fern","bed1_fern","rost"]:
        if not _meshes.has(key):
            continue
        var b := Batch.new()
        if key=="rost" and _meshes.has("rost_schatten"):
            b.shadow=_multi("rost_schatten",32,true)
            b.shadow.visible_instance_count=0
        b.mesh = _multi(key,32,key=="rost" and not b.shadow)
        b.mesh.visible_instance_count = 0
        _pits[key] = b
    var grass_count := 0
    for field in h.fields:
        var buffer: PackedFloat32Array = data.next()
        var count := floori(buffer.size()/12.)
        var blades := _multi("grass%d"%int(field[0]),count,false,44.)
        blades.buffer = buffer
        var x := floorf(field[1]/16.)*16.
        var z := floorf(field[2]/16.)*16.
        blades.custom_aabb = AABB(Vector3(x-1.,-.12,z-1.),Vector3(18.,.85,18.))
        grass_count += count
    assert(data.done())
    stats.trees = int(h.trees)+points.size()-original_count
    stats.shrubs = int(h.shrubs)
    stats.colliders = colliders
    stats.grass = grass_count
    stats.beds = beds.size()
    stats.far_groups = _far.size()
    stats.lod = _levels
    stats.close_shrubs = 0

# Die entpackten Mesharchive vor dem Aufbau der Kollisionskörper freigeben.
func _load_models() -> void:
    # Vorberechnete Mips für Borke, Blattwerk und Baumscheiben. Fehlt
    # das Archiv, lädt _texture dieselben unkomprimierten Quellbilder.
    if FileAccess.file_exists(DATA+"kronen.ffm7"):
        _textures=preload("res://kneipe/bc7.gd").read(DATA+"kronen.ffm7")
        stats.kronentexturen=_textures.size()
    var data:=Archive.new(DATA+"wuchs.bin")
    assert(data.header.version==1)
    var green: Archive
    if FileAccess.file_exists(Stadtgruen.FILE):
        green=Archive.new(Stadtgruen.FILE)
        if green.header.get("version",0)!=3:
            green=null
    var moves:=_stadtgruen.read_transitions(green) if green else {}
    _geometry(data,moves)
    assert(data.done())
    if green:
        _geometry(green,moves)
        _stadtgruen.setup(self,green)
    else:
        push_warning("Stadtgrün fehlt oder ist veraltet. Neu erzeugen mit node tools/native/stadtgruen.mjs")

func setup() -> void:
    var start := Time.get_ticks_msec()
    _load_models()
    _ferngruen.setup(self)
    var district:=get_parent()
    if district and "weather" in district and district.weather:
        _sun=district.weather.sun
        for mat: ShaderMaterial in _materials.values():
            if mat.shader in [_shaders.laub,_shaders.blatt,_shaders.wechsel,Stadtgruen.PlantShader]:
                _leaf_materials.append(mat)
    stats.load_ms = Time.get_ticks_msec()-start
    _places()
    stats.setup_ms = Time.get_ticks_msec()-start

func _tree(t: Plant, lod: int) -> void:
    if lod == t.lod:
        return
    if t.lod<3:
        _levels[t.lod]-=1
    if lod<3:
        _levels[lod]+=1
    if t.lod == 3 or lod == 3:
        _far_visibility(t,lod==3)
    if lod == 3:
        t.item.visible = false
        _reserve.append(t.item)
        t.item = null
    else:
        if t.item == null:
            if _reserve.is_empty():
                t.item = Crown.new()
                add_child(t.item)
            else:
                t.item = _reserve.pop_back()
            t.item.transform = t.tr
            t.item.shadow.mesh=_meshes["tree%d_schatten"%t.style]
            t.item.visible = true
        t.item.mesh = _meshes["tree%d_%d"%[t.style,lod]]
    t.crossing=false
    t.lod = lod

func _ground_group(t: Plant,level: int,detail: bool) -> Batch:
    if level==3:
        return null
    if t.pit.is_empty():
        return _bushes[3*t.style+level]
    if level<=1 or detail:
        return _pits[t.pit]
    if t.pit.begins_with("bed"):
        return _pits[t.pit+"_fern"]
    return null

func _ground_write(b: Batch,i: int) -> void:
    var t:=b.plants[i]
    b.mesh.set_instance_transform(i,t.tr if t.pit.is_empty() else t.paving)
    if b.mesh.use_custom_data:
        var sizing:=Color(t.guard_scale(),0.,0.,0.)
        b.mesh.set_instance_custom_data(i,sizing)
        if b.shadow:
            b.shadow.set_instance_transform(i,t.paving)
            b.shadow.set_instance_custom_data(i,sizing)

# Ein Standort hat höchstens eine sichtbare Bodeninstanz. Schließt sich
# eine Lücke, rückt nur die letzte Instanz nach. Ein kompletter Upload
# ist nur beim erstmaligen Wachsen des betreffenden Puffers nötig.
func _ground_move(t: Plant,old: Batch,next: Batch) -> void:
    if old:
        var i:=_ground_slot[t]
        _ground_slot.erase(t)
        var last: Plant=old.plants.pop_back()
        if last!=t:
            old.plants[i]=last
            _ground_slot[last]=i
            _ground_write(old,i)
        old.mesh.visible_instance_count=old.plants.size()
        if old.shadow:
            old.shadow.visible_instance_count=old.plants.size()
    if next:
        var count:=next.plants.size()+1
        _ground_slot[t]=count-1
        next.plants.append(t)
        if count>next.mesh.instance_count:
            next.mesh.instance_count=nearest_po2(count)
            if next.shadow:
                next.shadow.instance_count=next.mesh.instance_count
            for i in count:
                _ground_write(next,i)
        else:
            _ground_write(next,count-1)
        next.mesh.visible_instance_count=count
        if next.shadow:
            next.shadow.visible_instance_count=count

func _transition(t: Plant,level: int,detail:=false) -> void:
    var old:=_ground_group(t,t.lod,t.paving_detail)
    var next:=_ground_group(t,level,detail)
    if old!=next:
        _ground_move(t,old,next)
    t.paving_detail=detail
    if t.pit.is_empty():
        stats.close_shrubs+=int(level<3)-int(t.lod<3)
        t.lod=level
    else:
        _tree(t,level)

func _detail(cam: Vector3) -> void:
    var next := {}
    # Nur die Zellen im Schnitt der Sichtkugel mit dem Gelände prüfen.
    # Die 3 m Hysterese mit abdecken. Vom Turm ist der Schnitt leer.
    var reach := (NEAR_RADIUS+3.01)*(NEAR_RADIUS+3.01)-cam.y*cam.y
    if reach>0.:
        var radius := sqrt(reach)
        for j in range(floori((cam.z-radius)/CELL),floori((cam.z+radius)/CELL)+1):
            var dz := cam.z-clampf(cam.z,j*CELL,(j+1)*CELL)
            var width := sqrt(maxf(.0,reach-dz*dz))
            for i in range(floori((cam.x-width)/CELL),floori((cam.x+width)/CELL)+1):
                var k := Vector2i(i,j)
                if _cells.has(k):
                    next[k] = _cells[k]
    for k in _active:
        if next.has(k):
            continue
        for t: Plant in _active[k]:
            if t.lod != 3:
                _transition(t,3)
    _active = next
    for cell in _active.values():
        for t: Plant in cell:
            var d := cam.distance_to(t.tr.origin)
            if d>=NEAR_RADIUS and t.lod==3:
                continue
            var k := 3
            var detail := false
            if t.pit.is_empty():
                if d < 14.*t.size+(1.6 if t.lod==0 else .0):
                    k = 0
                elif d < 37.*t.size+(2. if t.lod==1 else .0):
                    k = 1
                elif d < 86.+(3. if t.lod==2 else .0):
                    k = 2
            else:
                if d < 13.*t.size+(1.7 if t.lod==0 else .0):
                    k = 0
                elif d < 42.*t.size+(2. if t.lod==1 else .0):
                    k = 1
                elif d < NEAR_RADIUS+(3. if t.lod==2 else .0):
                    k = 2
                if (d<81. or t.paving_detail) and (t.pit=="rost" or t.pit.begins_with("bed")):
                    detail=d<81.+(3. if t.paving_detail else .0)
            if k!=t.lod or detail!=t.paving_detail:
                _transition(t,k,detail)
            if k==1 and not t.pit.is_empty():
                var crossing:=d>(29.5 if t.crossing else 30.5)*t.size
                if crossing!=t.crossing:
                    t.crossing=crossing
                    t.item.mesh=_meshes["tree%d_wechsel"%t.style if crossing else "tree%d_1"%t.style]

func tick(_dt: float, camera_position: Vector3, player_position: Vector3, rain_0_1: float, daylight_0_1: float) -> void:
    _stadtgruen.tick(camera_position,player_position)
    if _sun:
        if _ferngruen.enabled:
            _ferngruen.tower_shadows(_sun)
        # Auch mittags bei konstantem Tageslicht wandert die Sonne.
        var axis:=_sun.global_basis.z
        var direct:=smoothstep(.35,3.8,_sun.light_energy)*daylight_0_1 if _sun.visible else .0
        var light:=Vector4(axis.x,axis.y,axis.z,direct)
        if _sunlight.distance_squared_to(light)>.000004:
            for mat in _leaf_materials:
                mat.set_shader_parameter("leaf_sun",light)
            _sunlight=light
    var weather := Vector2(rain_0_1,daylight_0_1)
    if _weather.distance_squared_to(weather)>.000004:
        for mat: ShaderMaterial in _materials.values():
            mat.set_shader_parameter("rain",rain_0_1)
            mat.set_shader_parameter("daylight",daylight_0_1)
        _weather = weather
    if _last.distance_squared_to(camera_position) > 1.21:
        _last = camera_position
        _detail(camera_position)
    # Der Hauptblick entscheidet auch für die Spiegel- und Schattenkameras.
    # Nur die fünf Übergangsmaterialien benötigen die fortlaufende Position.
    if _levels[1]>0 and _cross_eye.distance_squared_to(camera_position)>.000001:
        for mat in _cross_materials:
            mat.set_shader_parameter("standpoint",camera_position)
        _cross_eye=camera_position
