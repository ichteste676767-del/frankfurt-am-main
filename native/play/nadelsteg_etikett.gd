extends RefCounted
## A sleeve, a strip of six cue marks and a four-channel desk. All
## envelopes below come from the encoded audio at 8 points per beat.
const Crate=preload("res://play/nadelsteg_kiste.gd")
const W:=442.
const H:=652.
const BLACK:=Color("161b21")
const PAPER:=Color("ffefcf")
const ORANGE:=Color("ff5828")
const COBALT:=Color("193e93")
const AMBER:=Color("ffbd28")
const SOFT:=Color("c4cbd0")
const LIGHT:=Color("fffbeb")

static func _text(d,s: String,x: float,y: float,sz: int,c:=BLACK,bold:=false,limit:=INF) -> void:
    while sz>10 and d.width(s,sz,bold)>limit:
        sz-=1
    d.words(s,Vector2(x,y),sz,c,bold)

static func _right(d,s: String,x: float,y: float,sz: int,c:=BLACK,bold:=false) -> void:
    d.words(s,Vector2(x-d.width(s,sz,bold),y),sz,c,bold)

static func _center(d,s: String,x: float,y: float,sz: int,c:=BLACK,bold:=false) -> void:
    d.words(s,Vector2(x-d.width(s,sz,bold)*.5,y),sz,c,bold)

static func _box(d,x: float,y: float,w: float,h: float,c: Color) -> void:
    d.draw_rect(Rect2(x,y,w,h),c)

static func _button(d,key: String,word: String,x: float,y: float,color:=PAPER,space:=177.) -> void:
    var span:=maxf(25.,d.width(key,14,true)+14.)
    _box(d,x,y-18,span,24,Color(color,.17))
    _center(d,key,x+span*.5,y,14,color,true)
    _text(d,word,x+span+9.,y,16,color,false,space-span-10.)

static func _stamp(d) -> void:
    var center:=Vector2(42,36)
    d.draw_circle(center,22,BLACK,true,-1,true)
    for i in 3:
        d.draw_arc(center,12+i*3,-.48,3.8,28,PAPER,1.05,true)
    d.draw_circle(center,8,ORANGE,true,-1,true)
    d.draw_circle(center,2,PAPER,true,-1,true)
    d.draw_line(center+Vector2(9,8),center+Vector2(24,-1),PAPER,3.3,true)
    d.draw_line(center+Vector2(9,8),center+Vector2(28,-3),BLACK,1.5,true)

static func _masthead(d,a) -> void:
    _box(d,0,0,W,72,Color("fff0d6"))
    _stamp(d)
    d.draw_texture_rect(a.crate.sign,Rect2(72,5,173,42),false)
    _text(d,"SCHALLPLATTEN   /   60329",78,55,12,COBALT,true)
    _right(d,a.game.euro(a.game.cash),W-21.,34,19,BLACK,true)
    _right(d,"TAPE    %02d / 32"%a.crate.tape.size(),W-21.,55,13,COBALT,true)

static func _header(d,left: String,right: String,ink:=COBALT) -> void:
    _box(d,0,72,W,40,ink)
    _text(d,left,21,98,17,PAPER,true)
    _right(d,right,W-21.,98,15,PAPER,true)

static func _rotate(d,origin: Vector2,scale: float,x: float,y: float,rotation: float) -> void:
    d.draw_set_transform(origin+Vector2(x,y)*scale,rotation,Vector2.ONE*scale)

static func _jacket(d,texture: Texture2D,x: float,y: float,w: float,tint:=Color.WHITE) -> void:
    _box(d,x+4.,y+6.,w,w,Color(.02,.01,.0,.23))
    _box(d,x-1.,y-1.,w+2.,w+2.,LIGHT)
    d.draw_texture_rect(texture,Rect2(x,y,w,w),false,tint)

