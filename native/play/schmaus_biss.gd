extends RefCounted
## Cut an actual crescent into the presented mesh at mouth contact. Project
## the affected skin onto the inside of the bite, keeping the sandwich
## layers closed. No per-pixel clipping and no second draw call.
static func after(mesh: ArrayMesh,id: String,second: bool) -> ArrayMesh:
    var along:=Vector2(0,1)
    var center:=Vector2(.0,.069)
    var width:=.029
    match id:
        "dueruem":
            along=Vector2(.69,.724).normalized()
            center=along*.083
        "mandel":
            center=Vector2(.0,.028)
            width=.022
        "kranz","kaese","streusel":
            center=Vector2(.046,.044)
            along=Vector2(.5,.866).normalized()
        "adana":
            center=Vector2(.044,.045)
            width=.025
        "grie","doener","falafel","koefte":
            width=.033
        _:
            var size:=mesh.get_aabb()
            center=Vector2(size.end.x*.61,size.end.z*.71)
            along=Vector2(.65,.76).normalized()
            width=.022
    if second:
        if id=="dueruem":
            center=along*.062
        elif id in ["grie","doener","falafel","koefte"]:
            center=Vector2(-.034,.061)
        else:
            center.x*=-1.
            along.x*=-1.
    var a:=mesh.surface_get_arrays(0)
    var v: PackedVector3Array=a[Mesh.ARRAY_VERTEX]
    var normals: PackedVector3Array=a[Mesh.ARRAY_NORMAL]
    var colors: PackedColorArray=a[Mesh.ARRAY_COLOR]
    var side:=along.orthogonal()
    for i in v.size():
        var p:=Vector2(v[i].x,v[i].z)
        var lateral:=side.dot(p-center)
        if absf(lateral)>=width:
            continue
        var distance:=along.dot(p-center)
        var limit:=-sqrt(maxf(.0,width*width-lateral*lateral))
        if distance<=limit:
            continue
        # A trace of the original depth prevents coplanar crumbs.
        var depth:=lerpf(limit,distance,.072)+sin(lateral*729.+v[i].y*307.)*.00054
        p+=along*(depth-distance)
        v[i]=Vector3(p.x,v[i].y,p.y)
        var face:=along*(-limit)-side*lateral
        var slope:=Vector3(face.x,.005,face.y).normalized()
        normals[i]=normals[i].lerp(slope,.78).normalized()
        colors[i]=colors[i].lerp(Color(.78,.51,.22),.09)
    a[Mesh.ARRAY_VERTEX]=v
    a[Mesh.ARRAY_NORMAL]=normals
    a[Mesh.ARRAY_COLOR]=colors
    var result:=ArrayMesh.new()
    result.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,a)
    return result
