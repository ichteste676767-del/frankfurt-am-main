extends RefCounted

## Each journey follows a strip of connected streets. Either direction is
## legal, shortcuts are welcome. Stops are on the *side* of the line.
enum { BAHNHOF, KIEZ, ZEIL, ALTSTADT, UFER, WALD, WACHE }
const STREETS := [
    # Schindlerplatz – Kaisersack – Kaiserpassage.
    [-782,173.6, -789.5,160.3, -801,141, -812.41,123.69, -810.5,122.1,
     -805,119.9, -793,111.0, -777,103.8, -770,106.3, -759,101.5,
     -751,96, -732,89, -714,81, -702,77, -673,64, -645,47, -630,39],
    # Taunusstraße.
    [-711,-38, -690,-50, -669,-63, -628,-86, -584,-113, -544,-140, -518,-158, -491,-176],
    # Rathenauplatz – Biebergasse – Hauptwache – Zeil.
    [72,-568, 70,-586, 72,-617, 84,-621, 116,-618, 134,-620, 160,-616.8, 177,-607,
     204,-601, 226,-604, 234,-598, 253,-593, 270,-590, 294,-592, 320,-600, 367,-615,
     407,-629, 419,-637, 425.5,-646, 427,-652, 440,-656, 466,-662, 486,-669.5, 503,-678, 536,-687],
    # Römer – Fahrtor – Mainkai.
    [430,-244, 439,-233, 445,-222, 443,-203, 433,-185, 431,-166, 431,-149,
     421,-140, 426,-119, 436,-97, 444,-80, 450,-59, 433,-50.5, 402,-42.5, 372,-33, 333,-19, 297,-6],
    # Schaumainkai.
    [213,270, 270,234, 320,202, 370,169, 404,156, 454,143, 474,140, 496,134,
     553,114.65, 592,105, 637,102, 681,103, 733,111],
    # Waldstadion.
    [-2021,4267, -2055,4307, -2089.6,4335.38, -2116,4363, -2141,4389, -2157,4405],
    # Rathenauplatz – Steinweg – Hauptwache – Biebergasse.
    [72,-617, 70,-586, 72,-568, 102,-559, 150,-548, 169,-542, 186,-530,
     197,-529, 198,-535, 184,-539, 168,-549, 171,-582, 173,-600, 183,-604, 204,-601, 226,-604],
]

const ADDRESSES := [
    [[0,2.1,"Vorplatz"], [12,2.1,"Kaisersack"], [9,-2.,"Kaiserstraße"], [15,-1.7,"Passage"]],
    [[3,-1.9,"Elbestraße"], [0,1.9,"Taunusstraße"], [2,1.9,"Gleis 13"], [7,1.9,"Weserstraße"]],
    [[13,-2.3,"Zeil"], [24,2.2,"Zeil-Ost"], [3,-2.1,"Rathenauplatz"], [18,2.1,"Zeil"]],
    [[7,2.,"Fahrtor"], [16,-2.2,"Mainkai"], [0,2.1,"Römer"], [11,2.1,"Anleger"]],
    [[8,2.1,"Schaumainkai"], [2,-2.1,"Museumsufer"], [0,2.3,"Uferwiese"], [12,-2.3,"Alte Brücke"]],
    [[3,-1.9,"Gegengerade"], [0,1.9,"Vorplatz"], [1,2.2,"Stadiontor"], [5,-2.1,"Blockzugang"]],
    [[4,2.1,"Steinweg"], [15,-2.2,"Hauptwache"], [1,-2.1,"Rathenauplatz"], [11,2.1,"Biebergasse"]],
]
const FROM_DEPOT:=[BAHNHOF,ZEIL,ALTSTADT,ALTSTADT,WACHE,UFER,ZEIL,WALD,KIEZ]
var zone:int
var points:=PackedVector2Array()
var stations:=PackedVector2Array()
var along:=PackedFloat32Array()

func _init(id:int) -> void:
    zone=id
    var strip:Array=STREETS[id]
    for j in range(0,strip.size(),2):
        var p:=Vector2(strip[j],strip[j+1])
        along.append(.0 if points.is_empty() else along[-1]+points[-1].distance_to(p))
        points.append(p)
    for site in ADDRESSES[id]:
        var j:int=site[0]
        var tangent:=points[maxi(0,j-1)].direction_to(points[mini(j+1,points.size()-1)])
        stations.append(points[j]+tangent.orthogonal()*float(site[1]))

static func flat(at:Vector3) -> Vector2:
    return Vector2(at.x,at.z)

static func world(at:Vector2) -> Vector3:
    return Vector3(at.x,.0,at.y)

func title(site:int) -> String:
    return ADDRESSES[zone][site][2]

func anchor(site:int) -> int:
    return ADDRESSES[zone][site][0]

func nearest(p:Vector2) -> float:
    var s:=.0
    var best:=INF
    for j in range(1,points.size()):
        var q:=Geometry2D.get_closest_point_to_segment(p,points[j-1],points[j])
        var d:=q.distance_squared_to(p)
        if d<best:
            best=d
            s=along[j-1]+points[j-1].distance_to(q)
    return s

func at(s:float) -> Vector2:
    var j:=clampi(along.bsearch(s),1,points.size()-1)
    return points[j-1].lerp(points[j],clampf(inverse_lerp(along[j-1],along[j],s),.0,1.))

func path(p:Vector2,site:int) -> PackedVector2Array:
    var strip:=PackedVector2Array([p])
    var dest:=anchor(site)
    var s:=nearest(p)
    var dir:=1 if s<along[dest] else -1
    var q:=at(s)
    if p.distance_to(q)>5.:
        strip.append(at(s+dir*minf(4.,absf(along[dest]-s))))
    var j:=along.bsearch(s) if dir==1 else along.bsearch(s)-1
    while (dest-j)*dir>0:
        if (along[j]-s)*dir>1.8 and strip[-1].distance_to(points[j])>1.8:
            strip.append(points[j])
        j+=dir
    if strip[-1].distance_to(points[dest])>.2:
        strip.append(points[dest])
    strip.append(stations[site])
    return strip
