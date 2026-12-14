extends Node3D
## The three tins are the percussion section. Each has a loose tether,
## its own ground contact and rolling phase. The ticket punch at the bow
## uses one small MultiMesh, only while the paper is in flight.
const TINT:=["f6b337","dc4554","30bcca"]
const CORD:=[.48,.65,.82]
const R:=.046
var _case: MeshInstance3D
var _tins: Array[MeshInstance3D]=[]
var _strings: Array[MeshInstance3D]=[]
var _speed: Array[Vector3]=[]
var _spin:=Vector3.ZERO
var _previous:=Vector3.INF
var _ticket: MultiMeshInstance3D
var _age:=5.
var _force:=.0

# Merge small trim, wheels and enamel surfaces into a single draw.
static func batch(parts: Array,metal:=.25) -> ArrayMesh:
    var st:=SurfaceTool.new()
    st.begin(Mesh.PRIMITIVE_TRIANGLES)
    for part in parts:
        var arrays: Array=part[0].get_mesh_arrays()
        var t: Transform3D=part[1]
        var normal:=t.basis.inverse().transposed()
        var color:=Color(part[2]).srgb_to_linear()
        for j in arrays[Mesh.ARRAY_INDEX]:
            st.set_color(color)
            st.set_normal((normal*arrays[Mesh.ARRAY_NORMAL][j]).normalized())
            st.add_vertex(t*arrays[Mesh.ARRAY_VERTEX][j])
    var mat:=StandardMaterial3D.new()
    mat.vertex_color_use_as_albedo=true
    mat.metallic=metal
    mat.roughness=.32
    st.set_material(mat)
    return st.commit()

static func piece(mesh: Mesh,where: Vector3,size_: Vector3,color: String,rot:=Basis.IDENTITY) -> Array:
    return [mesh,Transform3D(rot.scaled_local(size_),where),color]

static func trim(parent: Node,mesh: Mesh) -> MeshInstance3D:
    var item:=MeshInstance3D.new()
    item.mesh=mesh
    item.layers=1<<15
    item.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    parent.add_child(item)
    return item

static func rosette(parent: Node,red: bool) -> MeshInstance3D:
    var petal:=SphereMesh.new()
    petal.rings=4
    petal.radial_segments=7
    var flowers:=[]
    for i in 12:
        var angle:=i*TAU/6.+.47*(i/6)
        var r:=.027 if i<6 else .016
        var center:=Vector3(sin(angle)*r,cos(angle)*r,.01 if i<6 else .026)
        flowers.append(piece(petal,center,Vector3(.034,.042,.024),"e71838" if red else "ffebd4",Basis(Vector3.FORWARD,angle)))
    flowers.append(piece(petal,Vector3(.0,.0,.033),Vector3.ONE*.027,"fdac44"))
    for s: float in [-1.,1.]:
        flowers.append(piece(petal,Vector3(s*.023,-.041,-.005),Vector3(.021,.071,.009),"548452",Basis(Vector3.BACK,s*.58)))
    return trim(parent,batch(flowers,.04))

static func _tin(color: String) -> ArrayMesh:
    var tube:=CylinderMesh.new()
    tube.top_radius=.5
    tube.bottom_radius=.5
    tube.height=1.
    tube.radial_segments=16
    tube.rings=1
    var pieces:=[piece(tube,Vector3.ZERO,Vector3(.087,.132,.087),color)]
    for s: float in [-1.,1.]:
        pieces.append(piece(tube,Vector3.UP*.067*s,Vector3(.092,.007,.092),"dad6c8"))
        pieces.append(piece(tube,Vector3.UP*.043*s,Vector3(.088,.009,.088),"fff7dd"))
        pieces.append(piece(tube,Vector3(.0,.071*s,.017),Vector3(.016,.002,.025),"4c3441"))
    return batch(pieces,.39)

func setup(item: MeshInstance3D) -> void:
    _case=item
    var string:=CylinderMesh.new()
    string.height=1.
    string.top_radius=.0036
    string.bottom_radius=.0036
    string.rings=1
    string.radial_segments=5
    var mat:=StandardMaterial3D.new()
    mat.albedo_color=Color("f7c771")
    string.material=mat
    for tint: String in TINT:
        _tins.append(trim(self,_tin(tint)))
        _strings.append(trim(self,string))
        _speed.append(Vector3.ZERO)
    # Wedding ribbon and a bright rosette on the back of the trolley.
    var box:=BoxMesh.new()
    var band:=[piece(box,Vector3(.016,.323,.0),Vector3(.294,.055,.394),"ffe7b0")]
    trim(_case,batch(band,.04))
    for sign_: float in [-1.,1.]:
        var rose:=rosette(_case,true)
        rose.position=Vector3(.013,.327,sign_*.199)
        rose.rotation.y=PI if sign_<.0 else .0
    top_level=true
    global_transform=Transform3D.IDENTITY

