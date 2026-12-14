extends RefCounted
## Only the dispatch instrument, story subtitles and a short preview of
## the next bend live here. Normal driving overlays remain in the HUD.
const Book=preload("res://taxi/funkbuch.gd")
const Meter=preload("res://taxi/uhr.gd")
const NIGHT:=Color("0c191ff2")
const INK:=Color("142127")
const LIGHT:=Color("fff9ed")
const LOW:=Color("c2d1d1")
const GOLD:=Color("ffcc69")
const MINT:=Color("8ee8c4")
const ROSE:=Color("ff937c")
var shell:=StyleBoxFlat.new()
var keycap:=StyleBoxFlat.new()

func _init() -> void:
    shell.bg_color=NIGHT
    shell.border_color=Color("f8e6ab45")
    shell.set_border_width_all(1)
    shell.set_corner_radius_all(7)
    shell.shadow_size=3
    shell.shadow_color=Color(.0,.0,.0,.30)
    keycap.set_corner_radius_all(4)

func _key(d,x: float,y: float,copy: String,col:=GOLD) -> void:
    keycap.bg_color=col
    d.draw_style_box(keycap,Rect2(x,y-15.,21.,20.))
    d.words(copy,Vector2(x+(21.-d.width(copy,13,true))*.5,y),13,INK,true)

func _right(d,copy: String,x: float,y: float,px: int,tint: Color) -> void:
    d.words(copy,Vector2(x-d.width(copy,px,true),y),px,tint,true)

func _checker(d,x: float,y: float) -> void:
    for j in 2:
        for i in 3:
            d.draw_rect(Rect2(x+8.*i+j*4.,y+4.*j,4.,4.),GOLD)

func _top(d,s,edge: Vector2,compact: bool) -> void:
    var x:=edge.x
    var y:=edge.y+(68. if d._timer>.0 and not d._notice.is_empty() else .0)
    var w:=300. if compact else 331.
    var mission: bool=s.state in [s.BOARD,s.RIDE,s.PICKUP]
    var h:=100. if mission else 62.
    if s.state in [s.EXIT,s.PAID]: h=105.
    var x1:=x+w-13.
    d.draw_style_box(shell,Rect2(x,y,w,h))
    _checker(d,x+14.,y+13.)
    d.words("TAXI 69",Vector2(x+45.,y+22.),14,GOLD,true)
    var right: String="FREI"
    var right_col:=MINT
    match s.state:
        s.PICKUP: right="BESTELLT"
        s.BOARD: right="EINSTIEG"
        s.RIDE:
            right=s.game.euro(s.meter.fare)
            right_col=GOLD
        s.EXIT,s.PAID: right="+"+s.game.euro(s.meter.total())
    _right(d,right,x1,y+24.,19,right_col)
    if s.state in [s.FREE,s.PAID] and absf(s.car.speed)<.28:
        d.words("B · Schichtbuch",Vector2(x+110.,y+22.),12,LOW,true)
    if s.state==s.FREE:
        var balance: String=s.game.euro(s.shift.gross)
        d.words("Schicht · "+("1 Tour" if s.shift.completed==1 else "%d Touren"%s.shift.completed),Vector2(x+14.,y+47.),14,LIGHT,true)
        _right(d,balance,x1,y+47.,14,LOW)
        return
    if s.order<0: return
    var card: Dictionary=Book.FARES[s.order]
    if s.state in [s.EXIT,s.PAID]:
        var m: Meter=s.meter
        d.words("%d / 5 · %d m"%[m.stars,roundi(m.metres)],Vector2(x+14.,y+48.),15,LIGHT,true)
        _right(d,"Serie %d"%s.shift.streak,x1,y+48.,14,GOLD)
        d.words("Fahrt "+s.game.euro(m.fare)+" · Trinkgeld "+s.game.euro(m.tip),Vector2(x+14.,y+70.),14,LOW)
        var last: String="3er-Serie · +6,90 €" if m.bonus>0 else "Schicht · "+s.game.euro(s.shift.gross)
        d.words(last,Vector2(x+14.,y+91.),14,MINT,true)
        _right(d,"%d / %d Geschichten"%[s.shift.book.size(),Book.FARES.size()],x1,y+91.,12,LOW)
        return
    var text: String=card.name+" · "+card.to
    var bottom: String=Book.instruction(s.order)
    var shade:=LOW
    if s.state==s.PICKUP:
        text=card.name+" abholen"
        bottom="Am Ziel anhalten · dann "+card.to
    elif s.state==s.BOARD:
        text="Bitte stehen bleiben"
        bottom=card.name+" steigt ein · gleich losfahren"
    elif s.meter:
        bottom=s.meter.wish_label()
        shade=MINT if s.meter.wish_done else (ROSE if s.meter.wish_failed else GOLD)
    d.words(text,Vector2(x+14.,y+48.),16,LIGHT,true)
    var px:=14 if d.width(bottom,14,true)<w-24. else 13
    d.words(bottom,Vector2(x+14.,y+71.),px,shade,true)
    var value:=.0
    var tint:=GOLD
    if s.state==s.RIDE:
        value=s.meter.comfort
        tint=MINT if value>.76 else (GOLD if value>.40 else ROSE)
    elif s.state==s.BOARD:
        value=clampf(s.clock/(s.guest._approach+1.26),.0,1.)
    else:
        value=clampf(s.door_wait/.52,.0,1.)
    var len: float=(w-44.)*.2
    for i in 5:
        var p:=Vector2(x+14.+(len+4.)*i,y+84.)
        d.draw_rect(Rect2(p,Vector2(len,4.)),Color(tint,.19))
        d.draw_rect(Rect2(p,Vector2(len*clampf(value*5.-i,.0,1.),4.)),tint)
    if s.state==s.RIDE:
        var sec:=int(s.meter.seconds)
        d.words("%02d:%02d"%[sec/60,sec%60],Vector2(x+114.,y+22.),13,LOW,true)

