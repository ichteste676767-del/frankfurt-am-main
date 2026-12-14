extends RefCounted
## Compact punch ticket below the balance. Upper row is always the
## selected rider's address, the other package remains equally deliverable.
const Shift=preload("res://rad/post/schicht.gd")
const Road=preload("res://rad/post/wege.gd")
const DARK:=Color("0b1922ee")
const WHITE:=Color("fff9ed")
const GREY:=Color("bed0d2")
const ORANGE:=Color("ffb55e")
const MINT:=Color("79f1d7")
const SALMON:=Color("ff8e88")
const COLORS:=[ORANGE,MINT]
var _card:=preload("res://rad/post/gruss.gd").new()
var _sheet:=StyleBoxFlat.new()

func _init() -> void:
    _sheet.bg_color=DARK
    _sheet.set_corner_radius_all(5)
    _sheet.set_border_width_all(1)
    _sheet.border_color=Color(WHITE,.19)

func _arrow(d,p:Vector2,angle:float,tone:Color) -> void:
    var shape:=PackedVector2Array()
    for v:Vector2 in [Vector2(0,-10),Vector2(8,8),Vector2(0,4),Vector2(-8,8)]:
        shape.append(p+v.rotated(angle))
    d.draw_colored_polygon(shape,tone)

func _stamp(d,p:Vector2,tone:Color,done:bool) -> void:
    d.draw_circle(p,6.,tone,done,-1. if done else 1.3,true)
    if done:
        d.draw_polyline(PackedVector2Array([p+Vector2(-3,0),p+Vector2(-1,2),p+Vector2(3,-2)]),DARK,1.65,true)

func _ink(d,words:String,p:Vector2,limit:float,px:int,tone:Color,bold:=true) -> void:
    while px>12 and d.width(words,px,bold)>limit: px-=1
    if d.width(words,px,bold)>limit:
        var cut:=words.length()-1
        while cut>2 and d.width(words.left(cut)+"…",px,bold)>limit: cut-=1
        words=words.left(cut)+"…"
    d.words(words,p,px,tone,bold)

func _world(d,c,box:Rect2) -> void:
    var game=c.game
    var camera:Camera3D=game.camera
    var size:Vector2=d.size
    var safe:=Rect2(Vector2(24,56),size-Vector2(48,177))
    for j in 2:
        var i:int=(c.shift.priority+1+j)%2
        if not c.shift.pending[i] or c.gap[i]>60.: continue
        var here:Vector3=c.places[i]+Vector3.UP*2.15
        if camera.is_position_behind(here): continue
        var p:=camera.unproject_position(here)
        p.y-=9.+sin(c.age*4.)*2.
        if not safe.has_point(p) or box.grow(21.).has_point(p): continue
        var chosen:bool=i==c.shift.priority
        var tint:Color=COLORS[i]
        var armed:bool=i==c.shift.armed
        d.draw_circle(p,11. if chosen else 7.,DARK,true,-1.,true)
        if chosen:
            d.draw_circle(p,10.,tint,false,1.7,true)
            if armed:
                d.draw_arc(p,14.,-PI*.5,TAU*c.shift.call_time/6.5-PI*.5,25,tint,2.,true)
            d.draw_rect(Rect2(p-Vector2(5.,3.5),Vector2(10.,7.)),tint)
            d.draw_polyline(PackedVector2Array([p-Vector2(5.,3.),p+Vector2.DOWN,p+Vector2(5.,-3.)]),DARK,1.4,true)
        else:
            d.draw_circle(p,4.,tint,true,-1.,true)
        d.draw_colored_polygon(PackedVector2Array([p+Vector2(-4,10),p+Vector2(4,10),p+Vector2(0,15)]),tint)

func _summary(d,c,p:Vector2,w:float) -> void:
    var s:Shift=c.shift
    var rank:=["Angekommen","Geschafft","Starke Tour","Meisterstück"][s.stamped] as String
    _ink(d,rank,p+Vector2(13,23),w-86.,17,WHITE)
    var cash:="+%d €"%s.credit
    d.words(cash,p+Vector2(w-14.-d.width(cash,17,true),23.),17,MINT,true)
    var double_pass:bool=s.passed[0] and s.passed[1]
    var stamps:=[s.on_time,s.intact>.99,s.letter or double_pass]
    var names:=["Eilpost","Intakt","Gruß" if s.letter else "Doppelpass" if double_pass else "Gruß / Pass"]
    var offset:=[18.,w*.359,w*.625]
    for i in 3:
        var tone:=ORANGE if stamps[i] else GREY
        _stamp(d,p+Vector2(offset[i],44),tone,stamps[i])
        d.words(names[i],p+Vector2(offset[i]+11.,49),13,tone,true)
    var stats:="%d m   ·   %d s   ·   Postbuch %d / %d"%[roundi(s.distance),ceili(s.time),c.seen.size(),c.book_count()]
    if c.result<4.6: stats=c.next_tip
    _ink(d,stats,p+Vector2(13,73),w-24.,14,GREY)
    d.draw_line(p+Vector2(11,83),p+Vector2(w-11.,83),Color(WHITE,.2),1.)
    _ink(d,"I   Neue Tour",p+Vector2(13,104),w-122.,14,ORANGE)
    # Punched pairs correspond to the two tales in each neighbourhood.
    for i in c.book_count():
        var mark:=p+Vector2(w-105.+float(i/2)*14.,93.+float(i%2)*8.)
        d.draw_circle(mark,2.7,MINT if c.seen.get(i,-1)==3 else ORANGE if c.seen.has(i) else Color(WHITE,.23),true,-1.,true)

