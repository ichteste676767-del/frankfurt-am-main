shader_type spatial;
#include "res://fx/lichtraum.gdshaderinc"
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;

// Forward is +Z. One shared mesh per body. The axle and hinge transforms
// happen before the model transform, also in the shadow pass.
instance uniform vec4 paint : instance_index(0); // linear RGB and plate
instance uniform vec4 motion : instance_index(1); // wheel angle, steer, door L/R
instance uniform vec4 lights : instance_index(2); // running, low beam, stop, indicator
instance uniform float fade : instance_index(3);
instance uniform vec2 suspension : instance_index(4);
instance uniform bool patrol : instance_index(5);
instance uniform vec4 rolling : instance_index(15);
uniform vec4 axle; // x, radius, front z, rear z
uniform vec3 wheel;
uniform vec3 hinge;
uniform float tail_y;
uniform bool coupe;
uniform bool vertical;
uniform float wet;
uniform sampler2D plates : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D blade_track : filter_linear,repeat_disable;
uniform sampler2D flake : filter_linear_mipmap,repeat_enable;
uniform bool grain_ready=false;
#include "res://verkehr/lack_wischer.gdshaderinc"
#include "res://verkehr/lack_coupe.gdshaderinc"
#include "res://verkehr/lack_rad.gdshaderinc"
uniform sampler2DArray shops : source_color,filter_linear_mipmap,repeat_disable;
uniform sampler2DArray facades : source_color,filter_linear_mipmap,repeat_enable;
#include "res://fx/spiegelstadt.gdshaderinc"
#include "res://verkehr/lack_baum.gdshaderinc"
#include "res://fx/gischt_perlen.gdshaderinc"
#include "res://verkehr/blech.gdshaderinc"
varying flat int slot;
varying vec3 local;
varying flat float shell;
varying flat float hub;
varying vec3 rest_normal;

// Evaluate the nearest scuff in the pre-hinge coordinates of this part.
// The signed half-length distinguishes torn metal from a dragged edge.
void abrasion(vec3 p,vec4 m,vec4 c,inout vec4 gouge,inout vec2 coat) {
    vec3 d=p-m.xyz;
    float u=dot(d.xz,vec2(-c.y,c.x));
    float rub=step(c.z,0.);
    float v=d.y+.011*sin(4.7*u+19.*m.z)+.018*u;
    v+=(1.-rub)*(.052*sin(6.*u)-.12*u);
    float r=m.w;
    vec3 q=vec3(max(0.,abs(u)-abs(c.z))/(.119+.32*r),
                v/(.063+r*(.237-.092*rub)),dot(d.xz,c.xy)/(.20+.24*r));
    float weight=1.-dot(q,q);
    if(weight>gouge.z) {
        gouge=vec4(u,v,weight,r);
        coat=vec2(c.w,rub);
    }
}

