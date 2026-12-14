extends RefCounted
## "Lichter am Main" — original 16-bar miniature in 6/8. Each pair is a MIDI
## pitch and a duration in eighths. The left hand rolls into the next inversion.
## Guided play advances on the player's tap, never on a hidden timeout.
const TITLE := "Lichter am Main"
const THEME := [
    [[41,48,55,57], [64,2,67,1,69,2,72,1]],
    [[40,47,52,55], [71,3,67,2,64,1]],
    [[38,45,52,53], [65,2,64,1,62,2,65,1]],
    [[36,43,50,52], [64,4,60,2]],
    [[33,40,47,48], [60,1,64,1,67,1,71,2,72,1]],
    [[35,43,50,53], [74,3,71,1,69,1,67,1]],
    [[41,48,52,57], [69,2,72,1,67,2,65,1]],
    [[40,48,52,55], [64,5,62,1]],
    [[38,45,48,53], [65,2,69,1,72,2,74,1]],
    [[43,50,53,59], [71,2,69,1,67,3]],
    [[36,43,50,52], [64,1,67,1,71,1,72,2,67,1]],
    [[45,52,55,60], [69,4,64,1,62,1]],
    [[41,48,55,57], [64,2,67,1,69,2,72,1]],
    [[40,47,52,55], [71,3,67,2,64,1]],
    [[38,45,52,53], [65,2,64,1,62,2,67,1]],
    [[36,43,50,52], [60,6]]
]
const PATTERN := [0,1,2,3,2,1]
const CHORDS := [
    [36,43,52], [38,45,53], [40,47,55], [41,48,57],
    [43,50,59], [45,52,60], [35,41,50], [48,55,64]
]
# Twelve-bit pitch-class sets, relative to the candidate root. Keep the
# bass for inversion naming. Extended and ambiguous clusters show pitches.
const HARMONY := {
    0x091:"-Dur",0x089:"-Moll",0x049:" vermindert",0x111:" übermäßig",
    0x491:"7",0x489:"m7",0x891:"maj7",0x889:"m(maj7)",
    0x449:"m7♭5",0x249:"°7",0x291:"6",0x289:"m6",
    0x085:"sus2",0x0a1:"sus4",0x095:"add9",0x495:"9",0x895:"maj9"
}
const KEYS := [KEY_A,KEY_W,KEY_S,KEY_E,KEY_D,KEY_F,KEY_T,KEY_G,KEY_Z,KEY_H,KEY_U,KEY_J,KEY_K,KEY_O,KEY_L,KEY_P,KEY_SEMICOLON]
const LETTERS := ["A","W","S","E","D","F","T","G","Z","H","U","J","K","O","L","P","Ö"]
const NOTES := ["C","Cis","D","Dis","E","F","Fis","G","Gis","A","B","H"]
const MAX_LOOP := 90.
enum Mode { FREE, DEMO, GUIDE }
enum Tape { OFF, ARMED, RECORD, PLAY }

var sound
var mode:=Mode.FREE
var tape:=Tape.OFF
var octave:=4
var tempo:=72
var guide_index:=0
var bar:=0
var melody: Array[Vector3i]=[]
var highlights: Dictionary={}
var physical: Dictionary={}
var take: Array[Vector3] = []
var loop_time:=.0
var loop_length:=.0
var ended:=.0
var _pending: Array[Vector3]=[]
var _index:=0
var _demo_time:=.0
var _demo_step:=0
var _next_demo:=.0
var _pedal:=false
var _auto_pedal:=false
var _pedal_at:=INF
var _record_start:=.0
var _clock:=.0

func _init() -> void:
    for m in THEME.size():
        var line: Array=THEME[m][1]
        var offset:=0
        for i in range(0,line.size(),2):
            melody.append(Vector3i(line[i],m*6+offset,line[i+1]))
            offset+=line[i+1]
        assert(offset==6)

static func note_name(n: int) -> String:
    return NOTES[n%12]+str(int(n/12.)-1)

func base() -> int:
    return (octave+1)*12

static func chord_name(ordered: Array) -> String:
    if ordered.size()<3: return ""
    var set_bits:=0
    var candidates: Array[int]=[]
    for note in ordered:
        var pitch:=int(note)%12
        if set_bits & (1<<pitch): continue
        set_bits|=1<<pitch
        candidates.append(pitch)
    for root in candidates:
        var mask:=((set_bits>>root)|(set_bits<<(12-root))) & 0xfff
        if HARMONY.has(mask):
            var suffix: String="" if root==candidates[0] else "/"+NOTES[candidates[0]]
            return NOTES[root]+HARMONY[mask]+suffix
    return ""

