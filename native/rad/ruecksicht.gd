extends RefCounted
## A bell carries past the first walker. People who can clear the path
## keep their usual route and look back instead of leaving the crowd.
const Person = preload("res://street/leben_person.gd")
var _echo:=.0
var _response:=.0
var _cooldown:=.0
var _count:=0
var called:=0
var touches:=0

func ring(game,point:Vector3,speed:float) -> void:
    var dir:Vector3=game.player.forward()
    var right:=dir.cross(Vector3.UP)
    if _echo<=.0:
        _count=0
    _count+=1
    _echo=1.94
    var radius:=clampf(4.35+speed*.89,4.35,12.41)
    for p:Person in game.leben.nearby(point,radius):
        if p.busy or p.down or p.flee_time>.0 or p.eliminated: continue
        var v:=p.global_position-point
        var a:=v.dot(dir)
        var side:=v.dot(right)
        if a<-.61 or (absf(side)>2.94 and a>3.1): continue
        if not game.leben.ways.clear(p.pos,Vector2(point.x,point.z),1): continue
        p.interest_at=Vector2(point.x,point.z)
        p.interest=.64+.11*(p.uid%5)
        p.next_look=p.interest+.33
        called+=1
        var risk:=a<maxf(2.34,speed*.87) and a>.0 and absf(side)<1.
        if risk and speed>3.9:
            p.flee(point-right*(1. if side>.0 else -1.)*(2.3+a),.48+.034*a)
        elif _response<=.0 and absf(side)<2.78 and a>-.1 and a<4.2:
            if _count>1 and not game.funk.busy() and speed<3.:
                if game.say_line("nb_auto_w2" if p.avatar.model.info.female else "nb_auto_m2",1):
                    _response=6.9
            elif speed<.7 and not risk and p.rest>.12:
                p.react("nod",.93,point)
                _response=1.99

func tick(game,dt:float,drive) -> void:
    _response=maxf(.0,_response-dt)
    _echo=maxf(.0,_echo-dt)
    _cooldown=maxf(.0,_cooldown-dt)
    if _cooldown>.0 or not drive.struck is Person: return
    var p:Person=drive.struck
    if not is_instance_valid(p) or p.down or p.busy or p.eliminated: return
    _cooldown=.66
    touches+=1
    var dir:Vector3=game.player.forward()
    var v:Vector3=(p.global_position-game.player.global_position).normalized()
    p.car_reaction(dir.lerp(v,.72).normalized(),minf(drive.intensity,8.5),false)
    if _response<=.0 and drive.intensity>3.7 and not game.funk.busy():
        game.say_line("nb_auto_w2" if p.avatar.model.info.female else "nb_auto_m2",1)
        _response=3.8
