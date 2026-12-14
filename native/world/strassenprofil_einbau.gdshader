shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
#include "res://fx/lichtraum.gdshaderinc"

uniform sampler2D pattern : filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D mineral : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D tar : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D grain : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D patina : filter_linear_mipmap, repeat_enable;
uniform int part = 1;
uniform float limit = 149.;
uniform float wetness = .0;
uniform float daylight = 1.;
varying flat vec4 style;
varying flat vec2 axis;
varying vec3 world_p;
varying vec3 world_n;
varying float lateral;
varying float fade;

void vertex(){
    style = INSTANCE_CUSTOM;
    axis = normalize(MODEL_MATRIX[0].xz);
    lateral = VERTEX.z;
    vec3 centre = MODEL_MATRIX[3].xyz;
    float d = distance(CAMERA_POSITION_WORLD,centre);
    fade = 1.-smoothstep(limit*.68,limit,d);
    if(part<=2||part==6){
        // Exakter Gehrungsschnitt in der xz-Ebene. Gleise und
        // Rinnen bleiben auch über eine Zellgrenze hinweg verbunden.
        VERTEX.x += mix(style.x,style.y,UV.x)*VERTEX.z/style.z;
        if(part==6){
            vec2 p = (MODEL_MATRIX*vec4(VERTEX,1.)).xz;
            float crossing = abs(dot(p-vec2(-805.87,97.42),vec2(.621,.784)));
            float rise = smoothstep(2.2,5.3,crossing)*smoothstep(59.,72.,p.y)*(1.-smoothstep(116.,128.,p.y));
            VERTEX.y = .0017+(VERTEX.y-.0017)*rise;
        }else if(part==1){
            VERTEX.y *= mix(.16,1.,fade);
        }else{
            float centre_z = sign(VERTEX.z)*.7175;
            VERTEX.z = mix(centre_z,VERTEX.z,fade);
        }
    }else{
        VERTEX.xz *= fade;
    }
    if(fade<.003)VERTEX=vec3(0.);
    world_p = (MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
    world_n = normalize(MODEL_NORMAL_MATRIX*NORMAL);
}
vec3 local_slope(vec2 slope,vec2 along){
    return vec3(along.x*slope.x-along.y*slope.y,0.,along.y*slope.x+along.x*slope.y);
}
void fragment(){
    vec2 p = world_p.xz+world_p.y*vec2(.41,.78);
    vec3 flakes = texture(grain,p/3.46).rgb;
    vec3 dirt = texture(patina,p/2.97).rgb;
    float stain = dirt.b;
    vec3 n = normalize(world_n);
    vec3 rough_rock = vec3(flakes.x-.5,.0,.5-flakes.y);
    vec3 base;
    float rough,metal=.0,occlusion=1.,spec=.41;
    float detail = 1.-smoothstep(12.,38.,length(VERTEX));
    vec2 st = (UV-.5)*style.zw;
    vec2 footprint = fwidth(st);
    if(part==1){
        float channel = step(.95,UV.y);
        float light = fract(UV.y)*2.;
        vec3 granite = texture(mineral,p/2.81).rgb;
        granite = mix(granite,vec3(granite.g),.61)*vec3(1.,1.02,1.05);
        float pitch = max(1.,round(style.z*mix(.985,4.43,channel)));
        float run = UV.x*pitch+(flakes.r-.5)*.032;
        float seam = abs(fract(run+.5)-.5);
        float aa = max(.001,.47*fwidth(run));
        float w = mix(.007,.023,channel);
        float joint = (1.-smoothstep(.0,w+aa,seam))*min(1.,w/aa);
        float block = fract(sin(dot(vec2(floor(run),style.w),vec2(12.49,71.5)))*471.07);
        float wash = wetness*(.63+.37*channel);
        float soot = channel*smoothstep(.22,.91,dirt.g)*(.17+.37*dirt.r);
        base = granite*mix(.84,1.23,.65*style.w+.35*block)*mix(1.13,.53,channel);
        base *= light*(1.-joint*.65)*(1.-wash*.32)*(1.-stain*.47-soot*.43);
        base += vec3(.034,.024,.009)*soot;
        n = normalize(n+rough_rock*(.83-.34*wash));
        rough = clamp(.68+.15*joint+.12*stain-.44*wash,.16,.96);
        occlusion = min(light,1.)*(1.-.33*joint);
    }else if(part==2){
        float cross_pos = abs(lateral)-.7175;
        float roll = smoothstep(-.001,.006,cross_pos)*(1.-smoothstep(.05,.067,cross_pos));
        float recess = smoothstep(-.038,-.029,cross_pos)*(1.-smoothstep(-.01,.001,cross_pos));
        float seal = smoothstep(.061,.079,abs(cross_pos));
        float rust = clamp(stain*1.41+.34*dirt.g,.05,.79);
        vec3 steel = mix(vec3(.089,.081,.072),vec3(.132,.065,.028),rust);
        base = mix(steel,vec3(.276,.277,.267),roll);
        base = mix(base,vec3(.033,.028,.023),seal)*(1.-.69*recess);
        base *= fract(UV.y)*2.*(.85+.25*flakes.b);
        metal = (1.-seal)*(.55+.35*roll)*(1.-.75*recess);
        rough = clamp(.56-.27*roll+.24*recess+.12*rust-.17*wetness,.15,.86);
        n = normalize(n+rough_rock*(.42-.31*roll));
        occlusion = 1.-.77*recess;
    }else if(part==6){
        float dist = abs(lateral);
        float along = UV.x*max(1.,round(style.z*1.52));
        float seam = abs(fract(along+.5)-.5);
        float aa = max(.001,.46*fwidth(along));
        float joint = (1.-smoothstep(.0,.012+aa,seam))*min(1.,.017/aa);
        float crossing = abs(dot(p-vec2(-805.87,97.42),vec2(.621,.784)));
        float apron = smoothstep(2.2,3.6,crossing)*smoothstep(59.,72.,p.y)*(1.-smoothstep(116.,128.,p.y));
        if(UV.y<.95){
            vec3 gravel = texture(tar,p/3.46).rgb;
            float grease = 1.-smoothstep(.054,.214,abs(dist-.734));
            float oil = (1.-smoothstep(.03,.51,dist))*(.2+.67*dirt.g);
            float edge = 1.-smoothstep(.005,.017,abs(lateral-1.11));
            float border = 1.-smoothstep(.0,.028,abs(lateral-1.219));
            base = gravel*vec3(.85,.879,.94)*(.89+.41*flakes.b);
            base *= (1.-.41*grease-.26*oil)*(1.-.29*border)*(1.-.13*joint);
            base += vec3(.022,.012,.005)*grease;
            base = mix(base,vec3(.36,.35,.313),edge*apron*(1.-stain));
            base *= 1.-.41*wetness;
            rough = clamp(.72-.18*grease-.12*oil-.39*wetness,.15,.86);
            n = normalize(n+rough_rock*(1.97-.84*wetness));
            occlusion = 1.-.33*border-.11*grease;
        }else{
            float thin = (1.-smoothstep(.006,.036,fwidth(lateral)))*apron;
            float phase = (lateral-1.29)*111.65;
            float rib = smoothstep(.18,.48,cos(phase))*thin;
            vec3 stone = texture(mineral,p/2.39).rgb;
            base = mix(stone,vec3(.521,.50,.417),.52*apron);
            base *= fract(UV.y)*2.*(1.-.51*joint-.23*rib)*(1.-.36*wetness)*(1.-stain*.37);
            rough = .7-.34*wetness-.08*rib;
            n = normalize(n+rough_rock*.81+local_slope(vec2(.0,sin(phase)*.31*thin),axis));
            occlusion = 1.-.34*joint-.21*rib;
        }
    }else if(part==4){
        float metal_bar = step(1.5,UV.y);
        base = mix(vec3(.009,.007,.005),mix(vec3(.116,.115,.107),vec3(.152,.069,.023),
          clamp(.26*dirt.g+1.25*stain+.13*style.y,.0,.87)),metal_bar);
        base *= (.72+.43*flakes.b)*(1.-.17*wetness);
        metal = metal_bar*.67;
        rough = .78-.27*metal_bar-.22*wetness;
        n = normalize(n+rough_rock*.57);
        occlusion = .21+.79*metal_bar;
    }else if(part==5&&style.x<2.5){
        // Tastbelag mit gebrochenen Rippen bzw. diagonal versetzten
        // Noppen. Bei weniger als zwei Pixeln pro Raster bleibt Beton.
        bool dots = style.x>1.5;
        vec2 cell = st/.06;
        if(dots)cell.x+=.5*mod(floor(cell.y),2.);
        vec2 local = (fract(cell)-.5)*.06;
        float radius = dots?length(local):abs(local.y);
        float bump = dots?.012:.013;
        float ridge = 1.-smoothstep(bump-.003,bump+.003,radius);
        float flank = 1.-smoothstep(.0,.004,abs(radius-bump));
        vec2 incline = dots?local/max(radius,.001):vec2(.0,sign(local.y));
        float close = 1.-smoothstep(.006,.036,max(footprint.x,footprint.y));
        vec2 rel = abs(fract(UV*vec2(2.,6.)+.5)-.5);
        float seam = (1.-smoothstep(.002,.021,min(rel.x,rel.y)))*detail;
        vec3 stone = texture(mineral,p/2.76).rgb;
        base = mix(stone,vec3(.584,.552,.465),.68)*(.78+.18*ridge*close-.32*seam);
        base *= (1.-stain*.44)*(1.-.27*wetness);
        n = normalize(n+rough_rock*.68+local_slope(incline*flank*close*.49,axis));
        rough = .63-.13*ridge*close-.31*wetness;
        occlusion = 1.-.32*flank*close-.24*seam;
    }else if(part==5&&style.x>4.5){
        if(style.x>6.5){
            float lip = smoothstep(.008,.015,abs(st.y));
            float joint = smoothstep(.0,.006,abs(st.y)-.035);
            base = mix(vec3(.008,.006,.003),vec3(.118,.105,.083),lip)*(1.-.57*joint);
            rough = .53-.23*wetness;
            metal = .56*lip;
            occlusion = .31+.69*lip;
        }else{
            // Alter Leitungsaufbruch um die gusseiserne Fassung. Der
            // ausgesparte Innenkreis bleibt frei für den Bestandsdeckel.
            float radius = style.x>5.5?.39:.371;
            float rim = length(st)-radius;
            vec2 outline = abs(st)-style.zw*.466;
            float sd = max(outline.x,outline.y)+.018*(dirt.g-.5)+.038*(flakes.b-.5);
            if(sd>0.||rim<.0)discard;
            float aa = clamp(.42*max(footprint.x,footprint.y),.002,.067);
            float joint = (1.-smoothstep(.009,.025+aa,min(-sd,rim)))*min(1.,.026/aa);
            vec3 gravel = texture(tar,p.yx/2.78).rgb;
            base = gravel*vec3(.86,.884,.912)*(.64+.46*style.y)*(1.-joint*.52);
            base *= (1.-.46*wetness)*(1.-.25*stain);
            n = normalize(n+rough_rock*(1.71-.52*wetness)+local_slope(
                outline.x>outline.y?vec2(sign(st.x),.0)*joint*.11:vec2(.0,sign(st.y))*joint*.11,axis));
            rough = clamp(.72-joint*.21-wetness*.38,.148,.91);
            occlusion = 1.-.41*joint;
        }
    }else{
        float tile = part==3?style.x-1.:(style.x<3.5?12.:15.);
        vec2 art = vec2(UV.y,1.-UV.x);
        vec2 uv = (vec2(mod(tile,4.),floor(tile*.25))+clamp(art,.006,.994))*.25;
        float cast_depth = texture(pattern,uv).r;
        vec2 du = vec2(.00083,.0);
        vec2 height = vec2(texture(pattern,uv+du).r-texture(pattern,uv-du).r,
          texture(pattern,uv+du.yx).r-texture(pattern,uv-du.yx).r);
        float oil = smoothstep(.41,.94,cast_depth);
        float cavity = 1.-smoothstep(.1,.38,cast_depth);
        float rust = clamp(.27*dirt.r+1.23*stain+style.y*.19,.0,.95);
        vec3 steel = mix(vec3(.079,.075,.069),vec3(.149,.067,.024),rust);
        base = (steel+vec3(.103,.098,.091)*oil)*(1.-.78*cavity);
        base *= (.77+.39*flakes.b)*(1.-.26*wetness);
        metal = (.46+.28*oil)*(1.-rust*.63);
        n = normalize(n+rough_rock*.69+local_slope(vec2(height.y,-height.x)*.54*detail,axis));
        rough = clamp(.667+.15*cavity-.23*oil-wetness*.24,.14,.95);
        occlusion = 1.-.66*cavity;
    }
    ALBEDO = base;
    ROUGHNESS = rough;
    METALLIC = metal;
    SPECULAR = spec+.018*(1.-daylight);
    NORMAL = mat3(VIEW_MATRIX)*n;
    AO = ffm_light(ffm_field(world_p+vec3(.0,.11,.0)),n)*occlusion;
    AO_LIGHT_AFFECT = .46;
    IRRADIANCE = ffm_irradiance(world_p+vec3(.0,.18,.0),n);
}
