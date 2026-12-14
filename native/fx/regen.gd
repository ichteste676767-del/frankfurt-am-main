extends MultiMeshInstance3D
const N:=13500
const PATH:="res://content/atmosphaere/dach.zst"
const Indoor=preload("res://world/innenraum.gd")
const Eaves=preload("res://fx/regen_dach.gd")
const Tracks=preload("res://fx/regen_tritt.gd")
const MAX_ROOFS:=10
const MAX_CANOPIES:=8
const MAX_LAMPS:=13
const PER_LAMP:=96
# Three central pendants of the spans in kaiserstrasse-pflaster.mjs.
const SUSPENDED:=[Vector3(10.455,7.423,1.886),Vector3(31.697,6.987,1.508),Vector3(52.705,7.608,1.928)]
var material: ShaderMaterial
var clock:=.0
var heights: Image
var game
var _locations:=PackedVector4Array()
var _covers:=PackedVector4Array()
var _installed:=-1
var _count:=0
var _moving:=false
var _umbrellas:=PackedVector4Array()
var _beads:=PackedVector4Array()
var _release:=PackedVector3Array()
var _outlets:=0
var _tile:=Vector4.ZERO
var _last:=Vector3.INF
var _velocity:=Vector3.ZERO
var _fine:=false
var soles: Tracks
var _lamps:=PackedVector4Array()
var _colours:=PackedVector4Array()
var _pendants:=PackedVector3Array()
var _light_sample:=Vector3.INF
var _amount:=-1.

func setup(app=null) -> void:
    visible=false
    game=app
    _locations.resize(MAX_ROOFS)
    _covers.resize(MAX_ROOFS)
    _umbrellas.resize(MAX_CANOPIES)
    _beads.resize(MAX_CANOPIES)
    _release.resize(MAX_CANOPIES)
    _lamps.resize(MAX_LAMPS)
    _colours.resize(MAX_LAMPS)
    if DisplayServer.get_name()=="headless" or not FileAccess.file_exists(PATH):
        return
    var raw:=FileAccess.get_file_as_bytes(PATH).decompress(2048*2816,FileAccess.COMPRESSION_ZSTD)
    if raw.size()!=2048*2816:
        push_error("Höhenfeld für Niederschlag fehlt")
        return
    heights=Image.create_from_data(2048,2816,false,Image.FORMAT_R8,raw)
    material=ShaderMaterial.new()
    material.shader=preload("res://fx/regen.gdshader")
    material.set_shader_parameter("roof",ImageTexture.create_from_image(heights))
    var map:=FileAccess.get_file_as_bytes("res://content/atmosphaere/regendach.zst").decompress(2496*3200,FileAccess.COMPRESSION_ZSTD)
    if map.size()==2496*3200:
        material.set_shader_parameter("outlying_roof",ImageTexture.create_from_image(Image.create_from_data(2496,3200,false,Image.FORMAT_R8,map)))
    material.set_shader_parameter("bounds",Vector4(32.,-928.,1024.,1408.))
    var outlet:=PackedVector4Array()
    var local:=Eaves.data()
    if local.size()==Eaves.SIZE.x*Eaves.SIZE.y:
        _fine=true
        var image:=Image.create_from_data(Eaves.SIZE.x,Eaves.SIZE.y,false,Image.FORMAT_R8,local)
        material.set_shader_parameter("local_roof",ImageTexture.create_from_image(image))
        if FileAccess.file_exists(Eaves.OUTLETS):
            var source:=preload("res://packed.gd").new(Eaves.OUTLETS)
            outlet=source.next()
            _outlets=outlet.size()
    var quad:=QuadMesh.new()
    quad.size=Vector2.ONE
    quad.material=material
    multimesh=MultiMesh.new()
    multimesh.transform_format=MultiMesh.TRANSFORM_3D
    multimesh.use_custom_data=true
    multimesh.mesh=quad
    multimesh.instance_count=N+_outlets+MAX_LAMPS*PER_LAMP+MAX_CANOPIES
    var rng:=RandomNumberGenerator.new()
    rng.seed=690126
    var data:=PackedFloat32Array()
    data.resize(16*multimesh.instance_count)
    for i in multimesh.instance_count:
        var k:=i*16
        data[k]=1.
        data[k+5]=1.
        data[k+10]=1.
        var index:=i-MAX_CANOPIES-MAX_LAMPS*PER_LAMP
        if i<MAX_CANOPIES:
            data[k+15]=-64.-i
        elif index<0:
            data[k+12]=float((i-MAX_CANOPIES)%PER_LAMP)
            data[k+15]=-3.-floorf(float(i-MAX_CANOPIES)/PER_LAMP)
        elif index<_outlets:
            var point:=outlet[index]
            data[k+12]=point.x
            data[k+13]=point.y
            data[k+14]=point.z
            data[k+15]=-1.-point.w
        else:
            for j in 4:
                data[k+12+j]=rng.randf()
    multimesh.buffer=data
    custom_aabb=AABB(Vector3(-34.,-8.,-34.),Vector3(68.,21.,68.))
    ignore_occlusion_culling=true
    cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    gi_mode=GeometryInstance3D.GI_MODE_DISABLED
    # Same exclusion mask as the contact shadows for the street probe.
    layers=1<<17
    if game:
        soles=Tracks.new()
        # A wet pavement can still kick up water after rainfall stops.
        # Keep this draw independent of the visible falling drops.
        game.add_child(soles)
        soles.setup(game)
        var lane: Node3D=game.city.sectors.kaiserstrasse
        for s: Vector3 in SUSPENDED:
            _pendants.append(lane.to_global(Vector3(s.x-.28,s.y-s.z-.314,.08445*s.x-.8565)))

