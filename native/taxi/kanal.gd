extends AudioStreamPlayer
## Squelch, two-tone call and a short rising reply, made in memory once
## per sound. No external samples or edits to shared sound buses.
const RATE:=22050
var bank:={}
var game

func _process(_dt: float) -> void:
    if not game or not playing: return
    stream_paused=game.screen!="play"
    volume_db=linear_to_db(maxf(.0001,game.volume))-9.

func cue(which: String) -> void:
    if not bank.has(which):
        var notes: Array={"ruf":[859.,621.],"fahrt":[690.,1035.],"halt":[1046.,1318.,1568.],"aus":[440.,329.],"extra":[784.,1174.,1568.,2093.]}[which]
        var raw:=PackedByteArray()
        var n:=int((.08+.108*notes.size())*RATE)
        raw.resize(2*n)
        var rng:=RandomNumberGenerator.new()
        rng.seed=69
        var prev:=.0
        for i in n:
            var t:=float(i)/RATE
            var noise:=rng.randf_range(-1.,1.)
            var high:=noise-prev
            prev=lerpf(prev,noise,.59)
            var static_gain:=.23*exp(-absf(t-.025)*110.)+.025
            var sample:=high*static_gain
            for j in notes.size():
                var u:=t-.041-.108*j
                if u<=.0 or u>.139: continue
                var a: float=u*TAU*notes[j]
                sample+=(sin(a)+.11*sin(a*2.))*.44*exp(-u*10.)*smoothstep(.0,.005,u)*(1.-smoothstep(.08,.139,u))
            sample*=smoothstep(.0,.008,t)*(1.-smoothstep(n-410.,n,i))
            raw.encode_s16(i*2,roundi(clampf(sample,-1.,1.)*31000.))
        var snd:=AudioStreamWAV.new()
        snd.format=AudioStreamWAV.FORMAT_16_BITS
        snd.mix_rate=RATE
        snd.data=raw
        bank[which]=snd
    stream=bank[which]
    volume_db=linear_to_db(maxf(.0001,game.volume))-9.
    stream_paused=false
    play()
