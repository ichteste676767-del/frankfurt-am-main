extends Node3D
## Repeatable jobs, with one active objective shared by the world and the map.
const Profile=preload("res://play/profil.gd")
const JOBS := [
    ["Börsenstart","Bring den Banker vor Börsenöffnung zum Rathenauplatz.", 24000],
    ["Der goldene Bembel","Hol Babbas Bembel zurück und häng die Polizei ab.", 50000],
    ["Sieben für die Grie Soß","Sammle für Oma sieben Kräuter auf der Zeil.", 20000],
    ["Kalles Nachtgeschäft","Tanz eine gute Runde im Cabaret Rouge.", 16000],
    ["Scheidungswalzer","Gleis 12 · Hilf Hedi und Egon beim Entheiraten.  M → Z → Enter", 26000],
]
const Waltz=preload("res://nachtzug/zug.gd")
const WALTZ:=4
const ROUTE := [
    Vector3(105.,0.,-629.12), Vector3(42.,0.,-634.98),
    Vector3(30.8,0.,-599.2), Vector3(25.,0.,-567.)
]
const HERBS := ["Borretsch","Kerbel","Kresse","Petersilie","Pimpinelle","Sauerampfer","Schnittlauch"]
const HERB_SPOTS := [
    Vector3(271.,.16,-620.), Vector3(291.,.16,-620.), Vector3(311.,.16,-620.),
    Vector3(331.,.16,-620.), Vector3(351.,.16,-620.), Vector3(371.,.16,-620.),
    Vector3(391.,.16,-620.)
]
const BEMBEL := Vector3(398.,.18,-620.)
const Human=preload("res://humans/human.gd")
const SAVE := "user://nachtleben.cfg"

var game
var done: Array = []
var selected := 0
var active := -1
var stage := 0
var timer := -1.
var target := Vector3.INF
var objective := ""
var _marker: MeshInstance3D
var _jug: Node3D
var _contact: Human
var _contact_role:=""
var _save_wait := -1.
var vinyl: Dictionary={}
var walzer: Waltz
var _bow: Waltz
var finales:=0
var melody: Array[int]=[]
var _intro := 1.8
var _clock := 0.

func setup(owner_node) -> void:
    game=owner_node
    var beam:=CylinderMesh.new()
    beam.top_radius=.35
    beam.bottom_radius=1.35
    beam.height=.064
    _marker=MeshInstance3D.new()
    _marker.mesh=beam
    _marker.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    _marker.material_override=_material(Color("55bde2"),true)
    add_child(_marker)
    _marker.hide()
    _jug=Node3D.new()
    add_child(_jug)
    _build_jug()
    _jug.hide()
    if not game.manual:
        var file:=Profile.read(SAVE)
        if file:
            _restore(file)

func _restore(file: ConfigFile) -> void:
    game.cash=clampi(int(Profile.number(file,"profil","geld",game.cash)),0,99999999)
    var records: Variant=file.get_value("profil","platten",{})
    if records is Dictionary:
        vinyl=records
    _read_waltz(file.get_value("profil","walzer",{}))
    var jobs: Variant=file.get_value("profil","erledigt",[])
    if jobs is Array:
        for id in jobs:
            if id is int and id>=0 and id<JOBS.size() and id not in done:
                done.append(id)

func _read_waltz(data: Variant) -> void:
    if not data is Dictionary: return
    if data.get("ende") is int and data.ende in range(1,16): finales=data.ende
    var notes: Variant=data.get("takt")
    if notes is Array and notes.size()==3:
        for note in notes:
            if not note is int or note<0 or note>=Waltz.Music.NOTES.size(): return
        melody.assign(notes)

func _material(color: Color, glow:=false) -> StandardMaterial3D:
    var mat:=StandardMaterial3D.new()
    mat.albedo_color=color
    mat.metallic=.67 if not glow else .15
    mat.roughness=.28
    if glow:
        mat.emission_enabled=true
        mat.emission=color
        mat.emission_energy_multiplier=1.35
    return mat

func _build_jug() -> void:
    var brass:=_material(Color("ecc364"))
    for part in [[.08,.14,.08,.07],[.15,.12,.16,.17],[.145,.17,.14,.32],[.105,.145,.12,.44],[.12,.10,.045,.51]]:
        var segment:=CylinderMesh.new()
        segment.top_radius=part[0]
        segment.bottom_radius=part[1]
        segment.height=part[2]
        var node:=MeshInstance3D.new()
        node.mesh=segment
        node.material_override=brass
        node.position.y=part[3]
        _jug.add_child(node)
    var loop:=TorusMesh.new()
    loop.inner_radius=.068
    loop.outer_radius=.109
    var handle:=MeshInstance3D.new()
    handle.mesh=loop
    handle.material_override=brass
    handle.position=Vector3(.158,.322,0.)
    handle.rotation.x=PI*.5
    _jug.add_child(handle)

