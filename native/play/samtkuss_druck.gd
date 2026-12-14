extends RefCounted
## Lower-third subtitles, a single price strip and the shop's cream and
## claret stationery. The active camera always has the upper frame to itself.
const Cutaway=preload("res://play/samtkuss_fenster.gd")
const Extra=preload("res://play/samtkuss_extra.gd")
const Store=preload("res://play/samtkuss_laden.gd")
const Evening=preload("res://play/samtkuss_nische.gd")
const Sound=preload("res://play/samtkuss_ton.gd")
const INK:=Color("210f20f5")
const ROSE:=Color("ff91a9")
const ALMOND:=Color("ffefd9")
const GOLD:=Color("ffc785")
const PAPER:=Color("ffdfc2")
const WINE:=Color("8f153a")
const PALE:=Color("d9b8bc")
const BLACK:=Color("09060d")
const SWITCH:=[Color("ffc578"),Color("94d9ff"),Color("ff7296")]

static func _lines(d,copy: String,span: float,sz: int) -> Array[String]:
    var out: Array[String]=[]
    var row:=""
    for word in copy.split(" "):
        var next:=row+" "+word if row!="" else word
        if d.width(next,sz,true)>span and row!="":
            out.append(row)
            row=word
        else:
            row=next
    out.append(row)
    return out

static func _right(d,text: String,end: Vector2,px: int,ink: Color) -> void:
    d.words(text,end-Vector2(d.width(text,px,true),.0),px,ink,true)

static func _star(d,p: Vector2,r: float,c: Color) -> void:
    var pts:=PackedVector2Array()
    for i in 8:
        pts.append(p+Vector2.RIGHT.rotated(PI*.25*i)*r*(.32 if i%2 else 1.))
    d.draw_colored_polygon(pts,c)

static func _key(d,key: String,p: Vector2,color: Color,active: bool) -> float:
    var width:=maxf(22.,d.width(key,13,true)+11.)
    var box:=Rect2(p-Vector2(.0,16.),Vector2(width,22.))
    d.draw_rect(box,color if active else Color(color,.14))
    if not active: d.draw_rect(box,Color(color,.52),false,1.)
    d.words(key,p+Vector2((width-d.width(key,13,true))*.5,-.4),13,INK if active else color,true)
    return width+9.

static func _top(d,shop) -> void:
    var tag: String="SAMTKUSS     /     18+"
    if shop.date and shop.book.private_visit:
        tag="SPÄTER     /     BEI SELIN"
    elif not shop.date:
        tag+="     ·     "+shop.game.euro(shop.game.cash)
    var width: float=d.width(tag,14,true)+55.
    var p:=Vector2(d.size.x*.033,d.size.y*.051).round()
    d.draw_rect(Rect2(p,Vector2(width,37.)),Color(INK,.84))
    _star(d,p+Vector2(20.,18.5),9.,ROSE)
    d.words(tag,p+Vector2(38.,24.),14,ALMOND,true)
    var end: String="B   Gehen" if shop.pad else "Esc   Gehen"
    var view: String="RS   Blick" if shop.pad else "C   Blick"
    if shop.date and not shop.writing and not shop.book.private_visit and d.size.x>620.:
        end=view+"      "+end
    var w: float=d.width(end,14,true)+32.
    if d.size.x>width+w+2.*p.x+12.:
        var q:=Vector2(d.size.x-p.x-w,p.y).round()
        d.draw_rect(Rect2(q,Vector2(w,37.)),Color(INK,.84))
        d.words(end,q+Vector2(16.,24.),14,ALMOND,true)
    else:
        _right(d,end,Vector2(d.size.x-p.x,p.y+59.),13,ALMOND)

static func _shade(d,alpha: float) -> void:
    if alpha>.001:
        d.draw_rect(Rect2(Vector2.ZERO,d.size),Color(BLACK,clampf(alpha,.0,1.)))