func target() -> int:
    if mode!=Mode.GUIDE or guide_index>=melody.size(): return -1
    return melody[guide_index].x

func prepare_bass() -> int:
    if mode!=Mode.DEMO or _demo_step>=THEME.size()*6: return -1
    if _next_demo-_demo_time>.183: return -1
    var m:=int(_demo_step/6.)
    var sub:=_demo_step%6
    if m==15 and sub>=4: return -1
    return THEME[m][0][PATTERN[sub]]

func _cancel() -> void:
    sound.silence()
    _pending.clear()
    highlights.clear()
    physical.clear()
    mode=Mode.FREE
    tape=Tape.OFF
    _pedal=false
    _auto_pedal=false
    _pedal_at=INF
    ended=.0
    bar=0

func reset() -> void:
    _cancel()
    sound.silence(true)
    octave=4
    loop_time=.0
    loop_length=.0
    take.clear()

func _record(n: int, velocity: float) -> void:
    if tape==Tape.ARMED and n>0 and velocity>.0:
        tape=Tape.RECORD
        _record_start=_clock
        if _pedal: take.append(Vector3(.0,0.,1.))
    if tape==Tape.RECORD:
        take.append(Vector3(_clock-_record_start,n,velocity))

func _live(n: int, v: float) -> void:
    sound.strike(n,v)
    highlights[n]=.112
    _record(n,v)

func _timed(n: int, v: float, length: float, delay:=.0) -> void:
    if delay<=.00001:
        _live(n,v)
    else:
        _pending.append(Vector3(_clock+delay,n,v))
    _pending.append(Vector3(_clock+delay+length,n,.0))

func _lift(n: int) -> void:
    sound.lift(n)
    _record(n,.0)

func _left(m: int, subdivision: int, delay:=.0) -> void:
    var pattern:=int(PATTERN[subdivision])
    if m==15 and subdivision>=4: return
    var e:=30./tempo
    var vol:=.534 if subdivision==0 else .44 if subdivision==3 else .337
    if m==15: vol*=.89
    var n: int=THEME[m][0][pattern]
    # In the performed take the right pedal carries the harmony. The hand
    # is free to move to the next position without spanning two octaves.
    var duration: float=(.829 if subdivision==0 else .704) if mode==Mode.DEMO else (3.17 if subdivision==0 else 1.91)
    _timed(n,vol,duration*e,delay)

func _duet() -> void:
    var next:=melody[guide_index]
    # Replace any not-yet-played fill when the player starts the next
    # phrase early. Its release must vanish too or it would mute a later note.
    for i in range(_pending.size()-1,-1,-1):
        if i>=_pending.size(): continue
        if _pending[i].z>.0:
            _pending.remove_at(i+1)
            _pending.remove_at(i)
    bar=int(next.y/6.)
    for j in next.z:
        _left(bar,next.y%6+j,j*30./tempo)
    guide_index+=1
    if guide_index==melody.size():
        mode=Mode.FREE
        ended=4.

func _demo() -> void:
    if _demo_step>=THEME.size()*6:
        _auto_pedal=false
        _pedal_at=INF
        sound.dampers(_pedal)
        mode=Mode.FREE
        ended=4.
        return
    bar=int(_demo_step/6.)
    var sub:=_demo_step%6
    var beat:=30./tempo
    if sub==0:
        _auto_pedal=false
        sound.dampers(_pedal)
        _pedal_at=_clock+.096
    var rubato:=1.+.037*sin(_demo_step*.508)+(.084 if sub==5 else .0)
    if bar==7: rubato+=.1
    if bar>=14: rubato+=.032*(_demo_step-84)
    _left(bar,sub)
    if guide_index<melody.size() and melody[guide_index].y==_demo_step:
        var note:=melody[guide_index]
        var velocity:=.681+.062*sin(_demo_step*.317)+.048*float(sub==0)
        if bar==15: velocity=.493
        _timed(note.x,velocity,beat*(note.z*1.04+.162)*rubato,.016 if sub==0 else .0)
        guide_index+=1
    _demo_step+=1
    _next_demo+=beat*rubato

func _switch(next: Mode) -> void:
    var previous:=mode
    _cancel()
    if previous==next: return
    mode=next
    octave=4
    guide_index=0
    _demo_step=0
    _demo_time=.0
    _next_demo=.0

