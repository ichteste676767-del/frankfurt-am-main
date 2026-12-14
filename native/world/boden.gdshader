shader_type spatial;
#ifdef BODENZEIT_FARBE
// Die deckungsgleiche Geometrie aus bodenzeit_tiefe schreibt die Tiefe.
// Tiefentest, volle Normalen, Rauheit und Spiegelung bleiben im Farbpass.
render_mode depth_draw_never, diffuse_burley, specular_schlick_ggx;
#else
render_mode diffuse_burley, specular_schlick_ggx;
#endif
#include "res://fx/lichtraum.gdshaderinc"


// Die UV-Koordinaten basieren auf Metern in der Welt. Alle Albedos sind
// sRGB-Fotos. Normale, Rauheit, Höhen und Abstände sind lineare Daten.
uniform sampler2D district : filter_linear, repeat_disable;
uniform sampler2D outskirts : filter_linear, repeat_disable;
uniform sampler2D road_profile : filter_linear, repeat_disable;
uniform sampler2D patina : filter_linear_mipmap, repeat_enable;
uniform sampler2D zeil_plan : filter_linear, repeat_disable;
uniform bool woodland=false;
uniform sampler2D street_mirror : source_color,filter_linear,repeat_disable;
uniform mat4 street_projection;
uniform float street_weight=0.0;
uniform vec4 footsteps[8];
uniform sampler2D ortho : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D sett : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D sett_n : filter_linear_mipmap, repeat_enable;
uniform sampler2D cobble : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D cobble_n : filter_linear_mipmap, repeat_enable;
uniform sampler2D sidewalk : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D sidewalk_n : filter_linear_mipmap, repeat_enable;
uniform sampler2D asphalt : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D asphalt_n : filter_linear_mipmap, repeat_enable;
uniform sampler2D grass : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D grass_n : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D gravel : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D gravel_n : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D relief : filter_linear_mipmap, repeat_enable;
uniform sampler2D stone_anchors : filter_nearest, repeat_enable;
uniform vec4 play_area;
uniform vec4 world_area;
uniform vec3 walker;
uniform float wetness : hint_range(0.0,1.0);
uniform float rain : hint_range(0.0,1.0);
uniform float daylight : hint_range(0.0,1.0);
varying vec2 world_xz;

struct Ground {
    vec3 base;
    vec2 tilt;
    float rough;
    float cavity;
    float trench;
    float crown;
};

float hash21(vec2 a) {
    vec3 p = fract(a.xyx * vec3(0.1031,0.1030,0.0973));
    p += dot(p,p.yzx+33.33);
    return fract((p.x+p.y)*p.z);
}
float noise2(vec2 a) {
    vec2 id=floor(a), f=fract(a);
    f=f*f*(3.0-2.0*f);
    return mix(mix(hash21(id),hash21(id+vec2(1.0,0.0)),f.x),
               mix(hash21(id+vec2(0.0,1.0)),hash21(id+1.0),f.x),f.y);
}

// Lokale Achsen der Hauptgassen und der beiden Promenaden.
vec2 along(vec2 p, vec2 u) {return vec2(dot(p,u),dot(p,vec2(-u.y,u.x)));}
vec2 across(vec2 p, vec2 u) {return u*p.x+vec2(-u.y,u.x)*p.y;}
// Pixelabdeckung einer Fuge in Metern. Quer zur Blickrichtung bleibt ein
// schmaler Stoß scharf, auch wenn derselbe Pixel in die Tiefe viel abdeckt.
float strip(float d,float radius,float pixel) {
    float span=max(pixel,.001);
    return clamp((radius-d)/span+.5,0.,1.)-clamp((-radius-d)/span+.5,0.,1.);
}
bool bieber(vec2 p) {
    return p.x>55.0 && p.x<213.0 && abs(p.y+621.7-(p.x-174.1)*0.1107)<9.0;
}
vec2 axis_at(vec2 p, float bank) {
    if (bank<14.95) {
        if (p.y<53.0) {
            if(p.x<281.1) return vec2(0.8790,-0.4768);
            if(p.x<407.4) return vec2(0.9345,-0.3560);
            if(p.x<529.3) return vec2(0.9746,-0.2239);
            if(p.x<678.2) return vec2(0.9861,-0.1664);
            return vec2(0.9998,-0.0208);
        }
        if(p.x<363.4) return vec2(0.9058,-0.4237);
        if(p.x<410.5) return vec2(0.9456,-0.3252);
        return vec2(0.9721,-0.2348);
    }
    if(bieber(p)) return vec2(0.99393,0.11003);
    if(p.y< -550.0 && p.y> -742.0 && p.x>210.0 && p.x<853.0) {
        if(p.x<519.0) return vec2(0.9449,-0.3273);
        if(p.x<556.0) return vec2(0.9832,-0.1826);
        if(p.x<632.0) return vec2(0.9968,-0.0800);
        return vec2(0.99985,-0.017);
    }
    if(p.x<478.0 && p.x>345.0 && p.y> -333.0) return vec2(0.9981,-0.0619);
    if(p.x>=478.0 && p.y> -371.0) return vec2(0.9699,-0.2435);
    return vec2(0.9820,-0.1889);
}

// Im flachen Blick ist ein Bildpunkt entlang der Straße wesentlich länger
// als quer dazu. Die große Achse allein verschmiert Körnung und Fugen.
// Farbe und Rauheit bekommen dieselbe stetig begrenzte Filterbreite.
// Die Höhenprobe und die geometrische Kantenglättung bleiben unabhängig.
float scan_width(vec2 u,vec2 v) {
    vec2 span=vec2(length(u),length(v));
    return max(min(span.x,span.y),.67*max(span.x,span.y));
}
float scan_level(sampler2D scan,float width) {
    return log2(max(.00001,width)*float(textureSize(scan,0).x));
}

// Das Straßenfoto und die alten Pflastersteine brauchen auch in flacher
// Sicht ihre Querstruktur. Liegt die kurze Achse unter 43 % der langen,
// wandern zwei schmalere Proben stetig entlang der langen Achse auseinander.
// xy ist der halbe Abstand im Scan, z die Breite einer Probe.
vec3 scan_pair(vec2 u,vec2 v) {
    float x=length(u),y=length(v);
    float narrow=min(x,y),wide=max(x,y);
    float split=1.-smoothstep(.15,.43,narrow/max(.000001,wide));
    return vec3((x>y?u:v)*(.24*split),max(narrow,wide*(.67-.25*split)));
}
vec3 coating(sampler2D scan,vec2 uv,float mip,vec2 extent) {
    vec3 a=textureLod(scan,uv-extent,mip).rgb;
    if(dot(extent,extent)>0.)a=.5*(a+textureLod(scan,uv+extent,mip).rgb);
    return a;
}