static func _options(d,shop,caption: String,answers: Array,selected: int,title: String,light:=false) -> void:
    var sz:=21 if d.size.x>1090. else (17 if d.size.x>673. else 14)
    var choice:=17 if sz==21 else 14
    var span:=minf(885.,d.size.x*.924-44.)
    var row:=.0
    var large:=.0
    for option: String in answers:
        var w: float=d.width(option,choice,true)+54.
        row+=w
        large=maxf(w,large)
    var cols:=answers.size() if row<=span else (2 if large*2.<=span else 1)
    var rows:=ceili(float(answers.size())/maxi(cols,1))
    var needed:=maxf(d.width(caption,sz,true),row if rows==1 else large*cols)
    var width:=clampf(needed,minf(532.,span),span)
    var lines:=_lines(d,caption,width,sz)
    var spacing:=float(sz+5)
    var h:=60.+spacing*lines.size()+rows*35.
    var p:=Vector2((d.size.x-width)*.5,d.size.y*.949-h).round()
    d.draw_rect(Rect2(p-Vector2(22.,.0),Vector2(width+44.,h)),INK)
    d.draw_rect(Rect2(p-Vector2(22.,.0),Vector2(width+44.,2.)),Color("bd365a"))
    _star(d,p+Vector2(8.,22.),7.,GOLD)
    d.words(title,p+Vector2(25.,27.),14,ROSE,true)
    var hint: String="Steuerkreuz  ·  A" if shop.pad else "← →   wählen      E   bestätigen"
    if d.width(title,14,true)+64.+d.width(hint,13,true)<width:
        _right(d,hint,p+Vector2(width,27.),13,PALE)
    var pos:=p+Vector2(.0,31.+sz)
    for line in lines:
        d.words(line,pos,sz,ALMOND,true)
        pos.y+=spacing
    pos.y+=10.
    var extra: float=(width-row)/maxi(1,cols-1)
    for i in answers.size():
        var text: String=answers[i]
        var focus:=i==selected
        var accent: Color=SWITCH[i] if light else GOLD
        var color:=accent if focus or light else PALE
        var n:=_key(d,str(i+1),pos,color,focus)
        d.words(text,pos+Vector2(n,.0),choice,accent if focus else ALMOND,true)
        if rows==1:
            pos.x+=d.width(text,choice,true)+54.+extra
        elif (i+1)%cols==0:
            pos.x=p.x
            pos.y+=35.
        else:
            pos.x+=width/cols

static func _date(d,shop) -> void:
    var b: Evening=shop.book
    if b.private_visit:
        Cutaway.draw(d,b.light,shop.time)
        if b.node=="later": _shade(d,1.-smoothstep(.0,.63,b.age))
    if b.node=="cut":
        _shade(d,smoothstep(.0,.71,b.age))
        var alpha:=smoothstep(.62,1.1,b.age)*(1.-smoothstep(2.16,2.77,b.age))
        d.center("Zwei Stockwerke über der Passage",d.size.y*.49,21,Color(PAPER,alpha),true)
        d.center("Die Tür fällt ins Schloss.",d.size.y*.49+32.,17,Color(PALE,alpha))
    elif b.node=="kiss":
        var shut:=smoothstep(.07,.82,b.age)*(1.-smoothstep(1.69,2.43,b.age))
        _shade(d,shut)
    _top(d,shop)
    if b.node=="silence":
        var t:=clampf(b.age/Evening.LOOK_SECONDS,.0,1.)
        var p:=Vector2(d.size.x*.5,d.size.y*.88)
        d.draw_line(p-Vector2(61.,.0),p+Vector2(61.,.0),Color(ROSE,.38),2.,true)
        var q:=p+Vector2(122.*t-61.,.0)
        _star(d,q,7.,ROSE)
        var leave: String="A   Blick lösen" if shop.pad else "E   Blick lösen"
        var extra: String="←   Lächeln        →   Nicken        " if b.gesture<0 else ""
        d.center(extra+leave,p.y+31.,15,ALMOND,true,true)
    elif not b.options.is_empty():
        if shop.writing:
            _options(d,shop,b.line,b.options,shop.pick,"WUNSCHKARTE     /     "+shop.game.player.subject.to_upper()+"     /     GRATIS")
            return
        var who:="SELIN"
        if b.node=="hello": who="SELIN     /     32     /     BÜHNENBILDNERIN"
        if b.node=="note": who+="     /     "+Evening.NOTES[b.carried].to_upper()
        if b.node=="card": who+="     /     "+Evening.CARD_TITLES[b.card].to_upper()
        if b.node in ["look","ask"] and b.light>=0: who+="     /     "+Evening.LIGHTS[b.light].to_upper()
        _options(d,shop,"„"+b.line+"“",b.options,shop.pick,who,b.node=="light")

