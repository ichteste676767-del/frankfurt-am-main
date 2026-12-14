extends Node3D
## Two bounded batches for the whole scene. Shards tumble and skip, then
## stay on the street when F releases the car. No new physics bodies.
const Strike=preload("res://verkehr/blech_kontakt.gd")
const Wagen=preload("res://verkehr/wagen.gd")
const Klang=preload("res://verkehr/blech_klang.gd")
const LIMIT:=144
const CLOUDS:=44
const MAX_CARS:=4
const METAL=preload("res://verkehr/blech_splitter.gdshader")
const VAPOUR=preload("res://verkehr/blech_dunst.gdshader")

class Shard:
    var position: Vector3
    var velocity: Vector3
    var base: float
    var size: Vector3
    var rotation: Vector3
    var spin: Vector3
    var colour: Color
    var shine: float
    var spark: bool
    var settled:=false
    var life: float
    var age:=.0
    var changed:=true

class Puff:
    var position: Vector3
    var velocity: Vector3
    var tint: Color
    var size: float
    var seed: float
    var turn: float
    var life: float
    var age:=.0

class Shock:
    var car: Wagen
    var kick: Vector2
    var age:=.0

class Steam:
    var car: Wagen
    var at: Vector3
    var life: float
    var next:=.0

var pieces: Array[Shard]=[]
var puffs: Array[Puff]=[]
var jolts: Array[Shock]=[]
var steam: Array[Steam]=[]
var fragments: MultiMeshInstance3D
var clouds: MultiMeshInstance3D
var sound:=Klang.new()
var _rng:=RandomNumberGenerator.new()
var _ray:=PhysicsRayQueryParameters3D.new()
var _traffic
var _skip:=.0
var _replace:=0

func _batch(mesh: Mesh,shader: Shader,capacity: int) -> MultiMeshInstance3D:
    var mat:=ShaderMaterial.new()
    mat.shader=shader
    var node:=MultiMeshInstance3D.new()
    node.material_override=mat
    node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    node.multimesh=MultiMesh.new()
    node.multimesh.transform_format=MultiMesh.TRANSFORM_3D
    node.multimesh.use_colors=true
    node.multimesh.use_custom_data=true
    node.multimesh.mesh=mesh
    node.multimesh.instance_count=capacity
    node.multimesh.visible_instance_count=0
    node.hide()
    add_child(node)
    return node

func setup(traffic) -> void:
    _rng.seed=71293
    _traffic=traffic
    _ray.collision_mask=1
    # Slightly folded triangular flakes with two different specular faces.
    var flake:=SurfaceTool.new()
    flake.begin(Mesh.PRIMITIVE_TRIANGLES)
    for vertex: Vector3 in [Vector3(-.38,.0,-.55),Vector3(-.28,.08,.51),Vector3(.34,.0,.36),
            Vector3(.34,.0,.36),Vector3(.53,.19,-.17),Vector3(-.38,.0,-.55)]:
        flake.add_vertex(vertex)
    flake.generate_normals()
    fragments=_batch(flake.commit(),METAL,LIMIT)
    clouds=_batch(QuadMesh.new(),VAPOUR,CLOUDS)

func _exit_tree() -> void:
    sound.join()

func _shock(k: Strike) -> void:
    var w:=k.other
    if not w or w.controlled: return
    var spring: Shock
    for old in jolts:
        if old.car==w:
            spring=old
            break
    if not spring:
        if jolts.size()>=MAX_CARS:
            _tilt(jolts.pop_front().car,Vector2.ZERO)
        spring=Shock.new()
        spring.car=w
        jolts.append(spring)
    var weight:=clampf(k.speed*(2.-k.weight)*.005,.007,.097)
    spring.kick=Vector2(w.forward.dot(k.normal),-w.left.dot(k.normal))*weight
    spring.age=.0

func _tilt(w: Wagen,angle: Vector2) -> void:
    w.jolt=angle
    if _traffic and w.body and w.shown_fade!=INF:
        _traffic.fleet.show(w,_traffic.clock,w.shown_fade)

func _vapour(w: Wagen,at: Vector3,strength: float) -> void:
    if strength<11. or at.z<w.half_length-.58: return
    var boiler: Steam
    for hot in steam:
        if hot.car==w:
            boiler=hot
            break
    if not boiler:
        if steam.size()>=MAX_CARS: steam.pop_front()
        boiler=Steam.new()
        boiler.car=w
        steam.append(boiler)
    boiler.at=Vector3(at.x*.91,float(w.meta.head[1])+.19,w.half_length-.57)
    boiler.life=clampf((strength-8.)*1.17,3.8,19.)
    boiler.next=.0

