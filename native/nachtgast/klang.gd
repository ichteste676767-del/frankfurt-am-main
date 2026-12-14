extends Node
## Original syntheses, including the guests’ own two recordings.
const FILE="res://content/nachtgast/nachtglas.bin"
const PITCH:=[.749154,1.,1.259921]
enum { NOTE, TOAST, STEP, CALL, RIKA, JURI, BRAKE, REEL }
var voices:Array[AudioStreamPlayer3D]=[]
var bank:Array[AudioStreamWAV]=[]
var cursor:=0
var levels: Array[PackedFloat32Array]=[]

func setup(bus:StringName) -> void:
    if bus==&"" or not FileAccess.file_exists(FILE):
        return
    var file:=FileAccess.open(FILE,FileAccess.READ)
    if not file: return
    var rate:=file.get_32()
    if rate!=48000 or file.get_32()!=8: return
    for i in 8:
        var bytes:=file.get_32()*2
        if bytes<=0 or bytes>file.get_length()-file.get_position():
            bank.clear()
            return
        var clip:=AudioStreamWAV.new()
        clip.format=AudioStreamWAV.FORMAT_16_BITS
        clip.mix_rate=rate
        clip.data=file.get_buffer(bytes)
        bank.append(clip)
        if i>=BRAKE:
            var shape:=PackedFloat32Array()
            var data:=clip.data
            for j in 52:
                var peak:=.0
                for n in range(0,2880,29):
                    peak=maxf(peak,absf(float(data.decode_s16(2*(j*2880+n))))/32768.)
                shape.append(sqrt(peak))
            levels.append(shape)
    for i in 8:
        var v:=AudioStreamPlayer3D.new()
        v.bus=bus
        v.unit_size=2.9
        v.max_distance=18.
        v.panning_strength=.72
        v.max_db=.0
        add_child(v)
        voices.append(v)

func play(which:int,where:Vector3,level:float,pitch:=1.) -> void:
    if voices.is_empty(): return
    var channel:=voices[cursor]
    cursor=(cursor+1)%voices.size()
    channel.global_position=where
    channel.stream=bank[which]
    channel.pitch_scale=pitch
    channel.volume_db=level
    channel.play()

func note(where:Vector3,key:int,mine:bool=false) -> void:
    play(NOTE,where,-21.2 if mine else -20.6,PITCH[key]*(1.003 if mine else 1.))

func silence() -> void:
    for voice in voices:
        if voice.playing: voice.stop()