func _choice(d,at: Vector2,code: String,text: String,accent:=GOLD,px:=15) -> void:
    _key(d,at.x,at.y,code,accent)
    d.words(text,at+Vector2(29.,.0),px,LIGHT,true)

func _bottom(d,s,edge: Vector2,compact: bool) -> void:
    var left: float=edge.x+clampf(d.size.x*.188,176.,204.)+15.
    var right: float=d.size.x-edge.x-212.
    var w:=minf(right-left,598.)
    if w<214.: return
    var x:=roundf((right+left-w)*.5)
    var base: float=d.size.y-edge.y
    if d._caption_left>.0: base-=95.
    elif s.game.fahren._time<8.15 or s.game.streit.selected!=s.game.streit.HANDS: base-=43.
    var px:=14 if compact else 16
    if s.cancel>.0 or s.warn_time>.0:
        var info: String="G erneut · Fahrt ohne Bezahlung abbrechen" if s.cancel>.0 else s.warning
        d.draw_style_box(shell,Rect2(x,base-41.,w,41.))
        d.words(info,Vector2(x+14.,base-16.),px if d.width(info,px,true)<w-22. else 13,ROSE,true)
        return
    if s.state==s.FREE and s.offers.size()>=2:
        var drive: bool=absf(s.car.speed)>.38
        var local: bool=s._at_rank() and not drive
        var dispatch: bool=not s.local_fare() or drive
        var a: Dictionary=Book.FARES[s.offers[0]]
        var b: Dictionary=Book.FARES[s.offers[1]]
        if drive and s.clock>7.:
            _choice(d,Vector2(x+(w-210.)*.5,base-14.),"G","Funkfahrt anfordern",GOLD,px)
            return
        var height:=123. if s.offers.size()>2 else 94.
        var y:=base-height
        d.draw_style_box(shell,Rect2(x,y,w,height))
        var title: String="FUNK · ABHOLUNG" if dispatch else "AM STAND" if local else "NÄCHSTE TOUR"
        d.words(title,Vector2(x+14.,y+21.),13,GOLD,true)
        _right(d,"V · Fahrersitz" if not s.view.cabin else "V · Außenkamera",x+w-14.,y+21.,13,LOW)
        _choice(d,Vector2(x+14.,y+48.),"G",a.name+" · "+a.to,GOLD,px)
        _choice(d,Vector2(x+14.,y+77.),"2",b.name+" · "+b.to,MINT,px)
        if s.offers.size()>2:
            var caller: Dictionary=Book.FARES[s.offers[2]]
            _choice(d,Vector2(x+14.,y+106.),"3",caller.name+" ruft zurück",GOLD,px)
            if w>446.: _right(d,caller.title,x+w-14.,y+106.,13,GOLD)
        if w>446.:
            _right(d,a.title if not dispatch else "Funk",x+w-14.,y+48.,13,LOW)
            _right(d,b.title if local else "Funk",x+w-14.,y+77.,13,LOW)
        return
    if s.order<0: return
    var card: Dictionary=Book.FARES[s.order]
    var words: String=s.saying if s.line_time>.0 else ""
    var tag: String=card.name.to_upper()
    var choice: bool=s.asking and s.state==s.RIDE
    var bet: bool=s.state==s.RIDE and s.meter.bet.state==s.meter.bet.OFFER
    if bet:
        words=s.meter.bet.title
        choice=true
    if s.state==s.RIDE and not choice and (s.meter.alarm>.0 or s.meter.relief>.0):
        words=s.meter.reaction
    if s.state==s.PICKUP:
        words="Abholung · "+Book.FARES[s.target].to+"   /   Ziel · "+card.to
        tag="FUNK"
        if s.clock>6.: words=""
    elif s.state==s.BOARD: words=""
    if words.is_empty():
        if s.state==s.RIDE and s.meter.bet.state==s.meter.bet.RUNNING:
            var wager=s.meter.bet
            d.draw_style_box(shell,Rect2(x,base-48.,w,48.))
            d.words(wager.label().replace(".",","),Vector2(x+13.,base-24.),px,LIGHT,true)
            _right(d,"+2 € · %d s"%ceili(wager.time),x+w-13.,base-24.,14,GOLD)
            d.draw_rect(Rect2(x+14.,base-13.,w-28.,4.),Color(MINT,.18))
            d.draw_rect(Rect2(x+14.,base-13.,(w-28.)*wager.value/wager.limit,4.),MINT)
            return
        if s.state in [s.RIDE,s.PICKUP]:
            var line: String="C · zum Gast     V · Kamera     G · Storno" if s.state==s.RIDE else "I · Navi     G · Storno"
            if w<355.: line="V · Kamera   G · Storno"
            var length: float=d.width(line,13,true)
            d.words(line,Vector2(x+(w-length)*.5,base-9.),13,LIGHT,true,true)
        elif s.state==s.PAID:
            _choice(d,Vector2(x+(w-157.)*.5,base-18.),"G","Weiterfahren",GOLD,px)
        return
    var rows:=PackedStringArray()
    var row:=""
    for word in words.split(" ",false):
        var next:=word if row.is_empty() else row+" "+word
        if d.width(next,px,false)>w-28. and not row.is_empty():
            rows.append(row)
            row=word
        else: row=next
    rows.append(row)
    var a: String="Gilt!" if bet else card.a[0]
    var b: String="Lieber nicht" if bet else card.b[0]
    var wrap: bool=choice and d.width(a,14,true)+d.width(b,14,true)+96.>w
    var h:=41.+(px+4.)*rows.size()+((60. if wrap else 32.) if choice else .0)
    var y:=base-h
    d.draw_style_box(shell,Rect2(x,y,w,h))
    d.words(tag,Vector2(x+14.,y+21.),13,GOLD,true)
    var action: String="C · Blick zum Gast" if s.state==s.RIDE else "G · nächste Tour" if s.state==s.PAID else ""
    if not action.is_empty(): _right(d,action,x+w-14.,y+21.,13,LOW)
    for i in rows.size():
        d.words(rows[i],Vector2(x+14.,y+26.+(px+4.)*(i+1)),px,LIGHT)
    if choice:
        _choice(d,Vector2(x+14.,base-(45. if wrap else 17.)),"1",a,GOLD,14)
        _choice(d,Vector2(x+(14. if wrap else maxf(w*.5,61.+d.width(a,14,true))),base-17.),"2",b,MINT,14)

