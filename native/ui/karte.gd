extends RefCounted
const Stadtplan=preload("res://ui/stadtplan.gd")
const CREAM = Color("f6f1e8")
const YELLOW = Color("ffd481")
const DIM = Color("b4c3c4")
const ORANGE = Color("ea7e42")
const INK = Color("101b20")
var plan:=Stadtplan.new()
var station:=preload("res://hbf/hallenplan.gd").new()
var port_chart:=plan.port_chart
var box: Rect2
var source: Rect2
var nav
var factor := 2.
var origin := Vector2(-110.,-1050.)
var offset := Vector2.ZERO
var zoom := .58
var minimum := .065
var labels := []
var dragging := false
var mouse_start := Vector2.ZERO
var drag_distance := 0.
var ui
var _preview_from:=Vector2.INF
var _preview_to:=Vector2.INF
var _preview:=PackedVector2Array()
var _distance:=.0
var _roads:=false

func prepare(hud) -> void:
    ui=hud
    nav=ui.game.nav
    plan.prepare()
    factor=plan.factor
    origin=plan.origin

func uv(p: Vector3) -> Vector2:
    return (Vector2(p.x,p.z)-origin)*factor

func pos(p: Vector3) -> Vector2:
    return box.position+(uv(p)-source.position)*box.size/source.size

func to_point(q: Vector2) -> Vector3:
    var p := (source.position+(q-box.position)*source.size/box.size)/factor+origin
    return Vector3(p.x,0.,p.y)

func pin(p: Vector2,now:=false) -> void:
    var c:=YELLOW if now else CREAM
    ui.draw_circle(p,6.1,INK,true,-1.,true)
    ui.draw_circle(p,4.24,c,true,-1.,true)
    ui.draw_circle(p,1.96,INK,true,-1.,true)

func marker(p: Vector2,yaw: float) -> void:
    var f := Vector2(sin(yaw),cos(yaw))
    var s := f.rotated(PI*.5)
    var poly := PackedVector2Array([p+f*10.4,p-f*7.+s*6.8,p-f*4.,p-f*7.-s*6.8])
    ui.draw_polyline(PackedVector2Array([poly[0],poly[1],poly[2],poly[3],poly[0]]),INK,3.,true)
    ui.draw_colored_polygon(poly,CREAM)

func pin_inside(p: Vector2,margin:=10.) -> Vector2:
    var d:=p-box.get_center()
    var h:=box.size*.5-Vector2.ONE*margin
    return box.get_center()+d/maxf(1.,maxf(absf(d.x)/h.x,absf(d.y)/h.y))

func _walking_end() -> Vector2:
    var goal:Vector2=nav.walk_path[-1]
    return pos(Vector3(goal.x,.0,goal.y))

func road_preview() -> PackedVector2Array:
    var p:=Vector2(nav.here.x,nav.here.z)
    var q:=Vector2(nav.mark.x,nav.mark.z)
    if _preview_from!=p or _preview_to!=q:
        _preview_from=p
        _preview_to=q
        _distance=.0
        _preview=nav.drive.preview(p,q)
        for i in range(1,_preview.size()):
            _distance+=_preview[i-1].distance_to(_preview[i])
    return _preview

func path_on_map(full:=false) -> bool:
    _roads=false
    if ui.game.boot.active:
        var channel: PackedVector2Array=ui.game.boot.course_line()
        if channel.size()>1:
            var course:=PackedVector2Array()
            for q in channel:
                course.append(pos(Vector3(q.x,.0,q.y)))
            _draw_route(course,Color("65e9ed"))
            if box.grow(-6.).has_point(course[-1]):
                ui.draw_circle(course[-1],4.,Color("65e9ed"),false,1.8,true)
        # A manually selected pin remains independent of the boat's pilot.
        return false
    var driving: bool=ui.game.fahren.active
    if full and not driving and ui.game.player.state=="foot":
        nav.preview_walk()
    var points: PackedVector2Array=nav.drive.path if driving else nav.walk_path
    if full and not driving and points.size()<2 and nav.mark.is_finite() and nav.mark.y>=0. and nav.here.y<100. and ui.game.player.state=="foot":
        points=road_preview()
        _roads=points.size()>1
    if points.size()<2 or not nav.mark.is_finite():
        return false
    var line:=PackedVector2Array()
    for point in points:
        line.append(pos(Vector3(point.x,.0,point.y)))
        # On the small north-up plan show the way out of this block. A
        # distant winding bank can re-enter the rectangle facing backwards.
        if not full and nav.walking and not driving and not box.grow(12.).has_point(line[-1]):
            break
    if not _roads:
        line[0]=pos(nav.here)
    elif box.has_point(line[0]) and box.has_point(pos(nav.here)):
        ui.draw_dashed_line(pos(nav.here),line[0],YELLOW,1.8,4.,true,true)
    if (driving or _roads) and points[-1].distance_to(Vector2(nav.mark.x,nav.mark.z))>4. and box.has_point(line[-1]) and box.has_point(pos(nav.mark)):
        ui.draw_dashed_line(line[-1],pos(nav.mark),YELLOW,1.8,4.,true,true)
    _draw_route(line,YELLOW)
    if nav.walking and not driving:
        _on_foot(line,full)
    return true

