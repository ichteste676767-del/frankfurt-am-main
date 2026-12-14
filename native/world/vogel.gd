extends Node3D
## Only nearby groups simulate. Their pivots come from the Blender meshes.
## A single MultiMesh per species carries the poses to the renderer.
const Packed=preload("res://packed.gd")
const DATA:="res://content/tiere/"
const SHADER=preload("res://world/vogel.gdshader")
const SQUARES:=[
    Vector2(450.8,-219.25),Vector2(429.9,-213.2),Vector2(449.,-229.8),
    Vector2(212.13,-519.22),Vector2(201.,-547.26),Vector2(412.6,-621.6),
    Vector2(401.79,-621.82),Vector2(563.,-259.3),Vector2(586.,-274.),
    Vector2(407.,-37.6),Vector2(472.,146.),Vector2(828.,-32.5)
]
const SHOALS:=[Vector2(405.,-20.),Vector2(469.,109.),Vector2(332.,42.),Vector2(805.,1.),Vector2(540.,47.)]
class Bird:
    var p:=Vector3.ZERO
    var home:=Vector3.ZERO
    var phase:=.0
    var spin:=.0
    var yaw:=.0
    var yaw_to:=.0
    var march:=.0
    var mode:=0
    var target:=Vector3.ZERO
    var from:=Vector3.ZERO
    var height:=.0
    var flight:=.0
    var elapsed:=.0
    var strength:=.0
    var delay:=.0
    var tone:=.0
    var length:=1.

var game
var batch: Array[MultiMesh]=[]
var total: Array[int]=[0,0,0,0]
var groups: Dictionary={}
var time:=.0
var launched:=0
var _sound_at:=-1.
var _random:=RandomNumberGenerator.new()
var _near: Array[Vector3]=[]
var _shore: Array[Vector3]=[]
var on_water:=PackedVector3Array()
var _active:=true
var _space: PhysicsDirectSpaceState3D

func setup(driver) -> void:
    game=driver
    _random.seed=450069
    var archive:=Packed.new(DATA+"tiere.bin")
    var tex:=Packed.texture(DATA+"federn.png")
    for id in archive.header.names:
        var arr: Array=[]
        arr.resize(Mesh.ARRAY_MAX)
        for key in [Mesh.ARRAY_VERTEX,Mesh.ARRAY_NORMAL,Mesh.ARRAY_TEX_UV,Mesh.ARRAY_COLOR,Mesh.ARRAY_TEX_UV2,Mesh.ARRAY_INDEX]:
            arr[key]=archive.next()
        var geo:=ArrayMesh.new()
        geo.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arr)
        var material:=ShaderMaterial.new()
        material.shader=SHADER
        material.set_shader_parameter("plumage",tex)
        material.set_shader_parameter("pigeon",id=="taube")
        material.set_shader_parameter("duck",id in ["ente","ente_w"])
        geo.surface_set_material(0,material)
        var group:=MultiMesh.new()
        group.transform_format=MultiMesh.TRANSFORM_3D
        group.use_custom_data=true
        group.use_colors=true
        group.mesh=geo
        group.instance_count=38 if id=="taube" else 10
        group.visible_instance_count=0
        batch.append(group)
        var node:=MultiMeshInstance3D.new()
        node.name=id
        node.multimesh=group
        node.extra_cull_margin=.52
        add_child(node)
    if game.klang.mix:
        var sound:=AudioStreamWAV.new()
        sound.mix_rate=24000
        sound.format=AudioStreamWAV.FORMAT_16_BITS
        sound.data=FileAccess.get_file_as_bytes(DATA+"flug.pcm")
        game.klang.mix.sounds["flug"]=sound
    # Anchor ducks in open water. Omit an entire shoal near bridges or banks.
    for q: Vector2 in SHOALS:
        var p:=Vector3(q.x,-4.,q.y)
        var open:=true
        for i in 12:
            if not game.city.river.water_at(p+Vector3.BACK.rotated(Vector3.UP,i*TAU/12.)*7.2):
                open=false
                break
        if open:
            _shore.append(p)

func _put(i: int,t: Transform3D,pose: Color,tone:=.55) -> void:
    var at:=total[i]
    var m:=batch[i]
    if at>=m.instance_count:
        return
    m.set_instance_transform(at,t)
    m.set_instance_custom_data(at,pose)
    m.set_instance_color(at,Color(1.,1.,1.,tone))
    total[i]+=1