func _route(d,s,edge: Vector2) -> void:
    if s.state not in [s.BOARD,s.PICKUP,s.RIDE]: return
    var camera: Camera3D=s.game.camera
    var point:=Book.point(s.target)
    var gap: float=s.car.position.distance_to(point)
    var col:=MINT if s.state==s.PICKUP else GOLD
    var steer: PackedVector2Array=s.game.nav.drive.path
    var space:=Rect2(Vector2(24.,d.size.y*.21),Vector2(d.size.x-48.,d.size.y*.45))
    # Mark the next bend at road level, never draw over the player car
    # or across the sky when looking back at a passenger.
    if s._owns() and steer.size()>1 and gap>24. and s.view.glance<=.0:
        var remaining:=11.
        var travelled:=.0
        for i in range(1,steer.size()):
            var a:=steer[i-1]
            var v:=steer[i]-a
            var length:=v.length()
            if length<.1: continue
            while remaining<=length:
                var t:=a+v.normalized()*remaining
                var at:=Vector3(t.x,s.car.position.y+.16,t.y)
                if not camera.is_position_behind(at):
                    var tip: Vector2=camera.unproject_position(at)
                    var dir:=Vector3(v.x,.0,v.y).normalized()
                    var side:=dir.cross(Vector3.UP)*.73
                    var end:=at-dir*1.1
                    var left:=camera.unproject_position(end+side)
                    var right:=camera.unproject_position(end-side)
                    if space.has_point(tip) and left.distance_to(right)<114. and left.distance_to(right)>3.:
                        var line:=PackedVector2Array([left,tip,right])
                        d.draw_polyline(line,Color(NIGHT,.52),5.,true)
                        d.draw_polyline(line,Color(col,.84),2.5,true)
                remaining+=8.
            remaining-=length
            travelled+=length
            if travelled>46.: break
    if gap>145.: return
    if gap<47. and gap>7.:
        for i in 48:
            var a:=point+Vector3(sin(i*TAU/48.),.0,cos(i*TAU/48.))*6.+Vector3.UP*.11
            var b:=point+Vector3(sin((i+.68)*TAU/48.),.0,cos((i+.68)*TAU/48.))*6.+Vector3.UP*.11
            if camera.is_position_behind(a) or camera.is_position_behind(b): continue
            var p:=camera.unproject_position(a)
            var q:=camera.unproject_position(b)
            if space.has_point(p) and space.has_point(q): d.draw_line(p,q,col,3.,true)
    var goal:=point+Vector3.UP*2.35
    if gap>14. and not camera.is_position_behind(goal):
        var pos:=camera.unproject_position(goal)
        if space.has_point(pos):
            var width:=9.+2.*sin(s.clock*4.)
            d.draw_circle(pos,width+3.,NIGHT)
            d.draw_circle(pos,width,col)
            d.draw_circle(pos,width*.43,NIGHT)
            var copy:="%d m"%roundi(gap)
            d.words(copy,pos-Vector2(d.width(copy,14,true)*.5,19.),14,LIGHT,true,true)
    var lookout: bool=s.meter and s.meter.wish==Book.STOP and not s.meter.wish_done and gap>=15. and gap<=60.
    if gap<=38. or lookout:
        var inside:=gap<=Meter.MAX_STOP
        var stopping: float=s.meter.stop if s.state==s.RIDE else s.door_wait
        var time:=3. if lookout else 1.12
        if s.state==s.PICKUP: time=.52
        var copy: String=("Anhalten" if inside else "Abbremsen")+" · %d m"%roundi(gap)
        if absf(s.car.speed)<.38 and inside: copy="Hier halten"
        if lookout:
            copy="Fotostopp · 3 s"
            stopping=s.meter.pause
        var w:=152.
        var at:=Vector2(d.size.x*.5-w*.5,edge.y+98.)
        d.draw_style_box(shell,Rect2(at,Vector2(w,43.)))
        d.words(copy,at+Vector2((w-d.width(copy,15,true))*.5,22.),15,col,true)
        d.draw_rect(Rect2(at+Vector2(12.,31.),Vector2(w-24.,4.)),Color(col,.2))
        d.draw_rect(Rect2(at+Vector2(12.,31.),Vector2((w-24.)*minf(1.,stopping/time),4.)),col)