mat2 rotation(float a) { return mat2(vec2(cos(a),sin(a)),vec2(-sin(a),cos(a))); }
void vertex() {
    local=VERTEX;
    rest_normal=NORMAL;
    slot=int(UV2.x+.5);
    float g=UV2.y;
    float k=abs(g);
    hub=k<4.5?k:0.;
    if(slot==0 && COLOR.r>.98) {
        if(wash_cycle.y>0. && lights.x>.5) {
            float row=blade_position(paint.w)*24.;
            vec2 uv=vec2(round(COLOR.g*255.)+.5,row+.5)/vec2(90.,25.);
            VERTEX+=textureLod(blade_track,uv,0.).xyz;
        }
        COLOR.rgb=vec3(.009,.011,.014);
    }
    shell=(k<.5||k==5.) && slot!=10 && slot!=11 ? 1.:0.;
    if(bruise_a.w>0. && (k<.5||k==5.)) buckle(VERTEX,NORMAL);
    if(k>.5 && k<4.5) {
        bool front=k==1.0||k==3.0;
        vec3 centre=vec3(sign(g)*axle.x,axle.y,front ? axle.z : axle.w);
        vec3 p=VERTEX-centre;
        if(k<2.5) {
            float delta=front?(g>0.?rolling.x:rolling.y):sign(g)*rolling.z;
            // Cars parked in a row should not share a single wheel phase.
            float phase=fract((paint.w+1.)*(.3831+.03113*g));
            mat2 spin=rotation(motion.x+delta+6.283185*phase);
            p.yz=spin*p.yz;
            NORMAL.yz=spin*NORMAL.yz;
            if(slot==4) {
                // Flatten the rotating tread at the *current* patch, then
                // steer it with the upright. The rim stays circular.
                float load=clamp(.011+sign(g)*(-suspension.y)*.073+
                    (front?1.:-1.)*suspension.x*.082,.006,.016);
                float seat=1.-smoothstep(.0,.109,p.y+axle.y);
                p.y=max(-axle.y,p.y-seat*load);
                p.x+=sign(p.x)*seat*load*.49*smoothstep(.04,.12,abs(p.x));
            }
        }
        if(front) {
            float angle=atan(tan(motion.y)/(1.-sign(g)*axle.x*tan(motion.y)/(axle.z-axle.w)));
            mat2 steer=rotation(-angle);
            p.xz=steer*p.xz;
            NORMAL.xz=steer*NORMAL.xz;
        }
        VERTEX=centre+p;
    } else if(k==5.0) {
        vec2 axis=vec2(hinge.x*sign(g),hinge.z);
        mat2 door=rotation(g>0.0?motion.z:-motion.w);
        VERTEX.xz=axis+door*(VERTEX.xz-axis);
        NORMAL.xz=door*NORMAL.xz;
    } else if(k==7.0) {
        mat2 mount=rotation(.41888);
        mat2 turn=rotation(-motion.y*6.8);
        vec3 p=VERTEX-wheel;
        p.yz=transpose(mount)*p.yz;
        NORMAL.yz=transpose(mount)*NORMAL.yz;
        p.xy=turn*p.xy;
        NORMAL.xy=turn*NORMAL.xy;
        p.yz=mount*p.yz;
        NORMAL.yz=mount*NORMAL.yz;
        VERTEX=wheel+p;
    }
    // Suspension moves the sprung body only, never the wheel contact patches.
    if(k<.5 || k>4.5) {
        VERTEX.y-=axle.y;
        VERTEX.xy=rotation(suspension.y)*VERTEX.xy;
        VERTEX.yz=rotation(suspension.x)*VERTEX.yz;
        NORMAL.xy=rotation(suspension.y)*NORMAL.xy;
        NORMAL.yz=rotation(suspension.x)*NORMAL.yz;
        VERTEX.y+=axle.y;
    }
}

