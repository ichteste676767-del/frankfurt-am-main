extends RefCounted
## Use the same bottom margin as Nachtgold. Never cover the stage controls
## or borrow the white E prompt from the existing hall interactions.
const Ink=preload("res://club/parkett.gd")
const People=preload("res://club/parkett_leute.gd")
const WINE:=Color("180b17ef")

static func _key(d,at: Vector2,k: String,text: String,size: int,tint: Color,lit:=false) -> float:
    var rect:=Rect2(at+Vector2(.0,-size*.5-5.),Vector2(size+9.,size+7.))
    d.draw_rect(rect,tint if lit else Color(tint,.16))
    d.words(k,Vector2(roundf(rect.get_center().x-d.width(k,size,true)*.5),at.y+size*.28),size,WINE if lit else tint,true)
    d.words(text,Vector2(rect.end.x+6.,at.y+size*.28),size,tint,true)
    return rect.end.x+6.+d.width(text,size,true)

static func _meter(d,at: Vector2,pulse: float,colour: Color,fraction: float) -> void:
    d.draw_circle(at,12.,Color(colour,.16+.28*pulse))
    d.draw_arc(at,10.5,-PI*.5,TAU*fraction-PI*.5,40,colour,1.9,true)
    d.draw_circle(at,3.+pulse*3.,colour.lerp(Ink.GOLD,pulse))

static func draw(scene,d) -> void:
    var right: float=d.size.x*.974
    var y: float=d.size.y-21.
    if not scene.partner:
        var g=scene.picked
        if not g:
            return
        var offer: String="%s · %d    Zum Tanz"%[g.bio.name,g.bio.age]
        var w: float=d.width(offer,14,true)+79.
        var left: float=d.size.x-right
        if right-left-w<472.:
            y=d.size.y*.32
        var origin:=Vector2(left,y+4.)
        d.draw_rect(Rect2(origin-Vector2(.0,17.),Vector2(w,34.)),WINE)
        _meter(d,origin+Vector2(19.,.0),scene.pulse,g.colour,1.)
        _key(d,origin+Vector2(38.,.0),"7",offer,14,Ink.GOLD,true)
        return
    var names:=["Drehung","Führ mich","Alle mit!","Ja, näher" if scene.invited else "Flirten","Lösen"]
    if d.size.x<840.:
        names=["Drehung","Führen","Alle!","Näher" if scene.invited else "Flirt","Ende"]
    if scene.can_whisper:
        names[3]="Flüstern"
    var px:=14 if d.size.x>=900. else 13
    var gap:=16. if d.size.x>840. else 10.
    var title: String=scene.partner_name+"  ·  "+str(scene.partner.bio.age)
    var width: float=d.width(title,px,true)+56.
    var change: String=(("Zu " if d.size.x>=900. else "")+scene.offer.bio.name) if scene.offer else ""
    if change!="":
        width+=gap+px+15.+d.width(change,px,true)
    for i in 5:
        if i==3 and scene.boundary and not scene.can_whisper:
            continue
        width+=gap+px+15.+d.width(names[i],px,true)
    var x:=roundf((d.size.x-width)*.5)
    if x<165. and right-width>=153.:
        x=roundf(right-width)
    var origin:=Vector2(x,y)
    var band:=Rect2(origin-Vector2(.0,18.),Vector2(width,37.))
    d.draw_rect(band,WINE)
    var ink: Color=scene.partner.colour
    d.draw_rect(Rect2(band.position,Vector2(width,1.)),Color(ink,.55))
    _meter(d,origin+Vector2(20.,.0),scene.pulse,Ink.GOLD,1.-scene.progress)
    d.words(title,origin+Vector2(41.,px*.28),px,ink,true)
    x+=41.+d.width(title,px,true)
    for i in 5:
        if i==4 and change!="":
            x=_key(d,Vector2(x+gap,y),"7",change,px,scene.offer.colour,true)
        if i==3 and scene.boundary and not scene.can_whisper:
            continue
        var which:=5 if i==3 and scene.invited else i+1
        var lit: bool=i!=4 and (scene.action==which or scene.cue==which)
        var waiting: bool=i!=4 and scene.choice==which
        var tint: Color=Ink.GOLD if lit else ink if waiting else Ink.IVORY
        x=_key(d,Vector2(x+gap,y),"E" if i==4 else str(i+1),names[i],px,tint,lit or waiting)
    if scene.response!="" and d._caption_left<=.0:
        var txt: String=scene.response
        var tx: float=d.width(txt,15,true)
        var pos:=Vector2(roundf((d.size.x-tx)*.5),y-37.)
        d.draw_rect(Rect2(pos-Vector2(11.,19.),Vector2(tx+22.,27.)),WINE)
        d.words(txt,pos,15,Ink.GOLD,true)

