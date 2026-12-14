extends RefCounted

var title: String
var points: PackedVector3Array
var speeds: PackedFloat32Array
var directions: PackedFloat32Array
var length: float
var spacing: float
const SUBDIVISIONS:=4
const SIGNAL_BLOCK:=64
const SECTION:=32.
const GATE:=1
const LIGHT:=2
const GATE_LOOKAHEAD:=28.
const LIGHT_LOOKAHEAD:=32.
const FRONT_LIMIT:=8.
var _sections:=PackedByteArray()
var tangents:=PackedVector3Array()
var count: int
var gates: Array[Vector3]=[]
var signals: Array[Vector2]=[]
# Two different circuits may run along the very same lane. Each span
# stores its start and end on this circuit, then on the original one.
var shared_with: RefCounted
var shared_spans:=PackedVector4Array()

func shares_lane(here: float,there: float) -> bool:
    for span in shared_spans:
        if here>=span.x and here<=span.y and there>=span.z and there<=span.w:
            return true
    return false

func _init(pack,data: Dictionary) -> void:
    for gate in data.gates:
        gates.append(Vector3(gate[0],gate[1],gate[2]))
    title=data.title
    count=int(data.count)
    length=data.length
    points=pack.next()
    speeds=pack.next()
    directions=pack.next()
    spacing=length/points.size()
    _sections.resize(ceili(length/SECTION))
    for gate in gates:
        _mark(gate.y+gate.z,gate.z+GATE_LOOKAHEAD,GATE)
    # All cars share these surveyed loops. Cache yaw direction and bend
    # about every 20 cm instead of re-sampling four points per car per tick.
    # The centre line and distances to signals are still exact.
    tangents.resize(points.size()*SUBDIVISIONS+1)
    for i in tangents.size()-1:
        var s:=i*spacing/SUBDIVISIONS
        var f:=heading(s)
        var ahead:=heading(s+2.6)
        tangents[i]=Vector3(f.x,(f.z*ahead.x-f.x*ahead.z)/2.6,f.z)
    tangents[-1]=tangents[0]

func direction_at(s: float) -> Vector3:
    # Input distances are already wrapped on the loop.
    var u:=s*SUBDIVISIONS/spacing
    var k:=mini(int(u),tangents.size()-2)
    return tangents[k].lerp(tangents[k+1],u-k)

func point(s: float) -> Vector3:
    var k:=fposmod(s,length)/spacing
    var i:=int(k)%points.size()
    return points[i].lerp(points[(i+1)%points.size()],k-floorf(k))

func heading(s: float) -> Vector3:
    var d:=point(s+1.52)-point(s-1.52)
    d.y=0.
    return d.normalized()

# Only reject sections that cannot reach a gate or stop line anywhere
# within the full approach interval. The actual tests retain their exact
# distances, timing and order, including across the loop boundary.
func _mark(end: float,span: float,flag: int) -> void:
    # Expand both ends of each section by a metre for boundary rounding.
    for j in _sections.size():
        if fposmod(end-j*SECTION+1.,length)<=span+SECTION+2.:
            _sections[j]|=flag

func near_gate(s: float) -> bool:
    return s<.0 or s>=length or (_sections[int(s/SECTION)]&GATE)!=0

func install_signals(lines: Array) -> void:
    # Preserve the survey order, testing only blocks whose XZ bounds
    # touch the line's search window. Bounds are temporary during setup.
    if lines.is_empty():
        return
    var blocks:=PackedVector4Array()
    for start in range(0,points.size(),SIGNAL_BLOCK):
        var lo:=points[start]
        var hi:=lo
        for i in range(start+1,mini(points.size(),start+SIGNAL_BLOCK)):
            lo=lo.min(points[i])
            hi=hi.max(points[i])
        blocks.append(Vector4(lo.x,lo.z,hi.x,hi.z))
    for line in lines:
        var p:=Vector3(line.x,0.,line.z)
        var u:=Vector3(line.ux,0.,line.uz)
        var radius: float=line.w*.5+.38
        var pad:=radius+2.
        for j in blocks.size():
            var bounds:=blocks[j]
            if p.x<bounds.x-pad or p.x>bounds.z+pad or p.z<bounds.y-pad or p.z>bounds.w+pad:
                continue
            var start:=j*SIGNAL_BLOCK
            for i in range(start,mini(points.size(),start+SIGNAL_BLOCK)):
                var a:=points[i]-p
                if absf(a.x)>radius+1. or absf(a.z)>radius+1.:
                    continue
                var b:=points[(i+1)%points.size()]-p
                if a.dot(u)>0. or b.dot(u)<=0. or (b-a).normalized().dot(u)<.80:
                    continue
                var t:=-a.dot(u)/(b-a).dot(u)
                if a.lerp(b,t).length_squared()>radius*radius:
                    continue
                signals.append(Vector2((i+t)*spacing,line.offset))
                _mark(signals[-1].x,LIGHT_LOOKAHEAD+FRONT_LIMIT,LIGHT)

func red_distance(s: float,time: float,v: float,front: float) -> float:
    if front<=FRONT_LIMIT and s>=.0 and s<length and not (_sections[int(s/SECTION)]&LIGHT):
        return INF
    var gap:=INF
    for pole in signals:
        var distance:=fposmod(pole.x-s,length)-front
        if distance<-.36 or distance>LIGHT_LOOKAHEAD or distance>gap:
            continue
        var phase:=fposmod(time+pole.y,44.)
        if phase<17.:
            continue
        # A vehicle already in the dilemma zone finishes the crossing.
        if phase<20. and distance<v*.29+v*v/8.2:
            continue
        gap=distance
    return gap
