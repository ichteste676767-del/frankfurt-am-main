extends RefCounted
## Block dominoes. Only open puzzles allow Horst to inspect our hand.
## x is the left half, y the right half. Unplayed tiles are canonical x <= y.
const PUZZLES:=[
    [Vector2i(0,3),[Vector2i(0,5),Vector2i(0,0)],[Vector2i(3,5),Vector2i(0,2)]],
    [Vector2i(0,1),[Vector2i(1,5),Vector2i(1,3)],[Vector2i(2,5),Vector2i(0,6)]],
    [Vector2i(2,6),[Vector2i(0,2),Vector2i(2,5),Vector2i(0,6)],[Vector2i(0,0),Vector2i(0,3),Vector2i(6,6)]],
    [Vector2i(0,2),[Vector2i(0,0),Vector2i(0,5),Vector2i(2,3)],[Vector2i(4,5),Vector2i(1,1),Vector2i(2,4)]],
    [Vector2i(0,5),[Vector2i(2,5),Vector2i(1,5),Vector2i(0,3)],[Vector2i(1,1),Vector2i(4,5),Vector2i(0,6)]],
    [Vector2i(2,5),[Vector2i(5,5),Vector2i(2,2),Vector2i(1,2)],[Vector2i(3,5),Vector2i(3,6),Vector2i(1,3)]],
    [Vector2i(0,4),[Vector2i(3,4),Vector2i(0,6),Vector2i(0,2)],[Vector2i(1,4),Vector2i(4,5),Vector2i(1,2)]],
    [Vector2i(4,6),[Vector2i(6,6),Vector2i(0,5),Vector2i(2,4),Vector2i(4,4)],[Vector2i(2,6),Vector2i(3,3),Vector2i(2,2),Vector2i(0,2)]],
    [Vector2i(0,1),[Vector2i(0,0),Vector2i(2,6),Vector2i(1,5),Vector2i(0,6)],[Vector2i(1,4),Vector2i(2,2),Vector2i(1,1),Vector2i(4,4)]],
    [Vector2i(1,6),[Vector2i(0,1),Vector2i(3,3),Vector2i(1,2),Vector2i(0,6)],[Vector2i(4,6),Vector2i(4,4),Vector2i(0,2),Vector2i(2,4)]]
]
const NAMES:=["Depot","Pausengleis","Schaffner","Weiche","Lichtsignal","Fundbüro","Kurzstrecke","Gleiswechsel","Umleitung","Griesheim"]
const LEFT:=0
const RIGHT:=1
const RUNNING:=2
var me: Array=[]
var horst: Array=[]
var line: Array=[]
var puzzle:=-1
var turn:=true
var result:=RUNNING
var passed:=false
var last_side:=-1
var last_from_me:=false
var missing: Dictionary={}
var chatter:=""
var selected:=0
var side:=LEFT
var lag:=.0
var age:=.0
var rng:=RandomNumberGenerator.new()

static func options(hand: Array,ends: Vector2i) -> Array[Vector2i]:
    var out: Array[Vector2i]=[]
    for i in hand.size():
        var tile: Vector2i=hand[i]
        if tile.x==ends.x or tile.y==ends.x:
            out.append(Vector2i(i,LEFT))
        if ends.y!=ends.x and (tile.x==ends.y or tile.y==ends.y):
            out.append(Vector2i(i,RIGHT))
    return out

static func exposed(tile: Vector2i,ends: Vector2i,where: int) -> Vector2i:
    ends[where]=tile.x+tile.y-ends[where]
    return ends

static func pips(hand: Array) -> int:
    var sum:=0
    for t: Vector2i in hand:
        sum+=t.x+t.y
    return sum

static func _without(hand: Array,i: int) -> Array:
    var rest:=hand.duplicate()
    rest.remove_at(i)
    return rest

# Puzzles are small perfect-information endings. A pass cannot recurse twice.
static func solve(hand: Array,other: Array,ends: Vector2i) -> int:
    if other.is_empty(): return -1
    var moves:=options(hand,ends)
    if moves.is_empty():
        if options(other,ends).is_empty(): return signi(pips(other)-pips(hand))
        return -solve(other,hand,ends)
    var best:=-1
    for move in moves:
        var after:=exposed(hand[move.x],ends,move.y)
        best=maxi(best,-solve(other,_without(hand,move.x),after))
        if best==1: break
    return best

