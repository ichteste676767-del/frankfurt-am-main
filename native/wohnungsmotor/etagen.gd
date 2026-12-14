extends Node3D
## Entry, lift, flat and observation terrace share one world, a single
## player and the same clock. All distances refer to the actual floor.
const Flat=preload("res://wohnung/wohnung.gd")
const Lift=preload("res://wohnungsmotor/aufzug.gd")
const Reception=preload("res://pforte/pforte.gd")
const POINT:=Flat.ORIGIN+Vector3(.0,.065,4.24)
const ROAD:=Vector3(-286.257,.022,-427.179)
const INWARD:=PI-1.067
var game
var raumklang:=preload("res://turmklang/raum.gd").new()
var flat:=Flat.new()
var lift:=Lift.new()
var hall:=Reception.new()
var space:=preload("res://wohnungsmotor/freiraum.gd").new()
var ruhe:=preload("res://ausruhen/ruhe.gd").new()
var kueche:=preload("res://genuss/kueche.gd").new()
var wardrobe:=preload("res://wohnungsmotor/ankleide.gd").new()
var stereo:=preload("res://wohnungsmotor/anlage.gd").new()
var fluegel:=preload("res://klavier/fluegel.gd").new()
var gast:=preload("res://nachtgast/besuch.gd").new()
var home:=false
var spot:=""
var active:bool:
    get: return lift.active or fluegel.active or gast.active or stereo.active or wardrobe.active or ruhe.active or kueche.active
var _warm:=false
var _near:=false
var _was_inside:=false
var _stay:=.0
var _message:=.0

func setup(owner_) -> void:
    name="Main Tower"
    game=owner_
    space.setup(game)
    wardrobe.setup(game)
    for part in [hall,flat,fluegel,gast,stereo,raumklang,ruhe,kueche]:
        add_child(part)
        part.setup(game)
    fluegel.room=flat
    add_child(lift)
    lift.setup(self)
    refresh()

func gast_lift(open:bool) -> void:
    if open and not lift.guest and gast.journey in ["initial","enter"]:
        sound("doorbell",Flat.LIFT.origin+Vector3.UP*1.6,1)
    lift.guest=open

func sound(kind:String,at:Vector3,index:=0) -> void:
    raumklang.event(kind,at,index)

func reset() -> void:
    gast.reset()
    wardrobe.reset()
    ruhe.reset()
    kueche.reset()
    stereo.reset()
    fluegel.reset()
    lift.reset()
    raumklang.reset()
    flat.leave()
    space.set_open(false)
    home=false
    _was_inside=false
    spot=""
    _stay=.0
    _message=.0

func refresh() -> void:
    if is_inside_tree() and game.player:
        tick(.0)

func _nearest() -> String:
    if not home or active or game.player.state!="foot": return ""
    var local:Vector3=game.player.global_position-Flat.ORIGIN
    var best:=""
    var nearest:=1.52
    for where in Flat.WALK:
        if where=="lift": continue
        var info:Vector3=Flat.WALK[where]
        var diff:=Vector2(info.x-local.x,info.z-local.z)
        var r:=diff.length()
        if r<nearest:
            nearest=r
            best=where
    return best

func use() -> bool:
    if active: return true
    if home and gast.key(KEY_E): return true
    if lift.choose(-1): return true
    if home:
        match spot:
            "piano":
                stereo.suspend()
                return fluegel.begin()
            "bed","bath","sofa": return ruhe.begin(spot)
            "coffee","dining": return kueche.begin(spot)
            "wardrobe": return wardrobe.begin()
            "vinyl": return stereo.begin(false)
            "telescope":
                return game.lens_scope.look(Flat.ORIGIN+Vector3(5.70,1.44,15.03),.65,1.371,-.173)
    return false

func key(k:Key) -> bool:
    if not home and not lift.active and not lift.requested(): return false
    if game.lens_scope.engaged: return false
    if ruhe.active: return ruhe.key(k)
    if kueche.active: return kueche.key(k)
    if stereo.active: return stereo.key(k)
    if wardrobe.active: return wardrobe.key(k)
    if fluegel.active: return fluegel.key(k)
    if gast.active: return gast.key(k)
    if lift.key(k): return true
    if home and gast.key(k): return true
    if k==KEY_E: return use()
    if home and k==KEY_R and spot=="vinyl": return stereo.begin(true)
    if home and k==KEY_L:
        flat.lights_on=not flat.lights_on
        sound("light",game.player.global_position+Vector3.UP*1.013,1 if flat.lights_on else 0)
        return true
    return false