// Der Höhenversatz liegt ausschließlich unter der Trittfläche. Zwischen
// den beiden Punkten am ersten Schnitt bleiben die Ränder auch schräg scharf.
vec2 stone_trace(vec2 uv, vec2 ray, vec2 channel, float near_mix, float level) {
    if(near_mix<=0.0) return uv;
    // Die GPU kann alle fünf Höhenwerte unabhängig voneinander lesen.
    // Das erste Intervall mit Vorzeichenwechsel enthält die sichtbare Kante.
    float a=1.-dot(textureLod(relief,uv,level).rg,channel);
    float b=.75-dot(textureLod(relief,uv+ray*.25,level).rg,channel);
    float c=.50-dot(textureLod(relief,uv+ray*.50,level).rg,channel);
    float d=.25-dot(textureLod(relief,uv+ray*.75,level).rg,channel);
    float e=-dot(textureLod(relief,uv+ray,level).rg,channel);
    vec3 sector=b<=0.?vec3(a,b,.0):c<=0.?vec3(b,c,.25):
                d<=0.?vec3(c,d,.50):vec3(d,e,.75);
    return uv+ray*(sector.z+.25*sector.x/max(.00001,sector.x-sector.y));
}
void stone(inout Ground g, vec2 p, vec2 axis, vec2 dx, vec2 dy, vec2 eye, float dist,
           float weathering, float fine, bool rows, bool market) {
    vec2 st=along(p,axis);
    // Flache Bögen am Römerberg, anders verlegte Gassen am Hühnermarkt.
    if(rows && market) {
        st.y+=0.113*cos(st.x*1.25+st.y*0.097)+0.055*sin(st.x*0.63);
        st.x+=0.092*sin(st.y*0.81+st.x*0.32);
    }
    vec2 wobble=vec2(noise2(st*0.71),noise2(st*0.64+41.0))-0.5;
    st+=wobble*0.059;
    vec2 size=rows ? vec2(1.96,1.64):vec2(3.24);
    vec2 u=0.91*along(dx,axis)/size, v=0.91*along(dy,axis)/size;
    vec2 ch=rows ? vec2(1.0,0.0):vec2(0.0,1.0);
    float wide=max(length(u),length(v));
    float level=clamp(log2(max(.001,max(min(length(u),length(v)),.29*wide))*1024.),0.,5.);
    float close=(1.-smoothstep(7.5,23.,dist))*(1.-smoothstep(.028,.095,wide));
    vec2 ray=along(eye,axis)*(rows?0.019:0.013)*close/size;
    vec2 uv=stone_trace(st/size,ray,ch,close,level);
    vec3 kernel=scan_pair(u,v);
    float span=kernel.z;
    vec3 n;
    if(rows) {
        float mip=scan_level(sett,span);
        g.base=coating(sett,uv,mip,kernel.xy);
        n=coating(sett_n,uv,mip,kernel.xy);
    } else {
        float mip=scan_level(cobble,span);
        g.base=coating(cobble,uv,mip,kernel.xy);
        n=coating(cobble_n,uv,mip,kernel.xy);
    }
    float high=dot(textureGrad(relief,uv,u,v).rg,ch);
    float joint=1.0-smoothstep(0.15,0.47,high);
    float crest=smoothstep(.43,.78,high);
    float warmth=smoothstep(0.28,0.77,fine*0.59+weathering*0.41);
    float tint=noise2(st*vec2(3.7,4.6)+17.5)-0.5;
    g.base*=mix(vec3(0.77,0.85,0.97),vec3(1.07,0.99,0.90),warmth);
    g.base*=rows?0.586:1.01;
    float detail=(1.-smoothstep(14.,41.,dist))*(1.-smoothstep(.061,.18,wide));
    if(rows && detail>0.0) {
        vec2 shift=round(textureLod(stone_anchors,uv,0.0).rg*255.0)-128.0;
        // Die Weltposition der Steinkrone verhindert identische Farbreihen
        // auf aufeinander folgenden Kacheln desselben historischen Scans.
        vec2 site=(floor(uv*512.0)+shift)/64.0;
        float tone=hash21(site+3.1), iron=hash21(site+7.13);
        vec3 mineral=mix(vec3(0.75,0.84,1.01),vec3(1.19,1.015,0.81),iron);
        float old_stone=smoothstep(0.012,0.145,tone);
        mineral*=0.64+0.53*tone+0.17*old_stone;
        // Dunkler Basalt als Randeinfassung. Immer den ganzen Stein
        // anfärben, damit die Reparaturbänder an echten Fugen enden.
        if(market) {
            vec2 on_site=site*(size*0.125);
            vec2 delta=on_site-along(vec2(434.,-209.1),axis);
            float radius=length(delta);
            float band=min(abs(radius-6.1),abs(radius-6.86));
            float border=1.0-smoothstep(0.09,0.23,band);
            float mineral_wear=noise2(on_site*0.53);
            mineral*=mix(vec3(.68,.74,.78),vec3(1.12,1.04,.98),mineral_wear);
            mineral*=mix(vec3(1.),vec3(.39,.48,.56),border);
        }
        g.base*=mix(vec3(1.0),mineral,crest*detail);
    }
    float weathered=smoothstep(0.32,0.76,weathering*0.56+fine*0.44);
    g.base*=0.74+0.44*weathered+(rows?0.37:0.51)*tint*detail;
    // Sand und ausgewaschener Fugenmörtel bleiben auch im Schatten
    // sichtbar. Die im Scan enthaltene AO wurde bereits beim Backen angewandt.
    float mortar=joint*smoothstep(.23,.86,fine+.37*tint);
    g.base=mix(g.base*(1.-joint*.23),vec3(.084,.069,.049),mortar*.38);
    float moss=joint*smoothstep(0.56,0.79,fine+0.31*tint)*detail;
    g.base*=mix(vec3(1.0),vec3(0.58,0.83,0.38),moss);
    g.cavity=joint;
    g.crown=.26+.74*crest;
    g.trench=joint*.35;
    // OpenGL-Grün zeigt im Bild nach oben, Welt-Z wächst nach Süden.
    g.tilt=across((n.rg-0.5)*vec2(2.27,-2.27),axis);
    float polish=smoothstep(0.24,0.74,fine)*crest;
    g.rough=clamp(n.b*(rows?0.73:0.61)+0.21-polish*0.23+joint*0.18,0.38,0.95);
}

// Die Mitte der Zeil ist in dunklem Kleinpflaster verlegt. Helle Fugen
// trennen die einzelnen Basaltsteine, nicht jede Kante ist tief ausgespült.
void zeil_blocks(inout Ground g,vec2 p,vec2 axis,vec2 dx,vec2 dy,float fine,vec3 weather) {
    vec2 scale=vec2(1.11,1.03);
    vec2 uv=along(p,axis)/scale;
    vec2 du=along(dx,axis)/scale,dv=along(dy,axis)/scale;
    float mip=scan_level(sett,scan_width(du,dv));
    vec3 n=textureLod(sett_n,uv,mip).rgb;
    vec3 basal=textureLod(sett,uv,mip).rgb;
    float h=textureGrad(relief,uv,du,dv).r;
    float gap=1.-smoothstep(.19,.39,h);
    float grit=.12+.83*basal.g+.21*weather.r;
    g.base=mix(vec3(.078,.085,.089)*grit,vec3(.214,.208,.184),.51*gap);
    g.base*=.83+.28*fine;
    g.cavity=.53*gap;
    g.crown=.34+.51*h;
    g.trench=.31*gap;
    g.rough=clamp(.29+.57*n.b+.13*gap-.08*weather.g,.41,.88);
    g.tilt=across((n.rg-.5)*vec2(1.22,-1.22),axis);
}