func _journal(d,s) -> void:
    var shift=s.shift
    var w:=minf(468.,d.size.x*.535)
    var h:=306.
    var x:=roundf((d.size.x-w)*.5)
    var y:=roundf(maxf(15.,(d.size.y-h)*.43))
    var right:=x+w-18.
    var paper:=Color("f6ead1")
    d.draw_style_box(shell,Rect2(x,y,w,h))
    _checker(d,x+17.,y+17.)
    d.words("SCHICHTBUCH",Vector2(x+48.,y+26.),14,GOLD,true)
    _right(d,"B · schließen",right,y+26.,14,LOW)
    var top: String="%d Touren · %.1f km"%[shift.completed,shift.driven/1000.]
    if shift.completed==1: top="1 Tour · %.1f km"%(shift.driven/1000.)
    d.words(top.replace(".",","),Vector2(x+17.,y+56.),18,LIGHT,true)
    _right(d,s.game.euro(shift.gross),right,y+56.,20,MINT)
    d.words("Beste Serie · %d"%shift.best,Vector2(x+17.,y+80.),14,LOW)
    _right(d,"Trinkgeld "+s.game.euro(shift.tips),right,y+80.,14,LOW)
    # A paper counterpart of the roof light. One punch per story,
    # including three callbacks with a remembered conversation.
    d.draw_rect(Rect2(x+12.,y+95.,w-24.,128.),paper)
    for i in floori((w-26.)/10.):
        d.draw_circle(Vector2(x+18.+i*10.,y+95.),2.2,NIGHT)
        d.draw_circle(Vector2(x+18.+i*10.,y+223.),2.2,NIGHT)
    if shift.diary.is_empty():
        d.words("DIE ERSTE SCHICHT",Vector2(x+26.,y+124.),16,INK,true)
        var tips:=["G · im Stand mitnehmen, unterwegs per Funk",
            "Für Wünsche gibt es 3 € extra.",
            "3 Fahrten mit je 4 oder 5 Sternen · +6,90 €"]
        for i in tips.size(): d.words(tips[i],Vector2(x+26.,y+151.+23.*i),14,INK)
    else:
        var ride: Dictionary=shift.diary[shift.spread]
        var card: Dictionary=Book.FARES[ride.id]
        var reply: String=card.a[0] if ride.answer==1 else card.b[0] if ride.answer==2 else "Zugehört"
        var title: String=card.name+" · "+card.title
        d.words(title,Vector2(x+26.,y+123.),16,INK,true)
        _right(d,"%d / 5"%ride.stars,right-8.,y+123.,16,INK)
        var details: String="%s · %d m · %d:%02d"%[card.to,ride.metres,ride.seconds/60,ride.seconds%60]
        d.words(details,Vector2(x+26.,y+148.),14,INK)
        d.words("„"+reply+"“",Vector2(x+26.,y+171.),14,INK,true)
        _right(d,"Wunsch erfüllt" if ride.wish else "",right-8.,y+171.,13,Color("1c655f"))
        d.draw_line(Vector2(x+26.,y+181.),Vector2(right-8.,y+181.),Color(INK,.24),1.)
        var code: String="Tour %02d   ·   1 / 2 blättern"%(shift.completed-shift.spread)
        d.words(code,Vector2(x+26.,y+206.),14,INK,true)
        _right(d,s.game.euro(ride.fare+ride.tip+ride.bonus),right-8.,y+206.,17,INK)
    var span: float=(w-50.)/(Book.FARES.size()-1)
    for i in Book.FARES.size():
        var pos:=Vector2(x+25.+i*span,y+244.)
        var col:=MINT if i<Book.PUBLIC else GOLD
        d.draw_circle(pos,5.,col if shift.book.has(i) else Color(col,.28))
        if shift.book.has(i): d.draw_circle(pos,1.9,NIGHT)
    d.words("%d / %d Geschichten"%[shift.book.size(),Book.FARES.size()],Vector2(x+17.,y+273.),14,LIGHT,true)
    _right(d,"Serie · %d"%shift.streak,right,y+273.,14,MINT)
    var hint: String="3 Touren · Rückrufe von Lotte, Cem und Mira" if shift.completed<3 else "Je 3 gute Touren hintereinander · +6,90 €"
    d.words(hint,Vector2(x+17.,y+293.),13,LOW)

func draw(d,s) -> void:
    if s.shift.spread>=0:
        _journal(d,s)
        return
    var edge:=Vector2(d.size.x*.026,d.size.y*.045).round()
    var compact: bool=d.size.x<1020. or d.size.y<640.
    _route(d,s,edge)
    _top(d,s,edge,compact)
    _bottom(d,s,edge,compact)
