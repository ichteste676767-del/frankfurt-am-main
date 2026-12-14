extends RefCounted
## Compact lower third. The real hands, food, signage and background
## pedestrians stay in view. Rhythm and timing are readable without sound.
const Round=preload("res://play/strassenmarkt_runde.gd")
const CREAM:=Color("fff1cb")
const GOLD:=Color("ffcc72")
const PALE:=Color("e5dfc6")
const GREEN:=Color("bcdf87")
const FAIL:=Color("ff9070")
const SHADE:=Color("091812")
const BEATS:=[Color("f69861"),Color("ffcf71"),Color("a7e7c2")]
var _scale:=1.
var _px:=19
var _key_px:=17
var _small:=15
var _color:=Color("143831")
var _ink:=Color("0c231ffd")
var _lines:=PackedStringArray()
var _title:=""
var _last_width:=-1.
var _key_widths:=PackedFloat32Array()

func _leaf(d,p: Vector2,axis: Vector2,r: float,c: Color) -> void:
    var along:=axis.normalized()*r
    var across:=along.orthogonal()
    d.draw_colored_polygon(PackedVector2Array([p-along,p-along*.42+across*.455,p+along*.36+across*.374,p+along,p+along*.21-across*.354,p-along*.46-across*.461]),c)
    d.draw_line(p-along,p+along*.64,Color(SHADE,.55),maxf(1.,_scale),true)

func _sprig(d,start: Vector2,stamps: int,colored: bool) -> void:
    var stem:=Vector2(90.,-6.)*_scale
    d.draw_line(start,start+stem,Color(GREEN,.42),1.6*_scale,true)
    for j in 7:
        var axis:=Vector2(.58,-1. if j%2==0 else 1.)
        var length:=8.8*_scale*(1.1 if colored and j==stamps-1 else 1.)
        var p:=start+stem*((j+.42)/7.)+axis*length*.68
        _leaf(d,p,axis,length,GREEN if j<stamps else Color(PALE,.23))

func _fruit(d,p: Vector2,which: int,r: float) -> void:
    if which==0:
        d.draw_circle(p+Vector2(-.34,.0)*r,r*.78,Color("ed6037"),true,-1.,true)
        d.draw_circle(p+Vector2(.32,.08)*r,r*.76,Color("c7301e"),true,-1.,true)
        d.draw_circle(p+Vector2(-.62,-.36)*r,.15*r,Color("ffcb83"))
    elif which==1:
        d.draw_circle(p+Vector2(.0,.24)*r,.84*r,Color("c4d34c"),true,-1.,true)
        d.draw_circle(p+Vector2(.0,-.415)*r,.54*r,Color("c4d34c"),true,-1.,true)
        d.draw_circle(p+Vector2(-.37,.0)*r,.14*r,CREAM)
    else:
        d.draw_circle(p,.97*r,Color("ff9f28"),true,-1.,true)
        d.draw_arc(p,r*.7,PI+0.2,PI*1.52,10,Color("ffe5a1"),r*.16,true)
    d.draw_line(p+Vector2.UP*r*.65,p+Vector2(.246,-1.296)*r,GOLD,r*.12,true)
    _leaf(d,p+Vector2(.51,-1.043)*r,Vector2(.9,-.31),r*.443,GREEN)

func _tongs(d,p: Vector2,r: float) -> void:
    var grip:=p+Vector2(-.64,.63)*r
    for s: float in [-1.,1.]:
        var tip:=p+Vector2(.64+s*.26,-.64+s*.26)*r
        d.draw_line(grip,tip,CREAM,r*.16,true)
        d.draw_line(grip.lerp(tip,.67),tip,GOLD,r*.33,true)
        for k in 3:
            var tooth:=tip-(tip-grip)*(.093*k)
            d.draw_line(tooth,tooth-Vector2.ONE*.207*r*s,GOLD,r*.117,true)

func _text(d,copy: String,p: Vector2,size: int,color: Color,weight:=false,mid:=false) -> void:
    if mid: p.x-=d.width(copy,size,weight)*.5
    d.words(copy,p.round(),size,color,weight)