func ends() -> Vector2i:
    return Vector2i(line.front().x,line.back().y)

func deal(level:=-1,first:=true) -> void:
    result=RUNNING
    passed=false
    turn=first or level>=0
    last_side=-1
    puzzle=level
    age=1.
    lag=.0 if turn else .81
    missing.clear()
    if puzzle>=0:
        var layout: Array=PUZZLES[puzzle]
        line=[layout[0]]
        me=layout[1].duplicate()
        horst=layout[2].duplicate()
        chatter="Beide Hände offen. Nur ein erster Zug erzwingt den Sieg."
    else:
        var deck: Array=[]
        for a in 7:
            for b in range(a,7):
                deck.append(Vector2i(a,b))
        # Sample without replacement. Leave the other thirteen in the tin.
        for i in 15:
            var j:=rng.randi_range(i,27)
            var tile: Vector2i=deck[i]
            deck[i]=deck[j]
            deck[j]=tile
        me=deck.slice(0,7)
        horst=deck.slice(7,14)
        line=[deck[14]]
        chatter="„Wer zuerst leer ist, gewinnt. Wenn’s klemmt, zählen wir die Augen.“"
    choose(0)

func choose(i: int) -> void:
    selected=clampi(i,0,maxi(0,me.size()-1))
    side=LEFT
    if not turn or result!=RUNNING: return
    var moves:=options(me,ends())
    if moves.is_empty(): return
    for m in moves:
        if m.x==selected:
            side=m.y
            return
    selected=moves[0].x
    side=moves[0].y

func cycle(dir: int) -> void:
    var legal:=options(me,ends())
    if legal.is_empty(): return
    var idx:=legal.find(Vector2i(selected,side))
    var next:=legal[posmod(idx+dir,legal.size())]
    selected=next.x
    side=next.y

func play(move: Vector2i) -> bool:
    if result!=RUNNING: return false
    var hand:=me if turn else horst
    var before:=ends()
    var legal:=options(hand,before)
    last_from_me=turn
    if legal.is_empty():
        last_side=-1
        if passed: result=signi(pips(horst)-pips(me))
        passed=true
        if turn:
            missing[before.x]=true
            missing[before.y]=true
        chatter="Du passt. Horst ist dran." if turn else "Horst klopft zweimal. „Da kann ich nix machen.“"
    else:
        if not legal.has(move): return false
        var piece: Vector2i=hand.pop_at(move.x)
        var after:=exposed(piece,before,move.y)
        last_side=move.y
        if move.y==LEFT:
            line.push_front(Vector2i(after.x,before.x))
        else:
            line.push_back(Vector2i(before.y,after.y))
        if hand.is_empty(): result=1 if turn else -1
        passed=false
        if turn:
            chatter="„Jetzt überleg ich kurz.“"
        elif hand.size()==1:
            chatter="„Letzter Stein! Jetzt hilft nur noch ’ne Umleitung.“"
        elif piece.x==piece.y:
            chatter="„Pasch! Der liegt mir schon die ganze Zeit quer in der Tasche.“"
        else:
            chatter="Horst legt %d | %d %s an."%[piece.x,piece.y,"links" if move.y==LEFT else "rechts"]
    turn=not turn
    age=.0
    lag=.0 if turn else rng.randf_range(.62,1.04)
    choose(selected)
    return true

func reply() -> Vector2i:
    var best:=-INF
    var move:=Vector2i(-1,-1)
    var now:=ends()
    for m in options(horst,now):
        var tile: Vector2i=horst[m.x]
        var after:=exposed(tile,now,m.y)
        var hand:=_without(horst,m.x)
        var score: float
        if puzzle>=0:
            score=-solve(me,hand,after)
        else:
            # Shed high stones, keep exits and exploit the numbers on which
            # the other player knocked. No inspection of the hidden tiles.
            score=(tile.x+tile.y)*.45+rng.randf_range(-2.1,2.1)
            if tile.x==tile.y: score+=1.2
            score+=minf(options(hand,after).size(),3)*1.21
            if missing.has(after[m.y]): score+=2.6
            if missing.has(after.x) and missing.has(after.y): score+=3.8
        if score>best:
            best=score
            move=m
    return move