func _plane(at: Vector3,axis: Vector3,w: float,span: float) -> void:
    if _count==MAX_ROOFS:
        return
    var u:=Vector2(axis.x,axis.z).normalized()
    _locations[_count]=Vector4(at.x,at.z,u.x,u.y)
    _covers[_count]=Vector4(w,span,at.y,.0)
    _count+=1

func _shelter(eye: Vector3) -> void:
    if not game:
        return
    var districts: Dictionary=game.city.sectors
    var line=districts.tram
    var near_tram: bool=line.visible and line._car.size()==3 and line._car[1].global_position.distance_squared_to(eye)<39.*39.
    var near_auto: bool=game.fahren.active and game.fahren.car!=null
    var near_station:=eye.x> -737. and eye.x< -606. and eye.z> -98. and eye.z<70.
    var terminal:=eye.x< -798. and eye.x> -1092. and eye.z>61. and eye.z<334.
    var lobby:=absf(eye.x+282.)<24. and absf(eye.z+430.)<24. and eye.y<7.
    var suite:=eye.y>176. and eye.y<186. and Vector2(eye.x+270.8,eye.z+435.7).length_squared()<21.*21.
    var fixed:=4 if suite else (3 if lobby else (1 if near_station else (2 if terminal else 0)))
    if _installed==fixed and not (_moving or near_tram or near_auto):
        return
    _installed=fixed
    _moving=near_tram or near_auto
    _count=0
    if lobby:
        const Door=preload("res://pforte/schnitt.gd")
        var foyer:=Transform3D(Basis(Vector3.UP,Door.YAW),Door.ORIGIN)
        _plane(foyer*Vector3(0.,3.8,12.9),foyer.basis.z,4.52,3.2)
        _plane(foyer*Vector3(0.,3.8,16.9),foyer.basis.z,2.93,.79)
    if suite:
        # Three overlapping roofs extend under the curved eaves, leaving
        # rainfall in view through the panoramic corner panes.
        for i in 3:
            _plane(Vector3(-270.8,183.0,-435.7),Vector3.BACK.rotated(Vector3.UP,i*PI/6.),13.65,13.65)
    if near_station:
        var a: Transform3D=districts.kaiser.global_transform
        _plane(a*Vector3(0.,3.99,-4.47),a.basis.z,2.1,4.47)
        _plane(a*Vector3(0.,3.99,-48.47),a.basis.z,9.52,39.65)
        _plane(a*Vector3(-.86,3.99,-93.),a.basis.z,2.1,5.08)
        a=districts.kneipe.global_transform
        _plane(a*Vector3(0.,3.98,-6.73),a.basis.z,5.62,6.73)
    if terminal:
        var terminal_frame: Transform3D=Indoor.Station.FRAME
        _plane(terminal_frame*Vector3(-27.79,11.74,.0),terminal_frame.basis.x,17.14,28.22)
        _plane(terminal_frame*Vector3(-147.5,31.,.0),terminal_frame.basis.x,26.64,91.54)
    for shop in districts.laden.services:
        var dim: Vector2=Indoor.STORES.get(shop.id,Vector2.ZERO)
        _plane(shop.door-shop.facing*dim.y*.5+Vector3.UP*3.2,shop.facing,dim.x,dim.y*.5)
    if near_tram:
        for i in 3:
            var t: Transform3D=line._car[i].global_transform
            _plane(t*Vector3(0.,3.13,.0 if i==1 else -.185),t.basis.z,1.214,5.058)
    if near_auto:
        var car=game.fahren.car
        _plane(car.pose*Vector3(0.,car.height,-.17),car.forward,car.half_width*.968,car.half_length*.683)
    material.set_shader_parameter("buildings",_locations)
    material.set_shader_parameter("eaves",_covers)
    material.set_shader_parameter("roofs",_count)

