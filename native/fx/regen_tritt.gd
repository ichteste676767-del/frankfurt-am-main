extends MultiMeshInstance3D
## Transfer water from each posed sole independently. One bounded draw for
## the rising droplets and the last few transferred steps on a dry floor.
const Indoor=preload("res://world/innenraum.gd")
const Film=preload("res://klang/fahrt.gd")
const LIMIT:=16
const GRAINS:=19
const LIFETIME:=11.
var game
var _ink:=ShaderMaterial.new()
var _film:=Film.new()
var _at:=0
var _time:=.0
var _end:=.0
var _water:=Vector2.ZERO
var _body:=""
var _enabled:=false
var transfers:=0
var sprays:=0

func setup(app) -> void:
    game=app
    game.player.stepped.connect(_contact)
    game.departing.connect(clear)
    top_level=true
    global_transform=Transform3D.IDENTITY
    physics_interpolation_mode=Node.PHYSICS_INTERPOLATION_MODE_OFF
    cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    gi_mode=GeometryInstance3D.GI_MODE_DISABLED
    layers=1<<17
    extra_cull_margin=1.2
    _ink.shader=preload("res://fx/regen_tritt.gdshader")
    _ink.render_priority=-6
    multimesh=MultiMesh.new()
    multimesh.transform_format=MultiMesh.TRANSFORM_3D
    multimesh.use_custom_data=true
    multimesh.mesh=_bundle()
    multimesh.instance_count=LIMIT
    clear()

func _bundle() -> ArrayMesh:
    var vertices:=PackedVector3Array()
    var idx:=PackedInt32Array()
    for i in GRAINS+1:
        var start:=vertices.size()
        for corner: Vector2 in [Vector2(-1.,-1.),Vector2(-1.,1.),Vector2(1.,1.),Vector2(1.,-1.)]:
            vertices.append(Vector3(corner.x,corner.y,float(i)))
        for k in [0,1,2,0,2,3]:
            idx.append(start+k)
    var a:=[]
    a.resize(Mesh.ARRAY_MAX)
    a[Mesh.ARRAY_VERTEX]=vertices
    a[Mesh.ARRAY_INDEX]=idx
    var mesh:=ArrayMesh.new()
    mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,a)
    mesh.surface_set_material(0,_ink)
    return mesh

func clear() -> void:
    hide()
    _at=0
    _time=.0
    _end=.0
    _water=Vector2.ZERO
    multimesh.visible_instance_count=0
    transfers=0
    sprays=0

func tick(dt: float,wet: float,day: float) -> void:
    if wet<=.02:
        if _enabled:
            clear()
            _enabled=false
        return
    _enabled=true
    _time+=dt
    _water=_water.move_toward(Vector2.ZERO,dt*.025)
    if _time>=_end:
        if visible:
            hide()
            _at=0
            multimesh.visible_instance_count=0
        return
    _ink.set_shader_parameter("time_s",_time)
    _ink.set_shader_parameter("daylight",day)
    show()

func _publish(center: Vector3,direction: Vector3,side: int,size: float,amount: float,speed: float) -> void:
    var across:=Vector3.UP.cross(direction)
    var pose:=Basis(across,Vector3.UP,direction)
    var scale_sign: float=size*(-1. if side==0 else 1.)
    multimesh.set_instance_transform(_at,Transform3D(pose,center))
    multimesh.set_instance_custom_data(_at,Color(_time,amount,scale_sign,speed))
    _at=(_at+1)%LIMIT
    multimesh.visible_instance_count=mini(LIMIT,multimesh.visible_instance_count+1)
    _end=maxf(_end,_time+(LIFETIME if amount<.0 else .34))

func _contact(point: Vector3,speed: float) -> void:
    if not _enabled or point.y<-.15 or point.y>.53 or game.player.state!="foot":
        return
    if game.club.in_club:
        clear()
        _enabled=false
        return
    var actor=game.player
    var human=actor.avatar
    if _body!=actor.subject:
        _body=actor.subject
        _water=Vector2.ZERO
    var grip=human.hold
    if not grip or grip.weight<.42 or not grip._ground:
        return
    # The signal can be the metatarsal or the heel, depending on gait.
    # Recover the centre and yaw from the closer of the two actual shoes.
    var side:=-1
    var best:=.15
    var center:=Vector3.ZERO
    var direction:=Vector3.ZERO
    var length:=.0
    for i in 2:
        var heel: Vector3=human.global_transform*grip.heel_at(human.matrices,i)
        var toe: Vector3=human.global_transform*grip.toe_at(human.matrices,i)
        var score:=point.distance_squared_to(heel.lerp(toe,grip.toes[i]))
        if score>=best or minf(heel.y,toe.y)>actor.global_position.y+.12:
            continue
        best=score
        side=i
        center=heel.lerp(toe,.5)
        direction=toe-heel
        length=direction.length()
        direction.y=.0
    if side<0 or direction.length_squared()<.003:
        return
    direction=direction.normalized()
    center.y=actor.global_position.y+.007
    var size:=clampf(length,.218,.314)
    var districts: Dictionary=game.city.sectors
    var covered:=Indoor.depth(districts,center)
    if covered>.004:
        # Wet soles leave the strongest imprint on the first floor tiles.
        # The rubber mat, wood or stone removes water from one shoe only.
        var water:=_water[side]
        _water[side]*=.55
        if water>.084 and covered>.021:
            for shop in districts.laden.services:
                var q: Vector3=center-shop.door
                var distance: float=-q.dot(shop.facing)
                if distance>.21 and distance<1.967 and absf(q.dot(Vector3.UP.cross(shop.facing)))<.906:
                    # The ridges stand above the shop's flush floor collider.
                    center.y=shop.door.y+.039
                    water*=.64
                    break
            _publish(center,direction,side,size,-water,speed)
            transfers+=1
        return
    var ground=districts.boden
    var wet: float=ground.retained_water()
    if wet<.15 or ground.surface_at(center) in ["water","grass","gravel"]:
        return
    var xz:=Vector2(center.x,center.z)
    var pool:=_film.depth(xz,wet)
    var strength:=wet*(.21+.11*speed)+.66*pool
    if Indoor.Eaves.exposure(center)<.17:
        strength*=.24
    _water[side]=maxf(_water[side],minf(1.,.84*wet+.28*pool))
    if strength>.15:
        center.y=maxf(center.y,ground.footprint.height(xz)+.005)
        _publish(center,direction,side,size,minf(1.,strength),speed)
        sprays+=1