func _puff(at: Vector3,velocity: Vector3,size: float,colour: Color,life: float) -> void:
    if puffs.size()>=CLOUDS: puffs.pop_front()
    var puff:=Puff.new()
    puff.position=at
    puff.velocity=velocity
    puff.life=life
    puff.seed=_rng.randf_range(.0,49.)
    puff.turn=_rng.randf_range(-1.35,1.35)
    puff.tint=colour
    puff.size=size
    puffs.append(puff)

func _chipping(k: Strike,hot: bool,force: float) -> void:
    var chip:=Shard.new()
    var w:=k.source
    var across:=Vector3.UP.cross(k.normal)
    var offset:=_rng.randf_range(-.29,.29)
    chip.position=k.point+across*offset+k.normal*.045
    chip.position.y+=_rng.randf_range(-.23,.16)
    chip.base=w.position.y
    chip.spark=hot
    var velocity:=_rng.randf_range(.44,1.)*(.46+.47*force)
    var outward:=_rng.randf_range(-1.,1.) if not k.slide else _rng.randf_range(-.5,.5)
    var direction:=across*outward+k.normal*_rng.randf_range(.04,.51)+Vector3.UP*_rng.randf_range(-.21,.69)
    chip.velocity=velocity*direction+k.tangent*_rng.randf_range(.05,.56)
    chip.spin=Vector3(_rng.randf(),_rng.randf(),_rng.randf())*_rng.randf_range(7.,38.)
    chip.rotation=chip.spin
    if hot:
        var width:=_rng.randf_range(.005,.015)
        chip.size=Vector3(width,width,.01)
        chip.life=_rng.randf_range(.139,.437)
        chip.colour=Color(1.,_rng.randf_range(.27,.69),.045)
    else:
        var scale:=_rng.randf_range(.018,.056)*(.59+minf(1.7,force*.09))
        if _rng.randf()<.12 and force>9.: scale*=1.83
        chip.size=Vector3(scale,scale,scale*_rng.randf_range(1.08,2.4))
        chip.life=_rng.randf_range(19.,33.)
        var kind:=_rng.randf()
        if kind<.34:
            chip.colour=(k.other.paint if k.other and kind<.166 else w.paint).srgb_to_linear()
            chip.shine=.68
        elif kind<.64:
            chip.colour=Color(.018,.019,.021)
            chip.shine=.19
        else:
            var lens:=k.glass and kind>.83 and (k.local.z<.0 or k.other!=null)
            chip.colour=Color(.51,.012,.008) if lens else Color(.35,.419,.44)
            chip.shine=.94
    if pieces.size()<LIMIT:
        pieces.append(chip)
    else:
        pieces[_replace]=chip
        _replace=(_replace+1)%LIMIT

func touch(k: Strike) -> void:
    sound.touch(k)
    if k.first:
        _shock(k)
        _vapour(k.source,k.local,k.speed)
        if k.other:
            _vapour(k.other,k.other.pose.affine_inverse()*k.point,k.speed)
        if _traffic and k.speed>9.2:
            k.source.hazard_start=_traffic.clock
            if k.other and not k.other.route and not k.other.controlled:
                k.other.hazard_start=_traffic.clock
    if not k.first and _skip>.0: return
    _skip=.038
    var force:=clampf(maxf(k.speed,k.rub*.46),.0,24.)
    if force<1.6: return
    var count:=clampi(roundi((force-1.6)*2.21),1,47) if k.first else 2
    for i in count:
        _chipping(k,false,force)
    var sparks:=0
    if k.slide and k.rub>5.5:
        sparks=clampi(roundi(k.rub*.56),3,14)
    elif k.first and force>10.:
        sparks=clampi(roundi((force-8.)*(.68 if k.other else 1.18)),2,21)
    for i in sparks:
        _chipping(k,true,force)
    if k.first and force>3.5:
        var along:=Vector3.UP.cross(k.normal)
        for i in clampi(roundi(force*.58),2,13):
            var v:=along*_rng.randf_range(-1.,1.)+k.normal*.15+Vector3.UP*_rng.randf_range(.15,.72)
            var colour:=Color(.58,.52,.45,.27) if not k.other else Color(.54,.56,.58,.32)
            _puff(k.point,v*(.69+force*.14),_rng.randf_range(.7,1.9),colour,_rng.randf_range(.34,.85))

func _cool(dt: float) -> void:
    var nearest:=18.
    var hiss:=.0
    var source:=Vector3.ZERO
    for i in range(steam.size()-1,-1,-1):
        var hot:=steam[i]
        hot.life-=dt
        if hot.life<=.0:
            steam.remove_at(i)
            continue
        var w:=hot.car
        if not w.body: continue
        var strength:=smoothstep(.0,4.7,hot.life)*(1.-.86*smoothstep(1.,13.,absf(w.speed)))
        var start:=w.pose*hot.at
        if w.distance<nearest:
            nearest=w.distance
            source=start
            hiss=strength
        hot.next-=dt
        if hot.next>.0: continue
        hot.next=_rng.randf_range(.067,.119)
        var dusk: float=_traffic.fleet.low_beam if _traffic else .0
        var tint:=Color(.68,.728,.747,.402*strength*(1.-.54*dusk))
        var wind:=Vector3(.33,_rng.randf_range(1.18,1.91),.13)+w.forward*w.speed*.24
        _puff(start,wind,_rng.randf_range(1.12,2.18),tint,_rng.randf_range(.96,1.64))
    sound.cool(source,hiss)