static func _stack(d,a,origin: Vector2,scale: float) -> void:
    var pos: int=a.entries.find(a.selection)
    var length: int=a.entries.size()
    var movement: float=a.game.camera.movement_amount
    var flip: float=(1.-smoothstep(.0,.24,a.changed))*movement
    _box(d,0,112,W,235,Color("d8b27d"))
    for j in 17:
        _box(d,0,116+13.41*j,W,.92,Color("cc9969"))
    for i: int in [-2,2,-1,1]:
        if absi(i)>=length or (length==2 and i==-1):
            continue
        var id: int=a.entries[wrapi(pos+i,0,length)]
        var x:=221.+82.*i
        _rotate(d,origin,scale,x,232.+8.*absf(i),.053*i)
        _box(d,-70,-70,147,147,Color(.02,.01,.0,.28))
        var src:=Rect2((id%8)*128+2,(id/8)*128+2,124,124)
        d.draw_texture_rect_region(a.crate.strip,Rect2(-75,-75,150,150),src,Color(.85,.82,.8))
    _rotate(d,origin,scale,221.,227.+18.*flip,-.02-.106*flip)
    _jacket(d,a.crate.jacket(a.selection),-101.,-101.,202.)
    _rotate(d,origin,scale,.0,.0,.0)
    _box(d,0,337,W,10,Color("815039"))
    _box(d,0,337,W,2,Color("f8ce90"))
    _rotate(d,origin,scale,371.,306.,-.069)
    _box(d,-48,-20,96,44,Color(.04,.04,.05,.23))
    _box(d,-49,-23,96,44,BLACK if a.owns() else AMBER)
    var status: String="AUF TAPE" if a.owns() else ("GEBRAUCHT" if a.crate.releases[a.selection].used else "NEU")
    _center(d,status,-1.,-7.,12,PAPER if a.owns() else BLACK,true)
    _center(d,"NST %02d"%(a.selection+1) if a.owns() else "%d €"%(a.crate.price(a.selection)/100),-1.,14.,19,PAPER if a.owns() else BLACK,true)
    _rotate(d,origin,scale,.0,.0,.0)

static func _wave(d,a,row: Dictionary,y: float,light: bool) -> void:
    var ink:=BLACK if light else PAPER
    var pos: float=a.progress()
    var points: int=row.wave[0].size()
    var bands: int=a.band()
    var wave: Array=row.wave
    for j in 120:
        var peak:=0
        var lane: int=(a.mix>>(int(j/20)*4))&15
        for n in 4:
            if lane&(1<<n):
                peak+=wave[n][mini(points-1,int((j+.5)*points/120.))]
        var h:=clampf(pow(peak/355.,1.85)*10.,1.4,13.4)
        var tint:=ORANGE if float(j)/120.<pos else Color(ink,.52)
        _box(d,22.+3.33*j,y-h,2.1,h*2,tint)
    var x:=21.+400.*pos
    _box(d,x,y-16.,2.,33.,BLACK if light else AMBER)
    for part in 6:
        var left:=21.+part*400./6.
        _box(d,left,y+18.,65.,2.,ORANGE if part==bands else Color(ink,.25))

static func _catalogue(d,a,row: Dictionary,origin: Vector2,scale: float) -> void:
    _header(d,Crate.BINS[a.filter_id],"%02d   /   %02d"%[a.entries.find(a.selection)+1,a.entries.size()])
    _stack(d,a,origin,scale)
    _text(d,row.title,20,383,31,BLACK,true,315.)
    _text(d,row.artist,22,409,20,BLACK,true,257.)
    _right(d,"NST  %02d"%(a.selection+1),W-21,379,14,COBALT,true)
    _right(d,row.genre,W-21,407,15,COBALT,true)
    _wave(d,a,row,437.,true)
    _text(d,"Pause" if a.hold else "Probehören frei",21,477,14,COBALT,true)
    var pos:=roundi(a.progress()*row.length)
    var total:=roundi(row.length)
    var bpm:=roundi(row.bpm*(1.+a.pitch*.04))
    _right(d,"%d BPM     %d:%02d  /  %d:%02d"%[bpm,pos/60,pos%60,total/60,total%60],W-21,477,14,BLACK,true)
    _box(d,0,489,W,163,BLACK)
    _button(d,"← →","Platte",21,515)
    _button(d,"↑ ↓","Kiste",230,515)
    _button(d,"Leertaste","Abspielen" if a.hold else "Pause",21,547)
    _button(d,"F","Mischpult",230,547)
    _button(d,"Q","Blindprobe",21,579,AMBER)
    _button(d,"Esc","Zurück",230,579)

