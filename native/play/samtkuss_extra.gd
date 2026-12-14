extends RefCounted
## Purchased items keep their own customisation for this protagonist.
## The mask and the toy both use the same local speaker as Vera's samples.
const SOUNDS:=["Türglocke","Kaffeetasse","Straßenbahn"]
const OWN:=["Frage beilegen","Widmung wählen","Blind erraten","Eigener Takt","Heft lesen"]
const RATE:=.237
var labels: Dictionary={}
var pattern:=PackedByteArray([1,0,2,0,1,1,2,0])
var cursor:=0
var play_head:=-1
var _remaining:=.0
var _beats:=0
var ear: Array[int]=[]
var round_no:=0
var pick:=0
var hits:=0
var answered:=false
var _rng:=RandomNumberGenerator.new()

func start(item: int,tone) -> void:
    cursor=0
    play_head=-1
    _remaining=.0
    _beats=0
    pick=0
    answered=false
    hits=0
    round_no=0
    if item==2:
        # Draw from the three local sounds, with a different opener each
        # round and no consecutive repeats. No time pressure on the answer.
        var prior: int=ear.back() if not ear.is_empty() else _rng.randi_range(0,2)
        ear.clear()
        for i in 4:
            prior=(prior+_rng.randi_range(1,2))%3
            ear.append(prior)
        listen(tone)

func listen(tone) -> void:
    var sound:=ear[round_no]
    if sound==2: tone.play("tram")
    else: tone.street(["glocke","tasse"][sound],.13)

func answer(k: Key,tone) -> void:
    if k==KEY_C:
        listen(tone)
        return
    var accept:=k in [KEY_SPACE,KEY_E,KEY_ENTER,KEY_KP_ENTER]
    if answered:
        if not accept: return
        if round_no+1>=ear.size():
            start(2,tone)
        else:
            round_no+=1
            pick=0
            answered=false
            listen(tone)
        return
    if k in [KEY_LEFT,KEY_UP,KEY_RIGHT,KEY_DOWN]:
        pick=wrapi(pick+(1 if k in [KEY_RIGHT,KEY_DOWN] else -1),0,3)
        return
    if k>=KEY_1 and k<=KEY_3:
        pick=k-KEY_1
    elif not accept:
        return
    if pick==ear[round_no]: hits+=1
    answered=true

func _tap(level: int,tone) -> void:
    if level>0: tone.play("beat",.86 if level==1 else 1.43)

func edit(k: Key,tone) -> void:
    if k in [KEY_SPACE,KEY_E,KEY_ENTER,KEY_KP_ENTER]:
        if play_head<0:
            _remaining=.0
            _beats=0
            play_head=0
        else:
            play_head=-1
        return
    if k in [KEY_RIGHT,KEY_LEFT]:
        cursor=wrapi(cursor+(1 if k==KEY_RIGHT else -1),0,pattern.size())
        return
    if k in [KEY_DOWN,KEY_UP]:
        pattern[cursor]=wrapi(pattern[cursor]+(1 if k==KEY_UP else -1),0,3)
    elif k>=KEY_1 and k<=KEY_3:
        pattern[cursor]=k-KEY_1
    else:
        return
    if play_head<0: _tap(pattern[cursor],tone)

func step(dt: float,tone) -> void:
    if play_head<0: return
    _remaining-=dt
    if _remaining>.0: return
    if _beats>=pattern.size()*3:
        play_head=-1
        return
    play_head=_beats%pattern.size()
    _tap(pattern[play_head],tone)
    _beats+=1
    _remaining+=RATE
