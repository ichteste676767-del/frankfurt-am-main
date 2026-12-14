extends RefCounted

## All lettering lives in the game's HUD. Only the image inside the optical
## gate is recorded. Keep the centre clear so the face and the street can move.
const Film=preload("res://linse/film.gd")
const Portrait=preload("res://linse/portraet.gd")
const PAPER:=Color("fff9ed")
const GREY:=Color("bcc8c9")
const INK:=Color("0c1317")
const BLACK:=Color("080e12ef")
const AMBER:=Color("ffcc78")
const MINT:=Color("8cf0d3")
const CORAL:=Color("ff744b")

static func middle(d,s: String,x: float,y: float,px:=16,c:=PAPER,bold:=false) -> void:
    d.words(s,Vector2(x-.5*d.width(s,px,bold),y),px,c,bold)

static func right(d,s: String,x: float,y: float,px:=16,c:=PAPER,bold:=false) -> void:
    d.words(s,Vector2(x-d.width(s,px,bold),y),px,c,bold)

static func key(d,s: String,text: String,x: float,y: float,colour:=AMBER) -> float:
    var span: float=maxf(23.,10.+d.width(s,13,true))
    d.draw_rect(Rect2(x,y-16.,span,21.),Color(colour,.168))
    middle(d,s,x+span*.5,y,13,colour,true)
    d.words(text,Vector2(x+span+8.,y),16,PAPER,true)
    return span+26.+d.width(text,16,true)

static func _fit(texture: Texture2D,area: Rect2) -> Rect2:
    var dim:=texture.get_size()
    dim*=minf(area.size.x/dim.x,area.size.y/dim.y)
    return Rect2((area.get_center()-.5*dim).round(),dim.round())

static func _photo(d,texture: Texture2D,area: Rect2,scale: float,offset: Vector2) -> void:
    var box:=_fit(texture,area)
    if scale<=1.:
        d.draw_texture_rect(texture,box,false)
        return
    var dest:=Rect2(Vector2.ZERO,(box.size*scale).min(area.size))
    dest.position=area.get_center()-dest.size*.5
    var size:=texture.get_size()
    var extent:=dest.size*size/(box.size*scale)
    var region:=Rect2((offset+Vector2.ONE)*.5*(size-extent),extent)
    d.draw_texture_rect_region(texture,dest,region)

static func _album(d,v,c) -> void:
    d.draw_rect(Rect2(Vector2.ZERO,v),INK)
    var photo: Film.Print=c.roll.current()
    if not photo: return
    if c.clean:
        _photo(d,photo.texture,Rect2(Vector2.ZERO,v),c.inspect,c.pan)
        return
    var n: int=c.roll.rolls.size()
    d.words("K O N T A K T B O G E N",Vector2(36,43),16,AMBER,true)
    d.words("%02d   /   %02d"%[c.roll.index+1,n],Vector2(272,43),17,PAPER,true)
    right(d,"Nur diese Sitzung    ·    Bis zu 12 Bilder, die ältesten werden zuerst ersetzt",v.x-36.,43.,15,GREY)
    d.draw_line(Vector2(36,62),Vector2(v.x-36.,62),Color(PAPER,.18))
    var area:=Rect2(36.,80.,v.x-72.,v.y-275.)
    _photo(d,photo.texture,area,c.inspect,c.pan)
    d.words("%03d    %s"%[photo.number,photo.description],Vector2(36.,v.y-163.),16,PAPER,true)
    var dim:=photo.texture.get_size()
    right(d,"%d × %d   /   %.1f×"%[dim.x,dim.y,c.inspect],v.x-36.,v.y-163.,15,GREY)
    var span:=minf(108.,(float(v.x)-64.)/n)
    for i in n:
        var texture: ImageTexture=c.roll.rolls[i].thumb
        var item:=Rect2(.5*v.x+(i-n*.5)*span+4.,v.y-140.,span-8.,63.)
        var chosen: bool=i==c.roll.index
        d.draw_rect(item,Color("060a0c"))
        d.draw_texture_rect(texture,_fit(texture,item),false,Color.WHITE if chosen else Color("878987"))
        if chosen: d.draw_rect(item.grow(2.),AMBER,false,2.)
    d.draw_line(Vector2(36.,v.y-58.),Vector2(v.x-36.,v.y-58.),Color(PAPER,.18))
    var x:=36.
    x+=key(d,"A D","Blättern",x,v.y-24.)
    x+=key(d,"Rad","Detail",x,v.y-24.)
    x+=key(d,"H","Vollbild",x,v.y-24.)
    x+=key(d,"Y","Doppelbelichtung",x,v.y-24.)
    x+=key(d,"F8","PNG in Fotos speichern" if photo.filename=="" else "Gespeichert",x,v.y-24.,MINT)
    right(d,"Tab / Esc    Zurück zur Kamera",v.x-36.,v.y-24.,16,PAPER,true)

