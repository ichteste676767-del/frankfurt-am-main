extends RefCounted
## A small kitchen in millimetres. Indexed surfaces share a single finish
## and draw call per moving part. Colours are specified in sRGB.
var _v:=PackedVector3Array()
var _n:=PackedVector3Array()
var _c:=PackedColorArray()
var _ix:=PackedInt32Array()
var _dyes: Dictionary={}
var rng:=RandomNumberGenerator.new()
var paint:=Transform3D.IDENTITY

func _init(seed_: int=69) -> void:
    rng.seed=seed_

func _color(ink: String) -> Color:
    if not _dyes.has(ink):
        _dyes[ink]=Color(ink).srgb_to_linear()
    return _dyes[ink]

func _pt(point: Vector3,n: Vector3,tint: Color) -> void:
    _v.push_back((paint*point)*.001)
    _n.push_back(paint.basis*n)
    _c.push_back(tint)

func _quad(a: int,b: int,c: int,d: int) -> void:
    _ix.push_back(a)
    _ix.push_back(c)
    _ix.push_back(b)
    _ix.push_back(a)
    _ix.push_back(d)
    _ix.push_back(c)

func _rings(base: int,count: int) -> void:
    for j in count:
        var k:=(j+1)%count
        _quad(base+j,base+k,base+count+k,base+count+j)

func surface() -> ArrayMesh:
    if _v.is_empty():
        return null
    var a:=[]
    a.resize(Mesh.ARRAY_MAX)
    a[Mesh.ARRAY_VERTEX]=_v
    a[Mesh.ARRAY_NORMAL]=_n
    a[Mesh.ARRAY_COLOR]=_c
    a[Mesh.ARRAY_INDEX]=_ix
    var mesh:=ArrayMesh.new()
    mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,a)
    return mesh

func speck(c: Color,w: float) -> Color:
    var r:=rng.randf_range(1.-w,1.+w)
    return Color(c.r*r,c.g*r,c.b*r)

# Sweep a section from base to lip. A returning profile gives a hollow
# porcelain cup with a smoothly rounded rim and a real inner wall.
func turn(ink: String,at: Vector3,profile: Array,n:=32,depth:=1.,rough:=.0) -> void:
    var c:=_color(ink)
    var noise:=rng.randf_range(.0,TAU)
    for i in range(0,profile.size(),2):
        var r:=maxf(.018,profile[i])
        var y: float=profile[i+1]
        var b:=maxi(0,i-2)
        var a:=mini(profile.size()-2,i+2)
        var slope:=Vector2(profile[a+1]-profile[b+1],profile[b]-profile[a]).normalized()
        var base:=_v.size()
        for j in n:
            var u:=TAU*j/n
            var k:=1.+rough*(.41*sin(u*5.+noise)+.32*sin(u*7.+.317)+.27*sin(u*3.+y*.21))
            var pos:=at+Vector3(sin(u)*r*k,y,cos(u)*r*k*depth)
            var normal:=Vector3(sin(u)*slope.x,slope.y,cos(u)*slope.x/depth).normalized()
            _pt(pos,normal,speck(c,rough*1.72) if rough>.0 else c)
        if i>0:
            _rings(base-n,n)

func disk(ink: String,at: Vector3,r: float,h: float,n:=24,depth:=1.,rough:=.0) -> void:
    turn(ink,at,[.01,0,r*.98,0,r,.12*h,r,.86*h,r*.973,h,.01,h],n,depth,rough)

func blob(ink: String,at: Vector3,r: Vector3,angle:=.0,noise:=.0,n:=10,tilt:=.0) -> void:
    var rot:=Basis(Vector3.UP,angle)*Basis(Vector3.RIGHT,tilt)
    var c:=_color(ink)
    var m:=maxi(4,n/2)
    for k in m+1:
        var a:=PI*(float(k)/m-.5)*.995
        var y:=sin(a)
        var radius:=cos(a)
        var base:=_v.size()
        for j in n:
            var p:=TAU*j/n
            var pos:=Vector3(sin(p)*radius,y,cos(p)*radius)
            var v:=1.+rng.randf_range(-noise,noise) if noise>.0 else 1.
            _pt(at+rot*(pos*r*v),rot*(pos/r).normalized(),speck(c,noise*2.) if noise>.0 else c)
        if k>0:
            _rings(base-n,n)

