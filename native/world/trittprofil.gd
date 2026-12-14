extends RefCounted

## A read-only view of the street MultiMeshes for the local player's
## shoes. Keep the existing instance buffers by reference. Decode just
## the few sections around the walker, without creating physics bodies.
# IDs through PLATFORM follow strassenprofil_einbau.gdshader. CITY_*
# identifies the older, non-mitred sections in boden/strassen.bin.
enum Part { PAINT, KERB, RAIL, COVER, DRAIN, PLATE, PLATFORM, CITY_KERB, CITY_DRAIN, CITY_COVER }

class Section:
    var part: int
    var low: float
    var high: float
    var heights:=PackedFloat32Array()

    func _init(kind: int,vertices: PackedVector3Array) -> void:
        part=kind
        if kind in [Part.KERB,Part.RAIL,Part.PLATFORM,Part.CITY_KERB]:
            # One entry per millimetre of the actual cross section.
            # Duplicated face vertices include the gap between the rails.
            low=INF
            high=-INF
            for v in vertices:
                low=minf(low,v.z)
                high=maxf(high,v.z)
            heights.resize(ceili((high-low)*1000.)+1)
            for i in vertices.size()-3:
                var a:=vertices[i]
                var b:=vertices[i+3]
                # The older city kerbs have triangular end caps too.
                if a.x>-.49 or vertices[i+1].x<.49 or vertices[i+2].x<.49 or b.x>-.49 or a.z>=b.z:
                    continue
                for j in range(roundi((a.z-low)*1000.),roundi((b.z-low)*1000.)+1):
                    var value:=lerpf(a.y,b.y,clampf((low+j*.001-a.z)/(b.z-a.z),.0,1.))
                    heights[j]=maxf(heights[j],value)
        else:
            low=-.5
            high=.5
            var top:=.0
            for point in vertices:
                top=maxf(top,point.y)
            heights.append(top)

class Tile:
    var origin: Vector2
    var bounds: Rect2
    var transforms: PackedFloat32Array
    var section: Section

class Strip:
    var center: Vector2
    var along: Vector2
    var across: Vector2
    var radius: float
    var shift: Vector2
    var scale: float
    var base: float
    var section: Section
    var rise: Vector2

    # strassenprofil_einbau.gdshader lowers both ends of a platform
    # section separately, leaving a flush crossing in front of the Hbf.
    static func platform(p: Vector2) -> float:
        var dist:=absf((p-Vector2(-805.87,97.42)).dot(Vector2(.621,.784)))
        return smoothstep(2.2,5.3,dist)*smoothstep(59.,72.,p.y)*(1.-smoothstep(116.,128.,p.y))

    func _init(tile: Tile,p: Vector2,i: int) -> void:
        center=p
        section=tile.section
        var buf:=tile.transforms
        var axis:=Vector2(buf[i],buf[i+8])
        radius=axis.length()*.5
        along=axis.normalized()
        var span:=Vector2(buf[i+2],buf[i+10])
        across=span/span.length_squared()
        base=buf[i+7]
        scale=buf[i+5]
        if section.heights.size()>1:
            if section.part!=Part.CITY_KERB:
                shift=Vector2(buf[i+12],buf[i+13])
            if section.part==Part.PLATFORM:
                var lip:=p+span*1.416
                rise=Vector2(platform(lip+along*(shift.x*1.416-radius)),platform(lip+along*(shift.y*1.416+radius)))
        else:
            base+=scale*section.heights[0]
            if section.part==Part.CITY_DRAIN:
                radius*=.618
                across/=.314
            elif section.part==Part.CITY_COVER:
                radius*=.74
                across/=.74

var _tiles: Dictionary
var _area: Array[Strip]
var _near: Array[Strip]
var _under: Array[Strip]
var _focus:=Vector2.INF
var _window:=Vector2.INF
var _platforms: Array[Transform2D]
var _stops: Array[Transform2D]

static func urban(kind: String,vertices: PackedVector3Array) -> Section:
    match kind:
        "curb": return Section.new(Part.CITY_KERB,vertices)
        "grate": return Section.new(Part.CITY_DRAIN,vertices)
        "cover": return Section.new(Part.CITY_COVER,vertices)
    return null

func add(row: Array,section: Section,buf: PackedFloat32Array) -> void:
    var tile:=Tile.new()
    tile.origin=Vector2(row[0],row[1])
    if section.part>=Part.CITY_KERB:
        tile.bounds=Rect2(-64.,-64.,128.,128.).grow(6.)
    else:
        tile.bounds=Rect2(row[3],row[4],row[5],row[6]).grow(4.1)
    tile.section=section
    tile.transforms=buf
    var key:=Vector2i((tile.origin/128.).floor())
    if not _tiles.has(key):
        _tiles[key]=[]
    _tiles[key].append(tile)

# The two flush platforms at Platz der Republik are part of the track
# extension. Use its own sampled route and stop distances, as in tram-dienst.
func stations(line) -> void:
    if not line or line._extended.is_empty() or not _stops.is_empty():
        return
    _stop(line._extended,line._out_end,line._spacing)
    _stop(line._return_path,line._return_start,line._spacing)

