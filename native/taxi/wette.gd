extends RefCounted
## An optional back-seat bet for longer fares. A red light simply freezes
## the round. The passenger pays the stake, the driver never owes money.
enum {WAITING,OFFER,RUNNING,WON,PASSED}
var state:=WAITING
var title:=""
var time:=.0
var value:=.0
var limit:=8.
var min_speed:=30
var glide:=false

func invite(id: int) -> void:
    state=OFFER
    time=12.
    glide=id%3==2
    min_speed=20 if id%3==0 else 30
    limit=48. if glide else 8.
    if glide:
        title="Zwei Euro, wenn du 48 Meter rollst, ohne Gas und Bremse. Wette gilt?"
    else:
        title="Wetten, du schaffst keine acht Sekunden zwischen %d und %d km/h? Ich setze zwei Euro."%[min_speed,min_speed+20]

func answer(accept: bool) -> void:
    state=RUNNING if accept else PASSED
    time=34.

func track(dt: float,speed: float,accel: float,gap: float) -> void:
    if state not in [OFFER,RUNNING]: return
    if gap<92.:
        state=PASSED
        return
    if absf(speed)>1. or state==OFFER: time-=dt
    if time<=.0:
        state=PASSED
        return
    if state!=RUNNING: return
    var km:=roundi(speed*3.6)
    if glide:
        if speed>2. and accel<.25 and accel> -3.8:
            value+=speed*dt
        elif speed>2. or speed< -1.:
            value=.0
    elif km>=min_speed and km<=min_speed+20:
        value+=dt
    elif absf(km)>4:
        value=.0
    if value>=limit:
        state=WON
        value=limit

func label() -> String:
    if glide: return "Ausrollen · %d / 48 m"%floori(value)
    return "%d–%d km/h · %.1f / 8 s"%[min_speed,min_speed+20,value]
