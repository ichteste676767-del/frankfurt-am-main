extends RefCounted

## Native A* on survey points. The packed quarter-metre field stores the
## distance to the nearest solid in decimetres and two surface bits.
const Pack = preload("res://packed.gd")
const CELL := 12.
const ROAD := 64
const STEG := 128
const ALTE := 192

class Stop:
    var node: int
    var at: Vector2
    var look: Vector2
    var kind: String
    var title: String
    var owner := 0

    func _init(row: Array) -> void:
        node = int(row[0])
        at = Vector2(row[1],row[2])
        look = Vector2(row[3],row[4])
        kind = row[5]
        title = row[6]

var graph := AStar2D.new()
var points: PackedVector2Array
var stops: Array[Stop] = []
var bins: Dictionary
var local_stops: Dictionary
var field: PackedByteArray
var offsets: PackedInt32Array
var local: PackedInt32Array
var _origin: Vector2
var _max: Vector2
var _stride: int
var _scale: float
var _tiles: Dictionary
var _south: PackedByteArray
const Arcade=preload("res://kaiser/kaiser.gd")
const CORRIDOR:=Rect2(-700.,-50.,64.,90.)
const DOOR:=Vector2(-641.6,36.)
const EAST:=Vector2(cos(Arcade.ROTATION),-sin(Arcade.ROTATION))

# Replace the blocked inner yards with a through route. Keep the existing
# packed point IDs, so street destinations and their neighbourhoods survive.
func _passage(spots: Array,costs: PackedFloat32Array,edges: PackedInt32Array) -> void:
    var file:=Pack.new("res://content/kaiser/wege.bin")
    var h:=file.header
    if h.stride!=_stride or h.nodes!=points.size() or h.edges!=edges.size() or h.spots!=spots.size():
        push_error("Geänderte Fußwege. Kaiserpassage neu anschließen.")
        return
    var ids: PackedInt32Array=file.next()
    var lane: PackedVector2Array=file.next()
    var remove: PackedInt32Array=file.next()
    var add: PackedInt32Array=file.next()
    var cells: PackedInt32Array=file.next()
    var visits: PackedInt32Array=file.next()
    assert(file.done())
    for i in ids.size():
        points[ids[i]]=lane[i]
        costs[ids[i]]=1.
    var remaining:=edges.size()
    for k in remove:
        remaining-=2
        edges[k]=edges[remaining]
        edges[k+1]=edges[remaining+1]
    edges.resize(remaining)
    edges.append_array(add)
    for i in range(0,cells.size(),2):
        field[cells[i]]=cells[i+1]
    spots.append_array(h.destinations)
    for i in range(0,visits.size(),2):
        local[visits[i]]=visits[i+1]

# Merge only the local destination indices. Central survey IDs, costs,
# connections and the quarter-metre distance field are untouched.
func _suburbs(spots: Array, costs: PackedFloat32Array, edges: PackedInt32Array) -> void:
    var archive:=Pack.new("res://content/leben/suedwege.bin")
    var first:=points.size()
    var start:=spots.size()
    var coords: PackedVector2Array=archive.next()
    var links: PackedInt32Array=archive.next()
    var starts: PackedInt32Array=archive.next()
    var visits: PackedInt32Array=archive.next()
    var mask: PackedInt32Array=archive.next()
    assert(archive.done() and starts.size()==coords.size()+1 and starts[-1]==visits.size())
    _south=mask.to_byte_array()
    for pair in archive.header.keys:
        _tiles[Vector2i(pair[0],pair[1])]=4096*_tiles.size()
    assert(_south.size()==4096*_tiles.size())
    points.append_array(coords)
    for i in coords.size():
        costs.append(1.)
        offsets.append(local.size()+starts[i+1])
    for id in links:
        edges.append(first+id)
    assert(start+archive.header.spots.size()<65536)
    for row in archive.header.spots:
        row[0]+=first
        spots.append(row)
    for v in visits:
        local.append(v+start)

func setup() -> void:
    var packed := Pack.new("res://content/leben/wege.bin")
    var h := packed.header
    _origin = Vector2(h.origin[0],h.origin[1])
    _scale = h.scale
    _stride = int(h.stride)
    points = packed.next()
    var costs: PackedFloat32Array = packed.next()
    var edges: PackedInt32Array = packed.next()
    offsets = packed.next()
    local = packed.next()
    var terrain: PackedInt32Array = packed.next()
    field = terrain.to_byte_array()
    assert(packed.done())
    _max = _origin + Vector2(_stride,float(field.size())/_stride)/_scale
    _passage(h.spots,costs,edges)
    _suburbs(h.spots,costs,edges)
    graph.reserve_space(points.size())
    for i in points.size():
        graph.add_point(i,points[i],costs[i])
        var key := Vector2i((points[i]/CELL).floor())
        if not bins.has(key):
            bins[key] = []
        bins[key].append(i)
    for i in range(0,edges.size(),2):
        graph.connect_points(edges[i],edges[i+1])
    for row in h.spots:
        var s := Stop.new(row)
        stops.append(s)
        var key := Vector2i((s.at/48.).floor())
        if not local_stops.has(key):
            local_stops[key] = []
        local_stops[key].append(s)