func _story_person(dt: float) -> void:
    var role: String=""
    var position_: Vector3=target
    if active==1 and stage==0:
        role="leder"
        position_+=Vector3(1.37,0.,-.48)
    elif active==1 and stage==2:
        role="brille"
        position_+=Vector3(.88,0.,.78)
    if role=="" or game.club.in_club or distance()>34.:
        if is_instance_valid(_contact):
            _contact.hide()
        return
    if not is_instance_valid(_contact) or _contact_role!=role:
        if is_instance_valid(_contact):
            _contact.queue_free()
        _contact=Human.new()
        _contact_role=role
        add_child(_contact)
        _contact.setup(role,1,1.53)
        _contact.play("arms_crossed" if role=="leder" else "stand",.18)
    var eye: Vector3=game.player.global_position+Vector3.UP*1.63
    _contact.global_position=position_
    _contact.rotation.y=atan2(eye.x-position_.x,eye.z-position_.z)
    _contact.attention=eye
    _contact.speak=.65 if game.funk.busy() and distance()<5. else .0
    _contact.advance(dt)
    _contact.show()

func changed() -> void:
    if _save_wait<0.:
        _save_wait=1.2

func _profile() -> ConfigFile:
    var file:=ConfigFile.new()
    file.set_value("profil","geld",game.cash)
    file.set_value("profil","erledigt",done)
    file.set_value("profil","platten",vinyl)
    if finales:
        file.set_value("profil","walzer",{"ende":finales,"takt":melody})
    return file

func save() -> void:
    if game.manual or _save_wait<0.:
        return
    if Profile.store(_profile(),SAVE)==OK:
        _save_wait=-1.
    else:
        _save_wait=5.

func _goal(point: Vector3, words: String) -> void:
    target=point
    objective=words
    _jug.visible=active==1 and stage==0
    if _jug.visible:
        _jug.position=BEMBEL

func order(id: int) -> void:
    if id<0 or id>=JOBS.size():
        return
    if active>=0 and active!=id:
        game.hud.notice("Erst den laufenden Auftrag abbrechen.")
        return
    if active==id:
        return
    if _bow:
        _bow.close()
        _bow=null
    active=id
    selected=id
    stage=0
    timer=-1.
    match id:
        0:
            _goal(game.nav.point(10),"Zum Wagen an der Biebergasse")
            if game.fahren.active:
                _start_drive()
            else:
                game.say_line("m3_1",3)
        1:
            _goal(BEMBEL,"Den goldenen Bembel holen")
            game.say_line("m1_1",3)
            game.say_line("m1_3",3)
        2:
            _goal(HERB_SPOTS[0],"Zur Zeil · Borretsch einsammeln")
            game.say_line("m2_1",3)
        3:
            _goal(game.nav.point(9),"Ins Cabaret Rouge")
            game.say_line("kalle_1",3)
        WALTZ:
            walzer=Waltz.new()
            add_child(walzer)
            walzer.setup(self)

func cancel(words: String="Auftrag abgebrochen") -> void:
    if active<0:
        return
    if walzer:
        walzer.close()
        walzer=null
    active=-1
    objective=""
    target=Vector3.INF
    timer=-1.
    _marker.hide()
    _jug.hide()
    if is_instance_valid(_contact):
        _contact.hide()
    game.hud.notice(words,2.7)

func travel() -> bool:
    if active==0 and stage>0 or active==2 and stage>0 or active==1 and stage==1:
        game.hud.notice("Schnellreise nach dieser Etappe verfügbar.",2.7)
        return false
    return true

func distance() -> float:
    return _distance(game.player.global_position,target) if target.is_finite() else INF

func _distance(a: Vector3,b: Vector3) -> float:
    return Vector2(a.x-b.x,a.z-b.z).length() if absf(a.y-b.y)<12. else INF

func _finish(line: String, more: String="") -> void:
    var id:=active
    if id not in done:
        done.append(id)
        # A capped wallet can accept no money, but the job still counts.
        changed()
    cancel("Auftrag erledigt")
    game.earn(JOBS[id][2],JOBS[id][0]+" erledigt")
    if line!="":
        game.say_line(line,4)
    if more!="":
        game.say_line(more,4)