static func _corners(d,bounds: Rect2,length: float,tint: Color,width:=2.) -> void:
    for side in [Vector2(1.,1.),Vector2(-1.,1.),Vector2(-1.,-1.),Vector2(1.,-1.)]:
        var at: Vector2=bounds.get_center()+.5*bounds.size*side
        var pts:=PackedVector2Array([at-Vector2(side.x*length,0.),at,at-Vector2(0.,side.y*length)])
        d.draw_polyline(pts,Color(INK,.45),width+2.,true)
        d.draw_polyline(pts,tint,width,true)

static func _gate(d,v: Vector2,c) -> void:
    var rect:=Film.gate(v,c.format)
    if rect.position.x>.1:
        d.draw_rect(Rect2(0.,0.,rect.position.x,v.y),INK)
        d.draw_rect(Rect2(rect.end.x,0.,rect.position.x,v.y),INK)
    if rect.position.y>.1:
        d.draw_rect(Rect2(0.,0.,v.x,rect.position.y),INK)
        d.draw_rect(Rect2(0.,rect.end.y,v.x,rect.position.y),INK)
    if c.clean: return
    if c.grid:
        for i in [1.,2.]:
            var a: Vector2=rect.position+i*rect.size/3.
            d.draw_line(Vector2(rect.position.x,a.y),Vector2(rect.end.x,a.y),Color(PAPER,.36),1.,true)
            d.draw_line(Vector2(a.x,rect.position.y),Vector2(a.x,rect.end.y),Color(PAPER,.36),1.,true)
    if not c.optics.selfie:
        _corners(d,Rect2(v*.5-Vector2(39.,26.),Vector2(78.,52.)),12.,Color(PAPER,.86))
        d.draw_circle(v*.5,2.,PAPER)
    var inset:=rect.grow(-19.)
    if inset.position.y<76.:
        inset.position.y=76.
        inset.size.y=v.y-186.
    _corners(d,inset,23.,Color(PAPER,.64),1.6)

static func _meter(d,v: Vector2,c) -> void:
    var y:=v.y*.5
    d.draw_rect(Rect2(15.,y-112.,61.,218.),Color(INK,.62))
    middle(d,"EV",45.,y-88.,13,GREY,true)
    for step in range(-6,7):
        var pos:=y-step*12.
        var span:=8. if step%3==0 else 4.
        if step==c.exposure:
            d.draw_rect(Rect2(30.,pos-1.6,30.,3.2),AMBER)
        else:
            d.draw_line(Vector2(45.-span,pos),Vector2(45.+span,pos),Color(PAPER,.78),1.)
    middle(d,"%+.1f"%(c.exposure/3.),45.,y+94.,14,AMBER,true)

static func _live(d,v: Vector2,c) -> void:
    var lens=c.optics
    d.draw_rect(Rect2(0.,0.,v.x,55.),BLACK)
    d.draw_circle(Vector2(33.,27.),6.,CORAL)
    d.words("L I N S E   0 6 9",Vector2(52.,34.),16,PAPER,true)
    d.draw_line(Vector2(204.,16.),Vector2(204.,38.),Color(PAPER,.29))
    var x:=227.
    x+=key(d,"F",Film.STOCK[c.film],x,34.)
    x+=key(d,"R",Film.FORMATS[c.format],x,34.)
    x+=key(d,"T",c.DRIVE[c.drive],x,34.)
    var mode: String="STATIV" if lens.tripod else ("SELFIE" if lens.selfie else "STADT")
    right(d,"%s     /     %.2f×"%[mode,lens.zoom],v.x-226.,34.,17,MINT,true)
    key(d,"Tab","Album  %02d"%c.roll.rolls.size(),v.x-176.,34.)
    if lens.plate:
        var tag: String="Y     +    #%03d"%lens.plate.number
        d.draw_rect(Rect2(v.x-168.,73.,137.,35.),BLACK)
        middle(d,tag,v.x-99.,96.,16,MINT,true)
    _meter(d,v,c)
    if lens.selfie and lens.couple.available():
        var label: String="Allein" if lens.couple.enabled else "Mit "+lens.couple.guest.given_name
        var span: float=d.width(label,16,true)+76.
        d.draw_rect(Rect2(24.,73.,span,39.),BLACK)
        key(d,"Z",label,36.,99.,MINT)
    var y:=v.y-40.
    d.draw_rect(Rect2(0.,v.y-85.,v.x,85.),BLACK)
    x=26.
    x+=key(d,"C","Stadt" if lens.selfie else "Selfie",x,y+1.)
    if lens.selfie:
        x+=key(d,"Q",Portrait.Remote.NAMES[c.posture] if lens.tripod else Portrait.POSES[c.posture],x,y+1.)
        x+=key(d,"E",Portrait.EXPRESSIONS[c.expression],x,y+1.)
    else:
        x+=key(d,"Q E","Höhe",x,y+1.)
        x+=key(d,"W S","Zoom",x,y+1.)
    var point:=Vector2(v.x*.5,v.y-53.)
    d.draw_circle(point,21.,PAPER,false,2.,true)
    d.draw_circle(point,16.,PAPER,true,-1.,true)
    middle(d,"Klick  /  Leertaste",point.x,v.y-13.,13,GREY,true)
    x=v.x-493.
    x+=key(d,"B","Hand" if lens.tripod else "Stativ",x,y+1.)
    x+=key(d,"G","Raster",x,y+1.)
    x+=key(d,"H","Frei",x,y+1.)
    x+=key(d,"I","Tipps",x,y+1.,MINT)
    x+=key(d,"Esc","Zurück",x,y+1.)
    if c.preview>.0 and c.roll.current():
        var texture: ImageTexture=c.roll.current().thumb
        var card:=_fit(texture,Rect2(v.x-236.,v.y-280.,202.,148.))
        d.draw_rect(card.grow(8.),PAPER)
        d.draw_texture_rect(texture,card,false)
        d.draw_rect(Rect2(card.position.x-8.,card.end.y+8.,card.size.x+16.,22.),PAPER)
        middle(d,"# %03d"%c.roll.current().number,card.get_center().x,card.end.y+23.,13,INK,true)
    if c._armed and c.countdown>.0:
        var timer:=Vector2(v.x*.5,148.)
        d.draw_circle(timer,42.,Color(INK,.78),true,-1.,true)
        var strip: bool=c.drive==2
        var text: String="%d / 3"%(c.roll.strips.size()+1) if strip else str(ceili(c.countdown))
        middle(d,text,timer.x,timer.y+10.,26,AMBER,true)
        d.draw_arc(timer,42.,-PI*.5,-PI*.5+TAU*fposmod(c.countdown,1.),50,AMBER,3.,true)

