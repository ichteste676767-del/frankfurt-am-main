extends RefCounted
## Pedestrians use a separate quarter-metre distance field. They do not
## query the StaticBody3D in normal locomotion. Limit the existing clearance
## locally, retaining both surface bits and all closer kerbs or obstacles.
const Ways=preload("res://street/leben_wege.gd")
var _ways: Ways
var _before:=PackedInt32Array()
var _after:=PackedInt32Array()
var _indices:=PackedInt32Array()

func occupy(ways: Ways,at: Vector3,yaw: float) -> void:
    _ways=ways
    var centre:=Vector2(at.x,at.z)
    var scale:=ways._scale
    var cell:=Vector2i(((centre-ways._origin)*scale).floor())
    # clear() advances at most 2.1 m per sample on an unrestricted road.
    var radius:=ceili(4.5*scale)
    for y in range(cell.y-radius,cell.y+radius+1):
        for x in range(cell.x-radius,cell.x+radius+1):
            var p:=ways._origin+(Vector2(x,y)+Vector2(.5,.5))/scale
            var q:=(p-centre).rotated(yaw)
            var rect:=(q-Vector2(.0,.275)).abs()-Vector2(1.13,.476)
            var separation:=rect.max(Vector2.ZERO).length()-.115
            var n:=x+y*ways._stride
            var old:=ways.field[n]
            var clearance:=maxi(0,floori(separation*10.))
            if clearance>=(old&63): continue
            var new_cell:=(old&192)|clearance
            _before.append(old)
            _after.append(new_cell)
            _indices.append(n)
            ways.field[n]=new_cell

func release() -> void:
    for i in _indices.size():
        if _ways.field[_indices[i]]==_after[i]:
            _ways.field[_indices[i]]=_before[i]
    _ways=null
    _before.clear()
    _after.clear()
    _indices.clear()
