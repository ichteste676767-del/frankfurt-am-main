extends RefCounted
## A small printed slip to the right of the action. Keep the centre of the
## frame clear from the employee's eyes all the way down to the worktop.
const Visit=preload("res://hbf/verkauf/runde.gd")
const Games=Visit.Games
const PAPER:=Color("fff3d9")
const INK:=Color("172831")
const MUTED:=Color("4e5e5e")
const RULE:=Color("c3b9a2")
const LIGHT:=Color("fff9ed")
const NIGHT:=Color("0d1b21ef")
const PALE:=Color("ffda86")
const BAD:=Color("aa352b")
const OK:=Color("126550")
const ACCENTS:=[Color("90351e"),Color("135747"),Color("184273"),Color("234946")]
const W:=364.
const L:=22.
const R:=W-L
var d
var v: Visit
var g: Games
var tint: Color
var row_h:=44.
var w: float
var h: float
var base: Vector2
var _panel:=StyleBoxFlat.new()

func text(copy: String,x: float,y: float,px:=16,c:=INK,strong:=false,limit:=0.) -> void:
    if limit>0.:
        while px>11 and d.width(copy,px,strong)>limit: px-=1
    d.words(copy,base+Vector2(x,y),px,c,strong)

func right(copy: String,x: float,y: float,px:=15,c:=INK,strong:=false) -> void:
    text(copy,x-d.width(copy,px,strong),y,px,c,strong)

func mid(copy: String,x: float,y: float,px:=15,c:=INK,strong:=true) -> void:
    text(copy,x-d.width(copy,px,strong)*.5,y,px,c,strong)

func box(x: float,y: float,sx: float,sy: float,color: Color) -> void:
    d.draw_rect(Rect2(base+Vector2(x,y),Vector2(sx,sy)),color)

func round_box(x: float,y: float,sx: float,sy: float,color: Color,radius:=4) -> void:
    _panel.set_corner_radius_all(radius)
    _panel.bg_color=color
    d.draw_style_box(_panel,Rect2(base+Vector2(x,y),Vector2(sx,sy)))

func line(a: float,b: float,c: float,e: float,ink:=RULE,width:=1.) -> void:
    d.draw_line(base+Vector2(a,b),base+Vector2(c,e),ink,width,true)

func perforation(y: float) -> void:
    for i in 32: box(L+i*10.,y,5.,1.,RULE)

func _wrap(copy: String,span: float,px: int,heavy:=false) -> PackedStringArray:
    var rows:=PackedStringArray()
    var part:=""
    for token in copy.split(" ",false):
        var next:=token if part=="" else part+" "+token
        if part!="" and d.width(next,px,heavy)>span:
            rows.append(part)
            part=token
        else: part=next
    rows.append(part)
    return rows

func rounded_key(key: String,x: float,y: float,enabled:=true) -> void:
    var color:=tint if enabled else MUTED
    round_box(x,y-18,25.,25.,color)
    mid(key,x+12.5,y,15,LIGHT)

func option(num: int,label: String,tail: String,y: float,selected:=false) -> void:
    var ink:=tint if selected else INK
    if selected: round_box(L-8,y-27,W-2.*L+16.,38.,Color(tint,.106))
    rounded_key(str(num),L,y,selected)
    var end: float=d.width(tail,15,true)
    text(label,L+37.,y,17,ink,true,W-L*2.-47.-end)
    if tail!="": right(tail,R-2.,y,15,ink,true)

func skyline(baseline: float) -> void:
    for j in 17:
        var peak: float=[12.,8.,25.,9.,14.,30.,41.,10.,15.,21.,12.,32.,13.,10.,16.,6.,13.][j]
        var x:=R-102.+j*6.
        box(x,baseline-peak,5.,peak,Color(PAPER,.16))
        if j==6 or j==11: box(x+2.,baseline-peak-8.,1.,9.,Color(PAPER,.26))

