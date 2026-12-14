extends RefCounted
## A salon appointment card / a hang tag. Use the HUD faces and draw in
## local card coordinates so a small window doesn't obscure the model.
const PAPER:=Color("fcf7ed")
const QUIET:=Color("bdc9ce")
const LINE:=Color("f1edd929")
const INK:=Color("101719")
const WARN:=Color("ffb293")
const WIDTH:=334.

static func scale_for(size: Vector2,count: int) -> float:
    return minf(clampf(size.y/850.,.9,1.38),minf(size.x*.34/WIDTH,size.y*.91/(277.+39.*count)))

static func inset_for(size: Vector2,scale: float) -> float:
    return minf(size.x*.032,54.*scale)

static func _right(d,text: String,y: float,px: int,color: Color,bold:=false) -> void:
    d.words(text,Vector2(WIDTH-21.-d.width(text,px,bold),y),px,color,bold)

static func _mark(d,salon: bool,accent: Color) -> void:
    if salon:
        for i in 3:
            var wave:=PackedVector2Array()
            for j in 35:
                wave.push_back(Vector2(21.+j,31.+6.*i-4.1*sin(j*.19)))
            d.draw_polyline(wave,accent,2.4,true)
    else:
        for k in [-1,1]:
            var tip:=Vector2(38.,39.)
            var wing:=PackedVector2Array([tip,tip+Vector2(k*17.,-15.),tip+Vector2(k*15.,-3.),tip+Vector2(k*8.,1.),tip+Vector2(k*13.,6.),tip+Vector2(k*8.,12.)])
            d.draw_colored_polygon(wing,accent)
            d.draw_line(tip,tip+Vector2(k*5.,-12.),accent,1.3,true)

static func _amount(game,cost: int) -> String:
    return "%d €"%(cost/100) if cost%100==0 else game.euro(cost)

static func draw(d,a) -> void:
    var salon: bool=a.shop=="friseur"
    var tint:=Color("80e4ce") if salon else Color("ffb0cb")
    var back:=Color("0c2022f3") if salon else Color("211728f3")
    var game=a.game
    var own: int=game.outfit.current(a.shop)
    var compare: String="RB" if a.pad else "Q"
    if a.camera_rig.clean:
        var show: int=own if a.comparing else a.chosen
        var label: String=("Vorher   ·   " if a.comparing else "")+a.names[show]
        d.words(label,Vector2(24,34),16,PAPER,true,true)
        d.words("Y   Auswahl      B   Zurück" if a.pad else "H   Auswahl      Esc   Zurück",Vector2(24,57),14,PAPER,false,true)
        return
    var price: int=game.outfit.price(a.shop,a.chosen)
    var wearing: bool=own==a.chosen
    var row:=39.
    var y: float=90.+row*a.names.size()
    var height:=y+187.
    var scale:=scale_for(d.size,a.names.size())
    var inset:=inset_for(d.size,scale)
    var origin:=Vector2(d.size.x-inset-WIDTH*scale,(d.size.y-height*scale)*.5)
    d.draw_set_transform(origin.round(),.0,Vector2.ONE*scale)
    d.draw_rect(Rect2(3,5,WIDTH,height),Color(.0,.0,.0,.15))
    d.draw_rect(Rect2(0,0,WIDTH,height),back)
    d.draw_rect(Rect2(0,0,WIDTH,3),tint)
    _mark(d,salon,tint)
    d.words("WELLE 069" if salon else "NACHTFALTER",Vector2(70,39),22,PAPER,true)
    var room: String="PLATZ 03" if salon else ("KABINE" if a.pose.booth else "ANPROBE")
    d.words(room,Vector2(71,61),12,tint,true)
    _right(d,game.euro(game.cash),61.,15,PAPER,true)
    d.draw_line(Vector2(21,77),Vector2(WIDTH-21,77),LINE)
    for i in a.names.size():
        var top: float=90.+row*i
        var on: bool=i==(own if a.comparing else a.chosen)
        var color:=INK if on else PAPER
        var cost: int=game.outfit.price(a.shop,i)
        var value: String="Aktuell" if i==own else ("Im Schrank" if cost==0 else _amount(game,cost))
        if on:
            d.draw_rect(Rect2(11,top,WIDTH-22.,row-2.),tint)
        d.words(str(i+1),Vector2(21,top+24.),14,INK if on else QUIET,true)
        d.words(a.names[i],Vector2(48,top+25.),17,color,on)
        var amount:=INK if on else (tint if i==own else QUIET)
        if cost>game.cash:
            amount=Color("62221e") if on else WARN
        _right(d,value,top+24.,14,amount,on)
    var note: String="Dein Schnitt" if salon else "Dein Outfit"
    if a.comparing:
        note="Vorher   ·   "+compare+"   Zur Vorschau"
    elif not wearing:
        note="Vorschau   ·   "+compare+"   Vorher"
    if a.message_left>.0:
        note=a.message
    d.words(note,Vector2(21,y+25.),15,WARN if a.error and a.message_left>.0 else tint,true)
    y+=39.
    var verb: String="Schneiden" if salon else "Kaufen"
    if a.comparing:
        verb="Zur Vorschau"
    elif wearing:
        verb="Aufstehen" if salon else "Fertig"
    elif price==0:
        verb="Anziehen"
    elif price>game.cash:
        verb="Es fehlen "+game.euro(price-game.cash)
    else:
        verb+="   "+_amount(game,price)
    d.draw_rect(Rect2(11,y,WIDTH-22.,40.),Color(tint,.124))
    if price<=game.cash or a.comparing or wearing:
        d.words("A" if a.pad else "Enter",Vector2(21,y+26.),16,tint,true)
    _right(d,verb,y+26.,16,WARN if price>game.cash and not a.comparing else PAPER,true)
    y+=68.
    d.words("↑ ↓",Vector2(21,y),16,PAPER,true)
    d.words("Auswahl",Vector2(70,y),15,QUIET)
    d.words("R3" if a.pad else "C",Vector2(182,y),16,PAPER,true)
    d.words("Ansicht",Vector2(228,y),15,QUIET)
    d.words("L ↔" if a.pad else "A D",Vector2(21,y+28.),15,PAPER,true)
    d.words("Drehen",Vector2(70,y+28.),15,QUIET)
    d.words("L ↕" if a.pad else "W S",Vector2(182,y+28.),15,PAPER,true)
    d.words("Zoom",Vector2(228,y+28.),15,QUIET)
    d.words("B" if a.pad else "Esc",Vector2(21,y+57.),15,PAPER,true)
    d.words("Zurück",Vector2(70,y+57.),15,QUIET)
    d.words("Y" if a.pad else "H",Vector2(182,y+57.),15,PAPER,true)
    d.words("Ausblenden",Vector2(228,y+57.),15,QUIET)
    d.draw_set_transform(Vector2.ZERO,.0,Vector2.ONE)