func _ray(a: Vector3,b: Vector3) -> bool:
    return _space.intersect_ray(PhysicsRayQueryParameters3D.create(a,b,1)).is_empty()

func _clear(p: Vector3) -> bool:
    var ray:=PhysicsRayQueryParameters3D.create(p+Vector3.UP*2.37,p-Vector3.UP*.096,1)
    ray.hit_from_inside=true
    var hit:=_space.intersect_ray(ray)
    return hit and absf(hit.position.y)<.022 and hit.normal.y>.983 and not game.city.sectors.boden.has_opening(p)

func _new_flock(centre: Vector3,number: int) -> Array[Bird]:
    var list: Array[Bird]=[]
    for i in number:
        var b:=Bird.new()
        var dir:=Vector3.BACK.rotated(Vector3.UP,i*2.4+.12*centre.x)
        b.p=centre+dir*(.17+.197*i)
        if not _clear(b.p):
            continue
        b.phase=_random.randf()*TAU
        b.yaw=b.phase
        b.yaw_to=b.yaw
        b.home=centre
        b.tone=_random.randf()
        b.length=.92+_random.randf()*.233
        b.delay=.18+i*.105
        b.spin=_random.randf()*2.-1.
        list.append(b)
    return list

func _lift(b: Bird,away: Vector3) -> void:
    var angle:=atan2(away.x,away.z)+b.spin*.71
    var distance:=5.6+b.tone*3.47
    if b.p.distance_squared_to(b.home)>38.:
        var back:=b.home-b.p
        angle=lerp_angle(angle,atan2(back.x,back.z),.76)
    for i in [0,1,-1,2,-2,3]:
        var yaw: float=angle+i*.92
        var end:=b.p+Vector3.BACK.rotated(Vector3.UP,yaw)*distance
        if end.distance_squared_to(b.home)>167. or not _clear(end):
            continue
        var height:=1.63+1.24*b.tone
        var centre:=b.p.lerp(end,.5)+Vector3.UP*height
        if not _ray(b.p+Vector3.UP*.23,centre) or not _ray(centre,end+Vector3.UP*.23):
            continue
        var free:=true
        for p in _near:
            if p.distance_squared_to(end)<2.93:
                free=false
                break
        if not free:
            continue
        b.mode=3
        b.from=b.p
        b.target=end
        b.yaw_to=yaw
        b.height=height
        b.flight=distance/5.02+.1
        b.elapsed=0.
        b.delay=b.flight+.29
        launched+=1
        if time>_sound_at and game.klang.mix:
            _sound_at=time+.219
            game.klang.mix.play("flug",.193,.89+.19*b.tone,b.p)
        return
    b.delay=.32

func _pigeon(b: Bird,dt: float,player: Vector3) -> void:
    b.delay-=dt
    b.elapsed+=dt
    if b.mode!=3 and b.delay<=.0:
        var best:=INF
        var escape:=Vector3.ZERO
        for q in _near:
            var delta:=b.p-q
            delta.y=.0
            var range_:=.861 if q!=player else 1.16+minf(1.43,game.player.pace*.29)
            var d:=delta.length_squared()/(range_*range_)
            if d<best:
                best=d
                escape=delta
        if best<.78+b.tone*.39:
            _lift(b,escape)
    var tilt:=.0
    var roll:=.0
    var head:=.0
    var stride:=.0
    var pulse:=.0
    var y:=.0
    var extend:=.0
    if b.mode==3:
        var t:=minf(1.,b.elapsed/b.flight)
        # Thrust with bank, an arcing path, then flare before setting down.
        var u:=t-.089*sin(t*TAU)
        b.p=b.from.lerp(b.target,u)
        b.p.y=b.height*4.*t*(1.-t)
        extend=smoothstep(.0,.115,t)*(1.-smoothstep(.88,1.,t))
        pulse=(.145+.974*sin(b.elapsed*(36.+b.spin*3.)+b.phase))*extend
        tilt=(-.34+.49*t-.41*smoothstep(.74,.97,t))*extend
        roll=.212*b.spin*sin(t*TAU)
        head=.28*extend
        if t>=1.:
            b.mode=0
            b.elapsed=.0
    else:
        if b.elapsed>b.strength:
            b.elapsed=.0
            b.strength=_random.randf_range(.67,2.38)
            b.mode=_random.randi_range(0,2)
            b.yaw_to=b.yaw+_random.randf_range(-.95,.95)
            if b.mode==1:
                b.target=b.p+Vector3.BACK.rotated(Vector3.UP,b.yaw_to)*b.strength*.293
                if not _clear(b.target) or not _ray(b.p+Vector3.UP*.14,b.target+Vector3.UP*.14):
                    b.mode=0
        if b.mode==1:
            b.p=b.p.move_toward(b.target,.293*dt)
            b.march+=dt*14.1
            stride=sin(b.march)
            pulse=sin(2.*b.march)
            roll=.043*stride
        elif b.mode==2:
            var peck:=smoothstep(.0,.93,sin(time*6.02+b.phase))
            tilt=.43*peck
            head=1.09*peck
            y=.019*peck
        else:
            stride=.26*sin(time*1.41+b.phase)
    b.yaw=lerp_angle(b.yaw,b.yaw_to,1.-exp(-dt*(17. if b.mode==3 else 5.2)))
    var pose:=Basis.from_euler(Vector3(tilt,b.yaw,roll)).scaled(Vector3.ONE*b.length)
    _put(0,Transform3D(pose,b.p+Vector3.UP*y),Color(pulse,extend,head,stride),b.tone)

