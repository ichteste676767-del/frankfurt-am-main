extends RefCounted
## Four tuned glasses, one bar to borrow a visitor's tune or four rounds
## of answering Lotte. All scheduling uses the audible clock, never a timer.
const Score=preload("res://musikant/partitur.gd")
const STEP:=Score.STEP
const BAR:=Score.BAR
const WINDOW:=.164
const EMPTY:=[-1,-1,-1,-1,-1,-1,-1,-1]
const PATTERNS:=[
    ["1.2.3...","3.4.2...","4.1.3...","2.1.4..."],
    ["3.2.1.2.","4.3.2.1.","1.3.4.2.","1.4.2.3."],
    ["1..32.4.","3.42..1.","2..43.2.","4.21..3."],
    ["13.4.21.","42.1.34.","2.31.42.","3.42.13."]
]
const ROUNDS:=4
enum {FREE,ARMED,LOOP,ANSWER,RESULT}
var mode:=FREE
var start:=.0
var pattern:=EMPTY.duplicate()
var variation:=EMPTY.duplicate()
var calls: Array=[]
var replies: Array=[]
var points:=0
var mistakes:=0
var maximum:=0
var best:=0
var takes:=0
var visits:=0
var latest:=-1
var flash_until:=-1.
var response:=""
var message:=""
var message_until:=-1.
var _sent:=-INF
var _scheduled: Array[Vector3]=[]
var _bars:=-1
var _started_at:=.0
var _initial: Array[Vector3]=[]
var encore_end:=-1.

func reset() -> void:
    mode=FREE
    start=.0
    latest=-1
    message=""
    message_until=-1.
    response=""
    flash_until=-1.
    _scheduled.clear()
    _initial.clear()
    _sent=-INF
    encore_end=-1.

func greet(t: float) -> void:
    reset()
    var welcome:=[
        "„Gude! Die vier Gläser rechts sind für dich.“",
        "„Noch mal? Mein Ohrwurm und du?“",
        "„Die hier hab ich am Main gefunden.“",
        "„Nur anstoßen. Austrinken verstimmt sie!“"
    ]
    message=welcome[visits%welcome.size()]
    visits+=1
    message_until=t+3.1

func capture(t: float) -> void:
    if mode==LOOP or mode==ARMED:
        reset()
        message="„Dann halt wieder mein alter Schlager.“"
        message_until=t+2.
    else:
        reset()
        mode=ARMED
        pattern=EMPTY.duplicate()

func _begin(t: float,score: Score) -> void:
    _started_at=t
    _sent=t-.0001
    _initial=[score.around(t,0)[0],score.around(t,1)[0]]
    _scheduled.clear()

func challenge(t: float,score: Score) -> void:
    if mode==ANSWER:
        reset()
        return
    reset()
    _begin(t,score)
    mode=ANSWER
    points=0
    maximum=0
    mistakes=0
    calls=[]
    replies=[]
    start=ceilf((t+.55)/Score.BEAT)*Score.BEAT
    for r in ROUNDS:
        var line: String=PATTERNS[r][(takes+r*3)%4]
        var row:=EMPTY.duplicate()
        for i in 8:
            if line[i]==".":
                continue
            row[i]=int(line[i])-1
            _scheduled.append(Vector3(start+2.*BAR*r+i*STEP,row[i]+3,1.04 if i%2==0 else .87))
            maximum+=1
        calls.append(row)
        replies.append(EMPTY.duplicate())
    takes+=1

func round_index(t: float) -> int:
    return clampi(floori((t-start)/(2.*BAR)),0,ROUNDS-1)

func listening(t: float) -> bool:
    return t-start<.0 or fposmod(t-start,2.*BAR)<BAR

func silenced() -> bool:
    return mode==LOOP or mode==ANSWER or encore_end>.0

