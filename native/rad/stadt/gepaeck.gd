extends RefCounted
## Cargo on the 744 mm carrier. Four shared single-surface meshes.
## The whole assembly is outside the heel sweep, even in the bottom gear.
const CLOTH=preload("res://rad/stadt/gepaeck.gdshader")
const STRAP:="202529"
const BASE:="283138"
const PIPING:="14191e"
const RIM:="94a4a7"
const REFLECT:="fff3c9"
static var cache:Dictionary
var vertices:=PackedVector3Array()
var normals:=PackedVector3Array()
var colours:=PackedColorArray()
var indices:=PackedInt32Array()

static func fit(bike:Node3D,kind:int) -> void:
    if kind==0: return
    var item:=MeshInstance3D.new()
    item.name="Wochenmarkt" if kind==3 else "Packtasche"
    if not cache.has(kind):
        var make:=new()
        if kind==3:
            make.market()
        elif kind==4:
            make.pannier(1.,"285e64")
            make.pannier(-1.,"285e64")
        else:
            make.pannier(1. if kind==1 else -1.,"d99128" if kind==1 else "9e3434")
        cache[kind]=make.finish()
    item.mesh=cache[kind]
    item.skeleton=NodePath()
    bike.add_child(item)

func finish() -> ArrayMesh:
    var fields:=[]
    fields.resize(Mesh.ARRAY_MAX)
    fields[Mesh.ARRAY_VERTEX]=vertices
    fields[Mesh.ARRAY_NORMAL]=normals
    fields[Mesh.ARRAY_COLOR]=colours
    fields[Mesh.ARRAY_INDEX]=indices
    var mesh:=ArrayMesh.new()
    mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,fields)
    var mat:=ShaderMaterial.new()
    mat.shader=CLOTH
    mesh.surface_set_material(0,mat)
    return mesh

func _tint(col:String,shade:=1.) -> Color:
    var c:=Color(col).srgb_to_linear()*shade
    c.a=1. if col==REFLECT else .76 if col==RIM else .19
    return c

func _quad(a:Vector3,b:Vector3,c:Vector3,d:Vector3,col:Color) -> void:
    var n:=(d-a).cross(b-a).normalized()
    var i:=vertices.size()
    var triangle:=c==d
    for v:Vector3 in ([a,b,c] if triangle else [a,b,c,d]):
        vertices.append(v)
        normals.append(n)
        colours.append(col)
    indices.append_array([i,i+1,i+2] if triangle else [i,i+1,i+2,i,i+2,i+3])

# Sections share a rectangular plan with rolled corners. The edge radius
# is small for battens and generous for waterproof fabric and paper folds.
func _form(centre:Vector3,dims:Vector3,col:String,edge:=.003,axes:=Basis.IDENTITY,flare:=1.) -> void:
    var lo:=PackedVector3Array()
    var hi:=PackedVector3Array()
    var r:=minf(edge,minf(dims.x,dims.z)*.49)
    for k in 4:
        var a:=k*PI*.5
        var mid:=Vector3(signf(cos(a+.74))*(.5*dims.x-r),.0,signf(sin(a+.74))*(.5*dims.z-r))
        var count:=2 if edge<.012 else 4
        for j in count:
            var t:=a+PI*.5*j/(count-1)
            var xy:=mid+Vector3(cos(t),.0,sin(t))*r
            lo.append(centre+axes*(xy*flare-Vector3.UP*dims.y*.5))
            hi.append(centre+axes*(xy+Vector3.UP*dims.y*.5))
    var tint:=_tint(col)
    var base:=_tint(col,.73)
    var top:=centre+axes.y*dims.y*.5
    var foot:=centre-axes.y*dims.y*.5
    for i in lo.size():
        _quad(lo[i-1],lo[i],hi[i],hi[i-1],tint)
        _quad(hi[i-1],hi[i],top,top,tint)
        _quad(lo[i],lo[i-1],foot,foot,base)

func _fruit(at:Vector3,size:Vector3,col:String,axes:=Basis.IDENTITY,n:=10) -> void:
    var first:=vertices.size()
    var steps:=maxi(4,n/2)
    for j in steps+1:
        var a:=(float(j)/steps-.5)*PI
        var tint:=_tint(col,.78+.22*sin(a))
        for i in n:
            var t:=TAU*i/n
            var normal:=Vector3(cos(t)*cos(a),sin(a),sin(t)*cos(a))
            vertices.append(at+axes*(normal*size))
            normals.append(axes*(normal/size).normalized())
            colours.append(tint)
            if j>0:
                var b:=first+(j-1)*n+i
                var c:=first+(j-1)*n+(i+1)%n
                indices.append_array([b,c,b+n,b+n,c,c+n])