func _loop() -> void:
    if tape==Tape.RECORD:
        loop_length=clampf(_clock-_record_start,.36,MAX_LOOP)
        _cancel()
        tape=Tape.PLAY
        _index=0
        loop_time=.0
    elif tape==Tape.OFF:
        _cancel()
        tape=Tape.ARMED
        take.clear()
        loop_length=.0
        loop_time=.0
    else:
        _cancel()
        take.clear()

func _replay(dt: float) -> void:
    loop_time+=dt
    while true:
        while _index<take.size() and take[_index].x<=loop_time+.0001:
            var event:=take[_index]
            var n:=int(event.y)
            if n==0:
                _pedal=event.z>.0
                sound.dampers(_pedal or physical.has(KEY_SPACE))
            elif event.z>0.:
                _live(n,event.z)
            else:
                _lift(n)
            _index+=1
        if loop_time<loop_length: break
        # Release only the recorded layer at the splice. Live overdub can
        # keep holding any of the same pitches across a loop boundary.
        for n in sound.held.keys():
            var live:=0
            for batch in physical.values():
                if n in batch: live+=1
            while sound.held.get(n,0)>live: sound.lift(n)
        _pedal=false
        sound.dampers(physical.has(KEY_SPACE))
        loop_time-=loop_length
        _index=0

func press(k: Key) -> bool:
    if k==KEY_V:
        _switch(Mode.DEMO)
    elif k==KEY_B:
        _switch(Mode.GUIDE)
    elif k==KEY_R:
        _loop()
    elif k==KEY_BACKSPACE:
        _cancel()
    elif k in [KEY_LEFT,KEY_RIGHT]:
        if mode==Mode.GUIDE: return true
        octave=clampi(octave+(1 if k==KEY_RIGHT else -1),0,7)
    elif k in [KEY_UP,KEY_DOWN]:
        tempo=clampi(tempo+(4 if k==KEY_UP else -4),36,132)
    elif k==KEY_SPACE:
        if not physical.has(k):
            physical[k]=[]
            if tape!=Tape.PLAY: _pedal=true
            _record(0,1.)
            sound.dampers(true)
    else:
        var key:=KEYS.find(KEY_Z if k==KEY_Y else KEY_SEMICOLON if k in [214,246] else k)
        var v:=.92 if Input.is_key_pressed(KEY_SHIFT) else .389 if Input.is_key_pressed(KEY_ALT) else .697
        if key<0 and (k<KEY_1 or k>KEY_8): return false
        if physical.has(k): release(k)
        if key>=0:
            var n:=base()+key
            if n<21 or n>108: return true
            physical[k]=[n]
            _live(n,v)
            if n==target(): _duet()
        else:
            var chord: Array=CHORDS[k-KEY_1]
            physical[k]=chord
            for n in chord: _live(n,v*.72)
    return true

func release(k: Key) -> void:
    if not physical.has(k): return
    for n in physical[k]: _lift(n)
    physical.erase(k)
    if k==KEY_SPACE:
        if tape!=Tape.PLAY: _pedal=false
        _record(0,.0)
        sound.dampers(_pedal or _auto_pedal)

func tick(dt: float, poll:=true) -> void:
    _clock+=dt
    ended=maxf(.0,ended-dt)
    if poll:
        for k in physical.keys():
            if not Input.is_key_pressed(k): release(k)
    for n in highlights.keys():
        highlights[n]-=dt
        if highlights[n]<=.0: highlights.erase(n)
    if mode==Mode.DEMO:
        if _clock>=_pedal_at:
            _auto_pedal=true
            _pedal_at=INF
            sound.dampers(true)
        _demo_time+=dt
        while mode==Mode.DEMO and _demo_time>=_next_demo: _demo()
    if tape==Tape.RECORD:
        loop_time=_clock-_record_start
        if loop_time>=MAX_LOOP: _loop()
    if tape==Tape.PLAY: _replay(dt)
    # Delayed strikes precede their own release. Preserve that order even
    # if a stalled frame crosses both events, otherwise a note can stick.
    var i:=0
    while i<_pending.size():
        var event:=_pending[i]
        if event.x>_clock:
            i+=1
            continue
        _pending.remove_at(i)
        if event.z>.0: _live(int(event.y),event.z)
        else: _lift(int(event.y))
    sound.tick(dt)

func pressed() -> Dictionary:
    if highlights.is_empty(): return sound.held
    var result: Dictionary=sound.held.duplicate()
    result.merge(highlights)
    return result
