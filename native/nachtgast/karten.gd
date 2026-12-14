extends RefCounted
## Set the conversation low in frame. A reading line and a column of
## replies stay in the same position while expressions and gestures change.
const Story=preload("res://nachtgast/abend.gd")
const LIGHT:=Color("fff6e8")
const SECONDARY:=Color("dedbd7")
const DARK:=Color("111019")
const AMBER:=Color("ffc47b")
const GREEN:=Color("8ce6d3")
const WINE:=Color("ff9889")
const HUES:=[AMBER,GREEN]
var _bottom:GradientTexture2D
var _panel:GradientTexture2D
var _s:=1.
var _w:=.0
var _h:=.0

func _shade(side:bool) -> GradientTexture2D:
    var g:=Gradient.new()
    g.offsets=PackedFloat32Array([.0,.29,.63,1.])
    if side:
        g.colors=PackedColorArray([Color(DARK,.973),Color(DARK,.953),Color(DARK,.69),Color(DARK,.074)])
    else:
        g.colors=PackedColorArray([Color(DARK,.0),Color(DARK,.64),Color(DARK,.93),Color(DARK,.979)])
    var tex:=GradientTexture2D.new()
    tex.gradient=g
    tex.fill_to=Vector2.RIGHT if side else Vector2.DOWN
    tex.width=192 if side else 1
    tex.height=1 if side else 192
    return tex

func _px(size:float) -> int:
    return maxi(10,roundi(size*_s))

func _text(d,line:String,x:float,y:float,size:float,ink:=LIGHT,bold:=false,edge:=false) -> void:
    d.words(line,Vector2(x,y),_px(size),ink,bold,edge)

func _lines(d,source:String,span:float,sz:float,bold:=false) -> Array[String]:
    var lines:Array[String]=[]
    var line:=""
    for word in source.split(" "):
        var joined:=line+" "+word if not line.is_empty() else word
        if not line.is_empty() and d.width(joined,_px(sz),bold)>span:
            lines.append(line)
            line=word
        else: line=joined
    if not line.is_empty(): lines.append(line)
    return lines

func _block(d,texts:Array[String],x:float,y:float,sz:float,step:float,ink:=LIGHT,strong:=false) -> float:
    for line in texts:
        _text(d,line,x,y,sz,ink,strong)
        y+=step*_s
    return y

func _number(d,i:int,x:float,y:float,ink:Color) -> void:
    var p:=Vector2(x+13.*_s,y-5.8*_s)
    d.draw_circle(p,12.4*_s,Color(ink,.12),true,-1.,true)
    d.draw_circle(p,12.4*_s,Color(ink,.8),false,maxf(.85,_s),true)
    _text(d,str(i),p.x-d.width(str(i),_px(15.),true)*.5,y,15.,ink,true)

func _top(d,label:String,ink:Color=LIGHT) -> void:
    var span:float=d.width(label,_px(15.),true)
    _text(d,label,_w-span-42.*_s,44.*_s,15.,ink,true,true)