// Helle Doppelbänder, eingelegte rotbraune Kanten und zwei Ringe um
// jeden echten Platanenrost. Distanzen aus belag.mjs, Maße in Metern.
void zeil_inlay(inout Ground g,vec4 layout_map,vec2 p,vec2 axis,vec2 dx,vec2 dy,
                float fine,float stain,vec3 weather) {
    vec3 d=(255.*layout_map.rgb-128.)/44.;
    vec2 pixel=max(abs(along(dx,axis))+abs(along(dy,axis)),vec2(.001));
    float aa=max(pixel.x,pixel.y);
    float tile=min(abs(d.y),abs(d.z));
    float frame=min(abs(d.x),tile);
    vec2 middle=2.825-abs(d.yz);
    // Ein Zwischenband ist schmaler als ein Kartentexel. Beidseits der
    // Dreieckswellen abtasten, damit deren abgerundete Maxima die beiden
    // schmalen Linien nie zu einer unterbrochenen Fläche verschmelzen.
    if(min(middle.x,middle.y)<.42 && d.x>-.02) {
        vec2 uv=(p-vec2(208.,-736.))/vec2(624.,184.);
        vec2 offset=vec2(1./624.,1./184.);
        vec2 a=textureLod(zeil_plan,uv-offset,0.).gb;
        vec2 b=textureLod(zeil_plan,uv+offset,0.).gb;
        vec2 center=abs(a-b)*(255./88.);
        middle=mix(center,middle,smoothstep(vec2(.26),vec2(.42),middle));
    }
    float crease=min(middle.x,middle.y);
    float main=strip(frame,.351,aa);
    float red=strip(frame,.038,aa)+strip(abs(frame-.257),.034,aa);
    float pair=strip(abs(crease-.094),.041,aa);
    float inside=smoothstep(-.012-aa*.5,.014+aa*.5,d.x);
    float apron=strip(abs(d.x+.29),.261,aa);
    float accent=strip(abs(d.x+.42),.038,aa);
    float line=max(apron,max(main,pair)*inside);
    float band=max(accent,min(1.,red)*inside);
    float ring=(255.*layout_map.a-128.)/80.;
    float disk=1.-smoothstep(.337,.396+aa*.4,ring);
    float roundel=strip(abs(ring-.105),.047,aa)+strip(abs(ring-.278),.048,aa);
    line=clamp(mix(line,roundel,disk),0.,1.);
    band*=1.-disk;
    vec2 pos=abs(fract(along(p,axis)/.41+.5)-.5)*.41;
    float joint=max(strip(pos.x,.0027,pixel.x),strip(pos.y,.0027,pixel.y));
    vec3 trim=mix(vec3(.381,.366,.338),vec3(.119,.058,.043),band);
    trim*=(.73+.26*weather.r+.23*fine-.18*stain)*(1.-.41*joint);
    g.base*=1.-.17*disk;
    g.base=mix(g.base,trim,line);
    g.tilt*=1.-.71*line;
    g.crown=mix(g.crown,.71,line);
    g.cavity=mix(g.cavity,joint*.62,line);
    g.rough=mix(g.rough,.61+.12*weather.g,line);
    g.trench*=1.-.69*line;
}

// Geschliffene Gehwegplatten mit versetzten Stößen. Jede Platte erhält
// eine eigene Probe aus den 36 Steinflächen des Gehwegscans.
void slabs(inout Ground g, vec2 p, vec2 axis, vec2 dx, vec2 dy, vec2 eye, float dist,
           float bank, float fine, float stain, vec3 weather, bool promenade, float zeil) {
    vec2 st=along(p,axis);
    vec2 size=zeil>.0?vec2(1.02,.58):vec2(.61,.40);
    if(promenade) size=vec2(0.78,0.45);
    vec2 u=along(dx,axis), v=along(dy,axis);
    vec2 pixel=max(abs(u)+abs(v),vec2(.001));
    float width=max(pixel.x,pixel.y);
    float aa=clamp(.39*width,.0008,.12);
    float surface=1.-smoothstep(.15,.55,width);
    float close=(1.-smoothstep(10.,24.,dist))*(1.-smoothstep(.048,.25,width));
    float wear=.72*noise2(p*7.7)+.28*weather.r;
    st+=.003*(wear-.5)*close;
    // Ein schmalerer, quer gestoßener Plattenstreifen fasst die Abläufe
    // ein. Der Abstand folgt auf der Zeil den Knicken der Baumreihen.
    float drain=10.0;
    if(promenade) drain=bank-5.67;
    if(zeil>.0)drain=(zeil*255.-128.)/44.+.194;
    float groove=abs(drain);
    float border=1.0-smoothstep(0.137,0.145+aa,groove);
    if(groove<0.141) {
        st.y=drain;
        size=vec2(0.47,0.141);
    } else if(zeil>.0) {
        // Granit in durchlaufenden Bahnen mit drei Lieferformaten.
        // Feste Breite je Bahn hält die Längsfugen geradlinig.
        float format=hash21(vec2(floor(st.y/size.y),51.9));
        size.x=format<.22?.76:(format<.72?1.02:1.19);
    }
    vec2 f=st/size;
    f.x+=0.5*mod(floor(f.y),2.0);
    vec2 tile=floor(f);
    f=fract(f)-0.5;
    float seed=hash21(tile+21.4);
    float angle=hash21(tile+17.9);
    vec2 edge=(0.5-abs(f))*size;
    vec2 outwards=edge.x<edge.y ? vec2(sign(f.x),0.0):vec2(0.0,sign(f.y));
    // Aufgebrochene Kanten, besonders an den weniger stabilen Ecken.
    // Breite und Auslauf der Fuge bleiben in Metern definiert.
    float corner=1.0-smoothstep(0.005,0.052,max(edge.x,edge.y));
    float chip=smoothstep(.72,.93,wear+stain*.56+corner*.22+weather.b*.12)*close;
    float seam=min(edge.x,edge.y);
    float spall=chip*(.008+.017*corner);
    float joint_width=.0019+.0013*weather.r+spall;
    float bevel=joint_width+.0042+.001*seed;
    float cut=max(strip(edge.x,bevel,pixel.x),strip(edge.y,bevel,pixel.y))*surface;
    float cavity=max(strip(edge.x,joint_width,pixel.x),strip(edge.y,joint_width,pixel.y))*surface;
    float rim=(1.-smoothstep(.004,.033+aa,seam-spall))*min(1.,.026/aa);
    float sediment=rim*smoothstep(.31,.77,wear*.36+fine*.33+stain*.35+weather.g*.32);
    // Einzelne Steinbrüche laufen nur bis zur nächsten Mörtelfuge.
    if(seed<0.047 && close>0.0 && groove>0.16) {
        float line=abs(f.y+(angle-0.5)*2.65*f.x+(seed-0.023)*11.0
                       +0.051*(wear-0.5)+0.029*(stain-0.11))*size.y;
        float split=(1.0-smoothstep(0.0007,0.0038+aa,line))*min(1.0,0.004/aa)*close;
        cavity=max(cavity,split);
    }
    vec2 slide=along(eye,axis)*(.0025*cut)*(1.-smoothstep(7.,18.,dist));
    vec2 id=floor(vec2(seed,angle)*6.0);
    vec2 uv=(id+0.5+(f+slide/size)*0.87)/6.0;
    u*=0.145/size; v*=0.145/size;
    float mip=scan_level(sidewalk,scan_width(u,v));
    vec3 n=textureLod(sidewalk_n,uv,mip).rgb;
    g.base=textureLod(sidewalk,uv,mip).rgb;
    g.base*=mix(vec3(.79,.90,1.08),vec3(1.06,1.06,1.07),angle);
    // Selten nachgesetzte Platten, helle Mineralkörner und abgeriebene
    // Trittflächen. Die raueren, verfärbten Säume bleiben ausgespart.
    float batch=.79+seed*.37-.24*step(.957,angle)+.16*step(.967,seed);
    float exposed=smoothstep(.115,.322,g.base.g);
    float polish=(1.-rim)*smoothstep(.25,.85,.59*fine+.15*exposed+.49*weather.g);
    g.base*=batch*(.84+.37*exposed);
    // Nachgesetzte Kleinserien und dunkler Abrieb auf dem Stein.
    float quarry=hash21(floor(tile*vec2(.25,.5)));
    g.base*=mix(vec3(.86,.88,.92),vec3(1.08,1.04,.97),quarry);
    float scuff=smoothstep(.41,.78,wear*.19+fine*.24+stain*.63+weather.g*.5+angle*.09);
    g.base*=1.-.29*scuff*close;
    if(zeil>.0) {
        // Helle, großformatige Granitplatten vor den Schaufenstern.
        float quartz=dot(g.base,vec3(.28,.61,.11));
        vec3 granite=vec3(1.04,1.,.923)*(.16+.96*quartz);
        g.base=mix(g.base,granite,smoothstep(.0,.125,zeil));
    }
    g.base*=mix(vec3(1.0),vec3(0.55,0.60,0.67),border);
    g.base*=mix(vec3(1.0),vec3(.71,.68,.59),sediment);
    vec3 fill=vec3(.065,.058,.049)*(.65+.83*weather.r);
    g.base=mix(g.base*(1.-.13*cut),fill,cavity*.84);
    g.tilt=across((n.rg-.5)*vec2(1.83,-1.83)*(1.-polish*.21)
             +outwards*(.29+.21*chip)*max(0.,cut-.71*cavity)
             +(vec2(seed,angle)-.5)*.041*surface,axis);
    g.rough=clamp(n.b*.62+.16+.10*seed-.25*polish+.12*sediment,.38,.94);
    g.cavity=cavity;
    g.crown=(1.-.86*cut)*(.57+.25*seed);
    g.trench=cavity*.23;
    if(groove<0.24) {
        g.trench=max(g.trench,1.-smoothstep(.02,.21,groove));
        g.crown*=1.-g.trench;
        float slit=(1.0-smoothstep(0.006,0.010+aa,groove))*min(1.0,0.014/aa);
        g.base*=1.0-g.trench*0.22-slit*0.65;
        g.rough=mix(g.rough,0.53,slit);
    }
}