func _people(eye: Vector3,wet: float) -> void:
    if not game:
        return
    var n:=0
    for person in game.leben.people:
        var canopy=person._canopy
        if not canopy or not canopy.visible or person.global_position.distance_squared_to(eye)>12.*12.:
            continue
        _umbrellas[n]=canopy.cover()
        _beads[n]=canopy.runoff(clock,wet)
        _release[n]=canopy.release_speed
        n+=1
        if n>=MAX_CANOPIES:
            break
    if n>0:
        material.set_shader_parameter("canopies",_umbrellas)
        material.set_shader_parameter("beads",_beads)
        material.set_shader_parameter("release_motion",_release)
    material.set_shader_parameter("people",n)
    var head:=Vector4.ZERO
    var actor=game.player
    if actor.state=="foot":
        var at: Vector3=actor.avatar.joint("Head")
        head=Vector4(at.x,at.y+.176,at.z,.154)
    material.set_shader_parameter("head",head)

func _motion(eye: Vector3,dt: float) -> void:
    var d:=eye-_last
    if dt<=.0 or d.length_squared()>4.:
        _velocity=Vector3.ZERO
    else:
        _velocity=_velocity.lerp((d/dt).limit_length(18.),1.-exp(-dt*17.))
    _last=eye
    material.set_shader_parameter("eye_motion",_velocity)
    if _fine:
        var next:=Eaves.block(eye,15.) if eye.y<7. else Vector4.ZERO
        if next!=_tile:
            _tile=next
            material.set_shader_parameter("local_area",_tile)
            material.set_shader_parameter("local_size",.0 if _tile==Vector4.ZERO else (2048. if _tile==Eaves.WEST else 512.))

# Collect only the street's already active light pool. The larger, sparse
# rain volume around each luminous source makes the shower legible further
# down the street without filling the whole view with bright white streaks.
func _light(eye: Vector3,weather) -> void:
    if not game:
        return
    var amount: float=weather.street_lights if weather.quality>0 else .0
    if _amount==amount and eye.distance_squared_to(_light_sample)<.48:
        return
    _light_sample=eye
    _amount=amount
    var n:=0
    if amount>.04:
        for lamp: OmniLight3D in game.city.sectors.strasse.lamps:
            var p:=lamp.global_position+Vector3.UP*.28
            if not lamp.visible or p.distance_squared_to(eye)>32.*32. or lamp.light_energy<.01:
                continue
            var tint:=lamp.light_color
            _lamps[n]=Vector4(p.x,p.y,p.z,1.)
            _colours[n]=Vector4(tint.r,tint.g,tint.b,minf(1.,lamp.light_energy*.36))
            n+=1
        for p in _pendants:
            if p.distance_squared_to(eye)>32.*32.:
                continue
            _lamps[n]=Vector4(p.x,p.y,p.z,.73)
            _colours[n]=Vector4(1.,.729,.391,amount*.79)
            n+=1
    material.set_shader_parameter("lamp_count",n)
    if n:
        material.set_shader_parameter("lamps",_lamps)
        material.set_shader_parameter("tints",_colours)

func tick(dt: float,eye: Vector3,weather) -> void:
    var wet: float=weather.rain
    if soles:
        soles.tick(dt,game.city.sectors.boden.retained_water(),weather.daylight)
    visible=material!=null and wet>.02
    if not visible:
        _last=Vector3.INF
        return
    clock+=dt
    _shelter(eye)
    if _installed==2 and Indoor.Station.covered(eye) and Indoor.Station.local(eye).x< -15.:
        visible=false
        return
    if _installed==1 and game.city.sectors.kaiser.inside(eye):
        var exit_dist: float=-game.city.sectors.kaiser.to_local(eye).z
        if exit_dist>15. and exit_dist<83.:
            visible=false
            return
    global_position=eye
    _motion(eye,dt)
    _people(eye,wet)
    _light(eye,weather)
    multimesh.visible_instance_count=MAX_CANOPIES+MAX_LAMPS*PER_LAMP+_outlets+roundi(N*wet*(.74 if weather.quality==0 else 1.))
    material.set_shader_parameter("time_s",clock)
    material.set_shader_parameter("rain",wet)
    material.set_shader_parameter("sunlight",weather.daylight)