func pannier(hand:float,col:String) -> void:
    var x:=.169*hand
    var p:=Vector3(x,.548,-.666)
    _form(p,Vector3(.171,.354,.35),col,.046,Basis.IDENTITY,.84)
    _form(p+Vector3.DOWN*.152,Vector3(.15,.076,.304),BASE,.039,Basis.IDENTITY,.94)
    _form(p+Vector3.UP*.172,Vector3(.182,.072,.362),PIPING,.043)
    _form(p+Vector3.UP*.193,Vector3(.169,.053,.359),col,.041)
    # Concealed hooks on the brazed side rail, sewn webbing and buckles.
    for z in [-.764,-.567]:
        _form(Vector3(.092*hand,.742,z),Vector3(.081,.036,.039),STRAP)
        _form(Vector3(x,.771,z),Vector3(.181,.012,.033),STRAP)
        _form(Vector3(.259*hand,.716,z),Vector3(.009,.109,.032),STRAP)
        _form(Vector3(.265*hand,.672,z),Vector3(.012,.036,.043),RIM)
        _form(Vector3(.273*hand,.674,z),Vector3(.008,.015,.031),STRAP)
        _form(Vector3(.256*hand,.620,z),Vector3(.01,.079,.023),STRAP)
    var outer:=.25*hand
    _form(Vector3(outer,.529,-.666),Vector3(.024,.135,.229),BASE,.009)
    _form(Vector3(outer,.588,-.666),Vector3(.032,.014,.225),PIPING)
    _form(Vector3(.268*hand,.573,-.737),Vector3(.008,.032,.011),RIM)
    _form(Vector3(.264*hand,.489,-.664),Vector3(.004,.016,.172),REFLECT,.001)
    _form(Vector3(x,.623,-.842),Vector3(.101,.032,.011),REFLECT,.003)
    _form(Vector3(x,.486,-.836),Vector3(.104,.05,.009),STRAP)
    _form(Vector3(x,.486,-.843),Vector3(.076,.024,.008),"e25639")

func market() -> void:
    var green:="135943"
    var deep:="153e35"
    var mid:=Vector3(.0,.768,-.675)
    _form(mid,Vector3(.357,.029,.323),deep,.018)
    for i in 3:
        var y:=.819+i*.066
        for side in [-1.,1.]:
            var s:=float(side)
            _form(Vector3(.173*s,y,mid.z),Vector3(.014,.047,.318),green)
            if i<2:
                _form(Vector3(.0,y,mid.z+.152*s),Vector3(.348,.047,.015),green)
            else:
                _form(Vector3(.0,y+.016,mid.z+.152*s),Vector3(.348,.021,.015),green)
                for k in [-1.,1.]:
                    _form(Vector3(.12*float(k),y-.009,mid.z+.152*s),Vector3(.10,.033,.014),green)
    for x in [-.15,.15]:
        for z in [-.137,.137]:
            _form(Vector3(x,.87,mid.z+z),Vector3(.033,.206,.023),deep)
    _form(Vector3(.0,.886,-.837),Vector3(.209,.037,.005),"d4b481")
    for x in [-.108,.108]:
        _form(Vector3(x,.888,-.845),Vector3(.012,.02,.008),RIM)
    # Paper sleeve with two scored loaves, loose fruit and leafy greens.
    var tilt:=Basis(Vector3.BACK,-.24)*Basis(Vector3.RIGHT,-.21)
    _form(mid+Vector3(.053,.151,-.017),Vector3(.16,.244,.157),"ad753d",.018,tilt,.75)
    for i in 2:
        var axis:=tilt*Basis(Vector3.BACK,-.131+i*.24)
        var loaf:=mid+Vector3(.052+.069*i,.324-.059*i,-.045+.026*i)
        _fruit(loaf,Vector3(.036,.16,.034),"e9a14b",axis,12)
        for j in 3:
            _fruit(loaf+axis*Vector3(.0,-.021+j*.046,-.030),Vector3(.022,.007,.006),"ffda92",axis*Basis(Vector3.BACK,.41),8)
    for i in 7:
        var a:=TAU*i/7.
        _fruit(mid+Vector3(-.084+.044*sin(a),.22,.042+.041*cos(a)),Vector3(.037,.129,.024),
            "508132" if i%2 else "749941",Basis(Vector3.UP,a)*Basis(Vector3.RIGHT,.29+.053*i),8)
    for i in 4:
        _fruit(mid+Vector3(-.115+.063*(i%2),.159+.061*floori(i*.5),-.096+.012*sin(i)),Vector3(.041,.038,.041),
            "d54c2b" if i==2 else "ec8528",Basis.IDENTITY,10)
