extends RefCounted
## Keep a session notebook separate from the existing save format.
const Book=preload("res://taxi/funkbuch.gd")
var completed:=0
var gross:=0
var tips:=0
var driven:=.0
var diary: Array[Dictionary]=[]
var spread:=-1
var streak:=0
var best:=0
var book:={}
var round_:=[]
var last:=-1
var _rng:=RandomNumberGenerator.new()

func _init() -> void:
    _rng.randomize()

func close(id: int,answer: int,meter) -> void:
    completed+=1
    gross+=meter.total()
    tips+=meter.tip
    driven+=meter.metres
    diary.push_front({"id":id,"answer":answer,"fare":meter.fare,"tip":meter.tip,
        "stars":meter.stars,"bonus":meter.bonus,"metres":roundi(meter.metres),
        "seconds":roundi(meter.seconds),"wish":meter.wish_done})
    if diary.size()>24: diary.pop_back()
    streak=streak+1 if meter.stars>=4 else 0
    best=maxi(best,streak)
    book[id]=answer
    if id<Book.PUBLIC: round_.append(id)
    last=id
    if round_.size()>=Book.PUBLIC: round_.clear()

func page(k: Key) -> bool:
    if k==KEY_B:
        spread=0 if spread<0 else -1
        return true
    if spread<0: return false
    if k in [KEY_1,KEY_2]:
        if not diary.is_empty():
            spread=wrapi(spread+(-1 if k==KEY_1 else 1),0,diary.size())
        return true
    if k in [KEY_G,KEY_3,KEY_F,KEY_V,KEY_C]:
        spread=-1
    return false

func _pool(p: Vector2,f: Vector2,except: int,excluded: Array) -> Array:
    var list:=[]
    for i in Book.PUBLIC:
        if i==except or i in excluded: continue
        var delta: Vector2=Book.FARES[i].at-p
        var d:=delta.length()
        if d<202. or d>4100.: continue
        # Prefer rides into the street ahead. Leave room for a different
        # long or cross-river call even before this deck is exhausted.
        var weight:=d*(1.17-.33*f.dot(delta.normalized()))*_rng.randf_range(.79,1.31)
        list.append([weight,i])
    list.sort_custom(func(a,b): return a[0]<b[0])
    return list

func offers(car,at_rank: bool) -> Array[int]:
    var p:=Vector2(car.position.x,car.position.z)
    var f:=Vector2(car.forward.x,car.forward.z)
    var choices:=_pool(p,f,last,round_)
    if choices.size()<2:
        for alt in _pool(p,f,last,[]):
            if alt[1] in round_: choices.append(alt)
    if choices.size()<2: return []
    var first: int=choices[0][1]
    var second: int=choices[_rng.randi_range(1,mini(6,choices.size()-1))][1]
    if at_rank and completed==0:
        first=0
        second=1
    elif last in [0,1] and p.distance_to(Book.FARES[last].at)<19. and last+1 not in round_:
        first=last+1
    if second==first:
        for row in choices:
            if row[1]!=first:
                second=row[1]
                break
    var pair: Array[int]=[first,second]
    if completed>=3:
        for i in range(Book.PUBLIC,Book.FARES.size()):
            var parent: int=Book.FARES[i]["from"]
            if parent in book and i not in book:
                pair.append(i)
                break
    return pair

func pickup(here: Vector3,forward: Vector3,except: int) -> int:
    var available:=_pool(Vector2(here.x,here.z),Vector2(forward.x,forward.z),except,[])
    for row in available:
        if Book.point(row[1]).distance_to(Book.point(except))>265.:
            return row[1]
    return -1