func drive(dt:float,_move:Vector2) -> void:
    if lift.active:
        lift.drive(dt)
    elif stereo.active:
        stereo.drive(dt)
    elif wardrobe.active:
        wardrobe.drive(dt)
    elif gast.active:
        game.player.advance(dt,Vector3.ZERO,false,false,false,false)
        game.camera.follow(dt)

func tick(dt:float) -> void:
    hall.tick(dt)
    lift.tick(dt)
    var p:Vector3=game.player.global_position-Flat.ORIGIN
    var inside:=not lift.riding and absf(p.y)<4.4 and p.length_squared()<18.*18.
    if not _warm and lift.active and lift.goal==1:
        flat.request()
        if lift.riding:
            if not space._ready and lift._time>.39:
                space.prepare()
            elif flat.install():
                _warm=true
                fluegel.prepare()
    home=inside
    space.set_open(inside)
    if home:
        ruhe.tick(dt)
        flat.tick(dt)
        kueche.tick(dt)
        _warm=true
        if not _was_inside: _message=5.
        _stay+=dt
        _message=maxf(.0,_message-dt)
        fluegel.tick(dt)
        stereo.tick(dt)
        gast.tick(dt)
        if gast.active: gast.camera(dt)
        game.nav.district="Wohnung  ·  45. Stock"
    elif _was_inside:
        ruhe.reset()
        kueche.reset()
        wardrobe.reset()
        stereo.reset()
        fluegel.reset()
        gast.reset()
        flat.leave()
        _stay=.0
    _was_inside=inside
    raumklang.tick(dt,lift.level,lift.goal,lift.threshold,lift.opening,lift.riding,lift.speed,home)
    spot=_nearest()
    if active:
        game.prompt=""
    elif game.lens_scope.engaged:
        game.prompt="Fernrohr verlassen"
    elif home and not gast.prompt().is_empty():
        game.prompt=gast.prompt()
    elif lift.requested():
        game.prompt=lift.prompt()
    elif home:
        match spot:
            "piano": game.prompt="An den Flügel setzen"
            "bed": game.prompt="Hinlegen und Wecker stellen"
            "sofa": game.prompt="Aufs Sofa setzen"
            "bath": game.prompt="Frisch machen"
            "coffee": game.prompt="Espresso zubereiten"
            "dining": game.prompt="Zum Apfelwein setzen"
            "wardrobe": game.prompt="Garderobe öffnen"
            "telescope": game.prompt="Durchs Fernrohr schauen"
            "vinyl": game.prompt="Nadel anheben" if stereo.playing else "Platte auflegen"

func draw(d) -> void:
    if lift.active:
        var name_:String=lift.TITLE[lift.goal]
        if lift.goal!=0: name_+="  ·  %d. Stock"%lift.NUMBER[lift.goal]
        var base:=roundf(d.size.y*.91)
        var hint:="1   Empfang      2   Wohnung      3   Aussicht      Esc   Aussteigen"
        if lift.riding:
            hint="C   Blick wechseln      Leertaste   Schneller" if lift._rate==1. else "C   Blick wechseln"
        if lift.phase>=lift.Phase.OPEN: hint=""
        var width:=ceilf(maxf(d.width(hint,14),d.width(name_,19,true))*.5)+24.
        var box:=Rect2(roundf(d.size.x*.5)-width,base-29.,width*2.,46. if hint.is_empty() else 70.)
        d.draw_rect(box,Color("100e0bea"))
        d.draw_rect(Rect2(box.position,Vector2(box.size.x,1.)),Color("cbab72"))
        d.center(name_,base,19,Color("ffedc8"),true)
        if not hint.is_empty(): d.center(hint,base+24.,14,Color("fff9ed"))
    elif fluegel.active: fluegel.draw(d)
    elif wardrobe.active: wardrobe.draw(d)
    elif ruhe.active: ruhe.draw(d)
    elif kueche.active: kueche.draw(d)
    elif home:
        stereo.draw(d)
        if gast.active or gast.invited(): gast.draw(d)