func draw(display,visit: Visit) -> void:
    d=display
    v=visit
    g=v.challenge
    tint=ACCENTS[v.id]
    # The normal 1440 × 900 canvas and smaller offscreen viewports both use
    # the same readable layout, without assuming the window's screen scale.
    var size: Vector2=d.size
    var scale_: float=clampf(minf(size.x/1136.,size.y/695.),.35,1.24)
    w=size.x/scale_
    h=size.y/scale_
    d.draw_set_transform(Vector2.ZERO,.0,Vector2.ONE*scale_)
    var play:=v.mode=="play"
    var body_height: float=[277.,242.,382.,293.][v.id] if play else v.rows.size()*row_h+30.
    if v.mode=="read" and v.product==1: body_height+=116.
    var total:=body_height+169.
    base=Vector2(w-W-24.,(h-total)*.46)
    round_box(3.,6.,W+1.,total+3.,Color("050c133f"),6)
    round_box(.0,.0,W,total,PAPER,5)
    round_box(.0,.0,W,83.,tint,5)
    box(.0,68.,W,16.,tint)
    skyline(81.)
    text("FRANKFURT  /  MAIN",L,26.,12,Color("ffe3a3"),true)
    var minute:=floori(v._yesterday*60.)%1440
    right("%02d:%02d"%[minute/60,minute%60],R,26.,14,LIGHT,true)
    text(v.title,L,63.,25,LIGHT,true,W-L*2.)
    text(v.sub,L,110.,15,tint,true,W-L*2.)
    perforation(123.)
    if play:
        match v.id:
            0: coffee()
            1: letters()
            2: train()
            3: dice()
    else:
        var offset:=0.
        if v.mode=="read" and v.product==1:
            postcard()
            offset=116.
        for i in v.rows.size():
            option(i+1,v.rows[i][0],v.rows[i][1],165.+row_h*i+offset,v.selected==i)
    perforation(total-45.)
    if v.mode=="main":
        text("↑ ↓   wählen     ↵   bestätigen",L,total-17,14,MUTED,true)
    else:
        text("Esc   zurück",L,total-17,14,MUTED,true)
    right("E   gehen",R,total-17,14,tint,true)
    # Lower-left speech shares no fixed width with the slip or central props.
    var span:=minf(w*.329,456.)
    var rows:=_wrap(v.line,span-40.,18)
    var height:=64.+24.*rows.size()
    base=Vector2(24.,h-height-24.)
    round_box(0.,0.,span,height,NIGHT,5)
    box(0.,12.,3.,height-24.,PALE)
    text(Visit.Book.PEOPLE[v.id],19.,29.,17,PALE,true)
    right(Visit.Book.SHORT[v.id],span-19.,29.,14,Color("bad0ce"))
    for j in rows.size(): text(rows[j],19.,58.+24.*j,18,LIGHT)
    if v.mode=="main":
        var hint:=v.post_hint()
        if hint!="":
            round_box(0.,-46.,span,39.,NIGHT,5)
            text(hint,18.,-20.,15,PALE,true,span-35.)
    d.draw_set_transform(Vector2.ZERO,.0,Vector2.ONE)
    d=null