func _parcel(d,c,i:int,p:Vector2,w:float) -> void:
    var s:Shift=c.shift
    var person=c.book.people[i]
    var color:Color=COLORS[i]
    var arrived:bool=not s.pending[i]
    var selected:bool=s.priority==i
    var status:=""
    var left:=1.
    if arrived:
        status="+%d €"%s.amounts[i]
    elif i==0:
        status="%d s"%ceili(maxf(.0,s.limit-s.time))
        left=clampf(1.-s.time/s.limit,.0,1.)
    else:
        status="%d %%"%roundi(100.*s.intact)
        left=s.intact
    if selected: d.draw_rect(Rect2(p+Vector2(0,-13),Vector2(3,23)),color)
    _stamp(d,p+Vector2(16,0),color,arrived)
    var txt:String=person.parcel if selected else person.who+"  ·  "+person.parcel
    if arrived: txt=person.who+"  ·  "+("Im Rollen" if s.passed[i] else "Quittiert")
    _ink(d,txt,p+Vector2(29,5),w-99.,14,color if selected else GREY,selected)
    d.words(status,p+Vector2(w-13.-d.width(status,14,true),5),14, SALMON if left<=.22 else color,true)
    if arrived: return
    var track:=Vector2(w-40.,2.)
    d.draw_rect(Rect2(p+Vector2(28,10),track),Color(color,.17))
    d.draw_rect(Rect2(p+Vector2(28,10),Vector2(track.x*left,track.y)),color)

func draw(d,c) -> void:
    var game=c.game
    var size:Vector2=d.size
    var width:=roundf(clampf(size.x*.249,251.,289.))
    var top:=maxf(45.,size.y*.045+22.) if game.show_meters else size.y*.045
    top+=74. if game.ordnung.level()>0 else 47.
    var p:=Vector2(size.x*.974-width,top).round()
    var height:=115. if not c.active else 79. if c.collect else 143.
    var box:=Rect2(p,Vector2(width,height))
    var s:Shift=c.shift
    if c.active and not c.collect:
        _world(d,c,box)
    d.draw_style_box(_sheet,box)
    if c.post_time>.0:
        _card.draw(d,c,box)
    if not c.active:
        _summary(d,c,p,width)
        return
    var tag:String="" if c.collect else c.book.title
    var label:="STADTPOST"
    var tone:Color=ORANGE if c.collect else COLORS[s.priority]
    d.words(label,p+Vector2(13,20),12,tone,true)
    if not c.collect:
        _ink(d,tag,p+Vector2(104,20),width-115.,14,WHITE)
    var dest:Vector2=c.pilot.aim-Road.flat(game.player.global_position)
    var a:float=game.camera.yaw-atan2(dest.x,dest.y)
    _arrow(d,p+Vector2(20,40),a,tone)
    var street:String="Radstation" if c.collect else c.book.people[s.priority].who+" · "+c.lane.title(c.site(s.priority))
    var metres:="%d m"%maxi(0,roundi(c.pilot.metres))
    # The city's mini-map labels straight-line distance. Make the longer
    # street route explicit when it takes us round a bend or a block.
    if not c.collect and c.pilot.metres>c.gap[s.priority]+12.:
        metres="Route "+metres
    var span:float=d.width(metres,15,true)
    _ink(d,street,p+Vector2(38,45),width-57.-span,16,WHITE)
    d.words(metres,p+Vector2(width-12.-span,45),15,tone,true)
    if c.collect:
        _ink(d,"Zur Station fahren   ·   I   Aus",p+Vector2(13,67),width-22.,14,GREY)
        return
    _parcel(d,c,s.priority,p+Vector2(0,67),width)
    _parcel(d,c,1-s.priority,p+Vector2(0,94),width)
    d.draw_line(p+Vector2(11,113),p+Vector2(width-11.,113.),Color(WHITE,.2),1.)
    _ink(d,c.hint(),p+Vector2(13,133),width-24.,14,WHITE)
    if s.hold>.22 or s.can_write and s.writing>.01:
        var progress:=s.hold/1.45 if s.hold>.22 else s.writing/Shift.WRITE_TIME
        d.draw_rect(Rect2(p+Vector2(1,140),Vector2((width-2.)*clampf(progress,.0,1.),3.)),tone)
