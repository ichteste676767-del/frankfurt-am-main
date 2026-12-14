extends RefCounted
## The pedestrian field stores surface type in its top two bits and
## clearance in decimetres below it. Keep the bridge and quayside open.
## Just the goal and its short shooting lane are reserved while in use.
const Ways=preload("res://street/leben_wege.gd")
const Ball=preload("res://bolz/ball.gd")
var _ways: Ways
var _cells:=PackedInt32Array()
var _old:=PackedByteArray()
var _set:=PackedByteArray()

func setup(ways: Ways,origin: Vector3,yaw: float) -> void:
    _ways=ways
    var mid:=(Ball.SPOT+Ball.LINE)*.5
    var at:=origin+Basis(Vector3.UP,yaw)*Vector3(.0,.0,mid)
    var c:=Vector2(at.x,at.z)
    var scale:=ways._scale
    var pixel:=Vector2i(((c-ways._origin)*scale).floor())
    var steps:=ceili(8.*scale)
    var front:=Vector2(1.95,1.287)
    var post:=Vector2(.0,Ball.LINE-mid-.22)
    for y in range(pixel.y-steps,pixel.y+steps+1):
        for x in range(pixel.x-steps,pixel.x+steps+1):
            var p:=ways._origin+(Vector2(x,y)+Vector2(.5,.5))/scale
            var q:=(p-c).rotated(yaw)
            var delta:=(q-post).abs()-front
            var line:=Vector2(q.x,maxf(.0,absf(q.y)-3.69))
            var d:=minf(delta.max(Vector2.ZERO).length(),line.length()-1.53)
            if d>2.65: continue
            var cell:=x+y*ways._stride
            var previous:=ways.field[cell]
            var clearance:=maxi(0,floori(d*10.))
            if clearance>=(previous&63): continue
            var value:=(previous&192)|clearance
            _cells.append(cell)
            _old.append(previous)
            _set.append(value)
            ways.field[cell]=value

func release() -> void:
    for i in _cells.size():
        if _ways.field[_cells[i]]==_set[i]:
            _ways.field[_cells[i]]=_old[i]
    _cells.clear()
    _old.clear()
    _set.clear()
    _ways=null