func postcard() -> void:
    var front: int=v.open_page
    var sky: Color=[Color("acd4cf"),Color("fcbb81"),Color("8bbfc4"),Color("314864")][front]
    var river: Color=[Color("619496"),Color("936255"),Color("37606a"),Color("283d51")][front]
    var dark:=Color("1c3947")
    box(L,136.,R-L,107.,Color("d4b992"))
    box(L+3.,139.,R-L-6.,101.,sky)
    d.draw_circle(base+Vector2(284.,172.),19.,Color("ffe79c"),true,-1.,true)
    for i in 28:
        var ht:=10.+fposmod((i+front)*13.4,18.)
        if i in [12,16,18,19,21,24] and front!=2: ht+=29.
        box(L+6.+i*11.,218.-ht,10.,ht,Color("385461") if i%2==0 else Color("506e75"))
        if i==18 and front!=2: line(L+10.+i*11.,205.-ht,L+10.+i*11.,218.-ht,INK)
        if front==3:
            for j in 4: box(L+9.+i*11.,217.-ht+j*6.,4.,2.,PALE)
    box(L+3.,214.,R-L-6.,26.,river)
    if front==2:
        # A fanlight, side pavilions and a gilded clock above the entrance.
        for i in 3:
            var x:=135.+i*47.
            box(x,185.,44.,32.,PAPER)
            d.draw_circle(base+Vector2(x+22.,185.),22.,PAPER,true,-1.,true)
            d.draw_circle(base+Vector2(x+22.,189.),17.,dark,true,-1.,true)
            for j in 6:
                var a:=j*PI/5.
                line(x+22.,189.,x+22.+16.*cos(a),189.-16.*sin(a),PAPER)
            box(x+3.,189.,38.,8.,PAPER)
            for j in 3: box(x+5.+12.*j,198.,9.,19.,dark)
        d.draw_circle(base+Vector2(204.,164.),9.,PALE,true,-1.,true)
        line(204.,158.,204.,164.,dark,2.)
        line(204.,164.,210.,166.,dark,2.)
    else:
        for i in 18: box(L+7.+i*16.,219.+(i%4)*4.,9.+(i%3)*3.,1.,Color("ffefb390"))
        if front==1:
            line(31.,211.,331.,211.,dark,4.)
            for x: float in [104.,253.]:
                box(x,183.,6.,38.,dark)
                for s in [-1,1]:
                    line(x,186.,x+s*72.,211.,dark,3.)
                    for j in 6: box(x+s*j*11.,187.+j*3.8,1.,23.-j*3.8,dark)
    text(["Mainhattan","Eiserner Steg","Hauptbahnhof","Nachts am Main"][front],L+12.,161.,15,PAPER if front==3 else dark,true)

func coffee() -> void:
    var i:=mini(g.errors.size()+int(g.pouring),3)
    var goal:=g.target
    text("Becher %d / 3"%maxi(1,i),L,155.,16,INK,true)
    right("Ziel  %d ml"%goal,R,155.,17,tint,true)
    # Draw the target even when it is hidden under the filled portion.
    round_box(L,179.,R-L,45.,Color("dfd0b6"))
    var fill:=(R-L)*g.volume/g.CUP
    var target:=(R-L)*goal/g.CUP
    if fill>.0:
        box(L,180.,fill,43.,Color("78401e"))
        box(L+maxf(.0,fill-5.),180.,minf(5.,fill),43.,Color("c7853e"))
    for j in range(1,10): box(L+(R-L)*j*.1,214.,1.,8.,Color("b19a73"))
    box(L+target-2.,169.,4.,64.,Color("d03621"))
    text("%d ml"%roundi(g.volume),L,252.,19,tint,true)
    right("%d / 45 ml daneben"%g.total_error,R,252.,15,BAD if g.total_error>45 else MUTED,true)
    for j in 3:
        var past:=j<g.errors.size()
        var x:=L+110.*j
        var diff:=g.errors[j] if past else 0
        round_box(x,270.,100.,37.,Color(OK if absi(diff)<=15 else BAD,.14) if past else Color("e6dac1"))
        mid(("%+d ml"%diff if diff else "Genau!") if past else "–",x+50.,295.,15,INK)
    round_box(L,326.,R-L,42.,tint)
    mid("Leertaste   ·   "+("Stopp!" if g.pouring else "Einschenken"),W*.5,354.,18,LIGHT)
    mid("Ein kleiner Schluck läuft noch nach.",W*.5,387.,14,MUTED,false)

func letters() -> void:
    var clue:=_wrap(g.clue,W-2.*L,17,true)
    for i in clue.size(): text(clue[i],L,155.+i*21.,17,INK,true)
    var count:=g.tiles.length()
    var pitch:=minf(48.,(W-2.*L)/count)
    for i in count:
        var x:=W*.5+(i-count*.5)*pitch
        var chosen:=g.picked==i
        round_box(x+1.,202.,pitch-3.,49.,tint if chosen else Color("e7d8ba"))
        mid(g.tiles[i],x+pitch*.5,236.,23,LIGHT if chosen else INK)
        mid(str(i+1),x+pitch*.5,274.,15,tint)
    mid("Zwei Nummern tauschen die Lettern.",W*.5,308.,16,INK)
    rounded_key("0",L,346.)
    text("Eine setzen lassen",L+36.,346.,16,tint,true)
    right("%d Pkt."%maxi(0,30-maxi(0,g.moves-g.optimal)-g.assists*3),R,346.,15,MUTED)

