extends RefCounted
## Seven surveyed, independently indexed panes form the arc under the existing
## cantilever on Neue Mainzer Straße. Their head rail stays in the original
## shell. The same vertices are used by ArrayOccluder3D. Physics has its own
## non-indexed triangle soup, so it needs the identical edit in world metres.
const ORIGIN := Vector3(-270.8, 0., -435.7)
const YAW := -1.067
const LINTEL := 3.78

static func _bay(p: Vector3) -> bool:
    if absf(p.x + 284.8) > 3. or absf(p.z + 428.) > 4.5:
        return false
    var m := (p - ORIGIN).rotated(Vector3.UP, -YAW)
    return absf(m.x) < 4.56 and m.z > 15.29 and m.z < 16.02

static func open(row: Array, arrays: Array, faces: PackedVector3Array, _opaque: PackedInt32Array) -> void:
    if row[0] != -231 or row[1] != -468:
        return
    var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
    var uv: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV]
    var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
    var raised := {}
    for i in range(0, indices.size(), 3):
        var a := indices[i]
        var b := indices[i+1]
        var c := indices[i+2]
        if not (_bay(vertices[a]) and _bay(vertices[b]) and _bay(vertices[c])):
            continue
        for k: int in [a, b, c]:
            if vertices[k].y < .01:
                # The tower surface uses a continuous metre-based v coordinate.
                raised[k] = true
    if raised.size() != 14:
        push_error("Geometrie der Main-Tower-Pforte prüfen.")
        return
    for k: int in raised:
        vertices[k].y = LINTEL
        uv[k].y -= LINTEL / arrays[Mesh.ARRAY_TEX_UV2][k].y
    for i in range(0, faces.size(), 3):
        if not (_bay(faces[i]) and _bay(faces[i+1]) and _bay(faces[i+2])):
            continue
        for j in range(i, i + 3):
            if faces[j].y < .01:
                faces[j].y = LINTEL

## Continuous mix for the rubber entrance mat, street noise and rainfall.
static func depth(p: Vector3) -> float:
    var m := (p - ORIGIN).rotated(Vector3.UP, -YAW)
    if absf(m.x) > 4.49 or m.z < 5. or (m.z < 7.84 and absf(m.x) > 1.4):
        return 0.
    return smoothstep(.0, 1.85, 16.08 - m.z)