static func _thumbnail(d,a,row: Dictionary) -> void:
    _jacket(d,a.crate.jacket(a.selection),21,128,73)
    _text(d,row.title,111,151,23,PAPER,true,305.)
    _text(d,row.artist,112,175,17,SOFT,false,302.)
    _text(d,"%s    /    NST %02d"%[row.genre,a.selection+1],112,199,14,AMBER,true)
    _right(d,"%d BPM"%roundi(row.bpm*(1.+a.pitch*.04)),W-21,199,14,PAPER,true)

static func _matrix(d,a,row: Dictionary) -> void:
    var cut: int=a.band()
    var voices: Array=row.voices
    var y:=312.
    for j in 6:
        var x:=177.+41.*j
        if j==cut:
            _box(d,x-2.,y-24.,42.,168.,Color(PAPER,.11))
        _center(d,Crate.SIDES[j],x+18.,y-6.,14,AMBER if cut==j else SOFT,true)
        if int(row.get("place",[-1])[0])==j:
            d.draw_circle(Vector2(x+34.,y-16.),2.5,ORANGE,true,-1,true)
    _text(d,"SPUREN",22,y-6.,13,SOFT,true)
    var needle:=clampi(floori(a.progress()*row.wave[0].size()),0,row.wave[0].size()-1)
    for n in 4:
        var top:=y+n*35.
        var hot: bool=n==a.channel
        _box(d,21,top+3.,25.,25.,AMBER if hot else Color(PAPER,.1))
        _center(d,str(n+1),33.,top+21.,15,BLACK if hot else PAPER,true)
        _text(d,voices[n],53,top+21.,16,PAPER,hot,108.)
        var on: bool=bool(a.mix&(1<<(cut*4+n)))
        var strength: float=row.wave[n][needle]/175.
        _box(d,53,top+26.,106.,2.,Color(PAPER,.10))
        if on:
            _box(d,53,top+26.,minf(1.,strength)*106.,2.,AMBER)
        for j in 6:
            var x:=177.+41.*j
            var enabled: bool=bool(a.mix&(1<<(j*4+n)))
            var ink:=AMBER if j==cut else ORANGE
            _box(d,x,top+3.,37.,26.,ink if enabled else Color("31373f"))
            if not enabled:
                _box(d,x+14.,top+15.,10.,2.,Color(SOFT,.37))
            else:
                _box(d,x+10.,top+14.,17.,3.,Color(BLACK,.65))
            if j==cut and hot:
                d.draw_rect(Rect2(x-1.,top+2.,39.,28.),LIGHT,false,2.+a.punch*5.)

