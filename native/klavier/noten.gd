extends RefCounted
## Matching keyboard ribbon. Letters are the computer keys. German note
## names are shown separately so H on the keyboard is never mistaken for H4.
const Score=preload("res://klavier/partitur.gd")
const Board=preload("res://klavier/instrument.gd")
const INK:=Color("0d1117ef")
const TEA:=Color("f7edda")
const GOLD:=Color("f7c781")
const MUTE:=Color("c4bcb0")
const ICE:=Color("95e4d8")
const RED:=Color("ff9779")
const DARK:=Color("161821")
const STONE:=Color("33353c")

func _label(d,s: String,x: float,y: float,px: int,c: Color,strong:=false) -> void:
    d.words(s,Vector2(x,y),px,c,strong)

func _key(d,x: float,y: float,k: String,info: String,color:=TEA) -> void:
    var w:=maxf(23.,d.width(k,14,true)+13.)
    d.draw_rect(Rect2(x,y-16.,w,22.),Color(color,.116))
    _label(d,k,x+.5*(w-d.width(k,14,true)),y,14,color,true)
    _label(d,info,x+w+7.,y,15,TEA)

func _keyboard(d,s: Score,pressed: Dictionary,x: float,y: float) -> void:
    var w:=39.5
    d.draw_rect(Rect2(x-2.,y-4.,w*10.+2.,76.),Color("040505"))
    d.draw_rect(Rect2(x,y-3.,w*10.-2.,3.),Color("982c37"))
    for black in [false,true]:
        var at:=x
        for i in Score.LETTERS.size():
            var note:=s.base()+i
            var sharp:=Board.black(note)
            if sharp==black:
                var valid:=note>=21 and note<=108
                var held:=pressed.has(note)
                var waiting:=note==s.target()
                var width:=24. if sharp else w-2.
                var h:=41. if sharp else 68.
                var a:=at-13. if sharp else at
                var fill:=DARK if sharp else TEA
                if held: fill=ICE
                elif waiting: fill=GOLD
                if not valid: fill=STONE
                var cap:=Rect2(a,y,width,h)
                d.draw_rect(cap,fill.darkened(.44))
                cap.size.y-=1. if held else 4.
                d.draw_rect(cap,fill)
                if valid:
                    var ink:=TEA if sharp and not (held or waiting) else DARK
                    var label: String=Score.LETTERS[i]
                    _label(d,label,a+.5*(width-d.width(label,15,true)),y+h-9.,15,ink,true)
                if waiting:
                    d.draw_rect(Rect2(a,y+h+1.,width,3.),GOLD)
            if not sharp: at+=w

func _mode(d,s: Score,pressed: Dictionary,x: float,y: float) -> void:
    var title:="Freies Spiel"
    var heading:="FLÜGEL    /    "+Score.note_name(maxi(21,s.base()))+" – "+Score.note_name(mini(108,s.base()+16))
    var detail:="A S D F G H J K L"
    var color:=GOLD
    var names:=PackedStringArray()
    var pitches:=pressed.keys()
    pitches.sort()
    for n in pitches.slice(0,5): names.append(Score.note_name(n))
    if not pitches.is_empty(): detail="   ".join(names)
    if s.mode!=Score.Mode.FREE:
        title=Score.TITLE
        if s.mode==Score.Mode.GUIDE:
            var i:=s.guide_index
            heading="MITSPIELEN    /    %d VON %d"%[i+1,s.melody.size()]
            var cue:=PackedStringArray()
            for j in range(i+1,mini(i+5,s.melody.size())):
                cue.append(Score.LETTERS[s.melody[j].x-s.base()])
            detail="Drück  "+Score.LETTERS[s.target()-s.base()]
            if cue.size(): detail+="     ›     "+"   ".join(cue)
        else:
            heading="VORSPIEL    /    TAKT %02d VON 16"%(s.bar+1)
    elif s.tape!=Score.Tape.OFF:
        color=RED if s.tape==Score.Tape.RECORD else ICE
        heading="SCHLEIFE    /    %.1f s"%s.loop_time
        if s.tape==Score.Tape.ARMED:
            title="Aufnahme bereit"
            detail="Spiel den ersten Ton"
        elif s.tape==Score.Tape.RECORD: title="Aufnahme läuft"
        else:
            title="Spiel dazu"
            heading="SCHLEIFE    /    %.1f VON %.1f s"%[s.loop_time,s.loop_length]
    elif s.ended>.0:
        title=Score.TITLE
        heading="SCHLUSSAKKORD"
    elif pitches.is_empty():
        detail="1–8    C   Dm   Em   F   G   Am   H°   C′"
    else:
        var name:=s.chord_name(pitches)
        if not name.is_empty() and d.width(name,24,true)<247.: title=name
    _label(d,heading,x,y+11.,13,color,true)
    _label(d,title,x,y+41.,24,TEA,true)
    _label(d,detail,x,y+65.,14 if len(detail)>23 else 16,MUTE)

func draw(d,s: Score) -> void:
    var span:=1026.
    var scale:=minf(1.,(d.size.x-26.)/span)
    var x: float=floorf(.5*(d.size.x/scale-span))
    var y: float=d.size.y/scale-157.
    if scale<1.: d.draw_set_transform(Vector2.ZERO,.0,Vector2.ONE*scale)
    var pressed:=s.pressed()
    d.draw_rect(Rect2(x-1.,y-1.,span+2.,140.),Color("c99e6c6d"))
    d.draw_rect(Rect2(x,y,span,138.),INK)
    var progress:=.0
    if s.mode==Score.Mode.GUIDE: progress=float(s.guide_index)/s.melody.size()
    elif s.mode==Score.Mode.DEMO: progress=float(s._demo_step)/(6.*s.THEME.size())
    elif s.tape==Score.Tape.PLAY: progress=s.loop_time/s.loop_length
    if progress>.0: d.draw_rect(Rect2(x,y,span*progress,2.),GOLD)
    _mode(d,s,pressed,x+21.,y+17.)
    _keyboard(d,s,pressed,x+281.,y+18.)
    var b:=x+709.
    _key(d,b,y+40.,"B","Aufhören" if s.mode==Score.Mode.GUIDE else "Mitspielen",GOLD)
    _key(d,b+149.,y+40.,"V","Stopp" if s.mode==Score.Mode.DEMO else "Vorspiel",GOLD)
    var tape: String=["Aufnehmen","Abbruch","Wiederholen","Stopp"][s.tape]
    _key(d,b,y+77.,"R",tape,RED if s.tape==Score.Tape.RECORD else ICE)
    _key(d,b+149.,y+77.,"C","Kamera",ICE)
    d.draw_rect(Rect2(x+20.,y+100.,span-40.,1.),Color("f7c78136"))
    var items:=["1–8   Akkorde","← →   Oktave","↑ ↓   Tempo %d"%s.tempo,"Leertaste   Pedal",
        "⇧   kräftig","⌥   leise","Tab   Ausblenden","Esc   Aufstehen"]
    var available:=span-42.
    var total:=.0
    for i in items.size():
        total+=d.width(items[i],14,true)
    var gap: float=(available-total)/(items.size()-1)
    var start:=x+21.
    for i in items.size():
        var on: bool=i==3 and s.sound.sustain or i==4 and Input.is_key_pressed(KEY_SHIFT) or i==5 and Input.is_key_pressed(KEY_ALT)
        _label(d,items[i],start,y+124.,14,ICE if on else MUTE,true)
        start+=d.width(items[i],14,true)+gap
    if scale<1.: d.draw_set_transform(Vector2.ZERO,.0,Vector2.ONE)