func _stop(path: PackedVector3Array,d: float,step: float) -> void:
    var at:=path[roundi(d/step)]
    var dir:=path[roundi((d+1.6)/step)]-path[roundi((d-1.6)/step)]
    var axis:=Vector2(dir.x,dir.z).normalized()
    _stops.append(Transform2D(axis.orthogonal(),axis,Vector2(at.x,at.z)))

func focus(pos: Vector3) -> bool:
    var p:=Vector2(pos.x,pos.z)
    if _focus.distance_squared_to(p)>4.:
        _focus=p
        _area.clear()
        _window=Vector2.INF
        _platforms.clear()
        for stop in _stops:
            if p.distance_squared_to(stop.origin)<24.*24.:
                _platforms.append(stop.affine_inverse())
        # A section's centre determines its 128 m cell. Lengths are
        # bounded to 20 m, so only check adjacent tiles near the border.
        var lo:=Vector2i(((p-Vector2(17.,17.))/128.).floor())
        var hi:=Vector2i(((p+Vector2(17.,17.))/128.).floor())
        for x in range(lo.x,hi.x+1):
            for z in range(lo.y,hi.y+1):
                var group: Array=_tiles.get(Vector2i(x,z),[])
                for tile: Tile in group:
                    var local:=p-tile.origin
                    if not tile.bounds.has_point(local):
                        continue
                    var buf:=tile.transforms
                    var margin:=6.36 if tile.section.part==Part.PLATFORM else 5.2
                    for i in range(0,buf.size(),16):
                        if absf(buf[i+3]-local.x)>margin+absf(buf[i])*.5+absf(buf[i+2])*.5:
                            continue
                        if absf(buf[i+11]-local.y)>margin+absf(buf[i+8])*.5+absf(buf[i+10])*.5:
                            continue
                        _area.append(Strip.new(tile,tile.origin+Vector2(buf[i+3],buf[i+11]),i))
    if _window.distance_squared_to(p)>.09:
        _window=p
        _near.clear()
        for strip in _area:
            var delta:=p-strip.center
            if absf(strip.along.dot(delta))>strip.radius+1.79:
                continue
            var side:=strip.across.dot(delta)
            var pad:=1.68*strip.across.length()
            if side>=strip.section.low-pad and side<=strip.section.high+pad:
                _near.append(strip)
    return not _near.is_empty() or not _platforms.is_empty()

## Narrow the search once per foot, before projecting its whole outline
## and forward sweep. The long thin rail segments reject most samples.
func shoe(heel: Vector3,toe: Vector3,ahead: Vector3) -> bool:
    _under.clear()
    var center:=Vector2(heel.x+toe.x+ahead.x,heel.z+toe.z+ahead.z)*.5
    var foot:=Vector2(toe.x-heel.x,toe.z-heel.z)
    var lead:=Vector2(ahead.x,ahead.z)
    for strip in _near:
        var q:=center-strip.center
        var side:=strip.across
        var pad:=.092*side.length()+.5*(absf(foot.dot(side))+absf(lead.dot(side)))
        var z:=q.dot(side)
        if z+pad<strip.section.low or z-pad>strip.section.high:
            continue
        var axis:=strip.along
        var x:=q.dot(axis)
        var span:=strip.radius+.092+.5*(absf(foot.dot(axis))+absf(lead.dot(axis)))
        if x+span<strip.shift.x*z-absf(strip.shift.x)*pad or x-span>strip.shift.y*z+absf(strip.shift.y)*pad:
            continue
        _under.append(strip)
    return not _under.is_empty() or not _platforms.is_empty()

func height(p: Vector2,specific:=false) -> float:
    var top:=.0
    for stop in _platforms:
        var local:=stop*p
        if absf(local.y)<19. and absf(local.x+2.554)<1.264:
            top=.0178 if absf(local.x+1.466)<.153 else .0153
    for strip in (_under if specific else _near):
        var r:=p-strip.center
        var z:=strip.across.dot(r)
        var shape:=strip.section
        if z<shape.low or z>shape.high:
            continue
        var x:=strip.along.dot(r)
        var first:=strip.shift.x*z-strip.radius
        var end:=strip.shift.y*z+strip.radius
        if x<first or x>end:
            continue
        if shape.heights.size()==1:
            if (shape.part!=Part.COVER and shape.part!=Part.CITY_COVER) or x*x/(strip.radius*strip.radius)+4.*z*z<=1.:
                top=maxf(top,strip.base)
            continue
        var index:=(z-shape.low)*1000.
        var j:=mini(int(index),shape.heights.size()-2)
        var y:=lerpf(shape.heights[j],shape.heights[j+1],index-j)
        if shape.part==Part.PLATFORM:
            y=.0017+(y-.0017)*lerpf(strip.rise.x,strip.rise.y,(x-first)/(end-first))
        if y>.0:
            top=maxf(top,strip.base+strip.scale*y)
    return top