func _on_foot(line:PackedVector2Array,full:bool) -> void:
    # Keep the gold street line. A small open arrow distinguishes the
    # immediate exit from a pin across the river or beyond a block.
    var gap:=29.
    for i in range(1,line.size()):
        var a:=line[i-1]
        var b:=line[i]
        var leg:=a.distance_to(b)
        if leg>=gap:
            var forward:=a.direction_to(b)
            var side:=forward.orthogonal()*3.2
            var tip:=a+forward*gap
            if box.grow(-8.).has_point(tip) and (not full or tip.distance_squared_to(line[-1])>196.):
                var wing:=tip-forward*4.6
                var shape:=PackedVector2Array([wing-side,tip,wing+side])
                ui.draw_polyline(shape,INK,4.,true)
                ui.draw_polyline(shape,YELLOW,2.1,true)
            break
        gap-=leg
    var corner:int=nav.foot.corner()
    if corner>0 and corner<line.size()-1 and box.grow(-6.).has_point(line[corner]) and line[corner].distance_squared_to(line[0])>225.:
        ui.draw_circle(line[corner],4.3,INK,true,-1.,true)
        ui.draw_circle(line[corner],2.65,YELLOW,true,-1.,true)

func _draw_route(line: PackedVector2Array,ink: Color) -> void:
    var r:=box.grow(-3.)
    var clip:=PackedVector2Array([r.position,Vector2(r.end.x,r.position.y),r.end,Vector2(r.position.x,r.end.y)])
    for visible_line in Geometry2D.intersect_polyline_with_polygon(line,clip):
        if visible_line.size()>1:
            ui.draw_polyline(visible_line,Color(INK,.84),4.6,true)
            ui.draw_polyline(visible_line,ink,2.4,true)

func mini(area: Rect2) -> void:
    if not plan.ready:
        return
    box=area
    var p: Vector2=uv(nav.here)
    var driving: bool=ui.game.fahren.active
    var speed: float=absf(ui.game.fahren.car.speed) if driving else .0
    var span:=area.size*factor*(.606+.63*smoothstep(3.,27.,speed))
    var afloat: bool=ui.game.boot.active
    if afloat:
        span=area.size*factor*(1.68+.72*smoothstep(3.,21.,absf(ui.game.boot.speed)))
    source=Rect2(p-span*.5,span)
    ui.draw_rect(area.grow(3.),Color(INK,.64))
    plan.draw(ui,area,source,true)
    if "hbf" in ui.game and ui.game.hbf.visible:
        station.draw(self,ui.game.hbf.train.position.x)
    ui.draw_rect(area,Color(CREAM,.14),false,1.)
    for i in nav.PLACES.size():
        var q := pos(nav.point(i))
        if area.grow(-6.).has_point(q):
            ui.draw_circle(q,3.,Color(CREAM,.81),true,-1.,true)
    var guided:=path_on_map()
    if nav.mark.is_finite():
        var end:=pin_inside(pos(nav.mark),9.)
        if not driving and not afloat and nav.walking:
            end=_walking_end()
        if not guided:
            ui.draw_dashed_line(box.get_center(),end,YELLOW,1.75,4.,true,true)
        if not nav.walking or area.grow(-7.).has_point(end):pin(end,true)
    if afloat:
        for e in ui.game.city.river.landings:
            var landing:=pos(e.water)
            if area.grow(-6.).has_point(landing):
                ui.draw_circle(landing,3.8,INK,true,-1.,true)
                ui.draw_circle(landing,2.4,Color("65e9ed"),true,-1.,true)
    elif ui.game.player.state=="swim":
        var dest: Vector3=ui.game.city.river.nearest_exit(nav.here)
        var spot:=pin_inside(pos(dest),7.)
        ui.draw_circle(spot,5.,Color("6de8ee"),false,1.88,true)
    _jobs_map()
    marker(area.get_center(),ui.game.boot.yaw if afloat else (ui.game.fahren.car.yaw if driving else ui.game.camera.yaw))
    var north:=Vector2(area.end.x-12.,area.position.y+13.)
    ui.draw_circle(north,8.75,Color(INK,.82),true,-1.,true)
    ui.words("N",north+Vector2(-3.75,3.54),10,CREAM,true)

