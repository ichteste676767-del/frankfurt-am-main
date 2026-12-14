extends RefCounted
const INK:=Color("171a19")
const SHELL:=Color("f9ead4")
const BLOOD:=Color("b24329")
const GOLD:=Color("ffbb75")
const EDGE:=Color(.03,.05,.05,.85)

static func gate(size: Vector2) -> Rect2:
    var w:=minf(size.x*.473,size.y*.609)
    var aperture:=Vector2(w,w*1.25)
    return Rect2((size-aperture).floor()*.5,aperture)

static func _copy(d,text: String,p: Vector2,size: int,color: Color,span: float,strong:=false) -> void:
    var w: float=d.width(text,size,strong)
    var px:=size if w<=span else maxi(10,int(span/w*size))
    d.words(text,p,px,color,strong)

static func _ticket(d,site,frame: Rect2) -> void:
    d.draw_rect(Rect2(Vector2.ZERO,d.size),Color(.035,.041,.045,.84))
    var w:=frame.size.y*.348
    var sz:=Vector2(w,w*1.25)
    var inset:=floorf(w*.038)
    var mat:=Rect2(Vector2(d.size.x*.295-w*.5,(d.size.y-2.*sz.y-inset)*.48),sz)
    var paper:=Rect2(mat.position-Vector2.ONE*inset,Vector2(w*2.+3.*inset,sz.y*2.+3.*inset+32.))
    var x: float=maxf(paper.end.x+38.,d.size.x*.565)
    var y: float=d.size.y*.5
    var span: float=d.size.x-x-22.
    d.draw_rect(paper,SHELL)
    for i in site.prints.size():
        var pos: Vector2=mat.position+Vector2(i%2,i>>1)*(sz+Vector2.ONE*inset)
        d.draw_texture_rect(site.prints[i],Rect2(pos,sz),false)
    _copy(d,site.title,Vector2(paper.position.x+inset,paper.end.y-14.),14,INK,paper.size.x-2.*inset,true)
    _copy(d,"S I L B E R B I L D    /    069",Vector2(x,y-142.),16,GOLD,span,true)
    _copy(d,"Vier für dich.",Vector2(x,y-85.),44,SHELL,span,true)
    _copy(d,"Farbe" if site.colour else "Schwarzweiß",Vector2(x,y-46.),19,SHELL,span)
    _copy(d,"E    "+("Als PNG behalten" if site._saved=="" else "Gespeichert"),Vector2(x,y+21.),20,GOLD,span,true)
    _copy(d,"C    Papier wechseln",Vector2(x,y+56.),16,SHELL,span)
    _copy(d,"R    Nochmal für 4 €",Vector2(x,y+86.),16,SHELL,span)
    _copy(d,"Esc    Aufstehen",Vector2(x,y+116.),16,SHELL,span)
    if site._saved!="" and not site.game.manual:
        _copy(d,"F    Im Finder zeigen",Vector2(x,y+146.),16,GOLD,span,true)

static func _screen(d,site,r: Rect2) -> void:
    var w: float=d.size.x
    var h: float=d.size.y
    for part in [Rect2(0,0,r.position.x,h),Rect2(r.end.x,0,r.position.x,h),
            Rect2(r.position.x,0,r.size.x,r.position.y),Rect2(r.position.x,r.end.y,r.size.x,r.position.y)]:
        d.draw_rect(part,EDGE)
    d.draw_rect(r.grow(3.),SHELL,false,2.)
    var x:=r.end.x+minf(43.,w*.029)
    var y:=h*.426
    var span:=w-x-21.
    _copy(d,"S I L B E R B I L D",Vector2(x,y-90.),16,GOLD,span,true)
    _copy(d,"Dein Blick",Vector2(x,y-49.),31,SHELL,span,true)
    for i in 4:
        var hot: bool=i==site.pose
        var position:=Vector2(x,y+i*32.)
        if hot:
            d.draw_rect(Rect2(position-Vector2(7.,20.),Vector2(span,28.)),BLOOD)
        _copy(d,str(i+1)+"    "+site.NAMES[i],position,17,SHELL,span-11.,hot)
    _copy(d,"A / D    Kopf drehen",Vector2(x,y+158.),15,GOLD,span)
    _copy(d,"W / S    Bildausschnitt",Vector2(x,y+184.),15,GOLD,span)
    var iw:=r.size.y*.169
    var origin:=Vector2((r.position.x-iw)*.5,r.position.y)
    for i in 4:
        var box:=Rect2(origin+Vector2(0.,r.size.y*.259*i),Vector2(iw,iw*1.25))
        d.draw_rect(box.grow(5.),SHELL)
        if i<site.prints.size():
            d.draw_texture_rect(site.prints[i],box,false)
        else:
            d.draw_rect(box,INK)
            d.words("0"+str(i+1),box.get_center()+Vector2(-13.,7.),20,GOLD,true)
    if site.phase=="view":
        d.center("Vier Bilder   ·   4 €",r.position.y*.61,20,SHELL,true)
        d.center("E   Start       C   "+("Farbe" if site.colour else "Schwarzweiß")+"       Esc   Aufstehen",h-r.position.y*.405,17,SHELL,true)
    else:
        d.center("BILD  "+str(site.frame+1)+" / 4       ·       "+str(ceili(site.delay)),r.position.y*.68,23,GOLD,true)
        d.center("E   Jetzt auslösen       Esc   Abbrechen",h-r.position.y*.405,16,SHELL,true)

static func draw(d,site) -> void:
    var r:=gate(d.size)
    if site.phase=="album":
        _ticket(d,site,r)
    elif site.phase=="gallery":
        d.draw_rect(Rect2(0,d.size.y*.755,d.size.x,d.size.y*.245),EDGE)
        d.center("Frankfurt, morgens und abends",d.size.y*.826,22,SHELL,true)
        d.center("Gesichter aus dem Viertel   ·   Vier Aufnahmen aus dem Automaten",d.size.y*.875,16,SHELL)
        d.center("E   In die Fotokabine      Esc   Zurück",d.size.y*.939,16,GOLD,true)
    elif site._sit and site._sit.staged:
        _screen(d,site,r)
    if site.duration>.0:
        d.center(site.message,d.size.y*.95,16,GOLD,true,true)
    if site.flash>.01:
        d.draw_rect(Rect2(Vector2.ZERO,d.size),Color(SHELL,site.flash*site.flash*.54))
