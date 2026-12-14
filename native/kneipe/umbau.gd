extends RefCounted
## Cut through both the survey and the thin, offset shop plane. The occluder
## reuses the visible vertex buffer. Physics uses its own triangle soup.
const ORIGIN:=Vector2(-674.6328125,-57.765625)
const AXIS:=Vector2(-.86973285675,.49352282286)
const LINTEL:=4.04

static func _front(p: Vector3) -> bool:
    var off:=Vector2(p.x,p.z)-ORIGIN
    return absf(AXIS.cross(off))<.095 and absf(absf(AXIS.dot(off))-5.795)<.025

static func cut(row: Array,arrays: Array,faces: PackedVector3Array) -> PackedVector3Array:
    if row[0]!=-631 or row[1]!=-68:
        return faces
    var points: PackedVector3Array=arrays[Mesh.ARRAY_VERTEX]
    var indices: PackedInt32Array=arrays[Mesh.ARRAY_INDEX]
    var uv: PackedVector2Array=arrays[Mesh.ARRAY_TEX_UV]
    var ground: Dictionary
    var colliders:=PackedInt32Array()
    for i in range(0,indices.size(),3):
        var a:=points[indices[i]]
        if not _front(a):
            continue
        var b:=points[indices[i+1]]
        var c:=points[indices[i+2]]
        if not (_front(b) and _front(c)) or minf(a.y,minf(b.y,c.y))>.001:
            continue
        for j in range(i,i+3):
            var k:=indices[j]
            if points[k].y<.001:
                ground[k]=[maxf(a.y,maxf(b.y,c.y)),minf(uv[indices[i]].y,minf(uv[indices[i+1]].y,uv[indices[i+2]].y))]
    for i in range(0,faces.size(),3):
        if not (_front(faces[i]) and _front(faces[i+1]) and _front(faces[i+2])):
            continue
        for j in range(i,i+3):
            if faces[j].y<.001:
                colliders.append(j)
    if ground.size()!=4 or colliders.size()!=6:
        push_error("Gleis 13 · Grundriss der Taunusstraße geändert")
        return faces
    for i in ground:
        uv[i].y=lerpf(uv[i].y,ground[i][1],LINTEL/ground[i][0])
        points[i].y=LINTEL
    arrays[Mesh.ARRAY_VERTEX]=points
    arrays[Mesh.ARRAY_TEX_UV]=uv
    for i in colliders:
        faces[i].y=LINTEL
    return faces