static func _console(d,a,row: Dictionary) -> void:
    _header(d,"Mischpult","LINKS" if a.left_deck else "RECHTS")
    _thumbnail(d,a,row)
    _wave(d,a,row,231.,false)
    var band: int=a.band()
    var cut: String=Crate.LINER[band] if a.selection==0 else "Takt %02d – %02d"%[1+4*band,4+4*band]
    var place: Array=row.get("place",[-1,""])
    if int(place[0])==band:
        cut=place[1]
    _text(d,Crate.SIDES[band]+"    "+cut,21,274,16,PAPER,true,278.)
    _right(d,"Tempo   %+d %%"%(a.pitch*4),W-21,274,14,AMBER,true)
    _matrix(d,a,row)
    _box(d,21,462,W-42,1.,Color(SOFT,.33))
    _button(d,"← →","Rille",21,488)
    _button(d,"↑ ↓","Spur + Leertaste",230,488, PAPER,194.)
    _button(d,"1–4","An / aus",21,520)
    _button(d,"Q","Blindprobe",230,520,AMBER)
    _button(d,"C","Tempo",21,552)
    _button(d,"R","Original",230,552)
    _button(d,"F","Plattenkiste",21,584,AMBER)
    _button(d,"Esc","Zurück",230,584)

static func _test(d,a,row: Dictionary) -> void:
    _header(d,"Maliks Blindprobe","RUNDE  %d / 3"%(a.round_no+1))
    _thumbnail(d,a,row)
    for n in 2:
        var on: bool=(n==0)==a.reference
        var x:=21.+202.*n
        _box(d,x,225.,198.,40.,AMBER if on else Color(PAPER,.10))
        _center(d,"MALIK" if n==0 else "DEIN MIX",x+99.,251,16,BLACK if on else PAPER,true)
    _text(d,"Eine Spur finden" if a.round_no==0 else "%d Spuren finden"%(a.round_no+1),21,293,18,PAPER,true)
    _right(d,"%d Versuche"%a.attempts,W-21.,292.,15,SOFT)
    var step:=clampi(floori(a.progress()*row.wave[0].size()),0,row.wave[0].size()-1)
    for n in 4:
        var y:=309.+n*35.
        var on: bool=bool(a.answer&(1<<n))
        var lit: bool=bool(a.target&(1<<n)) if a.reference else on
        var hot: bool=a.channel==n
        _box(d,21,y,24.,25.,AMBER if hot else Color(PAPER,.15))
        _center(d,str(n+1),33.,y+18.,15,BLACK if hot else PAPER,true)
        _text(d,row.voices[n],55.,y+18.,16,PAPER,hot)
        for j in 14:
            var show: bool=not a.reference or a.help
            var hit: bool=lit and row.wave[n][step]>j*9
            _box(d,174.+j*11.,y+6.,8.,12.,AMBER if hit and show else Color(SOFT,.16))
        _box(d,344.,y,76.,25.,ORANGE if on else Color(SOFT,.14))
        _center(d,"AN" if on else "AUS",382.,y+18.,15,BLACK if on else SOFT,true)
    _box(d,21,453,W-42,1.,Color(PAPER,.28))
    _button(d,"1–4","Spuren",21,481)
    _button(d,"F","Malik / Du",230,481,AMBER)
    _button(d,"↑ ↓","Spur",21,513)
    _button(d,"Leertaste","An / aus",230,513)
    _button(d,"C","Pegel aus" if a.help else "Pegel zeigen",21,545)
    _button(d,"Q","Aufhören",230,545)
    _button(d,"Esc","Zurück",21,577)
    if a.crate.best>0:
        _right(d,"Bestwert   %d"%a.crate.best,W-21,577,15,AMBER,true)

