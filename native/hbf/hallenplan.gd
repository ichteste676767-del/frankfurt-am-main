extends RefCounted
## North-up insert for the street atlas. The course and the live position
## retain the same map transform inside and outside the station doors.
const Plan=preload("res://hbf/lage.gd")
const WALL:=Color("152732")
const FLOOR:=Color("53666a")
const PLATFORM:=Color("677779")
const EDGES:=Color("a4afa8")
const TRACK:=Color("22343c")
const RAIL:=Color("627580")
const TRAIN:=Color("52c9cc")
const COUNTER:=Color("f7c779")
const ENTRY:=Color("8ad8bf")
const HALLS:=[Rect2(-239.,-26.5,183.,53.),Rect2(-56.,-17.,56.,34.)]
const PLATFORMS:=[Vector2(-20.38,-12.96),Vector2(-5.7,2.1),Vector2(9.26,16.9)]
const TRAINS:=[-22.22,-11.24,-7.42,3.68,7.53,18.55,22.17]
var _clip:=PackedVector2Array()
var _origin:=Vector2.ZERO
var _right:=Vector2.ZERO
var _down:=Vector2.ZERO
var _bounds:=Rect2()
var _view:=Rect2()
var _hud

func _at(x: float,z: float) -> Vector2:
    return _origin+_right*x+_down*z

func _rect(r: Rect2,c: Color) -> void:
    if not _view.intersects(r):
        return
    var a:=_at(r.position.x,r.position.y)
    var hor:=_right*r.size.x
    var ver:=_down*r.size.y
    var poly:=PackedVector2Array([a,a+hor,a+hor+ver,a+ver])
    if _bounds.has_point(a) and _bounds.has_point(a+hor) and _bounds.has_point(a+ver) and _bounds.has_point(a+hor+ver):
        _hud.draw_colored_polygon(poly,c)
        return
    for cut in Geometry2D.intersect_polygons(poly,_clip):
        # A track grazing a corner can leave three collinear vertices.
        if cut.size()>2 and not Geometry2D.triangulate_polygon(cut).is_empty():
            _hud.draw_colored_polygon(cut,c)

func draw(k,train_at: float) -> void:
    var player:=Plan.local(k.nav.here)
    if player.x>80. or player.x< -310. or absf(player.z)>100. or player.y>14.:
        return
    _hud=k.ui
    _bounds=k.box.grow(-1.)
    var top:=_bounds.position
    var end:=_bounds.end
    _clip=PackedVector2Array([top,Vector2(end.x,top.y),end,Vector2(top.x,end.y)])
    _origin=k.pos(Plan.FRAME.origin)
    _right=(k.pos(Plan.FRAME*Vector3(24.,0.,0.))-_origin)/24.
    _down=Vector2(-_right.y,_right.x)
    var radius:=_bounds.size.length()*.5/_right.length()
    _view=Rect2(Vector2(player.x,player.z)-Vector2.ONE*radius,Vector2.ONE*radius*2.)
    for r: Rect2 in HALLS: _rect(r.grow(.9),WALL)
    for r: Rect2 in HALLS: _rect(r,FLOOR)
    _rect(Rect2(-239.,-26.5,165.,53.),TRACK)
    for rail: float in TRAINS:
        _rect(Rect2(-239.,rail-.31,165.,.62),RAIL)
    for w: Vector2 in PLATFORMS:
        _rect(Rect2(-235.,w.x,161.,w.y-w.x),EDGES)
        _rect(Rect2(-235.,w.x+.7,161.,w.y-w.x-1.4),PLATFORM)
    # Do not draw the trailing carriages beyond the playable underpass.
    var start:=maxf(-239.,train_at-148.)
    _rect(Rect2(start,Plan.RAIL-1.47,train_at-start,2.94),TRAIN)
    _rect(Rect2(train_at-5.3,Plan.RAIL-1.47,4.,2.94),Color("e8ffff"))
    for gate: float in [-9.07,0.,9.07]:
        _rect(Rect2(-1.9,gate-1.54,4.6,3.08),ENTRY)
    for x: float in [-36.,-18.]:
        for side: float in [-1.,1.]:
            _rect(Rect2(x-5.22,side*14.19-2.59,10.44,5.18),WALL)
            _rect(Rect2(x-4.,side*11.96-.61,8.,1.22),COUNTER)
    var sign_at:=_at(-79.2,-4.76)
    if _bounds.grow(-12.).has_point(sign_at) and sign_at.distance_squared_to(_bounds.get_center())>360.:
        _hud.draw_circle(sign_at,9.,Color("15385a"),true,-1.,true)
        _hud.words("12",sign_at+Vector2(-6.,3.6),10,Color("f9fcff"),true)
    _hud=null
