extends RefCounted

## Private index produced by tools/native/fussweg.mjs. A route is the
## intersection of two sorted junction lists and two short linked walks.
## All decoding happens when the navigation object is created at load time.
const Pack=preload("res://packed.gd")
const PLAN:="res://content/fussweg/plan.bin"
const GRID:=20.
var points:PackedVector2Array
var _offsets:PackedInt32Array
var _hubs:PackedInt32Array
var _steps:PackedInt32Array
var _cost:PackedFloat32Array
var _grid:PackedInt32Array
var _street:PackedInt32Array
var _names:Array
var _origin:Vector2
var _stride:int
var _scale:float
var _bounds:Rect2
var _bins:={}
var _first:=-1
var _last:=-1

func _init() -> void:
    if not FileAccess.file_exists(PLAN):
        return
    var data:=Pack.new(PLAN)
    points=data.next()
    _offsets=data.next()
    _hubs=data.next()
    _steps=data.next()
    _cost=data.next()
    _grid=data.next()
    _street=data.next()
    assert(data.done())
    var h:=data.header
    _names=h.names
    _origin=Vector2(h.origin[0],h.origin[1])
    _scale=h.scale
    _stride=h.stride
    _bounds=Rect2(_origin,Vector2(_stride,float(_grid.size())*16./_stride)/_scale)
    for i in points.size():
        var tile:=Vector2i((points[i]/GRID).floor())
        if not _bins.has(tile): _bins[tile]=[]
        _bins[tile].append(i)

func street(id:int) -> String:
    return _names[_street[id]] if id>=0 else ""

func clearance(p:Vector2) -> int:
    if not _bounds.has_point(p):return 0
    var q:=(p-_origin)*_scale
    var i:=int(q.x)+int(q.y)*_stride
    if q.x>=_stride or i>=_grid.size()*16:return 0
    return (_grid[i>>4]>>((i&15)<<1))&3

## The long legs were already checked against every touched cell offline.
## Only short joins at the current position and the final doorway need a
## fresh sight line. Never shortcut through a building or across the river.
func clear(a:Vector2,b:Vector2,minimum:=2) -> bool:
    if not _bounds.has_point(a) or not _bounds.has_point(b):return false
    var start:=(a-_origin)*_scale
    var delta:=(b-a)*_scale
    var count:=maxi(1,ceili(maxf(absf(delta.x),absf(delta.y))*1.55))
    var step:=delta/count
    var cells:=_grid.size()*16
    for j in count:
        var p:=start+step*j
        var k:=int(p.x)+int(p.y)*_stride
        if p.x>=_stride or k>=cells:return false
        if ((_grid[k>>4]>>((k&15)<<1))&3)<minimum:return false
    return clearance(b)>=minimum

# Search only the adjacent bins. Try close candidates first, so that a
# lamp between two nearby points cannot put us on the far side of a wall.
func _near(at:Vector2,minimum:int) -> PackedInt32Array:
    var tile:=Vector2i((at/GRID).floor())
    var choices:=PackedInt32Array()
    var gaps:=PackedFloat32Array()
    for x in range(tile.x-1,tile.x+2):
        for y in range(tile.y-1,tile.y+2):
            var bin:Variant=_bins.get(Vector2i(x,y))
            if bin==null:continue
            for id:int in bin:
                var d:=points[id].distance_squared_to(at)
                if d>=GRID*GRID:continue
                if d<.08:
                    return PackedInt32Array([id])
                var k:=gaps.bsearch(d)
                gaps.insert(k,d)
                choices.insert(k,id)
    var out:=PackedInt32Array()
    for id in choices:
        if clear(at,points[id],minimum):
            out.append(id)
            if out.size()==3:break
    return out

# Some kerbs are narrower than the preferred route. Allow the last step
# back onto the surveyed paving, with no change to the original map pin.
func approach(at:Vector2,radius:float) -> Vector2:
    if not _bounds.has_point(at):return Vector2.INF
    if clearance(at)>0:return at
    var p:=at
    var r:=.32
    while r<=radius:
        var angle:=0.
        for i in 16:
            p=at+Vector2.from_angle(angle)*r
            if clearance(p)>=2:
                return p
            angle+=PI*.125
        r+=.38
    return Vector2.INF

func _join(a:int,b:int,base:float,best:float) -> float:
    var i:=_offsets[a]
    var j:=_offsets[b]
    var m:=_offsets[a+1]
    var n:=_offsets[b+1]
    while i<m and j<n:
        var diff:=(_hubs[i]&65535)-(_hubs[j]&65535)
        if diff==0:
            var price:=base+_cost[i]+_cost[j]
            if price<best:
                best=price
                _first=i
                _last=j
        if diff<=0:i+=1
        if diff>=0:j+=1
    return best

func route(at:Vector2,to:Vector2) -> PackedInt32Array:
    var out:=PackedInt32Array()
    var from:=clearance(at)
    var until:=clearance(to)
    if from==0 or until==0:return out
    var first:=_near(at,mini(2,from))
    if first.is_empty():return out
    var last:=_near(to,mini(2,until))
    if last.is_empty():return out
    _first=-1
    var best:=INF
    for a in first:
        var left:=points[a].distance_to(at)
        for b in last:
            var base:=left+points[b].distance_to(to)
            if base+points[a].distance_to(points[b])<best:
                best=_join(a,b,base,best)
    if _first<0:return out
    var k:=_first
    while k>=0:
        out.append(_hubs[k]>>16)
        k=_steps[k]
    var back:=PackedInt32Array()
    k=_last
    while _steps[k]>=0:
        back.append(_hubs[k]>>16)
        k=_steps[k]
    back.reverse()
    out.append_array(back)
    return out
