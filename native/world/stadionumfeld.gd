extends RefCounted
## Matchday fixtures, local fan groups and the arc of trees along the
## approach. Loaded only with the stadium. Distances are in arena space.
const PATH="res://content/stadion/stadionumfeld"
const Packed=preload("res://packed.gd")
const Props=preload("res://world/props.gd")
const Human=preload("res://humans/human.gd")
const SURFACE=preload("res://world/stadionumfeld.gdshader")
const STONE=preload("res://world/stadionumfeld_platz.gdshader")
const TRAINING=preload("res://world/stadionumfeld_rasen.gdshader")
const SHADE="""
shader_type spatial;
render_mode unshaded,blend_mix,depth_draw_never,shadows_disabled,cull_disabled;
varying float strength;
void vertex(){strength=CUSTOM0.x;}
void fragment(){
    vec2 delta=UV*2.-1.;
    ALBEDO=vec3(.008,.006,.005);
    ALPHA=strength*exp(-4.37*dot(delta,delta))*(1.-smoothstep(41.,78.,length(VERTEX)));
}
"""
var _stream: Packed
var _atlas: Image
var _reader:=Thread.new()
var _hardware:=ShaderMaterial.new()
var _shadow:=ShaderMaterial.new()
var _paving: Array[ShaderMaterial]=[]
var _ground: Node
var _sector: Node3D
var _groups: Array=[]
var _supporters: Dictionary
var _actors: Array[Human]=[]
var _feet: MultiMesh
var _scarves: MultiMesh
var _wearers: Dictionary
var _forest: Node
var _trunks: Array=[]
var _tree_beds: Dictionary
var _previous:=Vector3.INF
var _weather:=Vector3.INF

func _read() -> void:
    _stream=Packed.new(PATH+".area")
    _atlas=Packed.image(PATH+".webp")
    Packed.prepare(_atlas)

func start() -> void:
    if _reader.start(_read,Thread.PRIORITY_LOW)!=OK:
        _read()

func finish() -> void:
    if _reader.is_started():
        _reader.wait_to_finish()

func _material(row: Dictionary) -> ShaderMaterial:
    if row.key.begins_with("Kontakt"):
        return _shadow
    if row.key.begins_with("Pflaster"):
        return _paving[0 if row.key=="Pflaster0" else 1]
    if row.key.begins_with("Training"):
        return _paving[2]
    return _hardware

func _scans(mat: ShaderMaterial,channels: Dictionary) -> void:
    for channel in channels:
        var scan: String=channels[channel]
        if _ground:
            mat.set_shader_parameter(channel,_ground._terrain.get_shader_parameter(scan))
        else:
            mat.set_shader_parameter(channel,Packed.texture("res://content/boden/"+scan+".jpg",512))

func build(owner: Node3D,cfg: Dictionary,pool: Texture2D) -> void:
    finish()
    if not _stream:
        _read()
    _sector=Node3D.new()
    _sector.name="Spieltag"
    owner.add_child(_sector)
    var district:=owner.get_parent()
    if "sectors" in district:
        _forest=district.sectors.get("baum")
        _ground=district.sectors.get("boden")
    _hardware.shader=SURFACE
    _hardware.set_shader_parameter("atlas",ImageTexture.create_from_image(_atlas))
    _atlas=null
    var ao:=Shader.new()
    ao.code=SHADE
    _shadow.shader=ao
    var pave:=ShaderMaterial.new()
    pave.shader=STONE
    _scans(pave,{"stone":"sidewalk","pores":"sidewalk_n","patina":"asphalt"})
    _paving.append(pave.duplicate(false))
    _paving.append(pave)
    _paving[0].set_shader_parameter("main_gate",true)
    var field:=ShaderMaterial.new()
    field.shader=TRAINING
    _scans(field,{"grass":"grass","blades":"grass_n"})
    _paving.append(field)
    var data:=_stream.header
    for row in data.surfaces:
        if row.key=="Fanschal":
            _scarves=MultiMesh.new()
            _scarves.transform_format=MultiMesh.TRANSFORM_3D
            _scarves.mesh=Props.mesh(_stream,row)
            _scarves.instance_count=34+data.fans.size()
            _scarves.visible_instance_count=0
            var cloth:=MultiMeshInstance3D.new()
            cloth.name="Fanschals"
            cloth.multimesh=_scarves
            cloth.material_override=_hardware
            cloth.layers=1<<15
            cloth.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
            _sector.add_child(cloth)
            continue
        var item:=MeshInstance3D.new()
        item.name=row.key
        item.mesh=Props.mesh(_stream,row)
        item.material_override=_material(row)
        item.visibility_range_end=row.distance
        item.visibility_range_end_margin=minf(12.,row.distance*.09)
        if item.material_override==_shadow:
            item.layers=1<<16
        elif row.key.begins_with("Pflaster") or row.key=="Medaillon" or row.key.begins_with("Training"):
            item.layers=1<<18
        item.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_DOUBLE_SIDED if row.shadow else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
        _sector.add_child(item)
    assert(_stream.done())
    cfg.walls.append_array(data.obstacles)
    for pos in data.lights:
        owner._fixture(Vector3(pos[0],pos[1],pos[2]),Color("ffcc92"),pos[3],pos[4])
    if _forest:
        _trunks=data.trees
        for t in _trunks:
            cfg.solids.append([t[0],t[1],t[6]])
    _groups=data.fans
    _footprints(pool)
    _stream=null