func layout(area: Rect2) -> void:
    box=area
    var dims:=plan.size
    if not plan.ready or not area.has_area(): return
    minimum=factor*1.04/(maxf(dims.x/area.size.x,dims.y/area.size.y)*1.055)
    zoom=maxf(zoom,minimum)
    var scale:=factor*1.04/zoom
    var span:=area.size*scale
    var p: Vector2=uv(nav.here)+offset
    var low:=span*.5
    p=p.clamp(low.min(dims*.5),(dims-low).max(dims*.5))
    offset=p-uv(nav.here)
    source=Rect2(p-span*.5,span)

func large(area: Rect2) -> void:
    labels.clear()
    if not plan.ready or not area.has_area(): return
    if ui.game.fahren.active:
        nav.drive.update(.0,ui.game.fahren.car,nav.mark)
    layout(area)
    var scale:=factor*1.04/zoom
    ui.draw_rect(area,Color("152127"))
    _grid(area)
    plan.draw(ui,area,source)
    ui.draw_rect(area,Color(DIM,.24),false,1.)
    var guided:=path_on_map(true)
    var order:=range(nav.PLACES.size())
    order.erase(nav.index)
    order.push_front(nav.index)
    for i: int in order:
        var q:=pos(nav.point(i))
        if not area.grow(-8.).has_point(q):
            continue
        pin(q,not nav.custom_pin and i==nav.index)
        if zoom<.31 and i!=nav.index and i not in [0,9,11,12,13]:
            continue
        var name_: String=nav.PLACES[i][0]
        var text_size: Vector2=ui.bold.get_string_size(name_,HORIZONTAL_ALIGNMENT_LEFT,-1,13)
        var rect:=Rect2(q+Vector2(9.,-13.),text_size+Vector2(14.,8.))
        # Leave the road through the marker clickable for custom pins.
        for delta in [-27.,27.,-54.,54.,0.]:
            rect.position.y=q.y-13.+delta
            var found:=false
            for side in [1.,-1.]:
                rect.position.x=q.x+9. if side>.0 else q.x-rect.size.x-9.
                if not area.encloses(rect) or labels.any(func(other):return rect.grow(2.).intersects(other[0])):
                    continue
                found=true
                break
            if not found:
                continue
            if delta!=.0:
                ui.draw_line(q,rect.get_center(),Color(CREAM,.63),1.,true)
            labels.append([rect,i])
            ui.draw_rect(rect,Color(INK,.84))
            ui.words(name_,rect.position+Vector2(7.,16.),13,YELLOW if not nav.custom_pin and i==nav.index else CREAM,true)
            break
    if nav.mark.is_finite():
        var end:=pin_inside(pos(nav.mark),9.)
        if guided and nav.walking and not ui.game.fahren.active:
            end=pin_inside(_walking_end(),9.)
        var start:=pin_inside(pos(nav.here),8.)
        if not guided:
            ui.draw_dashed_line(start,end,YELLOW,2.,5.,true,true)
        ui.draw_circle(end,9.,YELLOW,false,2.,true)
    _jobs_map()
    var player:=pos(nav.here)
    if area.grow(-12.).has_point(player):
        marker(player,ui.game.boot.yaw if ui.game.boot.active else ui.game.fahren.car.yaw if ui.game.fahren.active else ui.game.camera.yaw)
    if _roads or (guided and nav.walking and not ui.game.fahren.active):
        var title:=("Autostrecke   ·   %.1f km"%(_distance*.001)).replace(".",",")
        if not _roads:
            var metres:float=nav.foot.metres
            var journey:=("%d m"%roundi(metres)) if metres<1000. else ("%.1f km"%(metres*.001)).replace(".",",")
            title="Esc   Zu Fuß   ·   "+journey
            if nav.foot.local_tip():title+="   ·   Ortstipp"
        var at:=area.position+Vector2(12.,12.)
        var badge:=Rect2(at,Vector2(ui.width(title,13,true)+24.,28.))
        if not badge.has_point(player) and not badge.grow(8.).has_point(pos(nav.mark)):
            ui.draw_rect(badge,Color(INK,.93))
            ui.words(title,at+Vector2(12.,19.),13,YELLOW,true)
    var ruler:=1000. if zoom<.159 else 500. if zoom<.35 else 100. if zoom<1.88 else 25.
    var start:=area.end-Vector2(20.+ruler*factor/scale,16.)
    ui.draw_line(start,Vector2(area.end.x-20.,start.y),CREAM,2.)
    ui.words("1 km" if ruler==1000. else "%d m"%ruler,start-Vector2(0.,6.),12,CREAM,true,true)