func _wrap(d,copy: String,width: float) -> void:
    if width==_last_width and copy==_title: return
    _last_width=width
    _title=copy
    _lines.clear()
    var row:=""
    for word in copy.replace("\n"," ").split(" ",false):
        var next:=row+" "+word if row!="" else word
        if d.width(next,_px)>width and row!="":
            _lines.append(row)
            row=word
        else: row=next
    if row!="": _lines.append(row)

func _fit(d,items: Array,span: float) -> void:
    _key_px=roundi(17.*_scale)
    while true:
        _key_widths.clear()
        var sum:=.0
        for item: String in items:
            var w: float=d.width(item,_key_px,true)+57.*_scale
            _key_widths.append(w)
            sum+=w
        if sum<=span or _key_px<=11:
            var pad: float=(span-sum)/items.size()
            for j in _key_widths.size(): _key_widths[j]+=pad
            return
        _key_px-=1

func _keys(d,r: Round,at: Vector2,span: float) -> void:
    _fit(d,r.options,span)
    for i in r.options.size():
        var w:=_key_widths[i]
        var key_color:=GOLD
        var accent:=.0
        if r.phase in [Round.LISTEN,Round.ECHO] and i<3:
            key_color=BEATS[i]
            if r.highlight==i: accent=smoothstep(.0,.19,r.flashes)
        if r.picked==i:
            var right:=r.phase==Round.TOSS and r.cue==i
            key_color=GREEN if right else FAIL
            accent=smoothstep(.0,.27,r.flashes)
        var rect:=Rect2(at+Vector2(2.,-23.)*_scale,Vector2(w-5.*_scale,34.*_scale))
        d.draw_rect(rect,Color(key_color,.065+.25*accent))
        d.draw_line(rect.position+Vector2.DOWN*rect.size.y,rect.end,Color(key_color,.31+.64*accent),maxf(1.,_scale*(1.+2.*accent)))
        var title: String=r.options[i]
        var total: float=d.width(title,_key_px,true)+33.*_scale
        var x: float=at.x+(w-total)*.5
        var y: float=at.y-3.*_scale*accent
        var badge:=Rect2(Vector2(x,y-18.*_scale).round(),Vector2(23.,23.)*_scale)
        d.draw_rect(badge,key_color)
        _text(d,str(i+1),Vector2(x+11.5*_scale,y),_key_px,SHADE,true,true)
        _text(d,title,Vector2(x+33.*_scale,at.y),_key_px,CREAM,true)
        at.x+=w

func _sequence(d,r: Round,p: Vector2,span: float) -> void:
    var count:=r.pattern.size()
    for j in count:
        var at:=p+Vector2(32.*j,0.)*_scale
        var active_note:=r.index==j
        var color:=Color(PALE,.24)
        if r.phase!=Round.LISTEN and j<r.result.size():
            color=GREEN if r.result[j]>0 else FAIL
        elif active_note:
            color=GOLD
        elif r.phase==Round.LISTEN and j<r.index:
            color=Color(PALE,.59)
        d.draw_circle(at,(8. if active_note else 6.)*_scale,color,true,-1.,true)
        if active_note: d.draw_arc(at,11.*_scale,.0,TAU,25,Color(color,.58),1.33,true)
    var label:=""
    var tint:=CREAM
    var center:=p+Vector2(span*.57,.0)
    if r.phase==Round.TOSS:
        var travel:=clampf(r.time/Round.WINDOW,.0,1.)
        var path:=Vector2(span*.326,.0)
        var base:=p+Vector2(span*.664,9.*_scale)
        d.draw_line(base,base+path,Color(CREAM,.23),3.*_scale,true)
        d.draw_line(base,base+path*travel,GOLD,3.*_scale,true)
        var peak:=base+path*(Round.PEAK/Round.WINDOW)
        var span_px:=path.x*(Round.SLACK/Round.WINDOW)
        d.draw_rect(Rect2(peak-Vector2(span_px,5.*_scale),Vector2(span_px*2.,10.*_scale)),Color(GREEN,.26))
        d.draw_line(peak+Vector2.UP*8.*_scale,peak+Vector2.DOWN*5.*_scale,GREEN,3.*_scale,true)
        if r.cue>=0:
            var icon:=base+path*travel+Vector2.UP*(12.+8.*sin(travel*PI))*_scale
            _fruit(d,icon,r.cue,9.*_scale)
        if r.picked<0:
            label="Bereit?" if r.cue<0 else "Welche Frucht?"
        else:
            label=r.reaction
            tint=GREEN if r.picked==r.cue else FAIL
        center.x=p.x+span*.421
    else:
        label="Hör zu …" if r.phase==Round.LISTEN else "Du bist dran!"
        if r.highlight>=0 and r.flashes>.0:
            label=Round.TAPS[r.highlight]+"!"
            tint=BEATS[r.highlight]
        for j in 3:
            var energy:=smoothstep(.0,.32,r.flashes) if r.highlight==j else .0
            var height:=(11.+j*4.+11.*energy)*_scale
            var b:=p+Vector2(span-(48.-j*18.)*_scale,13.*_scale)
            d.draw_rect(Rect2(b-Vector2(0.,height),Vector2(10.*_scale,height)),Color(BEATS[j],.4+.6*energy))
    _text(d,label,center+Vector2.DOWN*6.*_scale,_px,tint,true,true)

