extends RefCounted
## Show the same message again when it reaches the other end. Crossing a
## whole district needn't depend on remembering a five-second caption.
const STOCK:=Color("fff0d4")
const PEN:=Color("193544")
const POSTMARK:=Color("962e20")
const FAINT:=Color("36596c4c")
var _source:=""
var _span:=.0
var _lines:=PackedStringArray()

func _layout(d,words:String,w:float) -> void:
    if _source==words and w==_span: return
    _span=w
    _source=words
    _lines.clear()
    var text:=""
    for piece in words.split(" "):
        var next:=piece if text=="" else text+" "+piece
        if d.width(next,15)>w-30.:
            _lines.append(text)
            text=piece
        else:
            text=next
    _lines.append(text)

func _seal(d,center:Vector2) -> void:
    d.draw_circle(center,14.,POSTMARK,false,1.,true)
    d.draw_circle(center,12.,POSTMARK,false,1.,true)
    d.words("069",center+Vector2(-d.width("069",11,true)*.5,4),11,POSTMARK,true)
    for i in 3:
        var line:=PackedVector2Array()
        for j in 17:
            line.append(center+Vector2(-51.+j*2.35,(i-1)*4.2+sin(j*.55)*1.24))
        d.draw_polyline(line,Color(POSTMARK,.83),1.,true)

func origin(size:Vector2,box:Rect2,slide:float) -> Vector2:
    # On a short viewport the space directly beneath the ticket is at
    # face height. Keep the centre clear for the rider and the recipient.
    if size.y<610. and size.x>box.size.x*2.+70.:
        return Vector2(size.x-box.end.x+3.-slide,box.position.y).round()
    return Vector2(box.position.x+3.+slide,box.end.y+8.).round()

func draw(d,c,box:Rect2) -> void:
    var s=c.shift
    var from=c.book.people[s.first]
    var recipient=c.book.people[1-s.first]
    var w:=box.size.x-6.
    _layout(d,from.letter,w)
    var h:=43.+20.*_lines.size()
    var alpha:=1.-smoothstep(.0,.28,minf(6.7-c.post_time,c.post_time))
    var p:=origin(d.size,box,(w+32.)*alpha)
    if p.y+h>d.size.y-105.: return
    var r:=Rect2(p,Vector2(w,h))
    d.draw_rect(Rect2(p+Vector2(1,3),r.size),Color("0b19224e"))
    d.draw_rect(r,STOCK)
    d.draw_rect(Rect2(p,Vector2(3,h)),Color("be6144"))
    d.words("Für "+recipient.who+"  ·  von "+from.who,p+Vector2(13,21),13,PEN,true)
    _seal(d,p+Vector2(w-22.,18.))
    var y:=45.
    for text in _lines:
        d.draw_line(p+Vector2(13,y+4),p+Vector2(w-12.,y+4),FAINT,1.)
        d.words(text,p+Vector2(13,y),15,PEN)
        y+=20.