// OSM-Spurkoordinaten, Belagwechsel, Mischgut und bituminöse Nähte.
// Alle Proben sind ortsfest. Auch das Zentrum eines Leitungsaufbruchs
// hat nur eine Verlegerichtung, wenn er mehrere Straßensegmente berührt.
void road_surface(inout Ground g, vec2 p, vec2 axis, vec2 dx, vec2 dy, float dist,
                  float edge, float fine, float stain, vec3 weather, float mix_road, float width) {
    vec3 kernel=scan_pair(dx/3.46,dy/3.46);
    float mip=scan_level(asphalt,kernel.z);
    vec3 n=coating(asphalt_n,p/3.46,mip,kernel.xy);
    vec3 col=coating(asphalt,p/3.46,mip,kernel.xy);
    vec3 age=textureLod(patina,p.yx/19.4+fine*.006,scan_level(patina,width/19.4)).rgb;
    float chip=smoothstep(.072,.139,col.g);
    float exposed=smoothstep(.24,.81,age.r*.65+weather.r*.35);
    // Freigefahrener Zuschlag ist heller, alte Bindemittel sind grau-braun.
    // Vermeide eine zweite Kopie des stark verkleinerten Asphalt-Fotos.
    col*=mix(vec3(.79,.84,.91),vec3(1.27,1.24,1.21),exposed);
    col*=.85+.28*chip+.29*(weather.r-.48)+.12*age.g;
    vec2 tilt=(n.rg-.5)*vec2(2.16,-2.16);
    float r=.36+n.b*.57+.12*exposed;
    float pixel=max(length(dx),length(dy));
    float detail=(1.-smoothstep(24.,53.,dist))*(1.-smoothstep(.17,.79,pixel));

    vec2 route_uv=(p-play_area.xy)/play_area.zw;
    vec2 margin=min(route_uv,1.-route_uv)*play_area.zw;
    float profile=woodland?1.:smoothstep(-2.,2.,min(margin.x,margin.y));
    vec4 route=textureLod(road_profile,route_uv,0.);
    // Außerhalb des detaillierten Fahrspurplans keine endlos fortgesetzte
    // letzte Texturspalte. Die Randspur folgt dort dem Abstand zum Bord.
    if(profile<1.)route=mix(vec4((128.-10.*edge)/255.,3.35/8.5,.51,.5),route,profile);
    float pitch=max(2.1,route.g*8.5);
    float lateral=(route.r*255.-128.)*.1;
    float lane=abs(fract(lateral/pitch)-.5)*pitch;
    float travel=route.b;
    // Durch die Parkreihe in der Biebergasse liegt die tatsächlich genutzte
    // Fahrspur um 63 cm außerhalb der Straßenmitte.
    if(bieber(p)) {
        lane=abs(along(p-vec2(174.1,-621.7),axis).y-.63);
        travel=.89;
    }
    float track_fade=(1.-smoothstep(.23,1.05,pixel))*(1.-smoothstep(56.,106.,dist));
    float use_mask=travel*track_fade*(1.-smoothstep(-.44,-.16,edge));
    float traffic=use_mask*clamp(.65+.38*age.g+.31*fine,.0,1.);
    float axle=abs(lane-.79+.104*(fine-.5)+.047*(weather.g-.27));
    float wheel=(1.-smoothstep(.064,.46,axle))*traffic;
    float tracks=(1.-smoothstep(.052,.15,axle+.031*(stain-.15)))*traffic;
    float oil=(1.-smoothstep(.07,.6,lane))*smoothstep(.55,.89,fine+weather.g*.32+stain*.58)*traffic;
    col*=1.-(.31-.13*chip)*wheel-.28*oil-.13*tracks;
    tilt*=1.-.33*wheel-.15*tracks;
    r-=.19*wheel+.17*oil+.087*tracks;
    float seal=.0;
    float inset=.0;
    if(detail>.0) {
        // Zwischen benachbarten Einbaubahnen bleiben stellenweise feine
        // Nähte. Beim Überfahren wird das Bitumen glatt gedrückt.
        float ridge=abs(lane-.5*pitch+.065*(fine-.5));
        float hot_joint=strip(ridge,.013+.01*weather.g,pixel)*traffic
                          *smoothstep(.28,.65,age.g+.45*stain)*detail;
        col*=1.-.39*hot_joint;
        r-=.13*hot_joint;
        vec2 block=floor((p+vec2(3.7,1.14))/7.4);
        float lot=hash21(block+13.647);
        if(lot<.48) {
            vec2 mid=(block+.5)*7.4-vec2(3.7,1.14);
            float angle=(textureLod(road_profile,(mid-play_area.xy)/play_area.zw,0.).a-.5)*3.14159265;
            angle=mix(atan(axis.y,axis.x),angle,profile);
            vec2 run=vec2(cos(angle),sin(angle));
            if(lot<.091)run=vec2(-run.y,run.x);
            vec2 dim=vec2(hash21(block+4.25),hash21(block+74.1));
            vec2 local=along(p-mid,run)+(dim-.5)*vec2(.98,1.21);
            vec2 radius=vec2(.74,.27)+dim*vec2(1.81,.68);
            // Gegen die Sägekante stößt ein schmaler Verguss. Ein zweiter,
            // kürzerer Schnitt bildet bei größeren Reparaturen einen Absatz.
            vec2 box=abs(local)-radius;
            if(dim.x>.61 && dim.y>.31)box.y=max(box.y,min(.37-local.x,local.y-.21));
            float sd=max(box.x,box.y)+.034*(stain-.14)+.016*(weather.r-.5);
            vec2 span=abs(along(dx,run))+abs(along(dy,run));
            float blur=max(.002,box.x>box.y?span.x:span.y);
            float repair=(1.-smoothstep(-.53*blur,.53*blur,sd))*detail;
            float lip=strip(abs(sd),.015+.009*weather.g,blur)*detail;
            inset=lip*.48+repair*.067;
            // Die Einlage hat feineren Splitt und andere Poren als der
            // Bestand. Das alte Material scheint nur am auslaufenden Rand durch.
            float fresh=1.-smoothstep(.08,.47,lot);
            vec3 tar=mix(vec3(.092,.088,.079),vec3(.035,.037,.039),fresh);
            tar*=.67+.62*weather.r+.25*(n.b-.5);
            col=mix(col,tar,repair*.76);
            col*=1.-lip*.53;
            tilt*=1.-(.18+.34*fresh)*repair;
            vec2 facing=box.x>box.y?vec2(sign(local.x),0.):vec2(0.,sign(local.y));
            tilt+=across(facing,run)*lip*sign(sd)*.11;
            r=mix(r,.68-.15*fresh+.19*(weather.r-.51),repair*.71)-.17*lip;
        }
        // Unregelmäßige Rissverzweigungen mit auslaufenden Enden. Explizite
        // Ableitungen bleiben auch an den Kachelgrenzen in derselben Mip-Stufe.
        vec2 st=along(p,axis)/4.37;
        vec2 cell=floor(st);
        float seed=hash21(cell+17.);
        if(seed<.52) {
            vec2 id=vec2(hash21(cell+2.),hash21(cell+5.));
            vec2 flip=step(vec2(.5),id)*2.-1.;
            vec2 scale=flip*(1.+.47*fract(id*4.7));
            vec2 offset=(fract(id*7.3)-.5)*(abs(scale)-1.);
            vec2 at=(fract(st)-.5)*scale+offset;
            vec2 u=along(dx,axis)*scale/8.74,v=along(dy,axis)*scale/8.74;
            if(seed<.26) {at=at.yx;u=u.yx;v=v.yx;}
            vec2 coord=.5*(floor(fract(id*3.1)*2.)+.5+at);
            float mark=textureGrad(patina,coord,u,v).a;
            float resin=smoothstep(.26,.64,fine*.38+id.y*.62);
            seal=mark*(1.-smoothstep(.45,.49,max(abs(at.x),abs(at.y))))*detail;
            col*=1.-seal*(.78-.14*resin);
            r+=seal*(.12-.49*resin);
            tilt*=1.-seal*resin*.79;
        }
    }
    float gutter=smoothstep(-1.05,-.16,edge);
    float trough=1.-smoothstep(.039,.155,abs(edge+.17));
    float dust=smoothstep(.19,.62,weather.g*.57+stain+age.g*.24);
    col*=1.-(.084+.22*fine)*gutter-.19*trough;
    col+=vec3(.042,.032,.018)*(chip+.18)*gutter*(.22+dust);
    g.base=mix(g.base,col,mix_road);
    g.rough=mix(g.rough,clamp(r,.33,.92),mix_road);
    g.tilt=mix(g.tilt,tilt,mix_road);
    g.cavity=mix(g.cavity,.078*wheel+.16*trough+.37*seal,mix_road);
    g.trench=mix(g.trench,min(1.,.32*wheel+.13*tracks+.68*trough+.13*gutter+inset),mix_road);
    g.crown=mix(g.crown,(1.-gutter)*(.39-.26*wheel+.13*exposed),mix_road);
}