# Outside the two playable regions, continue only the coordinate grid.
# Lines coincide with the scale bar and stay fixed when the map is dragged.
func _grid(area: Rect2) -> void:
    var spacing:=1000. if zoom<.159 else 500. if zoom<.35 else 100. if zoom<1.88 else 25.
    var pitch:=spacing*zoom/1.04
    var start:=pos(Vector3.ZERO)-area.position
    var shade:=Color(DIM,.055)
    var x:=area.position.x+fposmod(start.x,pitch)
    while x<area.end.x:
        ui.draw_line(Vector2(x,area.position.y),Vector2(x,area.end.y),shade)
        x+=pitch
    var y:=area.position.y+fposmod(start.y,pitch)
    while y<area.end.y:
        ui.draw_line(Vector2(area.position.x,y),Vector2(area.end.x,y),shade)
        y+=pitch

func focus(index: int) -> void:
    nav.choose(index)
    if nav.index==13:
        # Show the complete drive from downtown to the stadium.
        zoom=minimum
        offset=Vector2.ZERO
    elif nav.index==16 and nav.tram_index!=16:
        zoom=.68
        offset=uv(nav.point(nav.index))-uv(nav.here)
    elif not source.has_area() or not box.grow(-18.).has_point(pos(nav.point(nav.index))):
        offset=uv(nav.point(nav.index))-uv(nav.here)
    ui.queue_redraw()

func change_zoom(by: float,anchor:=Vector2.INF) -> void:
    if not anchor.is_finite():
        anchor=box.get_center()
    var old:=zoom
    zoom=clampf(zoom*by,minimum,5.1)
    offset+=(anchor-box.get_center())*factor*1.04*(1./old-1./zoom)

func overview() -> void:
    zoom=minimum if zoom>minimum+.002 else .58
    offset=Vector2.ZERO

func input(event: InputEvent) -> bool:
    if event is InputEventMouseMotion and dragging:
        offset-=event.relative*source.size/box.size
        drag_distance+=event.relative.length()
        return true
    if not event is InputEventMouseButton:
        return false
    if event.button_index==MOUSE_BUTTON_LEFT and not event.pressed and dragging:
        dragging=false
        if drag_distance<6. and box.has_point(event.position):
            for entry in labels:
                if entry[0].has_point(event.position):
                    nav.choose(entry[1])
                    return true
            var point:=to_point(event.position)
            var found: int=nav.nearest(point,8./zoom)
            if found>=0:
                nav.choose(found)
            else:
                var plane=ui.game.city.sectors.boden
                var xz:=Vector2(point.x,point.z)
                if plane._area.has_point(xz) or plane.SOUTH.has_point(xz):
                    nav.set_pin(point)
        return true
    if not box.has_point(event.position) or not event.pressed:
        return false
    if event.button_index==MOUSE_BUTTON_LEFT:
        mouse_start=event.position
        drag_distance=0.
        dragging=true
        return true
    if event.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:
        change_zoom(pow(1.19 if event.button_index==MOUSE_BUTTON_WHEEL_UP else 1./1.19,clampf(event.factor,.17,2.)),event.position)
        return true
    if event.button_index==MOUSE_BUTTON_RIGHT:
        nav.set_pin(Vector3.INF,"")
        return true
    return false


func _jobs_map() -> void:
    var job: Vector3=ui.game.jobs.target
    if job.is_finite():
        ui._diamond(pin_inside(pos(job),9.),Color("75e4ef"),5.8)
    var car: Variant=ui.game.fahren.car_point()
    if car is Vector3:
        var car_dot:=pin_inside(pos(car),9.)
        ui.draw_rect(Rect2(car_dot-Vector2(4.,2.),Vector2(8.,4.)),Color("ffcb73"),true)
    for at: Vector3 in ui.game.jagd.points():
        ui._diamond(pin_inside(pos(at),9.),Color("65bcff"),5.2)
    for officer in ui.game.ordnung.remotes:
        if officer.down:
            continue
        var point:=pos(officer.global_position)
        if box.grow(-6.).has_point(point):
            ui.draw_circle(point,4.,Color("78aaff"),true,-1.,true)
