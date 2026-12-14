extends RefCounted
## A matrix number is a permanent ID, regardless of sorting or new arrivals.
## Six nibbles per pressing. A set bit opens that channel in this four-bar cut.
const ROOT:="res://content/nadelsteg/"
const Pack=preload("res://packed.gd")
const FULL:=0xffffff
const BINS:=["Alle Platten","Neuware","Gebraucht","Tanzfläche","Leise Töne","Mein Tape"]
const SIDES:=["A1","A2","A3","B1","B2","B3"]
const LINER:=["Mainseite","Ankertau","Lichter am Osthafen","Taunusstraße","Nachtspiel","Anlegen am Steg"]
const VOICES:={"wah":"Wah-Gitarre","organ":"Orgel","guitar":"Gitarre","fuzz":"Fuzz-Gitarre",
    "harp":"Harfe","wave":"Fläche","ep":"E-Piano","piano":"Piano","glass":"Glas",
    "tape":"Synth","mute":"Trompete","metal":"Metall","acid":"Acid","flute":"Flöte",
    "reed":"Klarinette","breath":"Holzbläser","strings":"Streicher","pluck":"Synth",
    "vibe":"Vibrafon","horn":"Bläser"}
var releases: Array=[]
var tape: Array[int]=[]
var cuts: Dictionary={}
var speed: Dictionary={}
var current:=-1
var awarded:=false
var best:=0
var strip: Texture2D
var sign: Texture2D
var _art: Dictionary={}

func setup(profile: Dictionary) -> void:
    releases=JSON.parse_string(FileAccess.get_file_as_string(ROOT+"katalog.json"))
    for entry: Dictionary in releases:
        entry.voices=["Schlagzeug","Bass",VOICES[entry.voices[0]],VOICES[entry.voices[1]]]
        for j in 4:
            entry.wave[j]=entry.wave[j].hex_decode()
    read(profile)

static func _valid(bits: int) -> bool:
    if bits<1 or bits>FULL:
        return false
    for part in 6:
        if ((bits>>(part*4))&15)==0:
            return false
    return true

func read(profile: Dictionary) -> void:
    tape.clear()
    cuts.clear()
    speed.clear()
    var rows: Variant=profile.get("platten",[])
    if rows is Array:
        for track in rows:
            if not (track is Array) or track.size()!=3:
                continue
            if not (track[0] is int) or track[0]<0 or track[0]>=releases.size() or cuts.has(track[0]):
                continue
            var id: int=track[0]
            tape.append(id)
            cuts[id]=track[1] if track[1] is int and _valid(track[1]) else FULL
            speed[id]=clampi(track[2],-2,2) if track[2] is int else 0
    var choice: Variant=profile.get("anfang",-1)
    current=choice if choice is int and cuts.has(choice) else (-1 if tape.is_empty() else tape.front())
    var prize: Variant=profile.get("probe",false)
    awarded=not tape.is_empty() and prize is bool and prize
    var score: Variant=profile.get("rekord",0)
    best=score if score is int and score>=3 and score<10000 else 0

func write(profile: Dictionary) -> void:
    var rows: Array=[]
    for id in tape:
        rows.append([id,cuts[id],speed[id]])
    profile.platten=rows
    profile.anfang=current
    profile.probe=awarded
    profile.rekord=best

func keep(id: int,bits: int,pitch: int) -> void:
    if not cuts.has(id):
        tape.append(id)
    cuts[id]=bits
    speed[id]=pitch
    current=id

func price(id: int) -> int:
    return 800 if releases[id].used else 1800

func bin_entries(filter_id: int) -> Array[int]:
    if filter_id==5:
        return tape.duplicate()
    var ids: Array[int]=[]
    for id in releases.size():
        var row: Dictionary=releases[id]
        match filter_id:
            1: if row.used: continue
            2: if not row.used: continue
            3: if row.bpm<116: continue
            4: if row.bpm>98: continue
        ids.append(id)
    return ids

func jacket(id: int) -> Texture2D:
    if not strip:
        strip=Pack.texture(ROOT+"cover.webp")
        sign=Pack.texture(ROOT+"marke.webp")
    if not _art.has(id):
        if _art.size()>=4:
            _art.erase(_art.keys()[0])
        _art[id]=Pack.texture(ROOT+"h%02d.webp"%(id+1))
    return _art[id]

func close(tip: int) -> void:
    # Reuse the two counter textures and up to three sleeves. The shop
    # itself, any customer's selected jacket and the audio can go away.
    for id in _art.keys():
        if id!=0 and id!=1 and id!=tip:
            _art.erase(id)