func tube(ink: String,path: PackedVector3Array,r: float,n:=7,end:=1.) -> void:
    var x:=Vector3.ZERO
    var c:=_color(ink)
    for i in path.size():
        var z:=path[ maxi(0,i-1) ].direction_to(path[mini(path.size()-1,i+1)])
        if i==0:
            x=z.cross(Vector3.UP if absf(z.y)<.9 else Vector3.RIGHT)
        x=x.slide(z).normalized()
        var y:=z.cross(x)
        var radius:=r*lerpf(1.,end,float(i)/(path.size()-1))
        var base:=_v.size()
        for j in n:
            var a:=TAU*j/n
            var normal:=x*cos(a)+y*sin(a)
            _pt(path[i]+normal*radius,normal,c)
        if i>0:
            _rings(base-n,n)

func ring(ink: String,at: Vector3,r: float,gauge: float,n:=28,depth:=1.,tilt:=.0) -> void:
    var line:=PackedVector3Array()
    for i in n+1:
        var a:=TAU*i/n
        line.append(at+Vector3(cos(a)*r,sin(a)*tilt,sin(a)*r*depth))
    tube(ink,line,gauge,6)

func contact(x: float,z: float,rx: float,rz: float,angle:=.0) -> void:
    const N:=24
    for k in 6:
        var r:=maxf(.001,1.-k*.2)
        var base:=_v.size()
        var ink:=Color(.040,.012,.002,.62*(1.-r*r)*(1.-r))
        for i in N:
            var a:=TAU*i/N
            var p:=Vector2(x,z)+Vector2(rx*sin(a),rz*cos(a)).rotated(-angle)*r
            var rim:=Vector2(p.x,p.y/.955).length()
            var h:=.7+maxf(.0,rim-55.)*.17+maxf(.0,rim-69.)*.25
            _pt(Vector3(p.x,h,p.y),Vector3.UP,ink)
        if k>0:
            _rings(base-N,N)

# Convex footprint in x,z, ordered from the near edge towards +x.
func slice_(ink: String,foot: PackedVector2Array,y: float,h: float) -> void:
    var c:=_color(ink)
    var mid:=Vector2.ZERO
    for p in foot: mid+=p
    mid/=foot.size()
    for i in foot.size():
        var a:=foot[i]
        var b:=foot[(i+1)%foot.size()]
        var flat:=Vector3(a.x,y,a.y)
        var other:=Vector3(b.x,y,b.y)
        var up:=Vector3.UP*h
        var normal:=(other-flat).cross(Vector3.UP).normalized()
        var base:=_v.size()
        _pt(flat,normal,c)
        _pt(other,normal,c)
        _pt(other+up,normal,c)
        _pt(flat+up,normal,c)
        _quad(base,base+1,base+2,base+3)
        for k in 2:
            var f:=Vector3.UP if k else Vector3.DOWN
            base=_v.size()
            _pt(Vector3(mid.x,y+k*h,mid.y),f,c)
            _pt(flat+up*k,f,c)
            _pt(other+up*k,f,c)
            _ix.push_back(base)
            _ix.push_back(base+1+k)
            _ix.push_back(base+2-k)

func slab(ink: String,at: Vector3,w: float,h: float,d: float,angle:=.0,bevel:=.0) -> void:
    var foot:=PackedVector2Array()
    for i in 4:
        var center:=Vector2((w*.5-bevel)*(1 if i==1 or i==2 else -1),(d*.5-bevel)*(1 if i<2 else -1))
        for j in (5 if bevel>0. else 1):
            var a:=(2.-i-j*.25)*PI*.5
            var p:=center+Vector2(cos(a),sin(a))*bevel
            foot.append(Vector2(at.x,at.z)+p.rotated(-angle))
    slice_(ink,foot,at.y,h)