func _contact(d,scene) -> void:
    if not _panel: _panel=_shade(true)
    d.draw_texture_rect(_panel,Rect2(.0,.0,_w,_h),false)
    var list:bool=scene.mode=="contacts"
    var where:bool=scene.mode=="where"
    var w:=minf(_w-136.*_s,589.*_s)
    var x:=maxf(39.*_s,(_w-1210.*_s)*.5)
    var y:=maxf(69.*_s,(_h-553.*_s)*.5)
    var hours:float=scene.game.city.weather.hours
    var stamp:="%02d:%02d" % [floori(hours)%24,floori(hours*60.)%60]
    var accent:Color=AMBER if list else HUES[scene.book.contact]
    _text(d,stamp+"     MAIN TOWER     /     45",x,y,15.,accent,true)
    var title:="Wen einladen?" if list else str(scene.book.who)
    _text(d,title,x,y+62.*_s,45.,LIGHT,true)
    y+=98.*_s
    if list:
        for i in 2:
            var person:Story=scene.preview(i)
            var p:Array=Story.CONTACTS[i]
            var hint:String=person.callback if not person.callback.is_empty() else person.episode[0]
            d.draw_line(Vector2(x,y),Vector2(x+w,y),Color(LIGHT,.23),_s)
            _number(d,i+1,x,y+42.*_s,HUES[i])
            _text(d,"%s, %d" % [p[0],p[1]],x+42.*_s,y+44.*_s,23.,LIGHT,true)
            _text(d,p[2],x+42.*_s,y+72.*_s,16.,HUES[i],true)
            var parts:=_lines(d,hint,w-51.*_s,20.)
            y=_block(d,parts,x+42.*_s,y+106.*_s,20.,26.,SECONDARY)+20.*_s
    else:
        var person:Story=scene.book
        var p:Array=Story.CONTACTS[person.contact]
        _text(d,"%d   ·   %s"%[p[1],p[2]],x,y,18.,accent,true)
        var saying:=person.message()
        if where:
            saying="Ich bin am Fenster zum Main. Auf der rechten Seite, hinter dem Sofa." if person.at_window else "Ich steh noch am Aufzug. Kommst du?"
            if scene.journey=="window": saying="Ich geh zum Fenster. Rechts hinter dem Sofa."
        y=_block(d,_lines(d,saying,w,23.),x,y+58.*_s,23.,32.)+9.*_s
        if not where and person.short_visit:
            y=_block(d,_lines(d,"Heute nur kurz. Ein Kuss vielleicht, mehr möchte ich gerade nicht.",w,17.),x,y+11.*_s,17.,22.,accent)+18.*_s
        d.draw_line(Vector2(x,y),Vector2(x+w,y),Color(LIGHT,.23),_s)
        var choices:=["Lust auf ein Date bei mir?","Komm auf einen Drink vorbei. Als Freunde.","Andere Nachricht lesen"]
        if where: choices=["Ich komm gleich zu dir.","Ich würde gern allein sein. Bis bald."]
        for i in choices.size():
            y+=46.*_s
            _number(d,i+1,x,y,accent)
            _text(d,choices[i],x+42.*_s,y,20.,LIGHT,true)
    _text(d,"Esc   Zurück",x,_h-45.*_s,16.,SECONDARY,true)

func _wash(d,height:float) -> void:
    if not _bottom: _bottom=_shade(false)
    d.draw_texture_rect(_bottom,Rect2(0.,_h-height,_w,height),false)

func _talk(d,scene,person:Story) -> void:
    var ink:Color=HUES[person.contact]
    var width:=minf(_w-74.*_s,1234.*_s)
    var x:=(_w-width)*.5
    var split:=width*.508
    var rhs:=x+split+60.*_s
    var lines:=_lines(d,person.line,split-32.*_s,22.)
    var replies:=[]
    var height:=.0
    for option in person.options:
        var words:=_lines(d,option[0],x+width-rhs-41.*_s,18.,true)
        replies.append(words)
        height+=(words.size()*23.+14.)*_s
    var size:=maxf(height,maxf(89.,lines.size()*28.+33.)*_s)
    var y:=_h-size-57.*_s
    _wash(d,size+188.*_s)
    var tag:=person.who
    if person.page=="consent": tag+="   /   Unter uns"
    _text(d,tag,x,y+18.*_s,18.,ink,true)
    if scene.memo>=.0 and not scene.signal_shape.is_empty():
        var played:=clampf((scene.memo-.411)/3.12,.0,1.)
        var scale_:=minf(4.2*_s,(split-150.*_s)/52.)
        for k in 52:
            var base:=Vector2(x+split-32.*_s-(52-k)*scale_,y+12.*_s)
            var half:Vector2=Vector2.UP*(1.+scene.signal_shape[k]*12.)*_s
            d.draw_line(base-half,base+half,ink if k<played*52. else Color(ink,.3),1.9*_s,true)
    _block(d,lines,x,y+54.*_s,22.,28.)
    var divider:=x+split+8.*_s
    d.draw_line(Vector2(divider,y),Vector2(divider,y+size-9.*_s),Color(ink,.35),maxf(1.,_s))
    var py:=y+19.*_s
    for i in replies.size():
        var tone:=ink
        if person.options[i][1]=="private": tone=WINE
        _number(d,i+1,rhs,py,tone)
        py=_block(d,replies[i],rhs+40.*_s,py,18.,23.,LIGHT,true)+14.*_s
    var bottom:="C   Blick wechseln       I   Verabschieden       Esc   Frei bewegen"
    if person.page=="bye": bottom="E   Verabschieden       Esc   Umsehen"
    elif person.page in ["consent","ask","again"]: bottom="C   Blick wechseln       Esc   Zurücktreten"
    _text(d,bottom,x,_h-27.*_s,14.,SECONDARY,true)

