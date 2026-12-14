extends RefCounted
## Surveyed axes of shared paths in the native XZ plane. The two directions
## have their own approaches to trees, doors, platforms and waiting areas.
## An axis is a reference for steering, not a rail the tyres must follow.

enum { KAI, UFER, ZEIL, WACHE, KAISER, ROEMER }
const WIDTH:=2.45
const STEP:=.50
const AXES:=[
    # Mainkai. Landward of the ladders, planters and bridge abutment.
    [297,-6, 333,-19, 372,-33, 402,-42.5, 433,-50.5, 448,-55,
     489,-65, 516,-71, 528,-73, 533,-67, 537,-70, 534,-75.5,
     529,-77.5, 516,-76, 493,-69.4, 448,-57.7, 404,-46, 369,-35.4, 328,-21,
     298,-11, 291,-9, 292,-3],
    # Schaumainkai from the museums to the Alte Brücke.
    [145,313, 203,276, 270,234, 320,202, 370,169, 404,156, 454,143,
     474,140, 496,134, 553,114.65, 592,105, 637,102, 681,103,
     733,111, 791,125, 817,128, 823,126, 822,116, 811,115, 769,110,
     732,106, 689,99, 647,94, 605,96, 563,104, 512,119, 484,128,
     465,137.8, 452,139.2, 399,151, 367,163, 320,193, 274,219,
     211,263, 144,305, 136,310, 138,316],
    # After shopping on the Zeil, return on the other side of the trees.
    [256,-593, 270,-590, 294,-592, 320,-600, 367,-615, 407,-629, 419,-637, 425.5,-646, 427,-652,
     440,-656, 466,-662, 486,-669.5, 498,-673.5, 503,-678, 514,-680, 522,-685, 536,-687, 553,-691,
     564,-686, 565,-672, 573,-669,
     583,-670, 624,-672, 674,-673, 696,-676, 721,-678, 745,-675, 781,-670, 793,-667,
     801,-658, 798,-646, 779,-643, 757,-648, 755,-675, 727,-678,
     703,-677, 669,-675, 635,-674, 600,-670, 576,-669, 545,-666,
     511,-657, 490,-654, 484,-659, 480,-667, 451,-661, 427,-653, 418,-648, 413,-642, 410,-632, 375,-621,
     337,-610, 311,-599, 283,-596, 276,-592, 263,-592, 249,-592,
     244,-598, 251,-601],
    # Biebergasse, Rathenauplatz, Steinweg and Hauptwache.
    [168,-612, 160,-616.8, 143,-619, 134,-620, 122,-617, 116,-618, 84,-621, 72,-617, 70,-586,
     72,-568, 102,-559, 150,-548, 169,-542, 186,-530,
     197,-529, 198,-535, 184,-539, 168,-549, 171,-582, 173,-600,
     183,-604, 204,-601, 226,-604, 234,-598, 230,-591, 215,-591,
     192,-597, 178,-605],
    # Schindlerplatz via the two surveyed crossings into the Kaisersack.
    [-819,123, -815,120.8, -812,121.3, -805,118.3, -802,117, -797,116.5, -793,113.8,
     -785,109.8, -777,106.2, -770,106.75, -759,101.5, -751,96,
     -732,89, -714,81, -702,75, -698,69, -703,67, -714,71,
     -724,81.4, -736,87.7, -749,93, -761,98.5, -763,101.5, -765,104,
     -774,105.7, -783,109, -790,111.2, -796.7,112.65, -801.5,116.55, -805,118.3, -812,121.3,
     -815,120.8, -822,125, -832,129, -841,122, -843,111, -838,108,
     -829,110, -826,121],
    # Through the Römerberg and Fahrtor to the landing.
    [439,-233, 445,-222, 443,-203, 433,-185, 431,-166, 431,-149, 421,-140,
     426,-119, 436,-97, 444,-80, 444,-74, 438,-73, 439.5,-78, 441,-82, 436,-94,
     431,-107, 427,-117, 424.5,-123.5, 414,-125, 412,-137, 427,-144, 430,-151, 428,-166, 426,-190, 416,-202, 416,-216,
     423,-233, 431,-240],
]
# Unoccupied landing points for a short look at the water or shop window.
const STOPS:=[Vector2(535,-66),Vector2(816,116),Vector2(784,-644),
    Vector2(199,-532),Vector2(-840,112),Vector2(442,-76)]
