shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

// The nameplate, strings, case and full action share this pass. UV carries
// material id and MIDI number, no per-key instances or texture updates.
uniform float key_depth[88];
uniform float sustain;
uniform float daylight = 0.6;
uniform float lamps = 1.0;
uniform float guide = -1.;
uniform vec4 pads[10];
uniform vec3 left_wrist;
uniform vec3 right_wrist;
uniform bool playing = false;
uniform sampler2D harp : source_color, repeat_disable, filter_linear_mipmap_anisotropic;
varying vec3 p;
varying vec3 n;
varying float pressure;
varying flat int kind;

void vertex() {
    kind = int(round(UV.x));
    int key = int(round(UV.y)) - 21;
    pressure = 0.;
    if (key >= 0 && key < 88) {
        pressure = key_depth[key];
        if (kind == 15) {
            VERTEX.y += .011 * max(sustain, pressure);
        } else {
            // The balance rail lies behind the fallboard. A black key's
            // shorter projecting lever gives it slightly less vertical travel.
            float a = pressure*.042;
            VERTEX.y += (VERTEX.z-.166)*a;
            NORMAL.y += NORMAL.z*a;
            NORMAL.z -= NORMAL.y*a;
        }
    }
    if (kind == 16) VERTEX.y += (VERTEX.z-.212)*.089*sustain;
    p = VERTEX;
    n = MODEL_NORMAL_MATRIX * NORMAL;
}

float noise_at(vec2 st) {
    vec3 d = fract(st.xyx*vec3(.1031,.1030,.0973));
    d += dot(d,d.yzx+33.33);
    return fract((d.x+d.y)*d.z);
}

// Intersect the actual room radius and mullion spacing. Reflections
// follow the near polished surfaces as the player walks round the tail.
vec3 room(vec3 pos, vec3 r) {
    vec2 at = pos.xz + vec2(-9.45,7.53);
    vec2 ray = r.xz;
    float b = dot(at,ray);
    float a = max(.0001,dot(ray,ray));
    float t = (sqrt(b*b + a*(242.7364 - dot(at,at))) - b) / a;
    vec2 hit = at+t*ray;
    float h = pos.y + t*r.y;
    float arc = atan(hit.y, hit.x)*7.63944;
    float frame = abs(fract(arc)-.5);
    float panel = smoothstep(.007,.037,frame) * smoothstep(.11,.18,h)
        * (1.-smoothstep(3.43,3.55,h))*smoothstep(-3.75,-3.48,hit.y);
    float glint = exp(-65.*abs(frame-.031)) + .35*exp(-23.*abs(h-.21));
    vec3 reflection = mix(vec3(.104,.052,.022),vec3(.195,.161,.136),smoothstep(-.05,.15,r.y))
        * (.1+.52*lamps+.43*daylight);
    vec3 sky = vec3(.16,.27,.54)*.27 + daylight*vec3(.86,1.12,1.46);
    sky *= .52+.64*smoothstep(.04,1.61,h);
    reflection = mix(reflection,sky,panel);
    reflection += panel*glint*vec3(.92,.66,.42);
    // Two recessed lights above the action and tail, reflected through
    // the same world-space ray as the glass. Broaden the bloom at grazing.
    vec2 lamp = pos.xz + (3.4-pos.y)/max(.001,r.y)*ray;
    lamp.y -= clamp(round((lamp.y-.07)/1.85),0.,1.)*1.85+.07;
    float r2 = dot(lamp,lamp);
    reflection += lamps*vec3(1.,.72,.42)*(6.1*exp(-99.*r2)+.81*exp(-5.*r2))*step(.02,r.y);
    return reflection;
}

// Ground every fingertip on the reflective key. The local room lamps
// illuminate moving people without a shadow map, so cast the soft near
// field from measured pad positions and the two palms here.
float touch_shadow(vec3 key) {
    vec2 l=key.xz-left_wrist.xz-vec2(.0,.075);
    vec2 r=key.xz-right_wrist.xz-vec2(.0,.075);
    float palm=.29*exp(-min(dot(l,l),dot(r,r))*189.);
    float tips=0.;
    for(int j=0;j<10;j++) {
        vec2 d=key.xz-pads[j].xz;
        d.y*=.82;
        float dist=dot(d,d);
        float h=clamp(pads[j].y-key.y,.0,.083);
        float radius=.011+h*.61;
        tips=max(tips,.74*exp(-dist/(radius*radius)-h*34.));
    }
    return (1.-palm)*(1.-tips);
}

