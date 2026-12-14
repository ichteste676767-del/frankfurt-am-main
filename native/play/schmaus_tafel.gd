extends RefCounted
## A small printed house card. Every position, including the camera's
## horizontal allowance, uses the same scale in HUD coordinates.
const Card=preload("res://play/schmaus_karte.gd")
const PAPER:=Color("fff4db")
const INK:=Color("211d18")
const QUIET:=Color("635a49")
const RULE:=Color("49351a42")
const TINT:={"grill":Color("9e2317"),"obst":Color("155638"),"cafe":Color("10463f")}
const W:=374.
const H:=602.

static func scale_for(size: Vector2) -> float:
    return minf(minf(1.65,size.y*.925/H),minf(size.x*.414/W,maxf(.89,size.y/878.)))

static func fraction(size: Vector2) -> float:
    return (W*scale_for(size)+size.x*.032)/maxf(1.,size.x)

static func _text(d,text: String,x: float,y: float,px: int,ink: Color,bold:=false,limit:=.0) -> void:
    if limit>.0:
        while px>11 and d.width(text,px,bold)>limit:
            px-=1
    d.words(text,Vector2(x,y),px,ink,bold)

static func _right(d,text: String,y: float,px: int,ink: Color,bold:=false) -> void:
    _text(d,text,W-22-d.width(text,px,bold),y,px,ink,bold)

static func _rule(d,y: float) -> void:
    d.draw_line(Vector2(22,y),Vector2(W-22,y),RULE,1.)

static func _seal(d,shop: String,p: Vector2,k: float,ink: Color,back: Color) -> void:
    d.draw_circle(p,21.*k,ink,true,-1.,true)
    d.draw_circle(p,18.*k,back,false,1.3*k,true)
    if shop=="grill":
        var flame:=PackedVector2Array()
        for v: Vector2 in [Vector2(-9,6),Vector2(-11,0),Vector2(-8,-7),Vector2(-5,-1),Vector2(0,-13),Vector2(5,-6),Vector2(4,0),Vector2(9,-5),Vector2(11,2),Vector2(8,6)]:
            flame.append(p+v*k)
        d.draw_colored_polygon(flame,back)
        d.draw_line(p+Vector2(-10,9)*k,p+Vector2(10,9)*k,back,k*2.)
    elif shop=="obst":
        for i in [-1,1]:
            d.draw_circle(p+Vector2(i*4,2)*k,7.6*k,back,true,-1.,true)
        d.draw_line(p+Vector2(0,-1)*k,p+Vector2(-2,-11)*k,back,2.*k)
        d.draw_colored_polygon(PackedVector2Array([p+Vector2(0,-6)*k,p+Vector2(4,-11)*k,p+Vector2(10,-11)*k,p+Vector2(5,-7)*k]),back)
    else:
        d.draw_circle(p+Vector2(8,3)*k,k*3.1,back,false,2.*k,true)
        d.draw_arc(p+Vector2(-1,0)*k,7.*k,.0,PI,16,back,k*4.,true)
        d.draw_line(p+Vector2(-11,11)*k,p+Vector2(9,11)*k,back,k*1.6)
        for i in 2:
            var x:=-4.+6.*i
            d.draw_polyline(PackedVector2Array([p+Vector2(x,-3)*k,p+Vector2(x+2,-7)*k,p+Vector2(x,-11)*k]),back,1.6*k,true)

static func _pair(d,text: String,y: float,ink: Color) -> void:
    var words:=text.split(" ")
    var line:=""
    for word in words:
        var next:=line+" "+word if not line.is_empty() else word
        if d.width(next,16,false)>W-45.:
            _text(d,line,22,y,16,ink)
            line=word
            y+=20.
        else:
            line=next
    _text(d,line,22,y,16,ink)

