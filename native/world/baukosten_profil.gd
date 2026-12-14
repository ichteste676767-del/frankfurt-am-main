extends RefCounted
## Compact the shared, hard-edged profile prototypes once at load time.
## The trim shader sends its face normal as a flat varying. Both possible
## provoking corners (first and last) must carry the surveyed normal.
## The centre index is free to reuse the position on the adjacent face.
## Never merge colour, roughness, emission or the actual window geometry.
static func compact(a: Array) -> void:
    var positions: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
    var normals: PackedVector3Array = a[Mesh.ARRAY_NORMAL]
    var colors: PackedColorArray = a[Mesh.ARRAY_COLOR]
    var uv: PackedVector2Array = a[Mesh.ARRAY_TEX_UV]
    var src: PackedInt32Array = a[Mesh.ARRAY_INDEX]
    # Leave any future smooth-shaded prototypes untouched.
    for j in range(0,src.size(),3):
        if normals[src[j]]!=normals[src[j+1]] or normals[src[j]]!=normals[src[j+2]]:
            return
    var idx := src.duplicate()
    # Quads in profile.pack share the diagonal 2 → 0. Rotate the second
    # triangle without changing winding or that diagonal.
    for j in range(0,src.size()-5,3):
        if src[j+3]==src[j]+1 and src[j+4]==src[j] and src[j+5]==src[j+2]:
            idx[j+3] = src[j+5]
            idx[j+4] = src[j+3]
            idx[j+5] = src[j+4]
    var points := PackedVector3Array()
    var dirs := PackedVector3Array()
    var dye := PackedColorArray()
    var tex := PackedVector2Array()
    var by_face := {}
    var by_point := {}
    for pass_ in 2:
        for i in idx.size():
            if (i%3==1)!=(pass_==1):
                continue
            var k := idx[i]
            var key := [positions[k],colors[k],uv[k]]
            var face := [positions[k],colors[k],uv[k],normals[k]]
            var id: int = by_point.get(key,-1) if pass_ else by_face.get(face,-1)
            if id==-1:
                id=points.size()
                points.append(positions[k])
                dirs.append(normals[k])
                dye.append(colors[k])
                tex.append(uv[k])
                by_face[face]=id
                by_point[key]=id
            idx[i]=id
    a[Mesh.ARRAY_VERTEX]=points
    a[Mesh.ARRAY_NORMAL]=dirs
    a[Mesh.ARRAY_TEX_UV]=tex
    a[Mesh.ARRAY_COLOR]=dye
    a[Mesh.ARRAY_INDEX]=idx
