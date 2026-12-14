extends Node3D
## The turntable plays the same masters and the same personalised stem
## decisions as the copies bought at Nadelsteg in the Kaiserpassage.
const Flat=preload("res://wohnung/wohnung.gd")
const PRESSINGS:=[15,24,0]
const DESK:=Flat.ORIGIN+Vector3(4.38,.0,3.535)

class Hand extends "res://play/handgriff.gd":
    func _records(_shop) -> void:
        # The switch and the tone arm are separate. One fingertip on
        # the brass key, the other hand guarding the moving needle.
        _reach(left,Vector3(-.2,1.036,-.465),Vector3(.1,-.38,-1.),Vector3.DOWN,.06,6)
        _reach(right,Vector3(.117,1.10,-.432),Vector3(-.45,-.35,-1.),Vector3.DOWN,.21,6)

var hand:=Hand.new()
var game
var room
var store
var active:=false
var playing:=false
var track:=-1
var _wanted:=-1
var _drop:=false
var _time:=.0
var _release:=.0
var _notice:=.0
var _last:=-1
var _cover:MeshInstance3D
var _jacket:=StandardMaterial3D.new()
var _memo:=-1
var _back:=false
var _age:=.0

func setup(app) -> void:
    game=app
    room=app.wohnung.flat
    store=app.kaiser.vinyl
    name="Plattenfach"
    global_position=Flat.ORIGIN

func _show_cover() -> void:
    if DisplayServer.get_name()=="headless" or _last==track or track<0: return
    if not _cover:
        _cover=MeshInstance3D.new()
        _cover.name="Jetzt läuft"
        var q:=QuadMesh.new()
        q.size=Vector2.ONE*.342
        _cover.mesh=q
        _cover.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
        _cover.position=Vector3(3.51,1.143,2.846)
        _cover.rotation.x=-.239
        _jacket.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
        _jacket.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
        _jacket.albedo_color=Color("f6dcbe")
        _cover.material_override=_jacket
        add_child(_cover)
    _jacket.albedo_texture=store.crate.jacket(track)
    _last=track

func _list() -> Array[int]:
    var a:Array[int]=store.crate.tape.duplicate()
    for i in PRESSINGS:
        if i not in a: a.append(i)
    return a

func _preferred() -> int:
    var current:int=store.crate.current
    if current<0:
        return 15 if game.city.weather.rain>.21 else (24 if game.city.weather.daylight>.4 else 0)
    return current

func _load(id:int) -> void:
    track=id
    _show_cover()
    _notice=3.96

func next() -> int:
    var choices:=_list()
    return choices[(choices.find(track)+1)%choices.size()]

func begin(change:bool) -> bool:
    if active or game.player.state!="foot": return false
    _time=.0
    _release=-1.
    _drop=false
    active=true
    _wanted=next() if change else (-1 if playing else track)
    if _wanted<0 and not playing: _wanted=_preferred()
    if game.streit.selected!=game.streit.HANDS: game.streit.stow()
    hand.begin(game.player,"vinyl_browse",{"yaw":PI,"point":DESK})
    return true

func _play() -> void:
    if _wanted>=0:
        _load(_wanted)
        store.worn=false
    playing=_wanted>=0
    room.record_playing=playing
    if store: store.audio.noise("taste",game.volume,.94 if playing else 1.12)
    if not playing: _notice=.0
    _drop=true
    _release=.0

func key(k:Key) -> bool:
    if not active or k in [KEY_F3,KEY_F11]: return false
    if k==KEY_ESCAPE: _release=.24
    return true

func drive(dt:float) -> void:
    _time+=dt
    hand.walk(game.player,dt)
    hand.step(game.player,dt,Vector2.ZERO,_release<.0,null)
    if hand.weight>.99 and not _drop and _release<.0: _play()
    game.camera.follow(dt)
    if _release>=.0:
        _release+=dt
    if _time>3.64 or _release>.536:
        active=false
        hand.clear()

func amplitude() -> float:
    var p:Vector3=game.player.global_position-Flat.ORIGIN
    var distance:=p.distance_to(Flat.SPOTS.vinyl)
    var wall:=p.x< -3. and p.z<2.58
    var intimate:bool=game.wohnung.gast.active
    return lerpf(.55,.225,smoothstep(2.,16.,distance))*(.294 if wall else (.418 if intimate else 1.))

func finished() -> void:
    _load(next())

func suspend() -> void:
    if not store or not room: return
    if store.worn:
        _back=true
        store.worn=false
    if playing:
        playing=false
        room.record_playing=false
        _notice=.0

func tick(dt:float) -> void:
    if not store: return
    _notice=maxf(0.,_notice-dt)
    if _memo!=store.crate.current or track<0:
        _memo=store.crate.current
        if not playing:
            track=_preferred()
            _show_cover()
    visible=true
    if playing and store.worn:
        playing=false
        room.record_playing=false
        _notice=.0
    if _back and not game.wohnung.fluegel.active:
        _back=false
        store.worn=true
    if playing and not room.record_playing: playing=false

func reset() -> void:
    if _back and store: store.worn=true
    _back=false
    visible=false
    hand.clear()
    active=false
    playing=false
    _notice=.0
    if room: room.record_playing=false

func draw(d) -> void:
    if not playing or _notice<=.0 or not store: return
    if game.wohnung.gast.active or game.wohnung.fluegel.active or game.wohnung.lift.active: return
    var cover:Texture2D=store.crate.jacket(track)
    var row:Dictionary=store.crate.releases[track]
    var line:String=row.title
    var artist:String=row.artist
    if store.crate.cuts.has(track) and store.crate.cuts[track]!=store.crate.FULL: artist+="   /   Dein Mix"
    var w:=maxf(d.width(line,17,true),d.width(artist,14,false))
    var p:=Vector2(d.size.x*.026,d.size.y*.05).round()
    var a:=smoothstep(.0,.37,_notice)
    d.draw_rect(Rect2(p,Vector2(w+105.,82.)),Color(.015,.048,.045,.926*a))
    d.draw_texture_rect(cover,Rect2(p+Vector2(7.,7.),Vector2(68.,68.)),false,Color(1.,1.,1.,a))
    d.words(line,p+Vector2(86.,35.),17,Color(.99,.88,.68,a),true)
    d.words(artist,p+Vector2(86.,57.),14,Color(.86,.91,.89,a))