static func _menu(d,a) -> void:
    var game=a.game
    var g: Array=Card.CARDS[a.shop][a.page]
    var accent: Color=TINT[a.shop]
    var scale:=scale_for(d.size)
    var pos:=Vector2(d.size.x*.968-W*scale,(d.size.y-scale*H)*.5)
    d.draw_set_transform(pos.round(),.0,Vector2.ONE*scale)
    d.draw_rect(Rect2(3,6,W,H),Color(0,0,0,.24))
    d.draw_rect(Rect2(0,0,W,H),PAPER)
    d.draw_rect(Rect2(0,0,W,5),accent)
    _seal(d,a.shop,Vector2(42,43),1.,accent,PAPER)
    _text(d,Card.HOUSES[a.shop],76,41,24,accent,true,276.)
    var title: String=("BEI "+a.seller.to_upper()) if a.scene.wide and a.seller!="" else "KAISERPASSAGE"
    _text(d,title,77,63,12,QUIET,true,142.)
    _right(d,game.euro(game.cash),63,15,INK,true)
    _rule(d,80)
    _text(d,g[0],22,109,18,INK,true)
    var jump: String="RB" if a.pad else "Q"
    _right(d,jump+"   %d / %d  ›"%[a.page+1,Card.CARDS[a.shop].size()],108,15,accent,true)
    for i in 4:
        var y:=122.+40.*i
        var selected: bool=i==a.row
        var id: String=g[i+1]
        var product: Array=Card.MENU[id]
        var color:=PAPER if selected else INK
        var value: String=game.euro(product[1])
        if product[2]=="kg":
            value+=" / kg"
        elif product[2]=="piece":
            value+=" / St."
        if selected:
            d.draw_rect(Rect2(11,y,W-22,39),accent)
        _text(d,str(i+1),22,y+25,14,PAPER if selected else QUIET,true)
        _text(d,product[0],47,y+26,18,color,selected,202.)
        _right(d,value,y+25,15,color,selected)
    var product: Array=Card.MENU[a.item]
    var choice: String=Card.OPTIONS[product[2]][a.option]
    _text(d,"←  →",22,312,17,accent,true)
    _text(d,choice,84,312,17,INK,true,174.)
    _right(d,game.euro(Card.price(a.item,a.option)),312,16,accent,true)
    if not Card.beverage(a.item):
        var pair: String="Getränk dazu" if a.side=="" else Card.MENU[a.side][0]
        _text(d,"Y" if a.pad else "F",23,345,16,accent,true)
        _text(d,pair,84,345,16,INK,false,178.)
        _right(d,"+" if a.side=="" else "+ "+game.euro(Card.price(a.side,0)),345,16,accent,true)
    else:
        _text(d,"Frisch gepresst   ·   0,3 l" if a.shop=="obst" else ("Mit Milchschaum" if a.item=="cappuccino" else "Zum Hiertrinken"),22,345,15,QUIET)
    _rule(d,364.)
    var advice: bool=a.scene.wide and a.seller!=""
    var text: String="„"+Card.advice(a.item,a.option,a.side,a.visited)+"“" if advice else product[3]
    _pair(d,text,392,accent if advice else QUIET)
    var short: bool=game.cash<a.total
    var label: String="Es fehlen "+game.euro(a.total-game.cash) if short else "Bestellen   "+game.euro(a.total)
    var color:=Color("9a271a") if short else accent
    d.draw_rect(Rect2(11,438,W-22,48),color)
    _text(d,"A" if a.pad else "Enter",22,469,18,PAPER,true)
    _right(d,label,469,18,PAPER,true)
    var view: String="Nah dran" if a.scene.wide else ("Fragen" if a.seller!="" else "Theke")
    _text(d,"↑  ↓",23,520,16,accent,true)
    _text(d,"Auswahl",84,520,15,INK)
    _text(d,"R3" if a.pad else "C",209,520,15,accent,true)
    _text(d,view,262,520,15,INK)
    _text(d,"L ↔" if a.pad else "A D",23,549,15,accent,true)
    _text(d,"Drehen",84,549,15,INK)
    _text(d,"L ↕" if a.pad else "W S",209,549,15,accent,true)
    _text(d,"Zoom",262,549,15,INK)
    _text(d,"B" if a.pad else "Esc",23,578,15,accent,true)
    _text(d,"Gehen",84,578,15,INK)
    if a.shortage>.0:
        _right(d,"Zu wenig Bargeld",578,14,Color("9a271a"),true)
    elif game.ordnung.health<100:
        _right(d,"+%d Gesundheit"%mini(a.recovery,100-game.ordnung.health),578,14,accent,true)
    else:
        _right(d,"Füllt die Ausdauer",578,14,QUIET)
    d.draw_set_transform(Vector2.ZERO,.0,Vector2.ONE)

static func _receipt(d,a) -> void:
    var scale:=minf(clampf(d.size.y/850.,.9,1.55),d.size.x/850.)
    var width:=782.
    var p:=Vector2((d.size.x-width*scale)*.5,d.size.y-144.*scale)
    var ink:=Color("fff7de")
    var accent:=Color("f8ce81")
    var item: String=a.side if a.sip and a.side!="" else a.item
    var label: String=Card.MENU[item][0]
    var pairing: bool=a.sip and a.side!=""
    var line: String=Card.tasting(item,0 if pairing else a.option,a.item if pairing else "") if a.clock>=1.29 else ("Zum Wohl!" if a.sip else "Guten Appetit!")
    if a.second:
        line=Card.finish_note(item,0 if pairing else a.option) if a.clock>=1.29 else ("Noch ein Schluck …" if a.sip else "Noch ein Biss …")
    var back: String="B   Gehen" if a.pad else "Esc   Gehen"
    var benefit: String="Ausdauer voll"+("   ·   +%d Gesundheit"%a.gained if a.gained>0 else "")
    d.draw_set_transform(p.round(),.0,Vector2.ONE*scale)
    d.draw_rect(Rect2(.0,.0,width,117.),Color("101b19f2"))
    d.draw_rect(Rect2(.0,.0,4.,117.),accent)
    _text(d,label,24,29,18,accent,true,309.)
    var paid: String=a.game.euro(a.amount)+" bezahlt"
    _text(d,paid,width-24-d.width(paid,16,true),29,16,ink,true)
    _text(d,line,24,61,19,ink,false,width-48.)
    if a.done:
        var accept: String="A" if a.pad else "Enter"
        var next: String="   "+Card.MENU[a.side][0].get_slice("  ·",0)+" trinken" if a.paired else "   Fertig"
        _text(d,accept+next,24,96,16,accent,true,220.)
        if not a.second:
            var more: String="   Noch ein Schluck" if a.sip else "   Noch ein Biss"
            _text(d,("Y" if a.pad else "F")+more,262,96,16,ink,true)
        _text(d,("RB" if a.pad else "Q")+"   Zur Karte",476,96,16,ink,true)
    else:
        _text(d,benefit,24,96,15,accent,true)
    _text(d,back,width-24-d.width(back,15,true),96,15,ink,true)
    for i in 3:
        var shop: String=["grill","obst","cafe"][i]
        var center:=Vector2(399+35*i,23)
        if a.visited.has(shop):
            _seal(d,shop,center,.63,accent,INK)
        else:
            d.draw_circle(center,11,Color(ink,.3),false,1.3,true)
    if a._round:
        _text(d,"Alle drei!",494,29,14,accent,true)
    d.draw_set_transform(Vector2.ZERO,.0,Vector2.ONE)

static func draw(d,a) -> void:
    if a.paid:
        _receipt(d,a)
    else:
        _menu(d,a)