func draw(d,r: Round,recovery: int) -> void:
    var size: Vector2=d.size
    _scale=clampf(minf(size.x/1136.,size.y/677.),.74,1.17)
    _px=roundi(20.*_scale)
    _small=roundi(14.*_scale)
    _color=Color("922e1e") if r.stall==1 else Color("1b5747")
    _ink=Color("2d1614f6") if r.stall==1 else Color("0d2521f6")
    var width:=minf(size.x-32.,823.*_scale)
    var pad:=22.*_scale
    var span:=width-pad*2.
    var playing:=r.phase in [Round.TOSS,Round.LISTEN,Round.ECHO]
    _wrap(d,r.line,span)
    var lines:=2 if playing else maxi(1,_lines.size())
    var height:=((119. if playing else 137.)+lines*24.)*_scale
    var box:=Rect2(Vector2((size.x-width)*.5,size.y-height-23.*_scale).round(),Vector2(width,height))
    var top:=box.position
    var right:=box.end.x-pad
    var x:=top.x+pad
    d.draw_rect(box.grow(3.),Color("100c0ca3"))
    d.draw_rect(box,_ink)
    d.draw_rect(Rect2(top,Vector2(width,40.*_scale)),_color)
    d.draw_rect(box.grow(-4.*_scale),Color(GOLD,.47),false,1.)
    var logo:=top+Vector2(29.,22.)*_scale
    if r.stall==0: _fruit(d,logo,0,10.6*_scale)
    else: _tongs(d,logo,13.*_scale)
    var title: String=Round.PEOPLE[r.stall]+"   /   "+r.headline
    _text(d,title,top+Vector2(53.,28.)*_scale,roundi(18.*_scale),CREAM,true)
    var exit_label:="E   Gehen"
    _text(d,exit_label,Vector2(right-d.width(exit_label,_small,true),top.y+27.*_scale),_small,CREAM,true)
    _sprig(d,Vector2(right-242.*_scale,top.y+25.*_scale),r.stamp,r.footer.begins_with("+"))
    _text(d,str(r.stamp)+" / 7",Vector2(right-139.*_scale,top.y+27.*_scale),_small,GREEN,true)
    if playing:
        _sequence(d,r,Vector2(x+10.*_scale,top.y+64.*_scale),span-23.*_scale)
    else:
        for i in _lines.size():
            _text(d,_lines[i],Vector2(x,top.y+(70.+i*24.)*_scale),_px,CREAM)
    var base:=box.end.y
    _keys(d,r,Vector2(x,base-54.*_scale),span)
    _text(d,r.footer,Vector2(x,base-16.*_scale),_small,GREEN if r.footer.begins_with("+") else PALE,true)
    if recovery>0:
        var label:="+%d Erholung"%recovery
        _text(d,label,Vector2(right-d.width(label,_small,true),base-16.*_scale),_small,GREEN,true)
