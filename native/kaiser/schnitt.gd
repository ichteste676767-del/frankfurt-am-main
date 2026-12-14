extends RefCounted
## Sparse changes to the old facades. Indexed visible and occluder meshes
## share vertices. Colliders are independent, non-indexed triangle soup.
const Packed = preload("res://packed.gd")
const SLOTS:=[Mesh.ARRAY_VERTEX,Mesh.ARRAY_NORMAL,Mesh.ARRAY_TEX_UV,Mesh.ARRAY_TEX_UV2,Mesh.ARRAY_COLOR]
var _patch:=Packed.new("res://content/kaiser/schnitt.pack")
var _cursor:=0
var _origin:=Vector2(_patch.header.origin[0],_patch.header.origin[1])
var _right:=Vector2(cos(_patch.header.angle),-sin(_patch.header.angle))

func _replace(data: Variant) -> Variant:
    # Removed offsets sorted descending. Move the tail into each hole,
    # leaving all unrelated triangles (including other interiors) intact.
    var size: int=data.size()
    for i: int in _patch.next():
        size-=3
        for n in 3:
            data[i+n]=data[size+n]
    data.resize(size)
    data.append_array(_patch.next())
    return data

func open(row: Array,arrays: Array,faces: PackedVector3Array,occluder: PackedInt32Array) -> Array:
    if _cursor>=_patch.header.cuts.size():
        return [faces,occluder]
    var cut: Array=_patch.header.cuts[_cursor]
    if row[0]!=cut[0] or row[1]!=cut[1]:
        return [faces,occluder]
    _cursor+=1
    if arrays[Mesh.ARRAY_VERTEX].size()!=cut[2] or arrays[Mesh.ARRAY_INDEX].size()!=cut[3] or faces.size()!=cut[4] or occluder.size()!=cut[5]:
        push_error("Hausdaten geändert. Kaiserpassage neu schneiden.")
        _patch.skip(11)
        return [faces,occluder]
    for slot in SLOTS:
        arrays[slot].append_array(_patch.next())
    arrays[Mesh.ARRAY_INDEX]=_replace(arrays[Mesh.ARRAY_INDEX])
    return [_replace(faces),_replace(occluder)]

func ready() -> bool:
    return _cursor==_patch.header.cuts.size() and _patch.done()

func trim(row: Array,data: PackedFloat32Array) -> void:
    if row[1]<-10 or row[1]>-9 or row[2]<-1 or row[2]>0:
        return
    var count:=data.size()
    for i in range(count-16,-1,-16):
        if data[i+7]>4.21:
            continue
        var p:=Vector2(data[i+3],data[i+11])-_origin
        var x:=p.dot(_right)
        var d:=p.cross(_right)
        var cut:=false
        for zone: Array in _patch.header.zones:
            if x>zone[0]-.08 and x<zone[1]+.08 and d>zone[2]-.1 and d<zone[3]+.1:
                cut=true
                break
        if not cut:
            continue
        if row[0] in ["lisene","rinne"] and data[i+5]>4.52:
            var shorten:=4.16-data[i+7]
            data[i+5]-=shorten
            data[i+7]=4.16
            continue
        count-=16
        for j in 16:
            data[i+j]=data[count+j]
    if count!=data.size():
        data.resize(count)