func strike(i: int) -> void:
    if _tins.is_empty(): return
    _speed[i%3].y=2.24
    _speed[i%3].x+=.43 if i%2 else -.43

func tow(dt: float,ground: float) -> void:
    var t:=_case.global_transform
    var anchor:=t*Vector3(.013,.143,-.152)
    var direction:=t.basis.z.slide(Vector3.UP).normalized()
    var side:=Vector3.UP.cross(direction)
    var reset:=not _previous.is_finite() or anchor.distance_squared_to(_previous)>2.25
    _previous=anchor
    for i in 3:
        var root_:=anchor+side*(i-1)*.067
        var p:=_tins[i].position
        var n:=maxi(1,ceili(dt*90.))
        var h:=dt/n
        if reset:
            p=root_-direction*CORD[i]*.72+side*(i-1)*.146
            p.y=ground+R
            _speed[i]=Vector3.ZERO
        for j in n:
            var prev:=p
            var v:=_speed[i]-Vector3.UP*9.81*h
            p+=v*h
            p=root_+(p-root_).limit_length(CORD[i])
            if p.y<ground+R:
                p.y=ground+R
                var impact:=maxf(.0,-v.y)
                v=(p-prev)/maxf(h,.0001)
                v*=exp(-5.3*h)
                v.y=impact*.29 if impact>.83 else .0
            else:
                v=(p-prev)/maxf(h,.0001)
            _speed[i]=v.limit_length(8.)
            _spin[i]+=(p-prev).dot(direction)/R
        _tins[i].transform=Transform3D(Basis(side,_spin[i])*Basis(Vector3.UP,atan2(direction.x,direction.z)+(i-1)*.37)*Basis(Vector3.BACK,1.51),p)
        var line:=p-root_
        _strings[i].transform=Transform3D(Basis(Quaternion(Vector3.UP,line.normalized())).scaled_local(Vector3(1.,line.length(),1.)),root_+line*.5)

func shower(where: Vector3,strength: float) -> void:
    if not _ticket:
        _ticket=MultiMeshInstance3D.new()
        _ticket.layers=1<<15
        _ticket.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
        var chip:=BoxMesh.new()
        chip.size=Vector3(.036,.0018,.072)
        var mat:=StandardMaterial3D.new()
        mat.vertex_color_use_as_albedo=true
        mat.roughness=.4
        chip.material=mat
        var m:=MultiMesh.new()
        m.transform_format=MultiMesh.TRANSFORM_3D
        m.mesh=chip
        m.use_colors=true
        m.instance_count=96
        for i in m.instance_count:
            m.set_instance_color(i,Color(["ffda86","e9274d","ffedd4","2ebfc2","fde47d"][i%5]))
        _ticket.multimesh=m
        add_child(_ticket)
    _age=.0
    _force=strength
    _ticket.position=where
    _ticket.show()

func flutter(dt: float) -> void:
    if not _ticket or not _ticket.visible: return
    _age+=dt
    if _age>3.9:
        _ticket.hide()
        return
    var mesh:=_ticket.multimesh
    for i in mesh.instance_count:
        var t:=maxf(.0,_age-float(i%9)*.026)
        var a:=2.39996*i
        var v:=Vector3(sin(a),.0,cos(a))
        var u:=.5+.5*sin(i*8.371)
        var speed:=3.6+u*2.15
        var peak:=speed*.135
        var y:=.57+speed*minf(peak,t)-3.7*pow(minf(peak,t),2.)
        var fall:=maxf(t-peak,.0)
        y-=fall*(.98+u*.44)+.116*sin(8.*fall+a)*minf(1.,fall*6.)
        var p:=v*(.47+u*_force)*(1.-exp(-t*1.7))
        p+=Vector3(.11*cos(a+5.*t),.0,.09*sin(a+4.*t))*clampf(y,.0,1.)
        p.y=maxf(.008,y)
        var roll:=smoothstep(.0,.34,y)
        var b:=Basis.from_euler(Vector3((t*12.+a)*roll,a+t,(t*7.+a)*roll))
        var scale_:=maxf(.001,(1.-smoothstep(3.1,3.88,_age))*smoothstep(.0,.08,t))
        mesh.set_instance_transform(i,Transform3D(b.scaled_local(Vector3.ONE*scale_),p))
