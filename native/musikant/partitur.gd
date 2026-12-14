extends RefCounted
## Times are seconds relative to the beginning of the set. In a pair of
## strikes X denotes time, Y the physical bottle (0..9) and Z the accent.
const DIR := "res://content/musikant/"
const BAR:=2.4
const BEAT:=BAR/4.
const STEP:=BEAT*.5
const LENGTH:=BAR*72.
const TITLES:=["Bembel im Gepäck","Letzte Achtzehn","Wenn der Main schläft"]
var times: Array[PackedFloat64Array]=[PackedFloat64Array(),PackedFloat64Array()]
var notes: Array[PackedVector3Array]=[PackedVector3Array(),PackedVector3Array()]

func _init() -> void:
    var score: Dictionary=JSON.parse_string(FileAccess.get_file_as_string(DIR+"noten.json"))
    assert(absf(score.length/score.rate-LENGTH)<.00001)
    assert(absf(score.bar/score.rate-BAR)<.00001)
    for n in score.notes:
        var hand:=int(n[1]>=5.)
        var sec: float=n[0]/score.rate
        times[hand].append(sec)
        notes[hand].append(Vector3(sec,n[1],n[2]))

func around(time: float,side: int) -> Array[Vector3]:
    var local:=fposmod(time,LENGTH)
    var after:=times[side].bsearch(local,false)
    var n:=notes[side].size()
    var a:=notes[side][(after+n-1)%n]
    var b:=notes[side][after%n]
    a.x+=time-local-(LENGTH if after==0 else .0)
    b.x+=time-local+(LENGTH if after==n else .0)
    return [a,b]