func _river(player: Vector3) -> void:
    if player.z< -118. or player.z>239.:
        return
    var river=game.city.river
    for home in _shore:
        if home.distance_squared_to(player)>71.*71.:
            continue
        for i in 5:
            var t:=time*.094+.43*i+home.x*.38
            var orbit:=Vector3(4.3*sin(t),0.,2.15*cos(t)+.38*sin(4.*t+i))
            var p:=home+orbit
            var flow: Vector3=river.current_at(p)
            p+=flow*.72
            var v:=p-player
            v.y=.0
            var reaction:=1.-smoothstep(.0,3.8,v.length())
            p+=v.normalized()*reaction*1.75
            if not river.water_at(p):
                continue
            p.y=river.surface_at(p)-.038
            var yaw:=atan2(4.3*cos(t),-2.15*sin(t)+1.52*cos(4.*t+i))
            yaw=lerp_angle(yaw,atan2(v.x,v.z),reaction)
            var f:=Vector3.BACK.rotated(Vector3.UP,yaw)
            var rise: float=river.base_level(p+f*.23)-river.base_level(p-f*.23)
            var frame:=Basis.from_euler(Vector3(-atan2(rise,.46),yaw,.057*sin(2.26*time+i)))
            on_water.append(p)
            _put(2+i%2,Transform3D(frame,p),Color(.0,.0,.0,.44*sin(i+time*.87)))
    for i in range(-2,3):
        var x:=floori(player.x/107.)+i
        var t:=time*.113+x*.697
        var p:=Vector3(107.*x+41.*sin(t),18.6+1.37*sin(2.*t+x),42.+28.*cos(t))
        var yaw:=atan2(41.*cos(t),-28.*sin(t))
        var stroke:=.106+.61*sin(23.*time+x)*smoothstep(.37,.84,sin(time*1.04+x))
        var frame:=Basis.from_euler(Vector3(.171,yaw,.276+.095*sin(t)))
        _put(1,Transform3D(frame,p),Color(stroke,1.,.0,.0))

func tick(dt: float) -> void:
    var p: Vector3=game.player.global_position
    var active: bool=game.city.weather.daylight>.079 and p.y<83. and not game.club.in_club
    if active!=_active:
        visible=active
        _active=active
    if not active:
        return
    time+=dt
    _space=get_world_3d().direct_space_state
    total.fill(0)
    _near.clear()
    if absf(p.y)<.94:
        _near.append(p)
        for other in game.leben.people:
            if other.distance<30. and not other.down and absf(other.global_position.y)<.47:
                _near.append(other.global_position)
        for q: Vector2 in SQUARES:
            var centre:=Vector3(q.x,.0,q.y)
            var distance:=p.distance_squared_to(centre)
            if distance>42.*42.:
                continue
            if not groups.has(q):
                groups[q]=_new_flock(centre,5+int(absf(q.x))%3)
            for b in groups[q]:
                _pigeon(b,dt,p)
    on_water.clear()
    _river(p)
    for i in batch.size():
        if total[i]!=batch[i].visible_instance_count:
            batch[i].visible_instance_count=total[i]