func dance_won(_hits: int) -> void:
    if active==3 and game.club.in_club:
        _finish("kalle_2")

func use() -> bool:
    if active==WALTZ and walzer:
        return walzer.use()
    if active!=1 or game.fahren.active or game.player.state!="foot" or distance()>2.9:
        return false
    if stage==0:
        stage=1
        game.ordnung.raise_heat(34.)
        game.say_line("m1_6",3)
        _goal(Vector3.INF,"Mit dem Bembel die Polizei abschütteln")
        game.hud.notice("Bembel eingesteckt")
        return true
    if stage==2:
        _finish("m1_9","m1_10" if game.player.subject=="kaan" else "")
        return true
    return false

func _start_drive() -> void:
    stage=1
    timer=62.
    _goal(ROUTE[0],"Biebergasse · Kontrollpunkt 1/4")
    game.say_line("m3_4",3)

func tick(dt: float) -> void:
    if game.screen!="play":
        return
    _clock+=dt
    if _save_wait>0.:
        _save_wait-=dt
        if _save_wait<=0.:
            _save_wait=0.
            save()
    if _intro>0. and not game.manual:
        _intro-=dt
        # The greeting belongs to the opening street scene only. In a
        # carriage the passenger should hear the arrival announcement.
        if _intro<=0. and active<0 and not game.sprueche.active and not game.funk.busy() \
                and game.player.state=="foot" and not game.club.in_club and not game.hbf.inside:
            var nearby: Array=game.leben.nearby(game.player.global_position,4.7)
            if not nearby.is_empty():
                game.funk.say("pm_1",1,nearby[0])
    if _bow and not _bow.epilogue(dt):
        _bow.close()
        _bow=null
    if active<0:
        return
    _story_person(dt)
    if timer>=0.:
        timer-=dt
        if timer<=0.:
            if active==2:
                game.say_line("m2_5",4)
            cancel("Zeit abgelaufen · N zum Wiederholen")
            return
    if game.club.in_club:
        _marker.hide()
        if active==3:
            target=Vector3.INF
            objective="Mit G starten. Im Takt mindestens 8 Treffer."
        return
    if active==3 and not target.is_finite():
        _goal(game.nav.point(9),"Ins Cabaret Rouge")
    match active:
        0:
            if stage==0 and game.fahren.active:
                _start_drive()
            elif stage>0 and game.fahren.active and _distance(game.fahren.car.position,target)<10.5:
                if stage==ROUTE.size():
                    _finish("m3_8","m3_10")
                    return
                stage+=1
                game.funk.sound("checkpoint")
                _goal(ROUTE[stage-1],"Zum Rathenauplatz · Kontrollpunkt %d/4"%stage)
                if stage==3:
                    game.say_line("m3_7",3)
        1:
            if stage==1 and game.ordnung.heat<=0.:
                stage=2
                _goal(game.nav.point(4),"Zu Babba an der Hauptwache")
            if stage!=1 and not game.fahren.active and distance()<2.9:
                game.prompt="Bembel nehmen" if stage==0 else "Babba den Bembel geben"
        2:
            if not game.fahren.active and distance()<3.35:
                if stage==0:
                    timer=53.
                    game.say_line("m2_2",3)
                game.funk.sound("checkpoint")
                stage+=1
                if stage==HERB_SPOTS.size():
                    _finish("m2_4")
                    return
                game.hud.notice("%s  ·  %d/7 Kräuter"%[HERBS[stage-1],stage],1.3)
                _goal(HERB_SPOTS[stage],"Sammle %s · %d/7"%[HERBS[stage],stage])
        WALTZ:
            walzer.tick(dt)
            if walzer.result:
                finales|=walzer.result
                melody.assign(walzer.music.motif)
                changed()
                _bow=walzer
                walzer=null
                _finish("")
                return
    # The moving guide already wears a red rosette. Keep the HUD diamond
    # but leave her suitcase, feet and percussion visible.
    _marker.visible=active!=WALTZ and target.is_finite() and distance()<180.
    if _marker.visible:
        var size:=3.5 if active==0 and stage>0 else 1.15
        _marker.position=target+Vector3.UP*(.24+.09*sin(_clock*4.))
        _marker.scale=Vector3(size,1.+.45*sin(_clock*4.),size)
    if _jug.visible:
        _jug.rotation.y=_clock*.84
