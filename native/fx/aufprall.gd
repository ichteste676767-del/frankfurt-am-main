extends MultiMeshInstance3D
## Fixed budgets for impact flecks, droplets and street stains. All ages
## follow world time so a paused game never loses the end of a reaction.
const N:=168
const MARKS:=36
const FADE:=43.
var stains:=MultiMeshInstance3D.new()
var _where:=PackedVector3Array()
var _age:=PackedFloat32Array()
var _size:=PackedFloat32Array()
var _next:=0
var _live:=.0
var points:=PackedVector3Array()
var speeds:=PackedVector3Array()
var ages:=PackedFloat32Array()
var lengths:=PackedFloat32Array()
var ground:=PackedByteArray()
var cursor:=0
var active:=.0

func _ready() -> void:
    _where.resize(MARKS)
    _age.resize(MARKS)
    _age.fill(FADE)
    _size.resize(MARKS)
    var plane:=PlaneMesh.new()
    var paint:=ShaderMaterial.new()
    paint.shader=preload("res://fx/spuren_blut.gdshader")
    plane.material=paint
    plane.size=Vector2.ONE
    stains.multimesh=MultiMesh.new()
    stains.multimesh.transform_format=MultiMesh.TRANSFORM_3D
    stains.multimesh.use_custom_data=true
    stains.multimesh.mesh=plane
    stains.multimesh.instance_count=MARKS
    stains.multimesh.visible_instance_count=0
    stains.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    stains.gi_mode=GeometryInstance3D.GI_MODE_DISABLED
    add_child(stains)
    points.resize(N)
    speeds.resize(N)
    ages.resize(N)
    lengths.resize(N)
    ground.resize(N)
    var quad:=QuadMesh.new()
    var shader:=ShaderMaterial.new()
    shader.shader=preload("res://fx/staub.gdshader")
    quad.material=shader
    multimesh=MultiMesh.new()
    multimesh.transform_format=MultiMesh.TRANSFORM_3D
    multimesh.use_custom_data=true
    multimesh.mesh=quad
    multimesh.instance_count=N
    multimesh.visible_instance_count=0
    cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    gi_mode=GeometryInstance3D.GI_MODE_DISABLED

func clear() -> void:
    _age.fill(FADE)
    _live=.0
    stains.multimesh.visible_instance_count=0
    lengths.fill(.0)
    active=.0
    multimesh.visible_instance_count=0

func burst(at: Vector3,floor_hit: bool) -> void:
    for k in (11 if floor_hit else 17):
        var i:=cursor
        cursor=(cursor+1)%N
        var phi:=float(i)*2.399963
        var size:=fposmod(.75487766*float(i),1.)
        var rad:=Vector3(cos(phi),.0,sin(phi))
        points[i]=at+rad*(.16 if floor_hit else .117)
        speeds[i]=rad*(.55+1.14*size)+Vector3.UP*(.17+.28*size if floor_hit else .68+1.42*sin(phi*.72))
        lengths[i]=(.43 if floor_hit else .18)+.24*size
        ages[i]=.0
        ground[i]=int(floor_hit)
    active=maxf(active,.7)

func spray(at: Vector3,direction: Vector3,heavy: bool) -> void:
    for k in (64 if heavy else 30):
        var i:=cursor
        cursor=(cursor+1)%N
        var a:=i*2.399963
        var u:=fposmod(i*.75487766,1.)
        var v:=fposmod(i*.56984,1.)
        var drift:=Vector3(sin(a),cos(a),sin(2.37*a))
        points[i]=at+drift*.057
        speeds[i]=drift*(.29+u*1.75)+direction*(.24+v*1.87)
        speeds[i].y+=.46 if heavy else .21
        lengths[i]=.21+.34*v
        ages[i]=.0
        ground[i]=3 if k%6==0 else 2
    active=maxf(active,.6)

func mark(at: Vector3,radius: float) -> void:
    var ray:=PhysicsRayQueryParameters3D.create(at+Vector3.UP*.48,at-Vector3.UP*1.6,1)
    var floor_hit:=get_world_3d().direct_space_state.intersect_ray(ray)
    if floor_hit.is_empty() or floor_hit.normal.y<.94:
        return
    _where[_next]=floor_hit.position+Vector3.UP*(.012+.0004*_next)
    _age[_next]=.0
    _size[_next]=radius
    _next=(_next+1)%MARKS
    _live=FADE
    active=FADE

func _stains(dt: float) -> void:
    _live=maxf(.0,_live-dt)
    var n:=0
    for i in MARKS:
        if _age[i]>=FADE:
            continue
        _age[i]+=dt
        var span:=_size[i]*(.45+.55*smoothstep(.0,1.8,_age[i]))
        var basis:=Basis(Vector3.UP,i*2.39996).scaled_local(Vector3(span,1.,span*.74))
        stains.multimesh.set_instance_transform(n,Transform3D(basis,_where[i]))
        stains.multimesh.set_instance_custom_data(n,Color(_age[i]/FADE,float(i)/MARKS,.0,1.))
        n+=1
    stains.multimesh.visible_instance_count=n

func tick(dt: float,camera: Camera3D) -> void:
    if active<=.0:
        return
    active=maxf(.0,active-dt)
    if _live>.0: _stains(dt)
    var n:=0
    var basis:=camera.global_basis
    for i in N:
        var age:=ages[i]+dt
        if age>=lengths[i]:
            continue
        ages[i]=age
        var u:=age/lengths[i]
        var dust:=ground[i]==1
        var offset:=speeds[i]*((1.-exp(-age*3.1))/3.1)
        if not dust:
            offset.y-=3.9*age*age
        var radius:=(.16+.42*u if dust else .013+.048*lengths[i])
        var shape:=Vector3(radius*1.35,radius*.61,1.)
        var facing:=basis if dust else basis.rotated(basis.z,i*2.39)
        if ground[i]>=2:
            var r:=.011+.016*fposmod(i*.75488,1.)
            shape=Vector3(r*1.8,r,1.) if ground[i]==2 else Vector3.ONE*(.105+.32*u)
            var screen_speed:=basis.transposed()*(speeds[i]*exp(-3.1*age)-Vector3.UP*7.8*age)
            facing=basis.rotated(basis.z,atan2(screen_speed.y,screen_speed.x))
        multimesh.set_instance_transform(n,Transform3D(facing.scaled_local(shape),points[i]+offset))
        multimesh.set_instance_custom_data(n,Color(u,float(ground[i]),float(i%4)/3.,1.))
        n+=1
    multimesh.visible_instance_count=n