# Additional Schindlerplatz furnishings absent from the older walking field.
const POSTS:=[
    Vector3(-835.92,122.73,1.42),Vector3(-834.65,119.17,1.42),
    Vector3(-833.58,115.53,1.42),Vector3(-831.32,116.07,.53),
    Vector3(-829.58,113.87,.29),Vector3(-826.68,109.4,.22),
    Vector3(-823.57,113.82,.22),Vector3(-821.47,117.97,.22),
    Vector3(-815.16,126.49,.22),Vector3(-820.22,128.71,.19),
    Vector3(-825.54,130.53,.81),Vector3(-827.86,136.47,.22),
    Vector3(-845.41,111.55,.91),Vector3(-844.12,123.31,.84),
    Vector3(-845.10,123.92,.28),Vector3(-839.74,103.90,.28),
    Vector3(-788.57,105.67,.24),Vector3(-789.26,102.16,.36),
]
var id:int
var length:float
var spacing:float
var goal:float
var points:=PackedVector2Array()
var right:=PackedVector2Array()
var limits:=PackedVector2Array()
var pace:=PackedFloat32Array()

func _init(which:int,ways) -> void:
    id=which
    var raw:Array=AXES[id]
    var curve:=Curve2D.new()
    curve.bake_interval=.22
    # Quadratic fillets, expressed as two cubic handles. No change of
    # tangent on entry and no Catmull overshoot across a narrow crossing.
    for j in range(0,raw.size(),2):
        var p:=Vector2(raw[j],raw[j+1])
        var a:=Vector2(raw[j-2],raw[j-1])-p
        var b:=Vector2(raw[(j+2)%raw.size()],raw[(j+3)%raw.size()])-p
        var span:=minf(13.,minf(a.length(),b.length())*.47)
        a=a.normalized()*span
        b=b.normalized()*span
        curve.add_point(p+a,Vector2.ZERO,-a*(2./3.))
        curve.add_point(p+b,-b*(2./3.),Vector2.ZERO)
    curve.add_point(curve.get_point_position(0))
    length=curve.get_baked_length()
    var n:=ceili(length/STEP)
    spacing=length/n
    var nearest:=INF
    for i in n:
        var p:=curve.sample_baked(i*spacing)
        var d:=p.distance_squared_to(STOPS[id])
        if d<nearest:
            nearest=d
            goal=i*spacing
        points.append(p)
    for i in n:
        var f:=points[i-1].direction_to(points[(i+1)%n])
        var side:=Vector2(-f.y,f.x)
        right.append(side)
        var p:=points[i]
        var room:=_space(ways,p)
        var spans:=Vector2.ZERO
        if room>WIDTH+.91:
            spans=Vector2(-WIDTH,WIDTH)
        elif room>=.74:
            for hand in [-1.,1.]:
                var r:=.0
                while r<WIDTH:
                    var x:=minf(r+.24,WIDTH)
                    if _space(ways,p+side*x*float(hand))<.74:
                        break
                    r=x
                if hand<.0: spans.x=-r
                else: spans.y=r
        limits.append(spans)
    for i in n:
        var bend:=absf(right[i-2].angle_to(right[(i+2)%n]))/(4.*spacing)
        # 2.25 m/s² lateral acceleration, less on the tightest corners.
        var speed:=sqrt(2.25/maxf(.04,bend))
        if limits[i].y-limits[i].x<1.6:
            speed=minf(speed,2.38)
        pace.append(speed)
    # Back-propagate deceleration before a corner or a narrow gate.
    for i in range(n+28,0,-1):
        var k:=i%n
        pace[k-1]=minf(pace[k-1],sqrt(pace[k]*pace[k]+3.8*spacing))
    points.append(points[0])
    right.append(right[0])
    pace.append(pace[0])
    limits.append(limits[0])

func _space(ways,p:Vector2) -> float:
    var c:int=ways.cell(p)
    if (c&192)!=0 and not (id==KAISER and (c&192)==64):
        return .0
    var d:=(c&63)*.1
    if id==KAISER and p.x< -781.:
        for post in POSTS:
            if absf(p.x-post.x)>d+post.z:
                continue
            d=minf(d,p.distance_to(Vector2(post.x,post.y))-post.z)
    return d

func position(s:float,offset:=.0) -> Vector2:
    var u:=fposmod(s,length)/spacing
    var i:=mini(int(u),points.size()-2)
    return (points[i]+right[i]*offset).lerp(points[i+1]+right[i+1]*offset,u-i)

func side_at(s:float) -> Vector2:
    var u:=fposmod(s,length)/spacing
    var i:=mini(int(u),points.size()-2)
    return right[i].lerp(right[i+1],u-i)

func nearest(at:Vector2) -> float:
    var distance:=INF
    var where:=.0
    for i in points.size()-1:
        var d:=at.distance_squared_to(points[i])
        if d<distance:
            distance=d
            where=i*spacing
    return where