func train() -> void:
    var x: float
    mid("Fenster",L+35.,141.,12,MUTED)
    mid("Gang",W*.5,141.,12,MUTED)
    mid("Fenster",R-36.,141.,12,MUTED)
    for i in 8:
        x=L+float(i%4)*75.+(20. if i%4>=2 else .0)
        var y:=149.+floori(i/4.)*49.
        var j:=g.seats.find(i)
        var blocked:=g.blocked==i
        var fill:=BAD if blocked else (tint if j>=0 else Color("dcd4bf"))
        round_box(x,y,70.,44.,fill)
        mid(str(i+1),x+35.,y+17.,14,LIGHT if blocked or j>=0 else MUTED)
        mid(("×" if blocked else ("—" if j<0 else g.passengers[j])),x+35.,y+36.,15,LIGHT if blocked or j>=0 else INK)
    line(W*.5,151.,W*.5,242.,RULE,1.5)
    line(L,354.,R,354.,RULE,1.)
    for i in 6:
        var y:=270.+i*32.+(12. if i>=3 else .0)
        if i==g.cursor: round_box(L-5.,y-21.,W-2.*L+10.,29.,Color(tint,.13))
        var seated:=g.seats[i]>=0
        var ink:=tint if g.cursor==i else INK
        text(g.passengers[i],L+7.,y,16,ink,true)
        text(g.needs[i],L+69.,y,15,ink,false,209.)
        if seated: right(str(g.seats[i]+1),R-6.,y,15,OK if g.valid(i) else BAD,true)
    mid("1–8   setzen / tauschen     ↑ ↓   Person",W*.5,482.,15,tint)

func die(x: float,y: float,n: int) -> void:
    round_box(x+2.,y+3.,53.,53.,Color("a7a28e"))
    round_box(x,y,53.,53.,LIGHT)
    if n==0:
        mid("?",x+26.,y+36.,25,tint)
        return
    var mask: int=[0,16,257,273,325,341,365][n]
    for i in 9:
        if mask&(1<<i):
            d.draw_circle(base+Vector2(x+12.+14.5*(i%3),y+12.+14.5*floori(i/3.)),4.3,BAD if n==1 else INK,true,-1.,true)

func dice() -> void:
    text("Du  %d"%g.ours,L,155.,17,tint,true)
    right("Willi  %d"%g.his,R,155.,17,tint,true)
    var hidden:=g.shaking>.0 or g.stage in ["first","willi"]
    die(W*.5-61.,161.,0 if hidden else g.dice.x)
    die(W*.5+8.,161.,0 if hidden else g.dice.y)
    var bid: String="Noch keine Ansage" if g.claim<0 else "Willi sagt  %d"%Games.BIDS[g.claim]
    if g.stage=="next": bid="Aufgedeckt   "+g.reveal
    if g.shaking>.0: bid="Würfel laufen …"
    mid(bid,W*.5,248.,18,tint)
    if g.shaking<=.0:
        match g.stage:
            "first": option(1,"Willi fängt an" if g.he_starts else "Würfeln","↵",299.,true)
            "next": option(1,"Neue Runde","↵",299.,true)
            "player":
                var call: String="Ansage  ‹  %d  ›"%Games.BIDS[g.suggested]
                option(1,call,"Bluff" if g.suggested>g.rank_now() else "Ehrlich",296.,true)
                option(2,"Mäxchen sagen","21",339.)
                mid("← →   Ansage ändern",W*.5,371.,14,MUTED)
            "willi":
                option(1,"Aufdecken","",296.,true)
                if g.claim<20: option(2,"Glauben und würfeln","",339.)
    mid("31–65  <  Pasch  <  21     ·     2 Punkte",W*.5,400.,15,tint)