func _weave(t: float) -> void:
    # First answer is literal. In every second bar the last two beats get
    # a harmonised turnaround. The original is never overwritten.
    variation=pattern.duplicate()
    for i in range(4,8):
        if pattern[i]>=0:
            variation[i]=3-pattern[i]
    # Even a visitor who just plays one note gets a proper answer. When
    # there's room, Lotte picks up their opening and resolves it to D.
    if pattern[4]<0 and pattern[5]<0 and pattern[6]<0 and pattern[7]<0:
        variation[4]=(int(pattern[0])+1)%4
        variation[5]=3-int(pattern[0])
        variation[6]=2
    _bars=maxi(0,floori((t-start)/BAR))
    _scheduled.clear()
    for b in range(maxi(1,_bars-2),_bars+4):
        for i in 8:
            var button: int=pattern[i] if b%2 else variation[i]
            if button<0: continue
            _scheduled.append(Vector3(start+b*BAR+STEP*i,button+3,.92 if i%2 else 1.06))

func press(t: float,number: int,score: Score) -> bool:
    latest=number
    flash_until=t+.226
    response=""
    message_until=-1.
    if mode==ARMED:
        mode=LOOP
        _begin(t,score)
        start=roundf(t/STEP)*STEP
    if mode==LOOP and t<start+BAR:
        var i:=clampi(roundi((t-start)/STEP),0,7)
        if pattern[0]<0: i=0
        pattern[i]=number
        _weave(t)
        return true
    if mode!=ANSWER:
        return true
    var round_no:=round_index(t)
    var phase:=t-start-2.*BAR*round_no-BAR
    if phase< -WINDOW:
        return false
    var slot:=clampi(roundi(phase/STEP),0,7)
    var diff:=phase-slot*STEP
    var hit:=false
    if absf(diff)>WINDOW or calls[round_no][slot]<0:
        response="Dazwischen"
    elif replies[round_no][slot]>=0:
        return false
    else:
        replies[round_no][slot]=number
        hit=calls[round_no][slot]==number
        if hit:
            points+=1
            response="Genau!" if absf(diff)<.072 else "Sitzt!"
        else:
            response="Anderes Glas"
    if not hit:
        mistakes+=1
    return hit

func _result(t: float) -> void:
    mode=RESULT
    var success:=points>=ceili(maximum*.75) and mistakes<5
    best=maxi(best,points)
    if success:
        # A played cadence, then room for a bow. No canned applause.
        encore_end=t+BAR
        var cadence:=[0,1,2,3,2,1,0] if points==maximum else [0,-1,1,-1,3,-1,0]
        for i in cadence.size():
            if cadence[i]<0:continue
            _scheduled.append(Vector3(t+STEP+i*STEP*.5,3+cadence[i],1.09 if i%2==0 else .77))
        _scheduled.append(Vector3(t+STEP*4.,5.,1.02))
    message_until=t+5.4
    if points==maximum and mistakes==0:
        message="„Ei, jetzt bin ich deine Begleitung!“"
    elif success:
        message="„Dich nehm ich mit auf die Zeil!“"
    elif points>0:
        message="„Des wird! Noch ’ne Runde?“"
    else:
        message="„Zuhören zählt übrigens auch.“"

func step(t: float,audio) -> void:
    if not silenced(): return
    if mode==RESULT and t>=encore_end:
        encore_end=-1.
        return
    if mode==ANSWER and t>=start+ROUNDS*2.*BAR:
        _result(t)
        return
    if mode==LOOP and floori((t-start)/BAR)>_bars:
        _weave(t)
    # A new sample still has to get to the speakers. Queue it ahead of
    # its visual contact, using the same output latency as the backing.
    var until: float=t+audio.latency
    for event in _scheduled:
        if event.x>until: break
        if event.x>_sent and event.x>=t-.092:
            audio.tap(roundi(event.y)-3,false,event.z)
    _sent=until

func around(t: float,side: int) -> Array[Vector3]:
    var a:=_initial[side]
    var b:=Vector3(maxf(t,_started_at)+8.,2.+side*5.,.8)
    for event in _scheduled:
        if int(event.y>=5.)!=side: continue
        if event.x>t:
            b=event
            break
        a=event
    return [a,b]