static func _goods(d,shop,p: Vector2,width: float) -> void:
    var step:=width/5.
    var px:=14 if width>752. else 12
    for i in 5:
        var x:=p+Vector2(i*step,.0)
        var selected: bool=i==shop.product
        var accent:=GOLD if selected else PALE
        if selected:
            d.draw_rect(Rect2(x-Vector2(2.,21.),Vector2(step-3.,32.)),Color(WINE,.66))
        var n:=_key(d,str(i+1),x+Vector2(4.,.0),accent,selected)
        var item: String=Store.TAGS[i]
        if step>142.: item+="   "+str(int(Store.CENTS[i]/100))+" €"
        if step>d.width(item,px,true)+n+9.:
            d.words(item,x+Vector2(n+4.,.0),px,accent,true)
        if shop.store.bag.has(i):
            d.draw_circle(x+Vector2(step-13.,-15.),3.,ROSE)

static func _ears(d,shop,item: Extra) -> void:
    var replay: String="RS   Wiederholen" if shop.pad else "C   Wiederholen"
    var heading:="SEIDE    /    "+str(item.round_no+1)+" von 4"
    var question:="Was hörst du?"
    var options: Array=Extra.SOUNDS
    if shop.game.volume<=.001:
        question=["Metall schwingt lange nach. Jemand kommt herein.",
            "Ein heller Schlag. Porzellan auf Porzellan.",
            "Zwei Signaltöne, dann ein leises Rollen."][item.ear[item.round_no]]
    if item.answered:
        var right:=item.ear[item.round_no]
        question=("Stimmt! " if item.pick==right else "Fast. ")+"Das war die "+Extra.SOUNDS[right]+"."
        var last:=item.round_no+1==item.ear.size()
        heading+="    ·    "+str(item.hits)+" richtig"
        if last and item.hits==4: question+=" Du hörst ja die Flöhe husten."
        options=["Noch eine Runde" if last else "Nächstes Geräusch"]
    _options(d,shop,question,options,0 if item.answered else item.pick,heading)
    var help:=replay+("      RB   Zurück" if shop.pad else "      Q   Zurück")
    d.center(help,d.size.y*.61,15,PALE,true,true)

static func _rhythm(d,shop,item: Extra) -> void:
    var span:=minf(d.size.x*.92-42.,718.)
    var p:=Vector2((d.size.x-span)*.5,d.size.y*.946-168.).round()
    d.draw_rect(Rect2(p-Vector2(21.,.0),Vector2(span+42.,168.)),INK)
    d.draw_rect(Rect2(p-Vector2(21.,.0),Vector2(span+42.,2.)),Color("bd365a"))
    d.words("ZWEI     /     DEIN TAKT",p+Vector2(.0,28.),15,ROSE,true)
    var action: String="Anhalten" if item.play_head>=0 else "Vorspielen"
    var accept: String="A" if shop.pad else "E"
    var exit_key: String="RB" if shop.pad else "Q"
    _right(d,accept+"   "+action+"       "+exit_key+"   Zurück",p+Vector2(span,28.),14,ALMOND)
    var w:=span/item.pattern.size()
    for i in item.pattern.size():
        var base:=p+Vector2(i*w,110.)
        var size:=7.+26.*item.pattern[i]
        var active:=i==item.cursor
        var accent:=GOLD if active else ROSE
        d.draw_rect(Rect2(base-Vector2(.0,66.),Vector2(w-5.,66.)),Color(accent,.19 if active else .056))
        d.draw_rect(Rect2(base-Vector2(.0,size),Vector2(w-5.,size)),Color(accent,.86 if i==item.play_head else .38))
        if active: d.draw_rect(Rect2(base-Vector2(.0,66.),Vector2(w-5.,66.)),GOLD,false,1.4)
        if i==item.play_head: _star(d,base+Vector2(w*.5-2.,-29.),11.,ALMOND)
        else: d.words(str(i+1),base+Vector2(w*.5-6.,-22.),15,ALMOND,true)
    var tip: String="← →   Schritt      ↑ ↓   Stärke"
    if not shop.pad and span>547.: tip+="      1   Pause      2   Sanft      3   Kräftig"
    d.words(tip,p+Vector2(.0,145.),14,PALE,true)

