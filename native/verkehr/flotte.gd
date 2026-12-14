extends RefCounted

const Packed=preload("res://packed.gd")
const Wagen=preload("res://verkehr/wagen.gd")
const ROOT="res://content/verkehr/"
const PAINT=preload("res://verkehr/lack.gdshader")
const GLASS=preload("res://verkehr/glas.gdshader")
const CONTACT=preload("res://verkehr/kontakt.gdshader")
const FINISH:="res://content/lack/"
var models: Dictionary
var seats: Array[Mesh]
var heights: Array
var registrations: Array
var materials: Array[ShaderMaterial]
var _ground: Array[ShaderMaterial]
var owner: Node3D
var paint_film:=-1.
var low_beam:=.0
var lamps: Array[SpotLight3D]
var crowns:=preload("res://verkehr/lack_baum.gd").new()
var _wipers: Array[ShaderMaterial]
var _rain:=.0
var _last_wash:=.0
var _wash_phase:=.0
var _moving_blades:=false

func _surface(mesh: ArrayMesh,pack,mat: Material,finish: Packed=null) -> void:
    var fields:=[]
    fields.resize(Mesh.ARRAY_MAX)
    fields[Mesh.ARRAY_VERTEX]=pack.next()
    fields[Mesh.ARRAY_NORMAL]=pack.next()
    fields[Mesh.ARRAY_TEX_UV]=pack.next()
    fields[Mesh.ARRAY_TEX_UV2]=pack.next()
    if finish:
        var colours: PackedColorArray=finish.next()
        if colours.size()==fields[Mesh.ARRAY_VERTEX].size():
            fields[Mesh.ARRAY_COLOR]=colours
            pack.skip()
        else:
            fields[Mesh.ARRAY_COLOR]=pack.next()
    else:
        fields[Mesh.ARRAY_COLOR]=pack.next()
    fields[Mesh.ARRAY_INDEX]=pack.next()
    mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,fields)
    mesh.surface_set_material(mesh.get_surface_count()-1,mat)

func material(shader: Shader,params: Dictionary) -> ShaderMaterial:
    var m:=ShaderMaterial.new()
    m.shader=shader
    for k in params:
        m.set_shader_parameter(k,params[k])
    if shader!=CONTACT:
        materials.append(m)
    return m

func setup(parent: Node3D) -> void:
    owner=parent
    var people:=Packed.new(ROOT+"fahrer.cars")
    var fabric:=ShaderMaterial.new()
    fabric.shader=preload("res://verkehr/fahrer.gdshader")
    fabric.set_shader_parameter("atlas",Packed.texture(ROOT+"fahrer.webp"))
    heights=people.header.heights
    registrations=people.header.registrations
    for i in heights.size():
        var human:=ArrayMesh.new()
        _surface(human,people,fabric)
        seats.append(human)
    assert(people.done())
    var plates:=Packed.texture(ROOT+"schild.webp")
    var grain: ImageTexture
    if FileAccess.file_exists(FINISH+"schicht.lack"):
        var archive:=Packed.new(FINISH+"schicht.lack")
        var side:=int(archive.header.side)
        var film:=Image.create_from_data(side,side,false,Image.FORMAT_RGBA8,archive.next())
        film.generate_mipmaps()
        grain=ImageTexture.create_from_image(film)
    for key in people.header.cars:
        var pack:=Packed.new(ROOT+key+".cars")
        # Short-range visibility is baked against these exact batches.
        # Fall back to the original colours after a vehicle data refresh.
        var path: String=FINISH+key+".lack"
        var finish:=Packed.new(path) if FileAccess.file_exists(path) else null
        if finish and finish.header.tris!=pack.header.tris:
            finish=null
        var data: Dictionary=pack.header.meta
        var axle:=Vector4(data.wheels[1][0],data.r,data.wheels[3][2],data.wheels[1][2])
        var wheel:=Vector3(data.wheel_in[0],data.wheel_in[1],data.wheel_in[2])
        var hinge:=Vector3(data.doors.l[0],0.,data.doors.l[2])
        var paint:=material(PAINT,{"axle":axle,"wheel":wheel,"hinge":hinge,"plates":plates,
            "tail_y":data.tail[1],"coupe":key=="coupe","vertical":key=="van",
            "rim_style":["a","b","c","s"].find(data.rim)})
        if grain:
            paint.set_shader_parameter("flake",grain)
            paint.set_shader_parameter("grain_ready",true)
        var glass:=material(GLASS,{"hinge":hinge,"radius":data.r,
            "belt":float(data.belt),"rear_z":float(data.tail[2])+(.60 if key in ["sedan","coupe"] else .13),
            "vertical":key=="van"})
        var levels: Array[Mesh]=[]
        for n in 3:
            var mesh:=ArrayMesh.new()
            _surface(mesh,pack,paint,finish if n<2 else null)
            if n<2:
                _surface(mesh,pack,glass,finish)
            levels.append(mesh)
        assert(pack.done())
        if finish and finish.header.has("screen"):
            var plane: Array=finish.header.screen
            var path_data: PackedFloat32Array=finish.next()
            var track:=Image.create_from_data(90,25,false,Image.FORMAT_RGBAF,path_data.to_byte_array())
            paint.set_shader_parameter("blade_track",ImageTexture.create_from_image(track))
            glass.set_shader_parameter("screen_axis",Vector4(plane[0],plane[1],plane[2],plane[3]))
            _wipers.append(paint)
            _wipers.append(glass)
        assert(not finish or finish.done())
        var shadow:=PlaneMesh.new()
        shadow.size=Vector2(data.width+1.6,data.length+2.35)
        shadow.material=material(CONTACT,{"axle":axle,"half_size":Vector2(data.width*.47,data.length*.47),
            "tail":Vector2(data.tail[0],data.tail[2])})
        _ground.append(shadow.material)
        shadow.material.render_priority=-3
        var shape:=BoxShape3D.new()
        shape.size=Vector3(data.width*.89,data.height*.83,data.length*.953)
        models[key]={"meta":data,"mesh":levels,"shadow":shadow,"shape":shape}
    crowns.setup(materials)
    # A small shared pool. The paired emitting lenses remain on every car.
    for i in 3:
        var light:=SpotLight3D.new()
        light.light_color=Color(.91,.957,1.)
        light.spot_angle=32.
        light.spot_range=17.
        light.spot_attenuation=1.16
        light.spot_angle_attenuation=1.1
        light.light_specular=.48
        light.visible=false
        parent.add_child(light)
        lamps.append(light)