static func _pay(d,a,row: Dictionary) -> void:
    if a.confirm:
        _box(d,0,452,W,H-452.,BLACK)
        _box(d,13,456,W-26,181,PAPER)
        _text(d,"KAUF BEI MALIK",28,483,15,COBALT,true)
        _right(d,"NST – %02d"%(a.selection+1),W-28.,483.,15,COBALT,true)
        _box(d,28,494,W-56,1,BLACK)
        _text(d,row.title,28,526,22,BLACK,true,285.)
        _right(d,"%d €"%(a.crate.price(a.selection)/100),W-28,526,22,BLACK,true)
        _text(d,"Ein Exemplar mit deinem Mix auf Kassette.",28,554,16)
        _text(d,"Restbetrag   "+a.game.euro(a.game.cash-a.crate.price(a.selection)),28,579,15,BLACK,true)
        _button(d,"E","Kaufen",28,615,COBALT)
        _button(d,"Leertaste","Abbrechen",220,615,BLACK,201.)
        return
    _box(d,7,599,W-14,46.,AMBER)
    var action: String="Kaufen"
    var right: String="%d €"%(a.crate.price(a.selection)/100)
    if a.owns():
        var dirty: bool=a.crate.cuts[a.selection]!=a.mix or a.crate.speed[a.selection]!=a.pitch
        action="Mix speichern" if dirty else "Ab hier hören"
        right="Mein Tape"
    if a.panel==a.QUIZ:
        action="Vergleichen"
        right="Probe %d"%(a.round_no+1)
    _text(d,"E",23,629,19,BLACK,true)
    _box(d,49,608,1,27,Color(BLACK,.46))
    _text(d,action,66,629,20,BLACK,true)
    _right(d,right,W-23.,629.,18,BLACK,true)

static func _spool(d,c: Vector2,alpha: float) -> void:
    d.draw_circle(c,14.,Color("171315"),true,-1,true)
    d.draw_circle(c,10.,PAPER,true,-1,true)
    d.draw_circle(c,7.,BLACK,true,-1,true)
    for i in 6:
        var radial:=Vector2.from_angle(alpha+i*PI/3.)
        d.draw_line(c+radial*5.,c+radial*8.,PAPER,2.1,true)

static func _tape(d,a,row: Dictionary,width: float) -> void:
    # Compact cassette, paper inlay, two independently turning spools.
    # The ink mark shows the running position within this recording.
    var p: float=a.progress()
    var slot: int=a.crate.tape.find(a.selection)
    var intro:=smoothstep(3.84,4.2,a.ticket_left)
    _box(d,0,-134,width,134.,Color("10151af5"))
    _box(d,0,-134,4,134.,AMBER)
    var x:=18.
    var y: float=-120.+8.*intro*a.game.camera.movement_amount
    _box(d,x+3.,y+4.,166,103,Color.BLACK)
    _box(d,x,y,166,103,Color("45464b"))
    _box(d,x+1,y+1,164,101,Color("2a292c"))
    _box(d,x+7,y+6,152,67,PAPER)
    _box(d,x+7,y+25,152,7,ORANGE)
    _box(d,x+7,y+32,152,4,AMBER)
    _box(d,x+7,y+63,152,10,COBALT)
    _text(d,"NST   /   %02d   ·   C60"%(a.selection+1),x+14,y+20,11,BLACK,true)
    _right(d,"069",x+151,y+20,11,COBALT,true)
    _box(d,x+28,y+32,110,31,Color("33282a"))
    _box(d,x+64,y+39,38,16,Color("80695a"))
    _box(d,x+64,y+39,38*p,16,Color("201819"))
    _box(d,x+64+38*p,y+39,1,16,ORANGE)
    _spool(d,Vector2(x+44,y+47),-a.turn*(1.12+.47*p))
    _spool(d,Vector2(x+122,y+47),-a.turn*(1.55-.47*p))
    d.draw_colored_polygon(PackedVector2Array([Vector2(x+29,y+80),Vector2(x+137,y+80),
        Vector2(x+146,y+102),Vector2(x+20,y+102)]),Color("45444b"))
    for j in [33,52,114,133]:
        d.draw_circle(Vector2(x+j,y+94),3.7,Color("151519"),true,-1,true)
    for j in [4,162]:
        for k in [4,98]:
            d.draw_circle(Vector2(x+j,y+k),1.5,SOFT)
    var text_x:=202.
    var limit:=width-text_x-16.
    var title: String=a.ticket.to_upper() if a.ticket_left>.0 else "MEIN TAPE"
    _text(d,title,text_x,-106,13,AMBER,true,limit-68.)
    _right(d,"%02d / %02d"%[slot+1,a.crate.tape.size()],width-18.,-106.,13,SOFT,true)
    _text(d,row.title,text_x,-76,22,PAPER,true,limit)
    var edit: bool=a.filter_id==5 and a.crate.tape.size()>1 and a.panel==a.BROWSE
    if edit:
        _text(d,"A / D    Reihenfolge ändern",text_x,-47,16,LIGHT,false,limit)
        _text(d,"Y    Draußen anhören",text_x,-21,16,LIGHT,false,limit)
    else:
        _text(d,"Y    Kopfhörer unterwegs",text_x,-46,16,LIGHT,false,limit)
        _text(d,"Y    Im Auto Sender wählen",text_x,-21,16,LIGHT,false,limit)

