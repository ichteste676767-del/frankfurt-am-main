extends RefCounted
## Passenger cards and the five handwritten records beside the espresso
## machine. Reading order follows the original chalkboard.
const Ink=preload("res://play/daddel_bild.gd")
const DARK:=Ink.INK
const GOLD:=Ink.GOLD
const PINK:=Ink.PINK
const WHITE:=Ink.PAPER
const ICE:=Ink.ICE
const NAMES:=["SUSI / OSTEND","UWE 069","MAINTAUBE","RÖDEL-KLAUS","GUDI"]
const TIMES:=[88410,74220,69069,62470,58390]
const PEOPLE:=["Lola","Heinz","Gül","Rudi","Amal","Gio","Mats","Susi","Inge"]
const SKIN:=[Color("ed9473"),Color("f1bc8c"),Color("cb775b"),Color("c48676"),Color("a5574c"),Color("d98755"),Color("e2ad79"),Color("f69086"),Color("f3bb91")]
const HAIR:=[PINK,Color("d9d4db"),Color("361d48"),Color("9e5042"),Color("27234b"),Color("542239"),GOLD,Color("c62756"),Color("accde5")]
const JOBS:=[
    "3 Sterne laden Turbo",
    "Ohne Turbo, bitte!",
    "2 Sterne einsammeln",
    "Mit Turbo ins Ziel!",
    "Bremsen am Ziel",
    "Kein Blechschaden",
    "3 Sterne einsammeln",
    "Bremsen am Ziel",
    "Mit Turbo ins Ziel!"]
const EXTRA:=[0,1800,1200,1550,1800,1250,1600,2000,1950]

static func rank(score: int) -> int:
    for i in TIMES.size():
        if score>TIMES[i]: return i
    return TIMES.size()

static func portrait(b: Ink,id: int,x: float,y: float,t: float) -> void:
    var tone: Color=SKIN[id]
    var hair: Color=HAIR[id]
    var outfit: Color=[ICE,GOLD,PINK,Color("9a81e5")][id%4]
    b.shift(x,y,1.)
    b.box(-32,-32,64,64,Color("513053"))
    b.box(-31,-31,62,18,Color("845273"))
    b.box(-31,-12,62,4,Color("e07774"))
    b.box(-28,23,56,9,outfit)
    b.box(-19,18,38,10,outfit)
    b.box(-8,12,16,12,tone.darkened(.24))
    var long_hair:=id in [0,2,4,7]
    b.box(-21,-19,42,38 if long_hair else 25,hair)
    b.box(-16,-25,32,12,hair)
    b.box(-16,-12,33,24,tone)
    b.box(-11,10,23,6,tone)
    b.box(-18,-4,4,10,tone)
    b.box(-14,-7,4,15,tone.darkened(.18))
    b.box(6,0,4,6,tone.darkened(.19))
    if id in [0,7]:
        b.box(-21,-17,27,11,hair)
        b.box(-20,-13,8,17,hair)
        b.box(-14,8,4,6,GOLD)
        b.box(-16,-19,19,3,hair.lightened(.42))
    elif id in [1,8]:
        b.box(-19,-18,8,13,hair)
        b.box(12,-18,7,10,hair)
    elif id in [3,6]:
        b.box(-14,-23,41,7,outfit)
        b.box(-18,-27,34,8,outfit)
    else:
        b.box(-21,-19,16,14,hair)
        b.box(-25,-14,8,23,hair)
    var blink:=fposmod(t+id*.53,3.54)<.11
    if id in [1,5,7]:
        b.box(-13,-4,32,3,DARK)
        for u in [-9,9]:
            b.box(u,-4,10,8,DARK)
            b.box(u+3,-2,3,2,ICE)
    else:
        for u in [-7,10]:
            b.box(u,-4,4,2 if blink else 5,DARK)
            b.box(u-1,-8,6,2,hair)
    b.box(-2,8,10,3,PINK if long_hair else WHITE)
    if id in [1,3,5]: b.box(-5,5,16,4,hair)
    b.shift()

static func passenger(b: Ink,id: int,t: float,met: bool) -> void:
    var accent:=ICE if met or id==0 else GOLD
    b.box(16,81,358,79,Color(DARK,.94))
    b.box(16,81,4,79,accent)
    portrait(b,id,59,121,t)
    var more: String="   +%s"%Ink.number(EXTRA[id]) if id>0 else "   •   Start"
    b.text(PEOPLE[id].to_upper()+more,104,111,20,accent,254,1,b.mono)
    b.text(JOBS[id],104,143,23,WHITE,255,1)

static func table(b: Ink,score: int,summary: String,grade: int,practice: bool,earned: int,prev: int,stock: int,t: float) -> void:
    var place:=rank(score)
    b.box(0,0,960,720,Color(DARK,.86))
    b.box(0,71,960,534,Color(DARK,.946))
    b.box(0,71,960,5,GOLD)
    var head:="NACHTLINIE"
    if practice: head="ÜBUNGSRUNDE"
    elif place==0: head="SUSI GESCHLAGEN!"
    elif score>prev: head="NEUE BESTLEISTUNG"
    b.title(head,480,156,62,GOLD,835)
    b.text(summary,480,206,25,WHITE,874)
    b.title(Ink.number(score),249,328,90,WHITE,392)
    for i in 3:
        var fill:=i<grade
        b.star(176+i*73,385,29.+3.*sin(t*5.+i) if fill else 20.,GOLD if fill else Color("533855"))
    var msg:="Üben gibt keine Preise." if practice else "Preise gibt’s an der Theke."
    if earned and not practice:
        msg="+1 Stern an der Theke" if earned==1 else "+%d Sterne an der Theke"%earned
    b.text(msg,248,461,25,WHITE,407)
    b.text("BESTE  %06d"%prev,248,509,22,ICE,387,0,b.mono)
    b.text("1 MARKE" if stock==1 else "%d MARKEN"%stock,248,551,22,GOLD,390,0,b.mono)
    b.box(475,243,2,322,Color(GOLD,.44))
    b.text("DIE NACHTBESTEN",701,272,28,GOLD,388,0,b.display)
    for j in 6:
        var i:=j if j<place else j-1
        var live:=j==place
        var y:=321.+j*44.
        if live: b.box(498,y-30,423,39,GOLD)
        var shade:=DARK if live else PINK if i==0 else WHITE
        var rider: String=("DU" if not practice else "DU  /  ÜBUNG") if live else NAMES[i]
        var value: int=score if live else TIMES[i]
        b.text("%d  %s"%[j+1,rider],514,y,23,shade,261,1,b.mono)
        b.text(Ink.number(value),907,y,23,shade,127,-1,b.mono)
    if place>0:
        b.text("Noch %s Punkte bis Platz %d"%[Ink.number(TIMES[place-1]+1-score),place],480,665,25,WHITE,816)
    else:
        b.text("„Ei, des gibt Revanche!“   •   Susi aus dem Ostend",480,665,25,GOLD,816)