// Separat interpolierte Gras-, Kies- und Platzanteile an Materialgrenzen.
// Die südliche Karte kodiert Gras/Kies mit 160/222, die Stadt mit 128/192.
// Eine lineare Mischung der Kennzahlen erzeugte einen Pflasterstreifen
// um Wiesen und ließ ein Kiesbett beim Übergang zum Gehweg grün werden.
vec3 verge_layers(sampler2D source,vec2 uv,float label,float fine,vec3 weather) {
    float turf=woodland?160.:128.;
    float gravel_id=woodland?222.:192.;
    float id=label*255.;
    if(id<17.)return vec3(0.);
    if(abs(id-turf)<.002)return vec3(1.,1.,0.);
    if(abs(id-gravel_id)<.002)return vec3(1.,0.,0.);
    if(!woodland && abs(id-64.)<.002)return vec3(0.,0.,1.);
    ivec2 size=textureSize(source,0);
    vec2 grid=uv*vec2(size)-.5;
    ivec2 tile=clamp(ivec2(floor(grid)),ivec2(0),size-ivec2(2));
    vec4 raw=vec4(texelFetch(source,tile,0).g,
                  texelFetch(source,tile+ivec2(1,0),0).g,
                  texelFetch(source,tile+ivec2(0,1),0).g,
                  texelFetch(source,tile+ivec2(1,1),0).g)*255.;
    vec2 t=clamp(grid-vec2(tile),vec2(0.),vec2(1.));
    vec4 w=vec4(1.-t.x,t.x,1.-t.x,t.x)*vec4(1.-t.y,1.-t.y,t.y,t.y);
    vec4 soil=step(vec4(96.),raw);
    float cover=dot(soil,w);
    float lawn=dot(soil-step(vec4((turf+gravel_id)*.5),raw),w)/max(.001,cover);
    float stone=dot(raw*(1.-soil),w)/max(.001,1.-cover);
    // Nur an der Grenze wachsen Halme in die Fugen. Die eigentliche
    // Belaghöhe pro Probe kommt aus Normale und Farbscan in park().
    float edge_noise=.19*(fine-.5)+.22*(weather.r-.5)+.071*weather.b;
    cover=smoothstep(.22,.78,cover+edge_noise);
    return vec3(cover,lawn,step(32.13,stone));
}

// Die Höhe im Alpha-Kanal ist aus den Steigungen des Scans integriert.
// Vier Schritte reichen für die kurze Sichtstrecke zwischen den Halmen.
vec2 soil_trace(sampler2D scan,vec2 st,vec2 ray,float level) {
    float before=1.-textureLod(scan,st,level).a;
    float hit=1.;
    for(int i=1;i<=4;i++) {
        float t=float(i)*.25;
        float after=1.-textureLod(scan,st+ray*t,level).a-t;
        if(after<=0.) {
            hit=t+.25*after/max(.00001,before-after);
            break;
        }
        before=after;
    }
    return st+ray*hit;
}

void park(inout Ground g, vec2 p, vec2 dx, vec2 dy, vec2 eye, float variation, float fine,
          float lawn, vec3 weather, float stain) {
    // Beim Auflösen der Halme bildet der Rot-Grün-Unterschied des Scans
    // die lockere Erdauflage und das im Gras liegende Laub ab.
    float grass_mask=.0;
    float pixel=max(length(dx),length(dy));
    float near_blend=1.-smoothstep(.007,.032,pixel);
    float level=clamp(log2(max(.001,min(length(dx),length(dy))+.27*pixel)*372.),0.,3.5);
    if(lawn>.0) {
        vec2 st=p/2.83+vec2(.073*variation,.041*fine);
        if(near_blend>.0)st=soil_trace(grass_n,st,eye*(.0115/2.83)*near_blend,level);
        vec3 g1=textureGrad(grass,st,dx/2.83,dy/2.83).rgb;
        vec3 g2=textureGrad(grass,p.yx/13.7,dx.yx/13.7,dy.yx/13.7).rgb;
        vec4 n=textureGrad(grass_n,st,dx/2.83,dy/2.83);
        float straw=smoothstep(.29,.75,variation*.62+fine*.22+weather.r*.16);
        float blade=smoothstep(-.172,.026,g1.g-g1.r+.16*(n.a-.46));
        float leaf=smoothstep(.096,.23,g1.r-g1.g);
        float hollow=smoothstep(.42,.75,stain*.37+weather.g*.28+fine*.28+g2.r*.78);
        float green=clamp(.18+.64*blade+.29*(1.-hollow)+.47*(g2.g-.22)-.34*hollow,0.,1.);
        vec3 tint=mix(vec3(.16,.42,.074),vec3(.43,.58,.128),straw);
        vec3 cover=tint*(.8*g1.g+.2*g1.r+.011)*(.37+2.56*g2.g);
        vec3 soil=vec3(.29,.205,.117)*(.48*g1.r+.52*g1.g)*(.72+leaf*.59);
        g.base=mix(soil,cover,green);
        g.base*=(1.-.29*hollow)*(.57+.86*n.a);
        g.cavity=.43*(1.-n.a);
        g.rough=clamp(.62+.37*n.b+.09*blade,.76,.98);
        g.tilt=(n.rg-.5)*vec2(1.92,-1.92);
        g.crown=clamp(.11+.26*blade+.55*n.a-.18*hollow,0.,1.);
        grass_mask=smoothstep(.34,.66,lawn+.58*(g.crown-.48));
    }
    if(grass_mask<1.) {
        vec2 st=p/2.7+vec2(.024*fine,.052*variation);
        if(near_blend>.0)st=soil_trace(gravel_n,st,eye*(.0072/2.7)*near_blend,level);
        vec3 stone=textureGrad(gravel,st,dx/2.7,dy/2.7).rgb;
        vec4 n=textureGrad(gravel_n,st,dx/2.7,dy/2.7);
        float crown=.36*smoothstep(.063,.43,stone.g)+.64*n.a;
        float earth=smoothstep(.17,.61,weather.g*.42+variation*.29+fine*.32+stain*.52-.31*crown);
        vec3 gravel_tint=mix(vec3(.52,.58,.66),vec3(.23,.22,.21),earth);
        g.base=mix(stone*gravel_tint*(.64+.65*n.a),g.base,grass_mask);
        g.rough=mix(.66+.31*n.b,g.rough,grass_mask);
        g.cavity=mix(.48*(1.-n.a),g.cavity,grass_mask);
        g.tilt=mix((n.rg-.5)*vec2(1.78,-1.78),g.tilt,grass_mask);
        g.crown=mix(.19+.45*crown,g.crown,grass_mask);
        g.base*=1.-.74*grass_mask*(1.-grass_mask);
    }
    g.base*=1.-wetness*(.17+.18*(1.-g.crown));
}