func sky(wet: float,day: float,film: float=.0) -> void:
    _rain=wet
    low_beam=maxf(1.-smoothstep(.17,.57,day),smoothstep(.26,.86,wet))
    film=maxf(wet,film)
    if absf(paint_film-film)>.01:
        paint_film=film
        for mat in materials:
            mat.set_shader_parameter("wet",film)
        for mat in _ground:
            mat.set_shader_parameter("wet",film)

func _windshield(time: float) -> void:
    # Road film after a shower leaves the blades parked. Advancing by
    # elapsed simulation time also handles pause and fast travel.
    var dt:=clampf(time-_last_wash,.0,.12)
    _last_wash=time
    if _rain<.05 and not _moving_blades:
        return
    var active:=_rain>=.05
    var strength:=smoothstep(.06,.91,_rain)
    var period:=lerpf(3.9,.94,sqrt(strength))
    var stroke:=lerpf(1.46,.92,strength)
    _wash_phase=fposmod(_wash_phase+dt/period,1.)
    var sweep:=Vector2(_wash_phase,maxf(1.,period/stroke)) if active else Vector2.ZERO
    for mat in _wipers:
        mat.set_shader_parameter("wash_cycle",sweep)
    _moving_blades=active

func collision(w: Wagen,enabled: bool) -> void:
    if enabled and not w.collider:
        var solid:=AnimatableBody3D.new()
        solid.sync_to_physics=false
        solid.set_meta("fahrzeug",w)
        solid.collision_layer=1
        solid.collision_mask=0
        var box:=CollisionShape3D.new()
        box.shape=models[w.type].shape
        solid.add_child(box)
        box.position.y=w.height*.467
        solid.transform=w.pose
        owner.add_child(solid)
        w.collider=solid
    elif not enabled and w.collider:
        w.collider.collision_layer=0
        w.collider.queue_free()
        w.collider=null

func _mesh(mesh: Mesh) -> MeshInstance3D:
    var node:=MeshInstance3D.new()
    node.mesh=mesh
    owner.add_child(node)
    return node

func set_level(w: Wagen,level: int) -> void:
    if level==w.level:
        return
    w.level=level
    # A new body or material needs a complete first upload, even if the
    # last value on the previous LOD happened to be identical.
    w.shown_lights=Vector4.INF
    w.shown_motion=Vector4.INF
    w.shown_rolling=Vector4.INF
    w.shown_suspension=Vector2.INF
    w.shown_damage=-1
    w.shown_fade=INF
    if level<0:
        w.body.queue_free()
        w.foot.queue_free()
        w.body=null
        w.foot=null
    else:
        var model: Dictionary=models[w.type]
        if not w.body:
            w.body=_mesh(model.mesh[level])
            w.body.extra_cull_margin=.74
            w.foot=_mesh(model.shadow)
            w.foot.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
            var rgb:=w.paint.srgb_to_linear()
            w.body.set_instance_shader_parameter("paint",Vector4(rgb.r,rgb.g,rgb.b,w.plate))
        else:
            w.body.mesh=model.mesh[level]
        w.body.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_ON if level<2 else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    occupants(w)

