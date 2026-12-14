extends RefCounted

## Die Zeil-Bügel und die Baumscheibe teilen sich einen sichtbaren
## MultiMesh. Für ihren Schatten genügen die äußeren Ringe und Stützen.
## Alle Profile und Normalen direkt aus der Geometrie in
## tools/native/stadtgruen-zeil.mjs übernehmen. Auch beim skalierten
## Stamm läuft so der originale Vertex-Shader mit dem gleichen Bügelmaß.

static func _strip(indices: PackedInt32Array,a: int,b: int,c: int,d: int) -> void:
    indices.append_array(PackedInt32Array([a,c,b,b,c,d]))

static func _pipe(indices: PackedInt32Array,start: int,end: int) -> void:
    # Oben, außen, unten und innen am sechseckigen Rundstahl.
    for j in [0,1,3,4]:
        var k: int=(j+(1 if j%3==0 else 2))%6
        _strip(indices,start+j,start+k,end+j,end+k)

static func mesh(source: Array,material: Material) -> ArrayMesh:
    var points: PackedVector3Array=source[Mesh.ARRAY_VERTEX]
    var uv: PackedVector2Array=source[Mesh.ARRAY_TEX_UV]
    # Drei geschlossene Ringe mit je 28 Stationen, vier Stützen samt
    # Schraubfüßen und zehn konzentrische Ringe der Scheibe. Bei einem
    # anderen Archivformat weiterhin das vollständige Modell verwenden.
    const BASE=3*28*6+4*84
    if points.size()<BASE+480 or uv[BASE-1].x<1. or uv[BASE]!=Vector2.ZERO or not is_equal_approx(uv[BASE+432].x,.898):
        return null
    var indices:=PackedInt32Array()
    for ring in 3:
        var first:=ring*28*6
        for i in range(0,28,2):
            _pipe(indices,first+i*6,first+((i+2)%28)*6)
    for post in 4:
        var first:=3*28*6+post*84
        for i in [0,1,3,5]:
            _pipe(indices,first+i*6,first+mini(6,i+(1 if i==0 else 2))*6)
    for i in range(0,48,2):
        var next:=(i+2)%48
        indices.append_array(PackedInt32Array([BASE,BASE+384+i,BASE+384+next]))
        _strip(indices,BASE+384+i,BASE+384+next,BASE+432+i,BASE+432+next)
    var a:=source.duplicate()
    a[Mesh.ARRAY_INDEX]=indices
    var result:=ArrayMesh.new()
    result.resource_name="rost_schatten"
    result.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,a)
    result.surface_set_material(0,material)
    return result