void fragment() {
    if(fade<1.0 && fract(52.982*fract(dot(FRAGCOORD.xy,vec2(.06711,.005837))))>fade) discard;
    if(!FRONT_FACING) NORMAL=-NORMAL;
    // Swatches are already linear THREE.Color values in the source batch.
    // Only the cabin vertex colours were encoded to sRGB at assembly time.
    vec3 base=COLOR.rgb;
    float exposure=.0;
    float glow=lights.y;
    float amber=step(.51,abs(lights.w))*step(.26,lights.w>1.5?abs(local.x):sign(lights.w)*local.x);
    vec3 indicator=vec3(5.8,1.24,.032)*amber;
    ROUGHNESS=.52;
    METALLIC=.08;
    AO=1.;
    SPECULAR=.5;
    vec3 world_p=(INV_VIEW_MATRIX*vec4(VERTEX,1.)).xyz;
    vec3 n=mat3(INV_VIEW_MATRIX)*NORMAL;
    vec3 ray=reflect(mat3(INV_VIEW_MATRIX)*(-VIEW),n);
    vec4 environment=vec4(0.);
    if((slot==1||slot==2||(slot==3 && hub==0.)||slot==13)&&length(VERTEX)<36.){
        environment=car_reflection(world_p,ray,length(VERTEX),.17);
    }
    if(slot==1 || slot==2) {
        // Metallic base under a second, sharper clear coat. The wet film
        // changes its width without colouring the specular highlights.
        base=slot==1 ? paint.rgb : base;
        if (patrol && slot==1) {
            float flank=smoothstep(.71,.81,abs(local.x));
            float band=local.y-.032*local.z;
            float blue=smoothstep(.475,.49,band)*(1.-smoothstep(.85,.865,band))*flank;
            float trim=smoothstep(.79,.80,band)*(1.-smoothstep(.828,.835,band))*flank;
            float bonnet=smoothstep(1.15,1.19,local.z)*smoothstep(.795,.87,local.y)*(1.-smoothstep(.695,.71,abs(local.x)));
            base=mix(base,vec3(.008,.069,.347),max(blue,bonnet));
            base=mix(base,vec3(.72,.86,.046),trim);
        }
        float incidence=1.0-abs(dot(NORMAL,VIEW));
        // A deeper colour face and a lighter, neutral roll-off at the
        // shoulder. Preserve pearl whites and high-visibility patrol bands.
        float metal=clamp(2.*(max(base.r,max(base.g,base.b))-min(base.r,min(base.g,base.b))),.0,1.);
        base*=.62-.16*metal+(.44+.15*metal)*incidence;
        // A metallic flake layer under neutral varnish. The base hue
        // survives a head-on view, grazing reflections stay untinted.
        METALLIC=slot==1?.46:.22;
        SPECULAR=.59;
        float veil=rain_glare(ray,wet);
        float lower=smoothstep(.075,.57,-ray.y);
        vec3 road=vec3(.038,.044,.055)*(.34+.66*street_light.x);
        environment=mix(environment,vec4(road,1.),lower);
        ROUGHNESS=mix(mix(.19,.132,wet),.365,veil);
        CLEARCOAT=.98;
        CLEARCOAT_ROUGHNESS=mix(.099-.054*wet,.348,veil);
        AO=.42+.58*smoothstep(.10,.82,local.y);
        if(slot==1 && grain_ready && length(VERTEX)<12.) {
            // Three planar samples in original panel space. The lacquer
            // follows an opened door and never slides under a passing car.
            vec3 w=rest_normal*rest_normal;
            w*=w;
            w/=max(.001,w.x+w.y+w.z);
            vec3 p=local*.769+mod(paint.w,83.)*.213;
            vec4 mask=texture(flake,p.zy)*w.x+texture(flake,p.xz)*w.y+texture(flake,p.xy)*w.z;
            float near_coat=1.-smoothstep(5.,12.,length(VERTEX));
            vec2 peel=mask.rg-.5;
            float fleck=mask.a-.5;
            float sparkle=smoothstep(.58,.988,dot(ray,street_sun.xyz));
            float finish=fract((paint.w+.5)*.381961);
            // Dust settles below the swage. Dried spray fans out behind
            // each arch and collects along the lower edge of the rear lid.
            float wheel_z=local.z>.0?axle.z:axle.w;
            float trail=wheel_z-local.z;
            float arch=1.-smoothstep(.0,.63,abs(trail-.46));
            float rear=1.-smoothstep(-2.,-1.42,local.z);
            float height=.43+.19*arch+.21*rear+.074*(mask.b-.5);
            float band=1.-smoothstep(.13,height,local.y);
            float grit=smoothstep(.15,.83,mask.b+fleck*.55);
            float road_film=(.15+.77*finish)*near_coat*band*(.28+grit*.89);
            vec3 earth=mix(vec3(.16,.131,.098),vec3(.081,.068,.054),wet);
            base=mix(base,earth,.27*road_film);
            base*=1.+near_coat*fleck*(.083+metal*.113+sparkle*.38);
            NORMAL=normalize(NORMAL+vec3(peel,0.)*near_coat*(.022+.018*road_film));
            CLEARCOAT_ROUGHNESS+=.29*road_film+near_coat*.032*fleck;
            ROUGHNESS+=.28*road_film+near_coat*.053*fleck;
            METALLIC*=1.-.54*road_film;
            CLEARCOAT*=1.-.78*road_film;
        }
        if(wet>.025 && length(VERTEX)<8.) {
            vec3 caps=beading(local,paint.w,wet,1.26)*(1.-smoothstep(4.,8.,length(VERTEX)));
            caps*=.69*smoothstep(-.38,.12,n.y);
            NORMAL=normalize(NORMAL+vec3(.067*caps.xy,0.));
            CLEARCOAT_ROUGHNESS+=.19*caps.z;
            ROUGHNESS+=.076*caps.z;
            environment=wet_reflection(environment,caps,street_light.x);
        }
    } else if(slot==3 || slot==5) {
        METALLIC=.88;
        ROUGHNESS=slot==3?mix(.155,.337,rain_glare(ray,wet)):.37;
        if(hub>.5) {
            float z=(hub==1.||hub==3.)?axle.z:axle.w;
            float radius=length(local.yz-vec2(axle.y,z))*.335/axle.y;
            if(hub>2.) {
                // The fixed calliper can be seen through the moving spokes.
                base=coupe?vec3(.39,.024,.011):vec3(.113,.105,.094);
                METALLIC=.49;
                ROUGHNESS=.34;
            } else if(slot==5 && base.r>.112) {
                float groove=cos(radius*1127.)*(1.-smoothstep(.0008,.0039,fwidth(radius)));
                base=vec3(.265,.25,.23)*(.94+.09*groove);
                METALLIC=.68;
                ROUGHNESS=.37+.045*groove;
            } else if(slot==3) {
                // Fine cast aluminium under a machined lip. The brake
                // disc and back of the barrel remain much less reflective.
                float edge=smoothstep(.211,.224,radius);
                METALLIC=.79;
                ROUGHNESS=mix(.28,.155,edge);
                float satin=fract(paint.w*.3819);
                base*=.68+.21*edge;
                if(satin>.72 && !vertical) base*=mix(.42,.91,edge);
            } else {
                METALLIC=.45;
            }
            AO=.50+.5*smoothstep(.05,.81,world_p.y);
            if(hub<2.5 && !vertical && abs(rolling.w)>3. && radius>.054 && radius<.216 && length(VERTEX)<15.) {
                vec2 radial=vec2(local.y-axle.y,-sign(local.x)*(local.z-z));
                float coverage=spoke_exposure(radial,radius,rolling.w);
                exposure=smoothstep(3.,11.,abs(rolling.w))*smoothstep(.054,.08,radius)
                    *(1.-smoothstep(.175,.216,radius))*.86;
                float level=fract(paint.w*.3819)>.72?.42:1.;
                vec3 alloy=vec3(.397,.415,.445)*level;
                vec3 rotor=vec3(.161,.152,.14);
                vec3 axis=vec3(1.,.0,hub==1.?-tan(motion.y):.0)*sign(local.x);
                vec3 face=normalize(mat3(VIEW_MATRIX)*mat3(MODEL_MATRIX)*axis);
                if(dot(face,VIEW)>.0) {
                    base=mix(base,mix(rotor,alloy,coverage),exposure);
                    NORMAL=normalize(mix(NORMAL,face,exposure*.88));
                    METALLIC=mix(METALLIC,.7,exposure);
                    ROUGHNESS=mix(ROUGHNESS,.36,exposure);
                }
            }
        }
    } else if(slot==4) {
        ROUGHNESS=.82-.29*wet;
        METALLIC=0.;
        SPECULAR=.34;
        AO=.56+.39*smoothstep(.02,.23,world_p.y);
    } else if(slot==6) {
        // Combine letters and digits at the gap between the two runs.
        // Explicit gradients prevent a blurry mip seam across atlas rows.
        float tile=mod(paint.w+step(.65625,UV.x)*floor(paint.w/128.)*43.,128.);
        vec2 cell=vec2(mod(tile,8.),floor(tile/8.));
        vec2 texel=vec2(.125,.0625);
        vec2 st=(clamp(UV,vec2(.004),vec2(.996))+cell)*texel;
        base=textureGrad(plates,st,dFdx(UV)*texel,dFdy(UV)*texel).rgb;
        // Two small dark fasteners in the white rim, with a bright lip.
        vec2 stud=(vec2(abs(UV.x-.5),UV.y)-vec2(.416,.905))*vec2(.52,.11);
        float width=clamp(fwidth(stud.y),.00045,.0034);
        float dot_radius=length(stud);
        float fixing=1.-smoothstep(.0022,.0038+width,dot_radius);
        base=mix(base,vec3(.064+.28*smoothstep(.0018,.0032,dot_radius)),fixing);
        EMISSION=base*glow*.145;
        ROUGHNESS=.42;
    } else if(slot==7 || slot==8) {
        METALLIC=.68;
        ROUGHNESS=.16;
        float drl=slot==8 ? 1.34*lights.x : 0.;
        float beam=slot==7?8.2:1.25;
        float blinker=slot==8?amber:0.;
        EMISSION=mix(vec3(.86,.939,1.)*(drl+glow*beam),indicator,blinker);
    } else if(slot==9) {
        METALLIC=.33;
        ROUGHNESS=.19;
        // Central high-mount light and bumper reflectors are separate from
        // the two active chambers under the outer red covers.
        bool centre=abs(local.x)<.225 && local.y>tail_y+.08;
        bool reflector=local.y<tail_y-(vertical?.42:.235);
        vec3 red=vec3(1.,.006,.002);
        if(centre) {
            EMISSION=red*6.4*lights.z;
        } else if(reflector) {
            EMISSION=red*.074*glow;
        } else {
            EMISSION=red*(glow*.52+lights.z*2.35);
            EMISSION=mix(EMISSION,indicator,amber*smoothstep(.5,.67,abs(local.x)));
            if(coupe && rolling.w<-.055 && abs(local.x)<.43) {
                EMISSION=vec3(3.55,3.8,4.);
            }
        }
    } else if(slot==10) {
        METALLIC=0.;
        ROUGHNESS=.76;
        AO=.64;
        base=pow(base,vec3(2.2))*.74;
    } else if(slot==11) {
        float line=step(.83,fract(26.*UV.y))*step(.5,UV.x);
        base=vec3(.012,.02,.031);
        EMISSION=lights.x*(vec3(.042,.146,.208)+line*vec3(.32,.23,.067));
    } else if(slot==12) {
        EMISSION=lights.x*vec3(.84,.446,.09);
    } else if(slot==13) {
        METALLIC=.35;
        ROUGHNESS=.14;
        CLEARCOAT=.72;
        CLEARCOAT_ROUGHNESS=.10;
    }
    if(coupe && (slot==1 || slot==2) && abs(local.z)>1.92 && local.y<.94) {
        vec3 ribbon=vec3(0.);
        coupe_insert(local,lights,broken_lens(local),base,ribbon,ROUGHNESS,METALLIC,CLEARCOAT,environment.a);
        EMISSION=ribbon;
    }
    if(bruise_a.w>0. && shell>.5 && length(VERTEX)<39.) {
        vec4 gouge=vec4(0.);
        vec2 coat=vec2(0.);
        abrasion(local,bruise_a,cut_a,gouge,coat);
        if(bruise_b.w>0.) abrasion(local,bruise_b,cut_b,gouge,coat);
        if(bruise_c.w>0.) abrasion(local,bruise_c,cut_c,gouge,coat);
        if(bruise_d.w>0.) abrasion(local,bruise_d,cut_d,gouge,coat);
        vec2 uv=gouge.xy;
        float pixel=max(.0001,fwidth(local.y));
        if(gouge.z>0.) {
            float scratch=chip_hash(floor(uv*vec2(6.,108.)));
            float grit=chip_hash(floor(uv*vec2(67.,92.)));
            float chip=chip_hash(floor(uv*vec2(16.,21.)+vec2(grit*.46,scratch*.46)));
            float rake=abs(fract(uv.y*31.+.076*sin(9.*uv.x)+.24*chip)-.5);
            float line=(1.-smoothstep(.01,.084+min(.12,pixel*21.),rake))*step(.42,scratch);
            float worn=smoothstep(.35,.95,gouge.z+.52*(scratch-.5)+.44*(grit-.5)+.66*(chip-.5));
            float smear=1.-smoothstep(.11,.25,gouge.w);
            float torn=worn*clamp(.06+.62*line+.26*grit+.18*gouge.w+.31*coat.y+.17*smear,0.,1.);
            vec3 steel=mix(vec3(.018,.016,.017),vec3(.42,.43,.45),smoothstep(.61,.86,chip*.63+grit*.37+line*.35));
            if(coat.x>=0.) {
                vec3 rgb=mod(floor(coat.x/vec3(2048.,32.,1.)),vec3(32.,64.,32.))/vec3(31.,63.,31.);
                steel=mix(steel,pow(rgb,vec3(2.2)),.76*smoothstep(.38,.75,scratch+.14*smear)*(.95-.63*line));
            }
            base=mix(base*(1.-.47*worn),steel,torn);
            METALLIC=mix(METALLIC,.47,torn);
            ROUGHNESS=mix(ROUGHNESS,.64-.38*line,worn);
            CLEARCOAT*=1.-worn;
            NORMAL=normalize(NORMAL+vec3((grit-.5)*.17,(scratch-.5)*.19,0.)*worn);
            environment.a*=1.-.69*worn;
        }
    }
    if(slot==7||slot==8||slot==9) {
        float loss=broken_lens(local);
        EMISSION*=1.-.989*loss;
        base=mix(base,vec3(.023,.021,.022),loss*.83);
        ROUGHNESS+=.29*loss;
    }
    // Static visibility in panel gaps, behind door handles, between
    // spokes and under the arch. Preserve direct window highlights.
    float occlusion=mix(1.-COLOR.a,.21,exposure);
    float access=1.-occlusion*.79;
    AO*=access;
    base*=1.-occlusion*.46;
    SPECULAR*=1.-occlusion*.32;
    RADIANCE=environment;
    ALBEDO=base;
    IRRADIANCE=ffm_irradiance(world_p,n);
}