vec2 drops(vec2 p, float time) {
    vec2 delta=vec2(0.0);
    for(int i=0;i<2;i++) {
        vec2 q=p*(1.84+float(i)*0.95)+float(i)*14.1;
        vec2 id=floor(q), f=fract(q)-0.5;
        float phase=fract(time*1.41+hash21(id));
        vec2 r=f-(vec2(hash21(id+3.1),hash21(id+9.7))-0.5)*0.39;
        float d=length(r);
        float ring=sin((d-phase*0.41)*57.0)*(1.0-smoothstep(0.0,0.086,abs(d-phase*0.41)));
        float envelope=smoothstep(.0,.086,phase)*(1.-phase);
        delta+=r/max(d,.0001)*ring*envelope*(1.-smoothstep(.32,.45,d));
    }
    return delta;
}

// Erst Fugen und Spurrinnen, dann ein dünner Film über dem Zuschlag.
// Steinkronen bleiben bei gleicher Regenmenge länger über dem Wasser.
void wet_surface(inout Ground g, vec2 p, float fine, float dist, float absorb,
                 float time, vec3 weather, float pixel, out float film) {
    film=0.0;
    if((wetness>0.001 || daylight<0.48) && absorb>0.01) {
        // Die Mulde liegt fest in Weltkoordinaten, die Normale steuert
        // nur den Glanz. So folgt die Uferlinie nicht der Blickrichtung.
        float basin=noise2(p*.139+7.13)*.41+noise2(p*.33+17.03)*.245+
                    fine*.175+noise2(p*5.09)*.04+weather.g*.075+weather.r*.055;
        basin+=.173*g.trench+.035*g.cavity-.074*g.crown;
        float dew=(1.0-smoothstep(0.09,0.48,daylight))*smoothstep(0.47,0.75,basin)*0.34;
        float level=mix(.73,.55,smoothstep(.10,1.,wetness));
        float softness=.045+.03*smoothstep(.02,.19,pixel);
        float pool=smoothstep(level-softness,level+softness,basin);
        pool*=smoothstep(.10,.52,wetness)*absorb;
        float retained=.35+.46*smoothstep(.28,.65,basin)+.12*g.trench+.07*g.cavity;
        float damp=max(wetness*retained,dew)*absorb;
        float relief2=dot(g.tilt,g.tilt);
        float tips=smoothstep(.003,.051,relief2);
        float skin=smoothstep(level-.219,level+.027,basin+.033*g.trench);
        float slick=skin*damp*(1.-pool);
        g.base*=1.-.49*damp-.145*pool-.106*slick+.09*slick*tips;
        g.rough=mix(g.rough,.142+.25*g.rough,damp);
        g.rough=mix(g.rough,.173+.17*tips+.052*fine,slick);
        g.rough=mix(g.rough,.105+.054*rain+.019*fine+.10*smoothstep(9.,44.,dist),pool);
        g.tilt*=(1.-.33*damp-.26*slick)*(1.-.95*pool);
        // An der tiefsten Stelle läuft die Oberfläche fast eben aus.
        vec2 wave=vec2(sin(p.x*7.4+p.y*2.26+fine*4.),
                       sin(p.y*8.15-p.x*3.89+fine*6.));
        g.tilt+=wave*(.005*pool+.013*slick)*(1.-smoothstep(14.,42.,dist));
        float rings=rain*smoothstep(.05,.19,pool)*(1.-smoothstep(.013,.073,pixel));
        if(rings>.001 && dist<32.) {
            g.tilt+=drops(p,time)*(.177*rings*pool)*(1.-smoothstep(14.,32.,dist));
        }
        // Merge actual shoe and tyre contacts with the raindrops. The same
        // perturbed normal deflects the reflected street and nearby lamps.
        if(pool>.22 && dist<15. && dot(p-walker.xz,p-walker.xz)<86.) {
            for(int j=0;j<8;j++){
                vec4 crest=footsteps[j];
                if(crest.w<=.001)continue;
                vec2 d=p-crest.xy;
                float r2=dot(d,d);
                if(r2>.64)continue;
                float r=sqrt(r2+.0001);
                float tail=r-crest.z;
                float fade=smoothstep(.22,.38,pool)*(1.-smoothstep(.024,.09,pixel));
                float wave=sin(tail*69.)*exp(-abs(tail)*16.)*fade;
                g.tilt+=d/r*(wave*pool*crest.w*.117);
                g.rough+=abs(wave)*crest.w*.139;
            }
        }
        film=max(pool,(.46+.14*g.trench)*damp+.41*slick);
    }
}

void vertex() {
    world_xz=(MODEL_MATRIX*vec4(VERTEX,1.0)).xz;
}

// Gleiche Anordnung wie _outer_texel in boden.gd und umkreis-boden.mjs.
vec2 outskirts_uv(vec2 p) {
    vec2 pixel=p-world_area.xy+vec2(1.);
    if(p.y>=play_area.y) {
        bool east=p.x>=play_area.x+play_area.z;
        float base=east?play_area.x+play_area.z:world_area.x;
        pixel=vec2(p.y-play_area.y+1.+(east?play_area.w+2.:.0),
                   p.x-base+play_area.y-world_area.y+3.);
    }
    return pixel/vec2(textureSize(outskirts,0));
}

#ifdef BODENZEIT_FARBE
// Forward+ wendet sein SSAO nur auf die opake Farbliste an. Auch unter
// einem neuen, noch nicht im Lichtfeld erfassten Gegenstand muss der
// Boden abdunkeln. Die Originaltiefe enthält die Laufebene selbst.
uniform sampler2D paving_depth : hint_depth_texture, filter_nearest, repeat_disable;

// Sechs kurze Strahlen in Metern, dichter auf der sichtbaren Rückseite
// des Bodens. Tiefenpixel und Projektionsrichtung gehören zusammen.
// Die echte Materialnormale enthält auch Fugen und den Wasserfilm.
float paving_contact(vec2 screen,vec3 here,vec3 normal_view,mat4 inv,vec2 span) {
    const vec2 taps[6]=vec2[6](
        vec2(.052,-.066),vec2(-.121,-.044),vec2(.124,.087),
        vec2(-.136,.143),vec2(.195,-.201),vec2(-.073,-.318));
    float obscured=0.;
    vec2 size=vec2(textureSize(paving_depth,0));
    vec2 center=screen*size;
    vec2 radius=span*size;
    vec2 scale=vec2(1.,sign(inv[1][1]))/radius;
    // Perspektivische Kamera. Ein Nachbar auf derselben Tiefenebene
    // unterscheidet sich nur in XY. Die gespeicherte Tiefe skaliert
    // seinen gesamten Blickstrahl um den Faktor Z(Nachbar)/Z(Boden).
    vec2 linearize=-here.z*vec2(inv[2][3],inv[3][3]);
    for(int i=0;i<6;i++){
        vec2 pixel=clamp(floor(center+radius*taps[i]),vec2(0.),size-1.);
        float d=texelFetch(paving_depth,ivec2(pixel),0).x;
        float z=1./max(.0001,d*linearize.x+linearize.y);
        vec2 offset=(pixel+.5-center)*scale;
        vec3 delta=here*(z-1.)+vec3(offset*z,0.);
        float d2=dot(delta,delta);
        float horizon=max(.0,(dot(delta,normal_view)-.008)*inversesqrt(d2+.0001)-.044);
        obscured+=horizon*max(.0,1.-d2/.98);
    }
    return max(.0,1.-obscured*(2.45/6.));
}
#endif

