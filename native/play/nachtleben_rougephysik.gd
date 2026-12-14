extends RefCounted
## An den vorhandenen 120-Hz-Schritt der Revue anschließen. Bühne und Loge
## haben eigene Posen, auch wenn sie dasselbe Kostüm-Mesh verwenden.
const Dancer=preload("res://club/tanz.gd")
const Wardrobe=preload("res://play/nachtleben_rougephysik_kostuem.gd")
const Solo=preload("res://play/nachtleben_rougephysik_solo.gd")

static func setup(club) -> void:
    if not club or not "dancers" in club:
        return
    for dancer in club.dancers:
        _fit(dancer)
    if "salon" in club and club.salon:
        for artist in club.salon.cast:
            _fit(club.salon.cast[artist],artist)

static func _fit(dancer: Dancer,artist:=-1) -> void:
    if dancer.springs[0] is Support:
        return
    var solo:=artist>=0
    Wardrobe.dress(dancer,solo)
    for i in 4:
        dancer.springs[i]=Support.new(dancer,i,solo)
    if solo:
        Solo.arrange(dancer,artist)
        # Auch die versetzten Startposen von Amara und Jade neu verankern.
        dancer.seek(dancer.elapsed)

class Support extends "res://club/feder.gd":
    var dancer: Dancer
    var joint: int
    var direction: float
    var frequency: Vector3
    var travel: Vector3
    var previous_local:=Basis.IDENTITY
    var following:=Vector3.ZERO

    func _init(actor: Dancer,i: int,solo: bool) -> void:
        var base:=actor.springs[i]
        var front:=i<2
        super(base.omega/TAU,base.damping*.89,base.limit,base.response)
        dancer=actor
        joint=actor.anchors[i]
        direction=1. if front else -1.
        # Kostümspezifische Grundwerte beibehalten, die Achsen unterschiedlich
        # führen. Aus der Nähe in der Loge genügt ein etwas weicherer Impuls.
        frequency=omega*(Vector3(.86,.95,.97) if front else Vector3(.89,.94,1.))
        response*=Vector3(1.47,1.34,1.59 if front else 1.49)*(.94 if solo else 1.)
        travel=limit*Vector3(.96,.72 if front else .76,.94)
        reset(base.anchor)

    func reset(point: Vector3) -> void:
        super.reset(point)
        following=Vector3.ZERO
        previous_local=Basis.IDENTITY

    # Gleicher Zeitpunkt wie tanz._anchor_point. Die angezeigte Pose kann
    # mehrere Integrationsschritte zurückliegen oder schon interpoliert sein.
    func _frame() -> Basis:
        var f:=dancer.elapsed*dancer.frames/dancer.duration
        var a:=floori(f)
        var l:=dancer.rotations[a*dancer.count+joint]
        var r:=dancer.rotations[((a+1)%dancer.frames)*dancer.count+joint]
        var q:=l.lerp(-r if l.dot(r)<0. else r,f-a).normalized()
        return Basis(Quaternion(q.x,q.y,q.z,q.w))*dancer.inverse[joint].basis

    func integrate(point: Vector3,h: float) -> void:
        if h<=.0:
            return
        if not anchor.is_finite() or anchor.distance_squared_to(point)>.09 or h>.1:
            reset(point)
            return
        var next:=(point-anchor)/h
        anchor=point
        if initial:
            velocity=next
            initial=false
        # Die Winkel der Aufnahme sind nur stückweise interpoliert. Kurze
        # Knicke vor dem Ableiten glätten, lange Schwünge passieren lassen.
        var filtered:=velocity.lerp(next,1.-exp(-h*44.))
        var acceleration:=((filtered-velocity)/h).limit_length(52.)
        velocity=filtered
        # Trägheit im Bühnenraum, Zug und Dämpfung in den Achsen der
        # drehenden Figur. Seitlicher Schwung läuft der Hebung etwas nach.
        var frame:=_frame()
        var local:=frame.transposed()
        var stretch:=local*offset
        var strain:=minf(2.,stretch.length_squared()/(limit*limit))
        var w:=frequency
        # Kompression zum Körper hin trifft früher auf Widerstand.
        w.z*=1.+.42*smoothstep(.0,.6,-stretch.z*direction/limit)
        var restoring:=w*w*(1.+strain*.48)*stretch
        # Bei einer Drehung zählt die Bewegung relativ zum mitgeführten Stoff.
        var slip:=local*speed+(stretch-previous_local*offset)/h
        previous_local=local
        var drag:=2.*w*damping*(1.+strain*.52)*slip
        speed-=frame*((local*acceleration)*response+restoring+drag)*h
        offset+=speed*h
        # Zwischen Saum und Bund steht weniger Platz als quer zur Naht
        # zur Verfügung. Am Ende des Wegs weich in die Begrenzung laufen.
        var r:=((local*offset)/travel).length()
        var soft:=offset*(tanh(r)/r if r>.00001 else 1.)
        var before:=output
        output=following
        following=output.lerp(soft,1.-exp(-h*48.))
        output_rate=(following-before)/(2.*h)

    # Ein fester Schritt Nachlauf liefert auf beiden Seiten des Bildzeitpunkts
    # bekannte Werte. Die mittlere Steigung hält auch 144-Hz-Bilder rund.
    func sample(fraction: float) -> Vector3:
        var u:=clampf(fraction/Dancer.H,.0,1.)
        var delta:=following-output
        return (output+u*(output_rate*Dancer.H).lerp(delta,u)).limit_length(limit)