func _footprints(pool: Texture2D) -> void:
    var plane:=PlaneMesh.new()
    plane.size=Vector2(1.71,1.21)
    var mat:=StandardMaterial3D.new()
    mat.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
    mat.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
    mat.albedo_texture=pool
    mat.albedo_color=Color(0.,0.,0.,.98)
    plane.material=mat
    _feet=MultiMesh.new()
    _feet.transform_format=MultiMesh.TRANSFORM_3D
    _feet.mesh=plane
    _feet.instance_count=_groups.size()
    _feet.visible_instance_count=0
    var view:=MultiMeshInstance3D.new()
    view.multimesh=_feet
    view.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    _sector.add_child(view)

# Cluster all additional trees by mesh and range. The existing city tree
# shaders own wind and weather. Only instance transforms are stored here.
func _trees(cam: Vector3) -> void:
    var next:={}
    for t in _trunks:
        var pos:=Vector3(t[0],0.,t[1])
        var distance:=cam.distance_squared_to(pos)
        if distance>411.*411.:
            continue
        var level:=1 if distance<24.*24. else 2 if distance<84.*84. else 3
        var key:="tree%d_%d"%[int(t[5]),level]
        if not _tree_beds.has(key):
            var batch:=MultiMesh.new()
            batch.transform_format=MultiMesh.TRANSFORM_3D
            batch.mesh=_forest._meshes[key]
            var item:=MultiMeshInstance3D.new()
            item.multimesh=batch
            item.name=key
            item.extra_cull_margin=.68
            item.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF if level==3 else GeometryInstance3D.SHADOW_CASTING_SETTING_ON
            _sector.add_child(item)
            _tree_beds[key]=batch
        if not next.has(key):
            next[key]=[]
        var basis:=Basis(Vector3.UP,t[2]).scaled_local(Vector3(t[3],t[4],t[3]))
        next[key].append(Transform3D(basis,pos))
    for k in _tree_beds:
        var batch: MultiMesh=_tree_beds[k]
        var places: Array=next.get(k,[])
        if batch.instance_count<places.size():
            batch.instance_count=nearest_po2(places.size())
        for j in places.size():
            batch.set_instance_transform(j,places[j])
        batch.visible_instance_count=places.size()

# Keep the street actor's colours when the full rig switches to its
# one-piece distant mesh. Never tint other people who share this model.
func outfit(h: Human,top: Vector3,jeans: Vector3,scarf: bool) -> void:
    if h.person_id=="bau":
        return
    h.variation(top,jeans)
    var garment:=ShaderMaterial.new()
    garment.shader=preload("res://humans/fern.gdshader")
    garment.set_shader_parameter("diffuse_map",h.model.materials.far.albedo_texture)
    garment.set_shader_parameter("has_zones","_part" in h.model.info.surfaces.far.custom)
    garment.set_shader_parameter("stature",h.height)
    garment.set_shader_parameter("top_tint",top)
    garment.set_shader_parameter("bottom_tint",jeans)
    h.parts.far.material_override=garment
    if scarf:
        _wearers[h]=true

# Groups near the other four gates never cost a pose update at E1.
func _refresh(cam: Vector3) -> void:
    _previous=cam
    if _forest:
        _trees(cam)
    const CAST=["fan","studentin","tourist","student","pulli","gruen","leder","hoodie","tuch"]
    _actors.clear()
    for i in _groups.size():
        var row: Array=_groups[i]
        var pos:=Vector3(row[0],.014,row[1])
        if pos.distance_squared_to(cam)>57.*57.:
            if _supporters.has(i):
                _supporters[i].visible=false
            continue
        if not _supporters.has(i):
            var h:=Human.new()
            _sector.add_child(h)
            h.setup(CAST[(i*2+i/7)%CAST.size()],2,.932+i*.31)
            h.position=pos
            h.rotation.y=row[2]
            outfit(h,Vector3(.88,.147,.165) if i%2 else Vector3(.57,.53,.52),Vector3(.54,.55,.57),i%3!=1)
            h.play(row[3],0.,.86+.038*(i%7))
            h.seek(fmod(i*.714,h.duration()))
            _supporters[i]=h
        var person: Human=_supporters[i]
        _feet.set_instance_transform(_actors.size(),Transform3D(Basis.IDENTITY,pos+Vector3.UP*.021))
        _actors.append(person)
        person.visible=true
        person.set_detail(1 if pos.distance_squared_to(cam)<9.5*9.5 else 2)
    _feet.visible_instance_count=_actors.size()

# One instanced draw, including the walkers. Place each collar with the
# current neck position and chest rotation from that person's pose.
func scarves(crowd: Array[Human],cam: Vector3) -> void:
    var count:=0
    for people in [_actors,crowd]:
        for i in people.size():
            var h: Human=people[i]
            if not h.visible or not _wearers.has(h) or h.position.distance_squared_to(cam)>39.*39.:
                continue
            var bone: int=h.slots.Spine
            var chest: Basis=(h.matrices[bone].basis*h.model.inverse[bone].basis).orthonormalized()
            var pose:=Transform3D(chest.scaled_local(Vector3.ONE*(h.height/1.76)),h.matrices[h.slots.neck].origin)
            _scarves.set_instance_transform(count,h.transform*pose)
            count+=1
    _scarves.visible_instance_count=count

func tick(cam: Vector3,dt: float,rain: float,flood: float) -> void:
    var wet: float=_ground.retained_water() if _ground else rain
    var now:=Vector3(rain,flood,wet)
    if _weather.distance_squared_to(now)>.000007:
        _weather=now
        _hardware.set_shader_parameter("flood",flood)
        _hardware.set_shader_parameter("rain",rain)
        for slab in _paving:
            slab.set_shader_parameter("wet",wet)
            slab.set_shader_parameter("flood",flood)
    if _previous.distance_squared_to(cam)>1.96:
        _refresh(cam)
    for h in _actors:
        h.wetness=rain
        h.advance(dt)

