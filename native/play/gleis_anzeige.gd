extends RefCounted
## Compact lower third. Keep the centre line free for faces, the menu on
## the actual wall, and anyone crossing in front of the player.
const Cast=preload("res://play/gleis_leute.gd")
const Evening=preload("res://play/gleis_abend.gd")
const Music=preload("res://play/gleis_musik.gd")
const INK:=Color("0c1a1ced")
const GOLD:=Color("ffcf83")
const LIME:=Color("87e4cc")
const CHALK:=Color("fff6df")
const RED:=Color("b33d2b")
const DIM:=Color("adbab5")

func _key(d,k: String,point: Vector2,col: Color) -> void:
    var rect:=Rect2(point-Vector2(0,16),Vector2(22,21))
    d.draw_rect(rect,Color(col,.12))
    d.draw_rect(rect,Color(col,.53),false,1.)
    d.words(k,point+Vector2((22.-d.width(k,13,true))*.5,-1.),13,col,true)

func _lines(d,copy: String,span: float,sz: int) -> Array:
    var out: Array=[]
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

func panel(d,book: Evening,balance: int,pad: bool,pick: int) -> void:
    var title:=book.heading
    if title=="" and Cast.PEOPLE.has(book.speaker):
        var who: Array=Cast.PEOPLE[book.speaker]
        title="%s, %d    /    %s"%[book.speaker.to_upper(),who[1],who[2]]
    elif title=="":
        title="GLEIS 13"
    elif book.speaker!="" and not title.contains(book.speaker.to_upper()):
        title=book.speaker.to_upper()+"    /    "+title
    var sz:=17 if d.size.x>=920. else 15
    var key_size:=15 if d.size.x>=920. else 14
    var row_w:=.0
    var biggest:=.0
    for option in book.options:
        var w: float=d.width(option[0],key_size,true)+51.
        biggest=maxf(w,biggest)
        row_w+=w
    var limit:=minf(d.size.x*.94-36.,714.)
    var columns:=book.options.size() if row_w<=limit else (2 if biggest*2.<=limit else 1)
    var rows:=ceili(float(book.options.size())/maxi(1,columns))
    var body:=book.line if book.speaker=="" else "„"+book.line+"“"
    var needed:=maxf(d.width(title,13,true)+124.,d.width(body,sz,true))
    var width:=clampf(maxf(needed,row_w if rows==1 else biggest*columns),minf(limit,434.),limit)
    var text_lines:=_lines(d,body,width,sz)
    var h:=49.+(sz+5.)*text_lines.size()+30.*rows
    var bottom: float=d.size.y*.903
    if d._caption_left>.0: bottom-=57.
    var x: float=maxf((d.size.x-width-36.)*.5,0.)
    # Shift a narrow window clear of the minimap before lifting a panel.
    if d.game.show_map and x<d.size.x*.026+220.:
        var margin: float=d.size.x*.026+220.
        if margin+width+43.<d.size.x: x=margin
        else: bottom=minf(bottom,d.size.y*.955-163.)
    var pos:=Vector2(x,bottom-h).round()
    d.draw_rect(Rect2(pos,Vector2(width+36.,h)),INK)
    d.draw_rect(Rect2(pos,Vector2(width+36.,2.)),Color("cc9962"))
    var origin:=pos+Vector2(18.,24.)
    d.draw_circle(origin+Vector2(11.,-4.),11.,RED)
    d.words("13",origin+Vector2(4.,0.),12,CHALK,true)
    d.words(title,origin+Vector2(30.,.0),13,GOLD,true)
    if pad and not book.options.is_empty() and d.width(title,13,true)+181.<width:
        d.words("D-Pad  ·  A",origin+Vector2(width-145.,1.),13,CHALK,true)
    _key(d,"X" if pad else "E",origin+Vector2(width-64.,1.),DIM)
    d.words("Ende",origin+Vector2(width-34.,1.),13,DIM,true)
    var p:=origin+Vector2(.0,28.)
    for line in text_lines:
        d.words(line,p,sz,CHALK,true)
        p.y+=sz+5.
    p.y+=7.
    for i in book.options.size():
        var row: Array=book.options[i]
        var col:=LIME if row.size()<3 or balance>=row[2] else DIM
        if pick==i:
            col=GOLD
            d.draw_rect(Rect2(p-Vector2(4.,19.),Vector2(d.width(row[0],key_size,true)+39.,27.)),Color(GOLD,.135))
        _key(d,str(i+1),p,col)
        d.words(row[0],p+Vector2(30,0),key_size,col,true)
        if rows==1:
            p.x+=d.width(row[0],key_size,true)+51.
        elif (i+1)%columns==0:
            p.x=origin.x
            p.y+=30.
        else:
            p.x+=width/columns

func alt(d,label: String) -> void:
    var w: float=d.width(label,15,true)+59.
    var origin:=Vector2((d.size.x-w)*.5,d.size.y*.822-52.).round()
    d.draw_rect(Rect2(origin-Vector2(.0,23.),Vector2(w,36.)),INK)
    _key(d,"7",origin+Vector2(13.,.0),LIME)
    d.words(label,origin+Vector2(43.,.0),15,CHALK,true)

func dance(d,music: Music,together: bool,pad: bool) -> void:
    if music.selected<0: return
    var width:=minf(d.size.x*.93,458.)
    var x: float=(d.size.x-width)*.5
    var y: float=d.size.y*.818
    if d.game.show_map and x<229.: y=minf(y,d.size.y*.955-220.)
    var start:=Vector2(x,y).round()
    d.draw_rect(Rect2(start-Vector2(.0,29.),Vector2(width,99.)),INK)
    var title: String=("MIT NEDA" if together else "SOLO")+"   /   "+Music.SIDES[music.selected]
    d.words(title,start+Vector2(16.,-6.),14,GOLD,true)
    d.words("%d / 8    ·    %s   Ende"%[music.hits,"X" if pad else "E"],start+Vector2(width-121.,-6.),14,CHALK,true)
    var beat:=music.beat()
    var lane:=start+Vector2(88.,25.)
    d.draw_line(lane-Vector2(68.,.0),lane+Vector2(width-105.,.0),Color(GOLD,.3),2.,true)
    var ring:=17.+4.*exp(-5.*fposmod(beat,1.))
    d.draw_arc(lane,ring,.0,TAU,40,LIME if music.pulse>.0 else GOLD,2.4,true)
    for i in range(music.count,8):
        var left:=music.first+i*2.-beat
        var distance:=left*(width-119.)/5.15
        if distance>width-116.: break
        var key: int=Music.STEPS[music.selected][i]
        var pos:=lane+Vector2(distance,.0)
        var color:=LIME if absf(left)<=Music.WINDOW else CHALK
        d.draw_circle(pos,13.,color)
        d.words(str(key),pos+Vector2(-5.,5.),16,INK,true)
    d.words("D-Pad   1 oben   2 unten" if pad else "1 oder 2 im Ring drücken",start+Vector2(18.,58.),14,CHALK,true)
    d.words(music.feedback,start+Vector2(width-18.-d.width(music.feedback,14,true),58.),14,LIME,true)
