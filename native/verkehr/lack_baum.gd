extends RefCounted
## Pick up the street trees already placed by the district. No tree search
## per vehicle and no second view of the world. The texture holds all 16
## local crown meshes as small, softly filtered leaf-density volumes.
const Archive=preload("res://packed.gd")
const PATH:="res://content/lack/kronen.lack"
const LIMIT:=8
const RANGE:=28.

var bounds: Array
var volume: ImageTexture3D
var _last:=Vector3.INF
var count:=0

func setup(materials: Array[ShaderMaterial]) -> void:
    if DisplayServer.get_name()=="headless" or not FileAccess.file_exists(PATH):
        return
    var file:=Archive.new(PATH)
    var side:=int(file.header.side)
    var plane:=side*side*16
    var raw: PackedByteArray=file.next()
    var slices: Array[Image]=[]
    for z in side:
        slices.append(Image.create_from_data(side*4,side*4,false,Image.FORMAT_R8,raw.slice(z*plane,(z+1)*plane)))
    volume=ImageTexture3D.new()
    if volume.create(Image.FORMAT_R8,side*4,side*4,side,false,slices)!=OK:
        volume=null
        return
    bounds=file.header.trees
    for mat in materials:
        mat.set_shader_parameter("crown_volume",volume)

func update(traffic,materials: Array[ShaderMaterial],quality: int) -> void:
    if not volume or not traffic._district or not traffic._camera:
        return
    var eye: Vector3=traffic._camera.global_position
    if quality<1 or eye.y>24.:
        _last=Vector3.INF
        return
    if _last.distance_squared_to(eye)<.81:
        return
    _last=eye
    var woods=traffic._district.sectors.get("baum")
    if not woods:
        return
    var reach:=Vector2.ONE*RANGE
    var center:=Vector2(eye.x,eye.z)
    var lo:=Vector2i(((center-reach)/woods.CELL).floor())
    var hi:=Vector2i(((center+reach)/woods.CELL).floor())
    var near: Array=[]
    for z in range(lo.y,hi.y+1):
        for x in range(lo.x,hi.x+1):
            var cell=woods._cells.get(Vector2i(x,z))
            if not cell: continue
            for tree in cell:
                if tree.pit=="" or tree.style<0 or tree.style>=bounds.size(): continue
                var at: Vector3=tree.tr.origin
                var d:=center.distance_squared_to(Vector2(at.x,at.z))
                if d<RANGE*RANGE:
                    near.append([d,tree])
    near.sort_custom(func(a,b):return a[0]<b[0])
    var n:=mini(LIMIT,near.size())
    if n==0 and count==0:
        return
    var limit:=sqrt(float(near[LIMIT][0])) if near.size()>LIMIT else RANGE
    var sites:=PackedVector4Array()
    var style:=PackedVector4Array()
    sites.resize(LIMIT)
    style.resize(LIMIT)
    for i in n:
        var t=near[i][1]
        var b: Array=bounds[t.style]
        var tr: Transform3D=t.tr
        var height:=tr.basis.y.length()
        var width:=tr.basis.x.length()
        var r:=width*float(b[1])
        var at:=tr.origin
        var weight:=1.-smoothstep(limit*.68,limit,sqrt(float(near[i][0])))
        sites[i]=Vector4(at.x,at.y+height*float(b[0]),at.z,r)
        style[i]=Vector4(r/(height*float(b[2])),tr.basis.x.x/width,tr.basis.z.x/width,float(t.style)+weight*.5)
    for mat in materials:
        if n!=count:
            mat.set_shader_parameter("crown_count",n)
        mat.set_shader_parameter("crown_sites",sites)
        mat.set_shader_parameter("crown_style",style)
    count=n