void fragment() {
    vec2 p=world_xz;
    vec2 dx=dFdx(p),dy=dFdy(p);
    vec2 uv=(p-play_area.xy)/play_area.zw;
    bool outer=!woodland&&(uv.x<0.||uv.x>=1.||uv.y<0.);
    float dist=length(vec3(p.x,0.0,p.y)-CAMERA_POSITION_WORLD);
    float distant=smoothstep(125.0,320.0,dist);
    // Keep the road mask continuous through the transition to the aerial
    // image. At a grazing angle a pixel can cover metres along the road.
    float footprint=clamp(.24*(length(dx)+length(dy)),.032,.42);
    vec4 field;
    if(outer) {
        uv=outskirts_uv(p);
        field=vec4(textureLod(outskirts,uv,0.).rg,1.,1.);
    }else{
        field=textureLod(district,uv,0.);
    }
    // Das Minimum erst nach der bilinearen Interpolation bilden. Sonst
    // zerfallen schmale Mittelinseln im groben Südraster zu hellen Rauten.
    if(woodland)field=vec4(min(field.b,field.a),field.g,1.,1.);
    float edge=(field.r*255.0-128.0)/16.0;
    float road=1.0-smoothstep(-footprint,footprint,edge);
    Ground g=Ground(vec3(0.09),vec2(0.0),0.93,0.0,0.0,0.0);
    float film=0.0;
    float ao=1.0;
    float local_shade=ffm_contact(p);
    if(distant<1.0) {
        float width=scan_width(dx,dy);
        float wall=field.b*3.0;
        float bank=field.a*15.0;
        float variation=noise2(p*0.048+7.13)*0.63+noise2(p*0.113)*0.37;
        float fine=noise2(p*0.83)*0.68+noise2(p*2.15+11.0)*0.32;
        // Derselbe Scan steuert Ausbrüche, eingetretenen Splitt und
        // Rückstände. Die Verschiebung unterbricht sichtbare Wiederholungen.
        float detail=1.0-smoothstep(21.0,45.0,dist);
        float stain=0.0;
        vec3 weather=vec3(.50,.267,.0);
        if(detail>0.0) {
            vec2 shift=vec2(variation*0.14,fine*0.023);
            stain=textureGrad(relief,p/6.17+shift,dx/6.17,dy/6.17).b*detail;
            vec2 uv_wear=p/6.57+vec2(.043*variation,.018*fine);
            weather=mix(weather,textureLod(patina,uv_wear,scan_level(patina,width/6.57)).rgb,detail);
        }
        float lawn=0.0;
        float earth=0.0;
        vec2 axis=axis_at(p,bank);
        vec2 eye=(p-CAMERA_POSITION_WORLD.xz)/max(0.001,max(CAMERA_POSITION_WORLD.y,dist*0.22));
        if(road<1.0) {
            vec3 layers;
            if(outer)layers=verge_layers(outskirts,uv,field.g,fine,weather);
            else layers=verge_layers(district,uv,field.g,fine,weather);
            earth=layers.x;
            lawn=layers.y;
            if(earth<1.0) {
                bool center=p.x>372.0 && p.x<702.0 && p.y> -331.0 && p.y< -108.0;
                bool market=center && p.x<478.0;
                bool shopping=p.y< -552. && p.y> -736. && p.x>208. && p.x<832.;
                vec4 plan=vec4(0.,0.,0.,1.);
                if(shopping)plan=textureLod(zeil_plan,(p-vec2(208.,-736.))/vec2(624.,184.),0.);
                bool promenade=bank<13.7;
                bool rows=center || (promenade && (bank<1.39 || bank>5.89));
                bool arc=layers.z>.5 && plan.r<=.0 && !promenade;
                if(plan.r>.502) {
                    zeil_blocks(g,p,axis,dx,dy,fine,weather);
                } else if(rows || arc) {
                    stone(g,p,axis,dx,dy,eye,dist,variation,fine,rows,market);
                    if(promenade) g.base*=vec3(0.69,0.73,0.79);
                    if(center && !market) {
                        // Gesägte Ringsteine am Stoltze-Brunnen.
                        vec2 delta=p-vec2(566.07,-254.43);
                        float radius=length(delta);
                        if(radius>2.06 && radius<2.74) {
                            float inner=step(radius,2.4);
                            vec2 angle=vec2(atan(delta.y,delta.x)*(43.0-inner*5.0)/6.2831853,
                                            (radius-2.06)/0.34);
                            vec2 join=abs(fract(angle+0.5)-0.5);
                            float mortar=1.0-smoothstep(0.004,0.031,min(join.x,join.y));
                            g.base=mix(vec3(0.36,0.33,0.28),vec3(0.2,0.13,0.095),inner);
                            g.base*=(0.89+0.19*fine)*(1.0-mortar*0.66);
                            g.cavity=mortar;
                            g.tilt*=0.23;
                        }
                    }
                } else {
                    slabs(g,p,axis,dx,dy,eye,dist,bank,fine,stain,weather,promenade,plan.r);
                }
                if(plan.r>.33 || plan.a<.76)zeil_inlay(g,plan,p,axis,dx,dy,fine,stain,weather);
            }
            if(earth>0.0) {
                Ground plants=Ground(vec3(0.0),vec2(0.0),0.93,0.0,0.0,0.0);
                park(plants,p,dx,dy,eye,variation,fine,lawn,weather,stain);
                // Ein Grashalm darf über einen niedrigen Fugenrand ragen.
                // Hohe Steinkronen bleiben auch in der Übergangszone sichtbar.
                float height=plants.crown-.47-.32*(g.crown-.43);
                earth=smoothstep(.17,.83,earth+.24*height);
                g.base=mix(g.base,plants.base,earth);
                g.tilt=mix(g.tilt,plants.tilt,earth);
                g.rough=mix(g.rough,plants.rough,earth);
                g.cavity=mix(g.cavity,plants.cavity,earth);
                g.trench*=1.0-earth;
                g.crown=mix(g.crown,plants.crown,earth);
                g.base*=1.0-0.97*earth*(1.0-earth);
            }
        }
        if(road>0.0) road_surface(g,p,axis,dx,dy,dist,edge,fine,stain,weather,road,width);
        float curb=smoothstep(-footprint,footprint,edge)*(1.0-smoothstep(.22-footprint,.22+footprint,edge));
        g.base=mix(g.base,vec3(0.21,0.204,0.196)*(0.82+0.28*fine),curb);
        g.crown=mix(g.crown,.94,curb);
        g.trench*=1.-curb;
        float foot=max(1.0-smoothstep(0.01,0.134,abs(edge)),
                       1.0-smoothstep(0.012,0.095,abs(edge-0.22)));
        float base_wall=1.0-smoothstep(0.02,1.39,wall);
        float shade=1.0-smoothstep(0.09,0.49,wall);
        g.base*=0.79+0.29*variation+0.14*fine;
        g.base*=1.0-0.32*foot-0.18*base_wall;
        ao=(1.0-0.38*foot)*(1.0-0.36*shade-0.21*base_wall)*(1.0-0.48*g.cavity);
        if(detail>0.0) {
            vec3 grain=textureLod(asphalt_n,p/2.39,scan_level(asphalt_n,width/2.39)).rgb;
            // Bodenkontakt enthält auch Stämme und Stadtmöbel. Dort, am
            // Gebäudesockel und in Rinnen bleibt feines Material liegen.
            float shelter=max(base_wall,smoothstep(0.013,0.20,local_shade));
            float margin=max(shelter,max(.61*g.trench,1.-smoothstep(.16,.78,abs(edge))));
            float fleck=smoothstep(0.14,0.47,stain+0.19*(grain.b-0.525));
            float grit=smoothstep(0.23,0.68,0.57*fine+stain+0.38*(grain.b-0.43));
            float silt=margin*grit*detail*(1.0-0.46*earth);
            // Organische Ablagerungen am Kai bilden sich vor allem in den
            // Fugen und am feuchten Rand, nicht über die ganze Promenade.
            float algae=(1.0-smoothstep(0.18,1.37,bank))*grit*detail;
            g.base*=mix(vec3(1.0),vec3(0.47,0.61,0.33),algae*(0.44+0.51*g.cavity));
            g.base*=mix(vec3(1.0),vec3(0.61,0.54,0.45),silt);
            // Blattreste aus dem Scan sammeln sich bevorzugt im Windschatten
            // und in den Säumen. Die Fahrspur bleibt weitgehend frei.
            float mulch=smoothstep(.047,.67,weather.b)*detail;
            mulch*=min(.94,.043+.75*margin+.16*g.cavity+.32*earth);
            vec3 leaf=mix(vec3(.086,.042,.016),vec3(.29,.156,.037),weather.r);
            g.base=mix(g.base,leaf,mulch);
            float deposits=fleck*(0.24+0.39*fine+0.31*margin)*(1.0-earth);
            g.base*=1.0-0.51*deposits;
            g.rough+=.14*silt-.11*deposits+.08*mulch;
            g.tilt+=(grain.rg-.5)*vec2(.71,-.71)*detail*(1.-.71*road+.38*silt);
            // Durch Fußverkehr plattgetretene Flecken mit ausgefransten Rändern.
            if(dist<14. && road<.1 && earth<.1){
                vec2 scale=p*2.39;
                vec2 cell=floor(scale);
                float value=hash21(cell+27.1);
                if(value<.217){
                    vec2 offset=vec2(hash21(cell+4.3),hash21(cell+11.7));
                    vec2 delta=(fract(scale)-.14-.72*offset)*vec2(.36,.48);
                    float radius=.011+.017*offset.y+.006*(grain.b-.5);
                    float aa=clamp(.39*max(length(dx),length(dy)),.001,.055);
                    float gum=(1.-smoothstep(radius*.67,radius+aa,length(delta)))*min(1.,radius/aa);
                    gum*=(1.-smoothstep(8.,14.,dist))*(1.-g.cavity);
                    g.base=mix(g.base,vec3(.035+step(.19,value)*.24)*vec3(1.,.92,.84),gum*.79);
                    g.rough=mix(g.rough,.63,gum);
                    g.tilt*=1.-.7*gum;
                }
            }
            // Ein weicher Standkontakt bleibt auch unter Vordächern sichtbar.
            float contact=(1.0-smoothstep(0.07,0.46,length(walker.xz-p)))*
                           (1.0-smoothstep(0.12,0.81,abs(walker.y)));
            g.base*=1.0-0.19*contact;
            ao*=1.0-0.39*contact;
        }
        float absorb=(1.-earth*.965)*(1.-smoothstep(72.,162.,dist));
        wet_surface(g,p,fine,dist,absorb,TIME,weather,max(length(dx),length(dy)),film);
    }
    if(distant>0.0) {
        vec2 far_uv=(p-world_area.xy)/world_area.zw;
        vec3 far_base=textureGrad(ortho,far_uv,dx/world_area.zw,dy/world_area.zw).rgb;
        float view_height=smoothstep(68.,174.,CAMERA_POSITION_WORLD.y);
        float mask=road*(1.-view_height)*(1.-smoothstep(470.,760.,dist));
        vec3 tar=vec3(.078,.082,.088)*(1.-wetness*.34);
        g.base=mix(g.base,mix(far_base*mix(.83,.43,view_height),tar,mask*.97),distant);
        g.tilt*=1.0-distant;
        ao=mix(ao,1.0,distant);
    }
    // Varianz der gefilterten Steigungen in die GGX-Verteilung übertragen.
    // Nur an aufgelösten Kanten breiter streuen, ebene Pfützen bleiben klar.
    // Ableitungen außerhalb aller ortsabhängigen Zweige bilden.
    vec2 tilt_dx=dFdx(g.tilt),tilt_dy=dFdy(g.tilt);
    float variance=min(.019,.084*(dot(tilt_dx,tilt_dx)+dot(tilt_dy,tilt_dy)));
    float alpha=g.rough*g.rough;
    g.rough=sqrt(sqrt(alpha*alpha+variance));
    vec3 n=normalize(vec3(g.tilt.x,sqrt(max(0.19,1.0-dot(g.tilt,g.tilt))),g.tilt.y));
    NORMAL=normalize((VIEW_MATRIX*vec4(n,0.0)).xyz);
    ALBEDO=max(g.base,vec3(0.003));
    ROUGHNESS=clamp(g.rough,0.055,0.99);
    // Thin water film approaches a dielectric F0 of 0.02. Retain the
    // stronger grazing reflections without giving wet stone a metal sheen.
    SPECULAR=mix(0.42,0.367,film);
    RADIANCE=vec4(0.);
    if(street_weight>.001 && film>.125 && dist<55.){
        // Perspective projection from the last reflected frame, independent
        // of the current view matrix. Keep normals and contact ripples.
        vec3 point=vec3(p.x,0.,p.y);
        vec3 view_dir=normalize(point-CAMERA_POSITION_WORLD);
        // Between captures the eye moves but the texture doesn't. The
        // reflected ray reaches a window or a pedestrian *beyond* the wet
        // plane. Reproject a point along that ray to compensate translation.
        // With coincident eyes this is exactly the original flat projection.
        vec3 plane_ray=view_dir*vec3(1.,-1.,1.);
        vec3 redirect=reflect(view_dir,n)-plane_ray;
        float behind=clamp(1.24*dist,3.8,15.5);
        float deflection=mix(.325,.14,smoothstep(.15,.44,g.rough));
        point+=plane_ray*behind+clamp(redirect*deflection,vec3(-.08),vec3(.08))*(dist+behind);
        vec4 ray=street_projection*vec4(point,1.);
        vec2 st=ray.xy/max(.01,ray.w);
        vec2 uv=vec2(.5)+vec2(.5,-.5)*st;
        float falloff=1.-smoothstep(.85,.998,max(abs(st.x),abs(st.y)));
        float weight=street_weight*falloff*step(.1,ray.w)*(1.-smoothstep(27.,55.,dist));
        weight*=smoothstep(.16,.73,film)*smoothstep(.21,.56,wetness);
        float scatter=.0015+.018*g.rough;
        vec3 reflected=textureLod(street_mirror,uv,0.).rgb*.54;
        reflected+=textureLod(street_mirror,uv+vec2(.0,scatter),0.).rgb*.23;
        reflected+=textureLod(street_mirror,uv-vec2(.0,scatter),0.).rgb*.23;
        // The planar buffer is display-referred and its high values are
        // capped. Restore room for the sun and lamps before the BRDF.
        float light=max(reflected.r,max(reflected.g,reflected.b));
        reflected*=1.+(.93+(1.-daylight)*1.38)*smoothstep(.27+.25*daylight,1.,light);
        RADIANCE=vec4(reflected,weight);
    }
    vec4 skyDome=ffm_field(vec3(p.x,.168,p.y));
    AO=ao*ffm_light(skyDome,vec3(0.,1.,0.))*(1.-local_shade*.68);
    ALBEDO*=1.-local_shade*.223;
#ifdef BODENZEIT_FARBE
    vec2 span=vec2(PROJECTION_MATRIX[0][0],abs(PROJECTION_MATRIX[1][1]))*.5/max(.01,-VERTEX.z);
    AO=min(AO,paving_contact(SCREEN_UV,VERTEX,NORMAL,INV_PROJECTION_MATRIX,span));
#endif
    AO_LIGHT_AFFECT=.281;
    IRRADIANCE=ffm_irradiance(vec3(p.x,.273,p.y),n);
}