static func _shelf(d,shop) -> void:
    var s: Store=shop.store
    if s.studying and s.product==2:
        _shade(d,.94*smoothstep(.0,.45,s.sample_time))
    _top(d,shop)
    if s.own and s.product==2:
        _ears(d,shop,s.item)
        return
    if s.own and s.product==3:
        _rhythm(d,shop,s.item)
        return
    if s.wrapping:
        var label: String="VERA     /     "+Store.LABELS[s.product].to_upper()
        var price: String=shop.game.euro(Store.CENTS[s.product])
        _options(d,shop,"„Wie willst du’s haben?“   "+price,["In die Tüte","Als Geschenk","Doch nicht"],s.pick,label)
        return
    var width:=minf(862.,d.size.x*.926-42.)
    var size:=18 if width>665. else 15
    var px:=15 if width>665. else 13
    var body:=s.text(shop.browse,shop.game)
    if not s.studying and not shop.browse: body="Vera   „"+body+"“"
    var lines:=_lines(d,body,width,size)
    var h:=92.+(0. if s.studying else 47.)+lines.size()*(size+5.)
    var p:=Vector2((d.size.x-width)*.5,d.size.y*.95-h).round()
    d.draw_rect(Rect2(p-Vector2(21.,.0),Vector2(width+42.,h)),INK)
    d.draw_rect(Rect2(p-Vector2(21.,.0),Vector2(width+42.,2.)),Color("bd365a"))
    if not s.studying:
        _goods(d,shop,p+Vector2(.0,33.),width)
        p.y+=47.
    var title: String=Store.LABELS[s.product]
    var price: String=shop.game.euro(Store.CENTS[s.product])
    if s.studying:
        title=Store.PAGE_TITLE[s.product][s.page]
        price=str(s.page+1)+"  /  "+str(s.pages())
    elif s.paid:
        price="Eingepackt"
    elif s.reserved==s.product:
        price="Vorgemerkt   ·   "+price
    d.words(title,p+Vector2(.0,28.),size+2,GOLD,true)
    _right(d,price,p+Vector2(width,28.),size,ALMOND)
    var offset:=p+Vector2(.0,39.+size)
    for line in lines:
        d.words(line,offset,size,ROSE if s.error else ALMOND,true)
        offset.y+=size+5.
    offset.y+=10.
    var left: String="Vormerken" if shop.browse else "Kaufen"
    var right: String=Store.SAMPLE[s.product]
    if s.reserved==s.product and shop.browse: left="Zurücklegen"
    if s.paid: left=Extra.OWN[s.product]
    if s.studying:
        left="Weiter"
        if s.own: left="Beilegen"
        if s.product==3: left="Nächstes Programm"
        if s.product==4 and not s.paid: left="Leseprobe umblättern"
        right="Zurück"
    var n:=_key(d,"A" if shop.pad else "E",offset,GOLD,true)
    d.words(left,offset+Vector2(n,.0),px,GOLD,true)
    var qx: float=n+d.width(left,px,true)+28.
    var hint: String="Steuerkreuz" if shop.pad else "← →   blättern"
    if qx+d.width(right,px,true)+d.width(hint,px,true)+80.<width:
        _right(d,hint,offset+Vector2(width,.0),px,PALE)
    if not s.paid or s.studying or s.product!=4:
        var at:=offset+Vector2(qx,.0)
        n=_key(d,"RB" if shop.pad else "Q",at,ROSE,false)
        d.words(right,at+Vector2(n,.0),px,ROSE,true)
    if s.studying and s.product==3:
        var amp:=Sound.motor(s.page,s.sample_time)
        var centre:=p+Vector2(width*.57,23.)
        for i in 27:
            var x:=centre.x+(i-13)*4.
            var v:=1.+amp*(2.5+7.*absf(sin(i*.578+s.sample_time*13.4)))
            d.draw_line(Vector2(x,centre.y-v),Vector2(x,centre.y+v),ROSE,2.,true)

static func draw(d,shop) -> void:
    if shop.date: _date(d,shop)
    else: _shelf(d,shop)