static func _note(d,a,row: Dictionary,width: float) -> void:
    if a.owns() and a.message_left<=.0 and (a.ticket_left>.0 or (a.panel==a.BROWSE and a.filter_id==5)):
        _tape(d,a,row,width)
        return
    var head: String="MALIK   /   NADELSTEG"
    var words: String=row.note
    if a.panel==a.MIX:
        head="DEIN SCHNITT   /   A UND D ZUM SCRATCHEN"
        words="1–4 schalten die Spuren für die vier Takte dieser Rille. Beim Kauf kommt dein Mix aufs Tape."
        if a.owns():
            words="Schalte die Spuren für jede Rille einzeln. E übernimmt den Mix für Kopfhörer und Autoradio."
    if a.panel==a.QUIZ:
        head="MALIK   /   DREI RUNDEN"
        if not a.crate.awarded and not a.owns():
            head="MALIK   /   DIESE PLATTE AUFS HAUS"
        words="Welche Spuren hörst du? Bau meinen Mix nach. Mit F hörst du beide im Wechsel. Schaffst du alle drei?"
    if a.confirm:
        head="NADELSTEG   /   MITNEHMEN"
        words="Mit Y hörst du dein Tape unterwegs. Im Auto schaltest du mit Y bis zu Nadelsteg."
    var tint:=AMBER
    if a.message_left>.0:
        head="NADELSTEG   /   60329"
        words=a.message
        if a.warning: tint=Color("ff9673")
    var rows:=PackedStringArray()
    var line:=""
    for word in words.split(" ",false):
        var next:=word if line=="" else line+" "+word
        if d.width(next,17)>width-43. and line!="":
            rows.append(line)
            line=word
        else:
            line=next
    rows.append(line)
    var height:=54.+rows.size()*22.
    _box(d,0,-height,width,height,Color("10151af2"))
    _box(d,0,-height,4.,height,tint)
    _text(d,head,20,25.-height,13,tint,true,width-36.)
    for j in rows.size():
        _text(d,rows[j],20,50.-height+22.*j,17,LIGHT)

static func draw(d,a) -> void:
    var row: Dictionary=a.crate.releases[a.selection]
    var scale:=minf(d.size.y*.924/H,d.size.x*.46/W)
    var inset:=minf(d.size.x*.036,40.*scale)
    var origin:=Vector2(d.size.x-inset-W*scale,(d.size.y-H*scale)*.5).round()
    _rotate(d,origin,scale,.0,.0,.0)
    _box(d,7,10,W,H,Color(.01,.01,.02,.36))
    _box(d,0,0,W,H,PAPER if a.panel==a.BROWSE else BLACK)
    _masthead(d,a)
    match a.panel:
        a.BROWSE:
            _catalogue(d,a,row,origin,scale)
        a.MIX:
            _console(d,a,row)
        a.QUIZ:
            _test(d,a,row)
    _pay(d,a,row)
    var left:=Vector2(inset,origin.y+H*scale)
    _rotate(d,left,scale,.0,.0,.0)
    _note(d,a,row,minf(494.,(origin.x-inset*1.72)/scale))
    _rotate(d,Vector2.ZERO,1.,.0,.0,.0)