static func _help(d,v: Vector2) -> void:
    d.draw_rect(Rect2(Vector2.ZERO,v),Color(INK,.54))
    var box:=Rect2(v*.5-Vector2(456.,244.),Vector2(912.,488.))
    var corner:=box.position
    d.draw_rect(box,BLACK)
    d.draw_line(corner,corner+Vector2(119.,0.),AMBER,4.)
    d.words("Das Foto von hier",corner+Vector2(36.,61.),33,PAPER,true)
    d.words("Frankfurt läuft weiter. Auch im Album.",corner+Vector2(36.,94.),18,GREY)
    var rows:=[
        ["Maus","Blick   ·   Rad oder W/S zum Zoomen"],
        ["A D","Schwenken   ·   Pfeile für Feinarbeit"],
        ["Q E","Kamera senken oder heben"],
        ["+ −","Belichtung   ·   0 für neutral"],
        ["V","Schärfe wechseln"],
        ["F R","Film und Bildformat"],
        ["T","Sofort, nach 3 s oder als Dreierstreifen"],
        ["C","Selfie   ·   auch per Rechtsklick"],
        ["Q","Pose wechseln"],
        ["E","Gesichtsausdruck wählen"],
        ["X","Platz im Bild wechseln"],
        ["L","Gesicht aufhellen"],
        ["B","Stativ   ·   Q für Bewegungen"],
        ["Tab","Album   ·   Y für Doppelbelichtung"]]
    for i in rows.size():
        var at:=corner+Vector2(36.+(i/7)*424.,148.+(i%7)*41.)
        key(d,rows[i][0],rows[i][1],at.x,at.y,AMBER if i<7 else MINT)
    d.words("Ein Dreierstreifen fängt drei echte Momente ein. Beim Selfie wechselt die Pose von selbst.",corner+Vector2(36.,453.),16,GREY)

static func draw(d,c) -> void:
    if d.size.x<1. or d.size.y<1.: return
    var scale:=minf(d.size.x/1280.,d.size.y/800.)
    var v: Vector2=d.size/scale
    d.draw_set_transform(Vector2.ZERO,.0,Vector2.ONE*scale)
    if c.album:
        _album(d,v,c)
    else:
        _gate(d,v,c)
        if not c.clean:
            _live(d,v,c)
            if c.help: _help(d,v)
    if c.message_time>.0 and not c.clean and not c.help:
        var span: float=d.width(c.message,17,true)+48.
        var y:=v.y-(250. if c.album else 156.)
        d.draw_rect(Rect2((v.x-span)*.5,y,span,45.),BLACK)
        middle(d,c.message,v.x*.5,y+29.,17,MINT,true)
    if c.flash>.0 and not c.album and not c.clean:
        d.draw_rect(Rect2(Vector2.ZERO,v),Color(PAPER,c.flash*3.4))
    d.draw_set_transform(Vector2.ZERO,.0,Vector2.ONE)