func _mist(dt: float) -> void:
    var mesh:=clouds.multimesh
    for i in range(puffs.size()-1,-1,-1):
        var p:=puffs[i]
        p.age+=dt
        if p.age>p.life:
            puffs.remove_at(i)
            continue
        p.position+=p.velocity*dt
        p.velocity*=exp(-dt*.68)
    for i in puffs.size():
        var p:=puffs[i]
        var f:=p.age/p.life
        var radius:=p.size*(.21+1.07*sqrt(f))
        var alpha:=smoothstep(.0,.13,f)*(1.-smoothstep(.25,1.,f))
        mesh.set_instance_transform(i,Transform3D(Basis.IDENTITY.scaled(Vector3.ONE*radius),p.position))
        mesh.set_instance_color(i,p.tint)
        mesh.set_instance_custom_data(i,Color(p.seed,p.turn,f,alpha))
    mesh.visible_instance_count=puffs.size()
    clouds.visible=not puffs.is_empty()

# Probe at each bounce, not at every step. Fragments must land on the
# height of the actual road or disappear beyond an unsupported edge.
func _skip_stone(chip: Shard) -> void:
    _ray.from=Vector3(chip.position.x,chip.base+.19,chip.position.z)
    _ray.to=_ray.from-Vector3.UP*.49
    var hit:=get_world_3d().direct_space_state.intersect_ray(_ray)
    if hit.is_empty() or hit.normal.y<.77:
        chip.life=.0
        return
    chip.base=hit.position.y
    if chip.position.y>chip.base+.012: return
    chip.position.y=chip.base+.008
    chip.velocity*=Vector3(.59,-.34,.59)
    chip.spin*=.52
    if chip.velocity.y<.62 or chip.age>1.47:
        chip.settled=true
        chip.rotation.x=.0
        chip.rotation.z=.0

func _chips(dt: float) -> void:
    var mesh:=fragments.multimesh
    for i in range(pieces.size()-1,-1,-1):
        var chip:=pieces[i]
        chip.age+=dt
        if chip.age>=chip.life:
            var last: Shard=pieces.pop_back()
            if i<pieces.size():
                pieces[i]=last
                last.changed=true
            continue
        if chip.settled: continue
        chip.position+=chip.velocity*dt
        chip.velocity.y-=9.81*dt
        chip.rotation+=chip.spin*dt
        if chip.position.y<chip.base+.05:
            _skip_stone(chip)
    for i in pieces.size():
        var chip:=pieces[i]
        var fade:=minf(1.,(chip.life-chip.age)*.49)
        if not chip.changed and chip.settled and fade>=1.: continue
        var orientation:=Basis.from_euler(chip.rotation)
        var scale:=chip.size*maxf(.001,fade)
        var glow:=.0
        if chip.spark:
            glow=(1.-smoothstep(.13,1.,chip.age/maxf(.001,chip.life)))*7.7
            scale=chip.size
            scale.z=clampf(chip.velocity.length()*.024,.022,.28)
            orientation=Basis.looking_at(chip.velocity.normalized(),Vector3.UP)
        mesh.set_instance_transform(i,Transform3D(orientation.scaled_local(scale),chip.position))
        mesh.set_instance_color(i,chip.colour)
        mesh.set_instance_custom_data(i,Color(glow,chip.shine,.0,.0))
        chip.changed=false
    mesh.visible_instance_count=pieces.size()
    fragments.visible=not pieces.is_empty()

func tick(dt: float,car: Wagen) -> void:
    sound.tick(dt,car)
    _skip=maxf(.0,_skip-dt)
    for i in range(jolts.size()-1,-1,-1):
        var j:=jolts[i]
        j.age+=dt
        if j.age>.87 or j.car.controlled:
            _tilt(j.car,Vector2.ZERO)
            jolts.remove_at(i)
        else:
            _tilt(j.car,j.kick*(sin(j.age*16.)*exp(-5.3*j.age)))
    if not steam.is_empty(): _cool(dt)
    if not pieces.is_empty(): _chips(dt)
    if not puffs.is_empty(): _mist(dt)

func reset() -> void:
    sound.reset()
    for j in jolts:
        _tilt(j.car,Vector2.ZERO)
    pieces.clear()
    puffs.clear()
    jolts.clear()
    steam.clear()
    fragments.multimesh.visible_instance_count=0
    clouds.multimesh.visible_instance_count=0
    fragments.hide()
    clouds.hide()
    _skip=.0
    _replace=0