func occupants(w: Wagen) -> void:
    if w.level in [0,1] and w.route:
        if not w.person:
            w.person=_mesh(seats[w.driver])
            w.shown_driver=Vector2.INF
            w.person.set_instance_shader_parameter("footwell",.284-w.driver_position.y)
            w.person.set_instance_shader_parameter("crown",heights[w.driver])
            w.person.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    elif w.person:
        w.person.queue_free()
        w.person=null

func show(w: Wagen,time: float,fade: float) -> void:
    if w.collider:
        w.collider.transform=w.pose
    if not w.body:
        return
    if w.shown_fade==INF or w.body.transform!=w.pose:
        w.body.transform=w.pose
        w.foot.transform=w.pose.translated(Vector3.UP*.009)
    var running:=1. if w.controlled or w.route else .0
    if w.blech and w.shown_damage!=w.blech.revision:
        w.blech.upload(w.body)
        w.foot.set_instance_shader_parameter("failed",w.blech.lamps)
        w.shown_damage=w.blech.revision
        w.shown_lights=Vector4.INF
    var sprung:=running>.0 and w.level<2
    var suspension:=Vector2(w.dip,w.lean) if sprung else Vector2.ZERO
    if w.level<2:
        suspension+=w.jolt
    if w.person:
        var transform:=w.pose
        if sprung:
            var pivot:=Vector3(0.,w.radius,.0)
            var tilt:=Basis(Vector3.RIGHT,suspension.x)*Basis(Vector3.BACK,suspension.y)
            transform=transform*Transform3D(tilt,pivot-tilt*pivot)
        w.person.transform=transform.translated_local(w.driver_position)
        var pilot:=Vector2(clampf(w.steer*.86,-.36,.36),clampf(suspension.x,-.02,.04)) if w.level==0 else Vector2.ZERO
        if pilot!=w.shown_driver:
            w.person.set_instance_shader_parameter("pilot",pilot)
            w.shown_driver=pilot
    if w.shown_suspension!=suspension:
        w.body.set_instance_shader_parameter("suspension",suspension)
        w.shown_suspension=suspension
    var blink:=w.turn if w.turn!=.0 and fposmod(time+w.id*.236,.82)<.432 else .0
    # A few paired warning flashes make a heavy front impact legible
    # from behind. Normal turn signals and driving away take precedence.
    if w.hazard_start!=-INF:
        var age:=time-w.hazard_start
        if age>=4.1 or absf(w.speed)>4.:
            w.hazard_start=-INF
        elif w.turn==.0 and age>=.0 and fposmod(age,.82)<.41:
            blink=2.
    var status:=Vector4(running,running*low_beam,1. if w.braking else .0,blink)
    var reverse:=w.speed<-.055
    if reverse!=w.shown_reverse or w.shown_lights==Vector4.INF:
        w.foot.set_instance_shader_parameter("reverse",reverse)
        w.shown_reverse=reverse
    if w.shown_lights!=status:
        w.body.set_instance_shader_parameter("lights",status)
        w.foot.set_instance_shader_parameter("lights",status)
        w.shown_lights=status
    if w.shown_fade!=fade:
        w.body.set_instance_shader_parameter("fade",fade)
        w.foot.set_instance_shader_parameter("fade",fade)
        w.shown_fade=fade
    if w.level<2:
        var motion:=Vector4(w.spin,w.steer,w.doors.x,w.doors.y)
        if w.shown_motion!=motion:
            w.body.set_instance_shader_parameter("motion",motion)
            w.shown_motion=motion
        var d:=w.differential
        var rolling:=Vector4(d.x,d.y,d.z,w.speed)
        if w.shown_rolling!=rolling:
            w.body.set_instance_shader_parameter("rolling",rolling)
            w.shown_rolling=rolling

func headlights(traffic: Array[Wagen],quality: int) -> void:
    crowns.update(owner,materials,quality)
    _windshield(owner.clock)
    var closest: Array[Wagen]=[]
    if low_beam>.02 and quality>0:
        for w in traffic:
            if (w.route or w.controlled) and w.distance<48.:
                closest.append(w)
        closest.sort_custom(func(a: Wagen,b: Wagen)->bool: return a.distance<b.distance)
    for i in lamps.size():
        var light:=lamps[i]
        light.visible=i<mini(closest.size(),quality)
        if light.visible:
            var w:=closest[i]
            var power:=1.-smoothstep(27.,48.,w.distance)
            light.light_energy=12.8*low_beam*power
            var pitch:=w.dip+w.jolt.x
            var origin:=w.pose*Vector3(0.,float(w.meta.head[1])-pitch*float(w.meta.head[2]),w.half_length+.045)
            if w.blech:
                # The shared cone tracks the surviving lens. Keep a little
                # spill after crushing both so the road remains readable.
                var damage:=w.blech.lamps
                light.light_energy*=1.-.41*(damage.x+damage.y)
                origin+=w.left*((damage.y-damage.x)*float(w.meta.head[0]))
            light.transform=Transform3D(Basis.looking_at(w.forward-Vector3.UP*(.142+pitch),Vector3.UP),origin)