void fragment() {
    vec3 axis = normalize(n);
    vec3 ray = reflect(-normalize((INV_VIEW_MATRIX*vec4(VIEW,0.)).xyz),axis);
    vec2 st = vec2(p.x+p.z*.633,p.y+p.z*.917);
    float grain = noise_at(floor(st*1423.))-.5;
    float close = 1.-smoothstep(.76,3.8,length(VERTEX));
    vec3 base = vec3(.0063,.009,.014);
    vec3 extra = vec3(0.);
    float gloss = .15;
    float metal = .06;
    float shade = 1.;
    float specular = .41;
    float rim = pow(1.-clamp(dot(NORMAL,VIEW),0.,1.),4.);
    if (kind==0 || kind==14 || kind==17 || kind==21) {
        bool under = kind==14;
        vec3 reflection = room(p,ray);
        if (under) {
            float t = (p.y-.86)/max(.001,-ray.y);
            vec2 uv = (p.xz+t*ray.xz+vec2(.8,.0))/vec2(1.6,2.7);
            float mask = smoothstep(.0,.015,min(min(uv.x,1.-uv.x),min(uv.y,1.-uv.y)));
            vec4 board = texture(harp,uv);
            reflection = mix(reflection,board.rgb*(.44+lamps*1.16+.76*daylight),mask*board.a*step(.01,-ray.y));
        }
        if (kind==21) {
            float t = (p.y-.77)/max(.001,-ray.y);
            vec2 strike = p.xz+t*ray.xz;
            float key = (.611-strike.x)/.0235;
            float place = mod(round(key),7.);
            float offset = (place==3. || place==6.)?-.107:((place==1. || place==4.)?.107:0.);
            float ebony = (place==2. || place==5.) ? 0. : 1.-smoothstep(.207,.256,abs(key-round(key)-offset));
            float edge = smoothstep(.0,.049,min(fract(key),1.-fract(key)));
            float cover = step(abs(strike.x),.61)*step(abs(strike.y),.078)*step(.01,-ray.y);
            reflection = mix(reflection,vec3(.91,.814,.69)*edge*(1.-ebony*smoothstep(-.012,-.009,strike.y)),cover);
        }
        if (kind==17) {
            float stripe = sin((st.y+.003*sin(st.x*14.+st.y*27.))*621.);
            base = vec3(.012,.008,.013)+vec3(.007,.002,.001)*stripe*close;
        }
        if (under) base = vec3(.023,.011,.009);
        extra += reflection*((under?.127:.052)+.19*rim);
        if (!under && p.y>1.039) {
            // Grazing sky reflections on the horizontal lacquer are already
            // present in the environment. Preserve the edge of the lid.
            extra *= .49;
            specular = .325;
        }
        gloss = .109 + .024*grain;
        if (p.y<=1.039 || under) specular = .55;
    } else if (kind==1 || kind==2 || kind==5 || kind==6 || kind==7 || kind==12 || kind==16 || kind==18) {
        base = vec3(.876,.487,.137);
        if (kind==2) base=vec3(.39,.169,.049);
        if (kind==5) base=vec3(.648,.293,.074);
        if (kind==6 || kind==12 || kind==18) base=vec3(.52,.525,.48);
        if (kind==7) base=vec3(.63,.219,.069);
        gloss = (kind==5?.36:.218)+.07*grain;
        metal = .77;
        vec3 reflection = room(p,ray);
        extra += base*(reflection*.28+vec3(.08+.127*lamps));
    } else if (kind==3 || kind==4) {
        float a = p.z + p.x*.32 + p.y*.37;
        float phase = (a+.002*sin(p.x*11.+a*28.))*487.;
        float fibre = .23*sin(phase)+.11*sin(phase*2.9)+grain*.19;
        base = (kind==3?vec3(.173,.046,.017):vec3(.602,.305,.126))*(1.+fibre*close);
        gloss = .36;
        shade = kind==4?.64:.84;
    } else if (kind==8 || kind==15) {
        base = kind==8?vec3(.39,.009,.026):vec3(.21,.105,.065);
        gloss = .86;
    } else if (kind==9) {
        base = vec3(.069,.019,.016)*(1.+grain*.17);
        gloss = .407+grain*.19;
        shade = .61+.39*smoothstep(.469,.496,p.y);
        extra += vec3(.031,.01,.004)*rim;
    } else if (kind==10 || kind==11) {
        bool white = kind==10;
        base = white ? vec3(.916,.866,.746) : vec3(.004,.004,.006);
        shade = 1.-.46*smoothstep(.026,.087,p.z);
        if(white) {
            float key = (.611-p.x)/.0235;
            float place = mod(round(key),7.);
            float offset = (place==3. || place==6.)?-.107:((place==1. || place==4.)?.107:0.);
            float spread = abs(key-round(key)-offset);
            float contact = 1.-smoothstep(.24,.57,spread);
            if(place!=2. && place!=5.) shade*=1.-.44*contact*smoothstep(-.037,-.004,p.z);
            shade*=.64+.36*smoothstep(.747,.77,p.y);
        }
        if(playing) shade *= touch_shadow(p);
        gloss = white?.256:.208;
        extra += pressure*(white?vec3(.074,.042,.016):vec3(.044,.018,.006));
        float show = 1.-step(.3,abs(UV.y-guide));
        extra += show*vec3(.71,.332,.042)*(.72+.28*sin(TIME*6.));
    } else {
        base = vec3(.011,.008,.008);
        gloss = .63;
    }
    ALBEDO = base*mix(1.,shade,.45);
    EMISSION = extra + base*(.026+.037*lamps)*shade;
    ROUGHNESS = gloss;
    METALLIC = metal;
    SPECULAR = specular;
    AO = shade;
    AO_LIGHT_AFFECT = .58;
}