func _notes(d,scene) -> void:
    var listening:bool=scene.mode=="play"
    var w:=minf(_w-90.*_s,1060.*_s)
    var x:=(_w-w)*.5
    var y:=_h-156.*_s
    _wash(d,255.*_s)
    var ink:Color=HUES[scene.book.contact]
    var title:String=scene.book.who+" spielt vor" if listening else "Deine vier Töne" if scene.compose else "Spiel die vier Töne nach"
    _text(d,title,x,y+18.*_s,22.,ink,true)
    var labels:=["Tief","Mittel","Hoch"]
    for i in 3:
        var at:=x+i*122.*_s
        var tone:Color=ink if i==scene.played and scene.pulse>.0 else LIGHT
        _number(d,i+1,at,y+70.*_s,tone)
        _text(d,labels[i],at+34.*_s,y+70.*_s,18.,tone,true)
    var start:=x+w*.49
    var dx:=w*.114
    var r:=13.5*_s
    for i in 3:
        var level:=y+(10.+31.*i)*_s
        d.draw_line(Vector2(start-dx*.29,level),Vector2(start+dx*3.58,level),Color(LIGHT,.31),_s)
    for i in 4:
        var value:=-1
        var live:=false
        if listening and i<=scene.note_index:
            value=scene.notes[i]
            live=scene.note_index==i
        elif not listening and i<scene.reply.size():
            value=scene.reply[i]
            live=i+1==scene.reply.size()
        # A visible score keeps the game accessible in a silent room.
        if not listening and not scene.compose and scene.elapsed<1.38 and i<scene.notes.size():
            var dot:=Vector2(start+i*dx,y+(72.-31.*scene.notes[i])*_s)
            d.draw_circle(dot,r+3.*_s,Color(ink,.67),false,1.51*_s,true)
        if value<0: continue
        var p:=Vector2(start+i*dx,y+(72.-31.*value)*_s)
        if live: d.draw_circle(p,r+scene.pulse*48.*_s,Color(ink,.23),true,-1.,true)
        d.draw_circle(p,r,ink if listening else LIGHT,true,-1.,true)
        var num:=str(value+1)
        _text(d,num,p.x-d.width(num,_px(16.),true)*.5,p.y+5.*_s,16.,DARK,true)
    var hint:="E   Gläser abstellen"
    if not listening: hint+=("       R   Noch mal hören" if not scene.compose else "")+"       Rücktaste   Ton löschen"
    _text(d,hint,x,_h-28.*_s,15.,SECONDARY,true)

func _caption(d,who:String,line:String,ink:Color) -> void:
    var w:=minf(_w-120.*_s,798.*_s)
    var lines:=_lines(d,line,w,21.,true)
    var y:=_h-(44.+28.*lines.size())*_s
    _wash(d,_h-y+83.*_s)
    d.center(who,y,_px(16.),ink,true,true)
    for text in lines:
        y+=28.*_s
        d.center(text,y,_px(21.),LIGHT,true,true)

func draw(scene,d) -> void:
    _w=d.size.x
    _h=d.size.y
    _s=clampf(minf(_w/1310.,_h/823.),.63,1.43)
    var person:Story=scene.book
    var mode:String=scene.mode
    var t:float=scene.elapsed
    if mode in ["contacts","invite","where"]:
        _contact(d,scene)
        return
    if not person: return
    var ink:Color=HUES[person.contact]
    match mode:
        "free":
            if scene.line_time>.0:
                d.center(person.who+"    "+scene.message,_h*.179,_px(19.),LIGHT,true,true)
        "arrival":
            var arrival:=person.line
            var label:=person.who
            if scene.journey!="call":
                label="Ein paar Minuten später"
                arrival="45. Stock   ·   "+person.who
            _caption(d,label,arrival,ink)
            _top(d,"E   Selbst gehen")
        "talk":
            _talk(d,scene,person)
        "approach","put":
            _top(d,"Esc   Umsehen")
        "toast":
            _caption(d,person.who,person.line,ink)
            _top(d,"E   Gläser abstellen")
        "play","input","wait":
            _notes(d,scene)
        "kiss","private":
            var fade:=.0
            if mode=="kiss":
                fade=smoothstep(.86,1.47,t)*(1.-smoothstep(2.07,2.77,t))
            else:
                fade=1.-smoothstep(.0,.74,t)+smoothstep(4.12,5.27,t)
            if fade>.001:
                d.draw_rect(Rect2(.0,.0,_w,_h),Color(.035,.024,.042,fade))
            if mode=="private" and t>3.74:
                d.center("Später",_h*.52,_px(21.),Color(LIGHT,smoothstep(3.74,4.53,t)),true,true)
            _top(d,"Esc   Stopp")