func cell(p: Vector2) -> int:
    if p.x<_origin.x or p.x>=_max.x or p.y<_origin.y or p.y>=_max.y:
        if p.y>704. and p.y<4370.:
            var x:=floori(p.x*2.)
            var y:=floori(p.y*2.)
            var tile: int=_tiles.get(Vector2i(x>>6,y>>6),-1)
            if tile>=0:
                return _south[tile+(x&63)+((y&63)<<6)]
        return 0
    return field[int((p.x-_origin.x)*_scale)+int((p.y-_origin.y)*_scale)*_stride]

func height(p: Vector2) -> float:
    if CORRIDOR.has_point(p):
        var q:=p-DOOR
        var d:=q.cross(EAST)
        if d>-.33 and d<97.98 and absf(q.dot(EAST)+(.88 if d>88. else .0))<(3.23 if d>9. and d<88. else 1.89):
            return Arcade.FLOOR
    match cell(p)&192:
        STEG: return .058
        ALTE: return .125
    return .0

func floor_at(p: Vector2) -> Vector3:
    return Vector3(p.x,height(p),p.y)

## Sphere tracing avoids scanning every pixel of a long open plaza. The
## narrowest final 40 cm are reserved for short evasive steps only.
func clear(a: Vector2,b: Vector2,margin := 5,road_ok := true) -> bool:
    var end := cell(b)
    if (end&63)<margin or (not road_ok and (end&192)==ROAD):
        return false
    var delta := b-a
    var length := delta.length()
    var dir := delta/maxf(.0001,length)
    var distance := .0
    while distance<length:
        var c := cell(a+dir*distance)
        var width := c&63
        if width<margin or (not road_ok and (c&192)==ROAD):
            return false
        distance += clampf((width-margin)*.079,.148,2.1 if road_ok else 1.15)
    return true

func nearest(at: Vector2,radius := 9.,line := true,sidewalk := false) -> int:
    var a := Vector2i(((at-Vector2.ONE*radius)/CELL).floor())
    var b := Vector2i(((at+Vector2.ONE*radius)/CELL).floor())
    var d := radius*radius
    var answer := -1
    for i in range(a.x,b.x+1):
        for j in range(a.y,b.y+1):
            var values: Variant = bins.get(Vector2i(i,j))
            if values==null:
                continue
            for k: int in values:
                var p := points[k]
                var dist := at.distance_squared_to(p)
                if dist>=d:
                    continue
                var c := cell(p)
                if sidewalk and ((c&63)<(6 if (c&192)==ALTE else 9) or (c&192)==ROAD):
                    continue
                if line and not clear(at,p,4):
                    continue
                d=dist
                answer=k
    return answer

## Pull a taut string through the route, retain the approach to each curb,
## and use individual clear lateral lanes across longer open stretches.
func route(at: Vector2,stop: Stop,lane: float) -> PackedVector2Array:
    var out := PackedVector2Array()
    if clear(at,stop.at,8,false):
        out.append(stop.at)
    else:
        var first := nearest(at)
        if first<0:
            return out
        var raw := graph.get_point_path(first,stop.node)
        if raw.is_empty():
            return out
        raw.append(stop.at)
        var current := at
        var k := 0
        while k<raw.size():
            var target := k
            var crossing := (cell(current)&192)==ROAD
            for j in range(k+1,mini(k+12,raw.size())):
                var next_cross := (cell(raw[j])&192)==ROAD
                if next_cross != crossing or ((cell(raw[j-1])&192)==ROAD)!=crossing:
                    break
                if clear(current,raw[j],7,crossing):
                    target=j
            if current.distance_squared_to(raw[target])>.035:
                out.append(raw[target])
                current=raw[target]
            k=target+1
    var previous := at
    var curved := PackedVector2Array()
    for i in out.size():
        var p := out[i]
        var offset := p-previous
        var on_road := (cell(p)&192)==ROAD or (cell(previous)&192)==ROAD
        if not on_road and offset.length_squared()>121.:
            var lateral := Vector2(-offset.y,offset.x).normalized()*lane
            var mid := previous.lerp(p,.51)+lateral
            if clear(previous,mid,9,false) and clear(mid,p,9,false):
                curved.append(mid)
        curved.append(p)
        previous=p
    return curved
