extends RefCounted
## Reactions run on the street's fixed tick. Only Ordnung can charge a fine,
## clear a pursuit, move the player or actually complete an arrest.
const Person=preload("res://street/leben_person.gd")
const Response=preload("res://play/nachtleben_folgen_pose.gd")
const ExpressionLayer=preload("res://play/nachtleben_folgen_mimik.gd")
const Surrender=preload("res://play/nachtleben_folgen_haende.gd")
var _props:=preload("res://play/nachtleben_folgen_fundsachen.gd").new()
var _witnesses:=preload("res://play/nachtleben_folgen_zeugen.gd").new()
var _seen: Dictionary={}
var _hands: Surrender
var game
var _contact:=.0
var _custody:=.0
var _pending:=false
var _chase_time:=.0
var _warned:=false
var _call_wait:=.0
var _in_car:=false

func setup(app) -> void:
    if not ("streit" in app and "jagd" in app and "leben" in app):
        return
    game=app
    app.departing.connect(_leave)

func _leave() -> void:
    # _reset_player clears contact before travel. Distinguish that transition
    # from a map jump (heat retained) and recovery after a knockout.
    var police=game.ordnung
    _pending=_contact>.88 and police.heat<=.0 and police._recover>0.
    _custody=.0
    _clear_chase()
    _witnesses.clear()
    _props.clear()
    _seen.clear()

func _clear_chase() -> void:
    if _hands:
        _hands.weight=.0
        _hands=null
    _contact=.0
    _chase_time=.0
    _warned=false
    _call_wait=.0
    _in_car=false

# The two collections overlap for ordinary knockdowns. Fatal falls have
# no recovery track, while a stumble is never in the landing collection.
func _observe(p: Person) -> void:
    if not is_instance_valid(p) or p.is_queued_for_deletion() or p._event not in ["stumble","knockdown"]:
        return
    var key:=p.get_instance_id()
    if _seen.has(key) and _seen[key].stamp==p.avatar._fade_start and _seen[key].clip==p._event:
        return
    _seen[key]={"actor":p,"stamp":p.avatar._fade_start,"clip":p._event}
    p.avatar.impact_pose=Response.new(p,game.player.global_position)
    var face:=p.get_node_or_null("FolgenMimik")
    if face and face.is_queued_for_deletion():
        p.remove_child(face)
        face=null
    if not face:
        face=ExpressionLayer.new()
        face.name="FolgenMimik"
        face.actor=p
        p.add_child(face)
    face.since=p.avatar.clock
    face.landing=maxf(.31/p.avatar.rate,p._air_time)
    if p.down:
        _props.release(game.leben,p)
    _witnesses.notice(game,p)

func _impacts() -> void:
    var street=game.streit
    if not _seen.is_empty():
        for key in _seen.keys():
            var p: Variant=_seen[key].actor
            if not is_instance_valid(p) or p.is_queued_for_deletion() or p._event!=_seen[key].clip or \
                not (street._falling.has(p.uid) or street._reactions.has(p.uid)):
                _seen.erase(key)
    if not street._falling.is_empty():
        for p in street._falling.values():
            if is_instance_valid(p):
                _observe(p)
    if not street._reactions.is_empty():
        for reaction in street._reactions.values():
            if is_instance_valid(reaction.actor):
                _observe(reaction.actor)

func _gesture(dt: float) -> void:
    var player=game.player
    if player.state!="foot" or player.avatar.clip!="stand" or player.social_lock>.0:
        if _hands:
            _hands.weight=.0
        _hands=null
        return
    var avatar=player.avatar
    if avatar.stage_prop and avatar.stage_prop.selected>=0:
        if _hands:
            _hands.weight=.0
            _hands=null
        return
    if avatar.impact_pose!=_hands:
        _hands=null
    if _contact>.37 and not avatar.impact_pose and avatar.model.clips.has("hands_up"):
        _hands=Surrender.new(avatar)
        avatar.impact_pose=_hands
    if not _hands:
        return
    _hands.weight=move_toward(_hands.weight,smoothstep(.35,.54,_contact),dt*3.1)
    if _hands.weight>.5:
        for p in game.ordnung.remotes:
            if not p.busy and p.distance<1.75:
                p._swing_wait=maxf(.32,p._swing_wait)

func _pursuit(dt: float) -> void:
    var police=game.ordnung
    if police.heat<=.0:
        _clear_chase()
        return
    _custody=.0
    _chase_time+=dt
    _contact=police.arrest_progress()
    if _contact>.0 or _hands:
        _gesture(dt)
    var driving: bool=game.fahren.active
    if _in_car!=driving:
        _in_car=driving
        _warned=false
    _call_wait-=dt
    if _warned or _call_wait>.0 or _chase_time<1.6 or _contact>.57:
        return
    _call_wait=.23
    if game.funk.time_left("cop_2" if driving else "cop_10")>.0:
        _warned=true
        return
    if game.funk.busy() or game.hud._caption_left>.0:
        return
    if _contact>.04:
        _warned=game.say_line("cop_6" if driving else "cop_3",2)
    elif driving and game.jagd.distance()<22.:
        _warned=game.say_line("cop_2",2)
    elif not driving:
        for p: Person in police.remotes:
            if not p.busy and p.distance<9. and p._visible_player(game.player.global_position):
                _warned=game.say_line("cop_10" if p.avatar.model.info.female else "cop_7",2)
                break

func tick(dt: float) -> void:
    if not game or dt<=.0 or game.screen!="play" or game.club.in_club:
        return
    _custody=maxf(.0,_custody-dt)
    if _pending:
        _pending=false
        if game.funk.time_left("cop_12")>.0:
            _custody=2.6
    _impacts()
    _pursuit(dt)
    _witnesses.tick(game,dt)
    _props.tick(dt)

func draw_overlay(d) -> void:
    if not game or game.hide_hud or game.screen!="play" or game.club.in_club:
        return
    var grab: float=game.ordnung.arrest_progress()
    if grab<=.0 and _custody<=.0:
        return
    var held:=_custody>.0
    var alpha:=smoothstep(.0,.42,_custody) if held else smoothstep(.0,.15,grab)
    var ink:=Color("ecbd87") if held else Color("afccff")
    ink.a=alpha
    var y: float=d.size.y*.045+52.
    # The standard notice just below already says "Festgenommen" and the fine.
    d.center("HAUPTWACHE" if held else "FESTNAHME",y,20,ink,true,true)
    if not held:
        var start:=Vector2(d.size.x*.5-74.,y+10.)
        d.draw_rect(Rect2(start,Vector2(148.,3.)),Color(d.INK,.78*alpha))
        d.draw_rect(Rect2(start,Vector2(148.*grab,3.)),ink)
