extends RefCounted

# Both materials use the same metre-scale scans, wetness and light cycle.
# Raw strings avoid depending on an editor-generated shader import.
const SHARED := """
#include "res://fx/lichtraum.gdshaderinc"
uniform float daylight : hint_range(0.0,1.0) = 1.0;
uniform float wetness : hint_range(0.0,1.0) = 0.0;
uniform sampler2DArray relief : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D weathering : filter_linear_mipmap, repeat_enable;

varying vec3 world_p;
varying flat vec3 wall_n;

float key21(vec2 p) {
    vec3 q = fract(vec3(p.xyx)*0.1031);
    q += dot(q,q.yzx+33.33);
    return fract((q.x+q.y)*q.z);
}
float patina(vec2 p) {
    vec2 i=floor(p);
    vec2 f=fract(p);
    f=f*f*(3.0-2.0*f);
    return mix(mix(key21(i),key21(i+vec2(1.0,0.0)),f.x),
               mix(key21(i+vec2(0.0,1.0)),key21(i+vec2(1.0)),f.x),f.y);
}
float nearest_edge(vec2 p,vec2 size) {
    vec2 d=min(p,size-p);
    return min(d.x,d.y);
}
vec3 right_axis(vec3 n) {
    return dot(n.xz,n.xz)>0.00001 ? normalize(vec3(n.z,0.0,-n.x)) : vec3(1.0,0.0,0.0);
}
vec3 surface_texture(vec2 p,vec2 dx,vec2 dy,int index) {
    return textureGrad(relief,vec3(p,float(index)),dx,dy).rgb;
}
// R is vertical water staining, G flaked paint and pores, B timber.
// Gradients come from the uninterrupted wall, including across windows.
vec3 finish_scan(vec2 p,vec2 dx,vec2 dy,vec2 scale,float seed) {
    vec2 shift=fract(seed*vec2(.371,.731));
    return textureGrad(weathering,p*scale+shift,dx*scale,dy*scale).rgb;
}

// Road dust clings to wet, porous patches. Evaporation leaves a paler
// salt margin above them. Use street height on both the skin and profiles.
void splashback(float y,vec2 surface,float rain,float amount,
        inout vec3 colour,inout float roughness) {
    float crust=surface.g+.36*surface.r;
    float rise=.105+.43*surface.r+.32*surface.g;
    float damp=1.-smoothstep(.0,.32,y-rise);
    float salt=smoothstep(.35,.91,crust)*(1.-smoothstep(.015,.16,abs(y-rise-.18)));
    float soil=(.094+.19*rain+.28*crust)*damp+.24*(1.-smoothstep(.008,.142,y));
    colour*=1.-min(.71,soil)*amount*vec3(.87,.916,1.);
    colour=mix(colour,vec3(.45,.402,.337),amount*(1.-rain)*salt*.23);
    roughness+=amount*(.105*salt-.138*rain*damp);
}
vec3 wall_detail(int k,vec2 p,vec2 dx,vec2 dy,vec3 across,vec3 up,float level,
        inout vec3 colour,inout float roughness) {
    float tile=k==0?2.7:k==1?2.1:k==2?1.25:k==3?3.2:2.4;
    float pitch=k==0?1.08:tile;
    vec2 size=vec2(1.0,-1.0)/tile;
    vec3 scan=surface_texture(p*size,dx*size,dy*size,k*2)*2.0;
    size=vec2(1.0,-1.0)/pitch;
    vec3 nr=surface_texture(p*size,dx*size,dy*size,k*2+1);
    vec2 relief_xy=nr.rg*2.0-1.0;
    float wear=patina(p*0.41);
    colour*=mix(vec3(1.0),scan*(0.947+wear*0.106),level*0.74);
    roughness=mix(roughness,clamp(nr.b+(wear-0.5)*0.146,0.36,0.96),level);
    return (across*relief_xy.x+up*relief_xy.y)*level*0.86;
}
"""

const SHELL := """
shader_type spatial;
render_mode cull_back, diffuse_burley, specular_schlick_ggx;
""" + SHARED + """
uniform sampler2DArray facades : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2DArray shops : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
#include "res://fx/spiegelstadt.gdshaderinc"
#include "res://world/zimmer.gdshaderinc"
uniform sampler2D aerial : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D south_aerial : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform vec4 south_area;
uniform sampler2D layout_map : filter_nearest, repeat_disable;
uniform vec4 bounds;

varying flat vec4 house;
varying flat vec2 metres;
#include "res://world/hausleben.gdshaderinc"
#include "res://world/hausfront.gdshaderinc"
#include "res://world/hauslicht.gdshaderinc"

// Each face carries a continuous tile coordinate, two physical tile sizes,
// and four unorm bytes (surface family, building seed, storeys, infill).
void vertex() {
    world_p=(MODEL_MATRIX*vec4(VERTEX,1.0)).xyz;
    wall_n=normalize(MODEL_NORMAL_MATRIX*NORMAL);
    house=floor(COLOR*255.0+0.5);
    metres=UV2;
}

vec4 parameter(int layer,int q) {
    return texelFetch(layout_map,ivec2(layer*4+q,47),0);
}

// Intersect the eye ray with the nearest return. Looking through a corner,
// the normal can belong to the side, the lintel or the sill.
float reveal_occlusion(vec2 p,vec2 size,vec3 ray,float depth,vec3 across,vec3 up,
        float weight,inout vec3 n) {
    vec2 left=mix(p,size-p,step(vec2(0.),ray.xy));
    vec2 travel=left/max(abs(ray.xy),vec2(.0001));
    vec3 face=travel.x<travel.y?-sign(ray.x)*across:sign(ray.y)*up;
    float through=clamp(min(travel.x,travel.y)*ray.z/max(depth,.005),.0,1.);
    n=normalize(mix(n,face,weight*.91));
    return (.87-.57*through)*(.72+.28*smoothstep(.0,.17,p.y));
}

vec3 finish_tint(int layer,float seed) {
    float a=key21(vec2(seed,7.17));
    float b=key21(vec2(seed,4.7));
    vec3 tint=vec3(0.88)+0.213*vec3(a,mix(a,b,0.43),b);
    if(layer==1||layer==13) {
        float colour=key21(vec2(seed,5.3));
        if(colour<.14)tint*=vec3(.864,.508,.352);
        else if(colour<.27)tint*=vec3(.476,.648,.742);
        else if(colour<.43)tint*=vec3(.529,.668,.479);
        else if(colour<.59)tint*=vec3(.98,.737,.437);
        else if(colour<.69)tint*=vec3(.577,.584,.558);
    }
    if(layer==2)tint*=mix(vec3(1.13,.774,.68),vec3(.667,.873,1.243),b);
    if(layer==0||layer==9)tint*=mix(vec3(.743,.479,.398),vec3(1.06,1.053,1.097),a);
    if(layer==3)tint*=mix(vec3(.68,.518,.428),vec3(1.04,1.295,1.26),b);
    if(layer==5||layer==8||layer==14)tint*=mix(vec3(.523,.596,.67),vec3(1.11,.945,.738),b);
    return tint;
}

// Base stones and precast slabs on blind walls. Their joints are measured
// in world metres and taper out before they are narrower than a pixel.
void stone_courses(vec2 p,vec2 pitch,float seed,float aa,float amount,
        vec3 across,vec3 up,inout vec3 colour,inout vec3 slope) {
    vec2 grid=p/pitch;
    grid.x+=seed*.314+.5*mod(floor(grid.y),2.);
    vec2 offset=(fract(grid+.5)-.5)*pitch;
    vec2 d=abs(offset);
    float width=min(d.x,d.y);
    float fade=1.-smoothstep(.005,.033,aa);
    float grout=1.-smoothstep(.004-aa,.008+aa,width);
    float stone=key21(floor(grid)+seed);
    colour*=1.+amount*((stone-.5)*.136-.516*grout*fade);
    float bevel=smoothstep(.002-aa,.007+aa,width)*(1.-smoothstep(.008,.015+aa,width));
    vec3 side=d.x<d.y?across*sign(offset.x):up*sign(offset.y);
    slope-=side*(.42*bevel*fade*amount);
}

// The entrance hall spans six panes. Its counter, lights, pillars and
// travertine floor are projected at their own depth. Applying the furniture
// photograph to a floor plane would otherwise pull chair legs forwards.
float box_at(vec3 p,vec3 inv_ray,vec3 lo,vec3 hi) {
    vec3 a=(lo-p)*inv_ray;
    vec3 b=(hi-p)*inv_ray;
    vec3 near_xyz=min(a,b);
    vec3 far_xyz=max(a,b);
    float t0=max(max(near_xyz.x,near_xyz.y),near_xyz.z);
    float t1=min(min(far_xyz.x,far_xyz.y),far_xyz.z);
    return t1>max(0.0,t0)?max(0.0,t0):10000.0;
}
vec3 business_hall(vec2 pane,vec2 span,vec3 ray,float id,float night,float aa) {
    vec3 p=vec3(pane,0.0);
    vec3 d=vec3(ray.x,-ray.y,ray.z);
    vec3 inv_ray=mix(vec3(-1.0),vec3(1.0),step(vec3(0.0),d))/max(abs(d),vec3(0.00001));
    vec3 t=mix(-p,vec3(span,5.75)-p,step(vec3(0.0),d))*inv_ray;
    float first=min(t.x,min(t.y,t.z));
    vec3 hit=p+d*first;
    float w=span.x;
    float h=span.y;
    float centre=w*(.4+.22*id);
    float counter_w=w*(.193+.064*id);
    float floor_shadow=1.0-.52*(1.0-smoothstep(0.0,.38,hit.y));
    vec3 lamp=mix(vec3(1.0,.685,.388),vec3(1.0,.885,.719),id);
    vec3 oak=mix(vec3(.189,.081,.034),vec3(.098,.071,.055),id);
    vec3 result=vec3(.23);
    if(first==t.y) {
        vec2 st=hit.xz/vec2(1.12,1.08);
        vec2 cell=abs(fract(st)-.5);
        float seam=smoothstep(.475,.499,max(cell.x,cell.y));
        if(d.y>0.0) {
            float led=1.0-smoothstep(.058,.071+aa,length(cell));
            float trim=1.0-smoothstep(.072,.093+aa,length(cell));
            result=vec3(.271,.252,.234)*(1.0-.17*seam-.36*trim)+lamp*led*2.15;
        } else {
            float tile=key21(floor(st)+id);
            float contact=smoothstep(.0,.44,max(abs(hit.x-centre)-counter_w,abs(hit.z-2.37)-.48));
            result=vec3(.158,.159,.145)*(.81+.24*tile)*(1.0-.37*seam)*(.34+.66*contact);
            result+=lamp*.074*exp(-abs(hit.z-1.6)*2.67)*step(abs(hit.x-centre),counter_w);
        }
    } else {
        float s=first==t.x?hit.z:hit.x;
        float surround=.18+.44*smoothstep(.28,h,hit.y);
        float spot=exp(-19.0*pow(abs(fract(s/1.26)-.5),2.0)/max(.25,h-hit.y));
        result=vec3(.42,.397,.355)*surround+lamp*spot*.14;
        // Walnut fins and a recessed warm light at the plaster return.
        if(first==t.z&&abs(hit.x-centre)>.28*w) {
            float grooves=smoothstep(.68,.77,fract(hit.x/.119));
            result=oak*(.62+.51*grooves);
        }
        if(first==t.z&&abs(hit.x-centre)<w*.171&&abs(hit.y-h*.55)<.436) {
            vec2 print_uv=vec2((hit.x-centre)/(w*.342)+.5,.5-(hit.y-h*.55)/.872);
            vec3 picture=textureLod(rooms,(vec2(2.0,1.0)+.17+.66*print_uv)/4.0,2.1).rgb;
            float rim=nearest_edge(print_uv,vec2(1.0));
            result=rim<.028?vec3(.037,.024,.016):picture*.52;
        }
        result+=lamp*.716*(1.0-smoothstep(.012,.029+aa,abs(hit.y-h+.21)));
        result*=floor_shadow;
    }
    float desk=box_at(p,inv_ray,vec3(centre-counter_w,.028,1.94),vec3(centre+counter_w,1.091,2.81));
    if(desk<first) {
        first=desk;
        vec3 q=p+d*first;
        float strip=smoothstep(.721,.861,fract((q.x+.12*q.z)*16.42));
        result=oak*(.766+.37*strip)*(.58+.42*q.y);
        if(q.y<.093)result=vec3(.039,.032,.029);
        if(q.y>1.019)result=vec3(.372,.34,.29);
        result+=lamp*.805*(1.0-smoothstep(.009,.027+aa,abs(q.y-.979)));
    }
    float sign_x=centre+counter_w*.47;
    float monitor=box_at(p,inv_ray,vec3(sign_x-.279,1.088,2.382),vec3(sign_x+.279,1.491,2.472));
    if(monitor<first) {
        first=monitor;
        result=vec3(.024,.031,.034);
    }
    float column_x=span.x*(id>.5?.14:.86);
    float post=box_at(p,inv_ray,vec3(column_x-.153,-.121,2.99),vec3(column_x+.153,h+.09,3.38));
    if(post<first) {
        vec3 q=p+d*post;
        float pattern=patina(q.xy*vec2(3.21,1.78)+id);
        result=vec3(.32,.288,.251)*(.61+.34*pattern)*(.76+.22*step(abs(q.z-2.99),.02));
    }
    return result*lamp*(.224+.548*night);
}

vec3 window_light(vec2 uv,vec2 size,vec3 ray,vec2 id,float tenant,int layer,int room_kind,
        float night,float distance_m,float fringe,float aa,float district) {
    float chance=key21(id+vec2(91.4,14.2));
    float owner=key21(id+vec2(72.0,-27.1));
    bool office=room_kind>0&&room_kind<4;
    bool tower=layer==6||layer==7;
    bool church=layer==10;
    float furnishing=key21(id+vec2(13.71,19.5));
    int room=church?9:office?8+int(furnishing*4.0):int(furnishing*8.0);
    float occupied=office?0.39:0.535;
    if(tower) {
        float shift=key21(vec2(id.y,house.y));
        float section=key21(vec2(floor(id.x*.23),id.y));
        occupied=shift<.31?.84:(section<.25?.59:.092);
    } else if(!church) {
        // A shared household or office suite plus a separate switch per
        // room. Keep unoccupied floors between pockets of evening light.
        occupied+=.43*(.5-tenant);
    }
    float lit=church?night:1.0-smoothstep(occupied*night-0.045,occupied*night+0.053,chance+0.047);
    float neon=district*night;
    lit=max(lit,neon);
    vec3 interior=vec3(0.21,0.175,0.128);
    if(distance_m<148.0) {
        float lod=clamp(log2(max(distance_m,3.8)*0.22),0.0,5.0);
        interior=room_at(uv,size,ray,office?4.7:3.53,room,owner>.51,lod);
        vec2 slope=ray.xy/ray.z;
        if(!church&&!tower&&distance_m<94.) {
            float arrangement=key21(id+vec2(4.3,1.9));
            // Part of the light reaches the near recess; the opposite
            // wall and ceiling below the pendant remain comparatively dim.
            vec2 pool=uv/size-vec2(.24+.54*owner,.32);
            float hotspot=1./(1.+dot(pool*pool,vec2(7.6,4.3)));
            float near=1.-smoothstep(54.,94.,distance_m);
            interior*=1.+near*(hotspot-.63)*.81;
            if(furnished_flats&&arrangement<(office?.6:.681)) {
                if(distance_m<73.)interior=inhabited(interior,uv,size,slope,arrangement,owner,tenant,lit,distance_m,aa,office);
            }else if(has_furnishings&&owner<.86) {
                // Remap the remaining choices over all sixteen original
                // inserts, staggered across neighbouring office suites.
                arrangement=fract(arrangement*3.17);
                if(office)arrangement=(2.*step(.5,arrangement)+mod(floor(id.x)+floor(id.y),2.)+fract(arrangement*2.))*.25;
                interior=front_room(interior,uv,size,slope,tenant,arrangement,office,lit,distance_m,aa);
            }
        }
        // The curtain hangs behind the sash and moves across the room as
        // the eye passes. Fold frequency is in metres, independent of UV.
        if((!office||district>.0)&&!church) {
            float drape=key21(id+vec2(7.4,13.3));
            interior=curtains(interior,uv,size,slope,drape,tenant,owner,aa,neon);
        }
        if(!church) {
            // Blinds run on a second plane in front of the curtains. In
            // offices use a shared fabric and independently adjusted drops.
            float drop=key21(id+vec2(17.3,1.61));
            float threshold=office?.59:.77;
            if(drop>threshold) {
                vec2 blind=uv+slope*.071;
                float drop_y=blind.y-size.y*(.094+.91*(drop-threshold)/(1.-threshold));
                float slats=.83+.165*cos(blind.y*112.)*(1.-smoothstep(.006,.019,aa));
                float rail=.51+.49*smoothstep(.009-aa,.027+aa,abs(drop_y+.013));
                vec3 shade=office?mix(vec3(.26,.281,.292),vec3(.54,.51,.437),key21(vec2(house.y,7.23))):
                    vec3(.478,.435,.377);
                interior=mix(interior,shade*slats*rail,.942*(1.-smoothstep(-aa,aa,drop_y)));
            }
        }
        interior=mix(interior,vec3(0.21,0.175,0.128),smoothstep(102.0,148.0,distance_m));
    }
    vec3 kelvin=office?mix(vec3(1.0,0.684,0.387),vec3(0.702,0.854,1.),owner):
        mix(vec3(1.18,.542,.22),vec3(.942,.894,.788),owner);
    if(!office&&furnishing>.816&&tenant>.47)kelvin=vec3(.562,.849,1.22);
    kelvin=mix(kelvin,mix(vec3(1.47,.224,.19),vec3(1.12,.23,.973),owner),neon);
    float dim=key21(id+vec2(4.0,12.0));
    if(office) {
        // More glass and less exposed room in offices. Side views should
        // read as reflected sky, not a row of illuminated plaster partitions.
        float forward=smoothstep(.18,.84,ray.z);
        interior*=.34+.48*forward;
    }
    float diffuse=office?.057+.173*dim:.086+.266*dim;
    if(tower) {
        // At long range the ceiling is more luminous than the room below.
        // Keep a mixture of warm fitted suites and cooler open-plan offices.
        float header=1.-smoothstep(.0,.32,uv.y/size.y);
        float office_light=(.82+2.35*dim)*(1.+.84*header);
        vec3 led=mix(vec3(1.,.693,.391),vec3(.714,.878,1.),key21(vec2(id.y,floor(id.x*.21))));
        // A suite reads as a single luminous floor beyond the point where
        // individual mullions and ceiling panels resolve to less than a pixel.
        float bank=smoothstep(164.,620.,distance_m);
        vec3 result=interior*(diffuse*daylight+.008)+lit*office_light*led*vec3(.156,.143,.129)*(1.+1.28*bank);
        if(house.z<=9.&&world_p.y>4.21&&world_p.y<19.2&&distance_m<89.&&ray.y<-.028) {
            result=showroom_ceiling(result,uv,ray,tenant,night,aa,distance_m);
        }
        return result*fringe;
    }
    return interior*(diffuse*daylight+.014+lit*kelvin*(.41+1.062*dim)*(office?.768:1.49))*
        (1.+neon*.62)*fringe;
}

// A roller in the outer guides hides the glass and the room, unlike the
// blinds behind the pane. Rebuild the three casements beneath the roller
// where the photograph has the same closed shutters every four floors.
void residential_window(vec2 hit,vec2 size,vec2 id,int layer,float aa,float amount,
        inout vec3 backing,inout float mask) {
    bool dark=layer==11;
    bool twins=dark||layer==12;
    float drop=key21(id+vec2(27.5,73.2));
    float extension=clamp((drop-.57)*2.42,.0,1.);
    float bottom=size.y*(dark?.102+.898*extension:extension);
    float distance_y=hit.y-bottom;
    float covered=1.-smoothstep(-aa,aa,distance_y);
    float bar=abs(abs(hit.x-.5*size.x)-(twins?.0:.16667)*size.x);
    float opening=smoothstep(.046-aa,.046+aa,bar);
    vec3 sash=dark?vec3(.039,.046,.054):vec3(.59,.58,.536);
    sash*=.34+.66*(1.-smoothstep(.032-aa,.039+aa,bar));
    vec3 slat=dark?vec3(.084,.093,.104):vec3(.474,.452,.401);
    float section=abs(fract(distance_y/.049+.5)-.5)*.049;
    float joint=(1.-smoothstep(.0,.004+aa,section))*(1.-smoothstep(.005,.016,aa));
    float lip=1.-smoothstep(.011-aa,.024+aa,abs(distance_y+.02));
    float guide=min(hit.x,size.x-hit.x);
    slat*=(1.-.39*joint-.48*lip)*(.57+.43*smoothstep(.0,.116,guide));
    vec3 base=mix(sash,vec3(.094,.12,.143),opening);
    backing=mix(backing,mix(base,slat,covered),amount);
    mask=mix(mask,opening*(1.-covered),amount);
}

void fragment() {
    vec3 n=normalize(wall_n);
    vec3 across=right_axis(n);
    vec3 upwards=cross(n,across);
    vec3 view_vector=CAMERA_POSITION_WORLD-world_p;
    float dist=length(view_vector);
    vec3 eye=view_vector/max(dist,0.005);
    vec3 ray=vec3(-dot(eye,across),dot(eye,upwards),max(0.034,dot(eye,n)));
    vec2 m=vec2(dot(world_p,across),dot(world_p,upwards));
    vec2 du=dFdx(m),dv=dFdy(m);
    vec2 dx=dFdx(UV),dy=dFdy(UV);
    vec2 d_air_x=dFdx(world_p.xz)/bounds.zw,d_air_y=dFdy(world_p.xz)/bounds.zw;
    float footprint=max(min(length(du),length(dv)),0.001);
    float fine=1.0-smoothstep(0.034,0.085,footprint);
    float soft=clamp(0.52*footprint,0.003,0.12);
    int tag=int(house.x);
    float seed=house.y;
    float y=world_p.y;
    float night=max(1.0-daylight,street_light.y*.76);
    bool quarter=world_p.x< -360.&&world_p.x> -890.&&world_p.z> -235.&&world_p.z<255.;
    float wet=wetness;
    float surface_rough=0.83;
    float metal=0.0;
    float specular=0.33;
    float glass=0.0;
    float shade=1.0;
    vec3 col=vec3(0.24);
    vec3 glow=vec3(0.0);
    vec3 delta_n=vec3(0.0);

    if(tag<15) {
        int layer=tag;
        // A grazing ray spans many more metres along the wall than up it.
        // Filter fine dividers on that axis even at arm's length.
        soft=max(soft,min(.086,.343*max(length(du),length(dv))));
        // On the southern survey and a few reversed fronts, increasing U
        // is physically to the left. Reverse the parallax, not the photo.
        float orientation=dot(vec2(dx.x,dy.x),vec2(du.x,dv.x))<0.?-1.:1.;
        vec3 window_axis=across*orientation;
        ray.x*=orientation;
        bool villa=layer==4&&orientation<0.&&world_p.z>1170.;
        vec4 layout_info=parameter(layer,1);
        vec4 rule=parameter(layer,2);
        vec3 border=parameter(layer,3).rgb;
        vec3 tint=finish_tint(layer,seed);
        float floor_no=(layout_info.y-UV.y)*layout_info.x;
        float below_eaves=(house.z-floor_no)*metres.y/layout_info.x;
        bool blank=house.w>0.5||floor_no< -0.003||floor_no>house.z+0.003;
        bool curtain=layer==6||layer==7;
        bool historic=period_house(layer);
        bool flats=layer==11||layer==12;
        bool steel=layer==3||layer==5||layer==8||layer==14;
        float detail=1.-smoothstep(74.,145.,dist);
        float drips=0.;
        float masonry=1.;
        if(blank) {
            // Never stretch the window image over a pediment or fire wall.
            col=mix(border,textureLod(facades,vec3(0.015,0.019,float(layer)),4.2).rgb,0.66)*tint;
            if(layer==4) col=vec3(0.689,0.631,0.554)*tint;
            if(layer==3||layer==9) col*=vec3(1.22,0.92,0.81);
            if(curtain) {
                col=textureGrad(facades,vec3(m/vec2(12.4,-15.6),float(layer)),du/vec2(12.4,-15.6),dv/vec2(12.4,-15.6)).rgb;
                glass=0.7;
                surface_rough=0.21;
                metal=0.48;
            }
        } else {
            vec3 photo=textureGrad(facades,vec3(UV,float(layer)),dx,dy).rgb;
            col=photo*tint;
            if(layer==4&&!villa) {
                // Preserve lime infill, vary the oak stain across houses.
                float oak=(1.-smoothstep(.085,.29,photo.g))*smoothstep(.018,.075,photo.r-photo.b);
                vec3 stain=mix(vec3(.412,.58,.716),vec3(1.37,1.02,.726),key21(vec2(seed,25.9)));
                col*=mix(vec3(1.),stain,oak);
            }
            vec2 p=fract(UV);
            ivec2 pix=ivec2(p*512.0);
            vec4 row_x=texelFetch(layout_map,ivec2(pix.x,layer*2),0);
            vec4 row_y=texelFetch(layout_map,ivec2(pix.y,layer*2+1),0);
            vec2 low=vec2(row_x.x,row_y.x),high=vec2(row_x.y,row_y.y);
            vec2 size=(high-low)*metres;
            vec2 front=(p-low)*metres;
            float edge=nearest_edge(front,size);
            float coverage=smoothstep(-soft,soft,edge);
            float bay=(floor(UV.x)+row_x.w)*(layer==4?2.:layer==14?8.:4.)+row_x.z;
            if(villa||(layer==2&&mod(seed,5.)>1.5)) {
                col=rendered_bay(front,size,bay,floor_no,seed,soft,villa,photo)*tint;
            }
            if(flats&&detail>.001) {
                vec3 wall=balcony_wall(front,size,bay,floor_no,seed,layer==11,soft);
                col=mix(col,wall*tint,detail);
            }else if((layer==1||layer==13)&&detail>.001) {
                // The old survey projects one triangular pediment over
                // every bay, including the ones with a flat stone lintel.
                // A pediment can straddle two lookup rows. Use one
                // continuous coat of limewash on the whole elevation.
                vec3 lime=layer==1?vec3(.693,.682,.627):vec3(.414,.509,.357);
                vec2 casing=min(front,size-front)+vec2(.127,.072);
                float relief_edge=min(casing.x,casing.y);
                float band=1.-smoothstep(.0,.032+soft,abs(relief_edge));
                float recess=1.-smoothstep(.04,.172,abs(relief_edge));
                col=mix(col,lime*tint*(1.-.185*band-.143*recess),detail*.928);
            }
            masonry=1.-coverage;
            if(!curtain&&detail>.001&&layer!=10) {
                // Projecting sills shade the wall. Their exposed ends
                // funnel water into two narrow trails beside the opening.
                float skirt=front.y-size.y;
                float side=max(-front.x,front.x-size.x);
                float end=side-size.x*(historic?.108:.062);
                float hood=1.-smoothstep(.0,.19,end);
                float ledge=hood*smoothstep(-soft,.065+soft,skirt)*(1.-smoothstep(.133,.53,skirt));
                float joint=1.-smoothstep(.0,.143+soft,abs(edge));
                float sun=ledge_shadow(front,size,dot(window_axis,street_sun.xyz),dot(n,street_sun.xyz),steel?.098:.233,soft);
                shade*=1.-detail*min(.73,.39*ledge+.237*joint+.39*sun);
                drips=(1.-smoothstep(.014,.129+soft,abs(end)))*smoothstep(.0,.124,skirt)
                    *(1.-smoothstep(.18,.76,skirt));
            }
            if(coverage>0.0005) {
                vec2 id=(floor(UV)+vec2(row_x.w,row_y.w))*10.0+vec2(row_x.z,row_y.z)+vec2(seed*3.77,seed*11.2);
                float tenant=key21(vec2(floor(bay/(rule.z==1.?4.:2.)),id.y)+vec2(seed,wall_n.z*37.));
                float deep=(1.0-smoothstep(54.0,108.0,dist))*layout_info.z*.77;
                vec2 hit=front+ray.xy*(deep/ray.z);
                float clearance=nearest_edge(hit,size);
                float pane=curtain?1.0:smoothstep(-soft,soft,clearance);
                vec2 shift=(clamp(hit,vec2(0.0),size)-front)/metres;
                vec3 back=photo;
                bool rebuilt=historic||flats||steel||layer==2;
                if(deep>.003&&!villa&&(!rebuilt||detail<.999))back=textureGrad(facades,vec3(UV+shift,float(layer)),dx,dy).rgb;
                vec4 threshold=parameter(layer,0);
                float mask=smoothstep(-0.027,0.032,dot(back,threshold.xyz)-threshold.w);
                vec2 tilt=vec2(.0);
                if(villa) {
                    float crossbar=min(abs(hit.x-.5*size.x),abs(hit.y-.29*size.y));
                    mask=smoothstep(.018-soft,.033+soft,crossbar);
                    back=mix(vec3(.672,.633,.52),vec3(.109,.13,.159),mask);
                }
                if(curtain)mask=max(mask,0.8);
                if(layer==10)mask*=0.49;
                if(detail>.001&&rebuilt) {
                    if(historic) {
                        // The solid cross is already at the OUTER face. A
                        // photographed cross floating on the recessed pane
                        // splits in two when the player walks past.
                        back=mix(back,vec3(.091,.118,.128),detail);
                        mask=mix(mask,1.,detail);
                        // The solid profile survey ends at the edge of
                        // the central district and above 34 m. Continue
                        // the same timber cross on the remaining openings.
                        vec2 rim=abs(world_p.xz-vec2(.0,-185.))-vec2(1170.,775.);
                        float outside=smoothstep(-8.,8.,max(rim.x,rim.y));
                        outside=max(outside,smoothstep(33.9,34.2,y+front.y-size.y));
                        if(outside>.001) {
                            vec2 d=abs(front-size*vec2(.5,.292));
                            float timber=outside*detail*(1.-smoothstep(.033-soft,.033+soft,min(d.x,d.y)));
                            back=mix(back,vec3(.473,.434,.366),timber);
                            mask*=1.-timber;
                        }
                    } else if(steel) {
                        sash_grid(hit,size,layer,soft,detail,back,mask);
                    } else {
                        residential_window(hit,size,id,layer,soft,detail,back,mask);
                    }
                    if(!steel&&dist<71.)
                        tilt=opened_sash(hit,size,ray.xy/ray.z,id,layer,historic,soft,
                            1.-smoothstep(41.,71.,dist),back,mask);
                }
                if(rule.z==1.&&detail>.001)office_shade(hit,size,id,tenant,detail,soft,back,mask);
                if(!curtain)mask*=smoothstep(-soft,0.037+soft,clearance);
                float jamb=coverage*(1.0-pane);
                if(jamb>0.001) {
                    float occlusion=reveal_occlusion(front,size,ray,deep,window_axis,upwards,jamb,n);
                    vec3 reveal=mix((villa?vec3(.46,.341,.247):border)*tint,col,.21)*occlusion;
                    col=mix(col,reveal,jamb);
                }
                col=mix(col,back*tint,pane*coverage);
                // Outer face of the frame, dark glazing bead, then glass.
                // A curtain wall has two pane axes per cell in the atlas.
                float frame=curtain?fine:detail;
                if(layer!=10&&frame>.001) {
                    float rail=curtain?min(clearance,abs(hit.x-size.x*.5)):clearance;
                    float width=curtain?.026:min(.048,.046*min(size.x,size.y));
                    float clear=smoothstep(width-soft,width+soft,rail);
                    float bead=smoothstep(width-.016-soft,width-.012+soft,rail);
                    vec3 metal_frame=vec3(.081,.088,.091);
                    vec3 sash=(curtain||rule.z>0.||layer==11)?metal_frame:mix(vec3(.48,.455,.392),border*tint,.33);
                    float profile=coverage*pane*frame;
                    col=mix(col,mix(sash,vec3(.014,.019,.02),bead),profile*(1.-clear));
                    mask*=mix(1.,clear,frame);
                    // Soft return shadow across the back plane. The head
                    // blocks more incident sky than the vertical jambs.
                    float edge_occlusion=1.-smoothstep(width,width+.145,rail);
                    float head=1.-smoothstep(.0,.074+deep,hit.y);
                    shade*=1.-profile*(.28*edge_occlusion+.24*head);
                }
                glass=coverage*pane*mask;
                if(glass>0.002) {
                    float rim=curtain?.94:.38+.62*smoothstep(-soft,.152+soft,clearance);
                    float fresnel=pow(1.0-clamp(ray.z,0.0,1.0),4.0);
                    float district=.0;
                    if(quarter&&!curtain&&layer!=10&&house.z>1.5&&key21(id+seed)<.157)
                        district=1.-smoothstep(12.7,17.4,y);
                    vec3 inside=window_light(hit,size,ray,id,tenant,layer,int(rule.z+0.5),night,dist,rim,soft,district);
                    glow=inside*glass*(1.0-0.8*fresnel);
                    // The view of the room continues across the open gap.
                    // Only the part covered by the leaf reflects the street.
                    delta_n+=upwards*tilt.y*glass;
                    glass*=1.-tilt.x;
                    float pane_tint=key21(id+vec2(11.0,3.7));
                    vec3 coating=curtain?vec3(.016,.052,.079):vec3(.011,.022,.03);
                    col=mix(col,vec3(.009,.011,.013),tilt.x*coverage*pane);
                    col=mix(col,coating*(.66+.57*pane_tint)+back*(curtain?.228:.052),glass);
                    surface_rough=mix(surface_rough,(curtain?.066:.079)+pane_tint*.043,glass);
                    if(curtain) {
                        // Thin-film colour and the changing brightness of the
                        // reflected horizon are coherent over a whole block.
                        float hue=key21(vec2(seed,613.1));
                        vec3 film=mix(vec3(.017,.041,.067),vec3(.068,.086,.093),hue);
                        float yaw_shift=dot(n.xz,vec2(.73,.41));
                        float ref_height=reflect(-eye,n).y+.033*(pane_tint-.5);
                        float horizon=smoothstep(.011,.223,ref_height-.053*yaw_shift);
                        col=mix(col,film*(.52+.71*horizon+.21*pane_tint)+back*.143,glass*.9);
                        glow+=vec3(.058,.093,.132)*horizon*glass*daylight*(.34+.87*hue);
                        float sunset=4.*daylight*(1.-daylight);
                        float sheen=1.-smoothstep(.025,.186,abs(ref_height-.052));
                        glow+=vec3(.124,.055,.021)*sunset*sheen*glass*(.47+.53*yaw_shift);
                        delta_n+=across*((pane_tint-.5)*.021)*glass;
                    }
                    metal=mix(metal,curtain?.56:.12,glass);
                    // A recessed pane sees less sky through the head and
                    // returns. Keep the thin-film tower response separate.
                    float reflectance=curtain?.681:(.41+.257*pane_tint)*(.56+.44*rim);
                    specular=mix(specular,reflectance,glass);
                    if(!curtain)surface_rough+=.078*(1.-pane_tint)*glass;
                    // A slight bow per insulating unit bends the existing
                    // street reflections continuously while the camera moves.
                    vec2 bend=hit/size;
                    if(curtain)bend.x=fract(bend.x*2.);
                    bend=(bend-.5)*(.012+.009*pane_tint);
                    delta_n+=(window_axis*(bend.x+(pane_tint-.5)*.021)-upwards*bend.y)*glass*fine;
                }
            }
        }
        if(curtain&&!blank&&floor_no<1.0&&y<5.4&&dist<124.0) {
            float axis_width=metres.x*.125;
            float hall_width=axis_width*6.0;
            float hall_height=metres.y/layout_info.x;
            float along=(UV.x*8.0-mod(seed,4.0))*axis_width;
            vec2 point=vec2(mod(along,hall_width),fract(floor_no)*hall_height);
            float closing=abs(fract(along/axis_width+.5)-.5)*axis_width;
            float cross_bar=abs(point.y-hall_height*.76);
            float rail=min(closing,cross_bar);
            rail=min(rail,min(point.y-.146,hall_height-.143-point.y));
            float visible=smoothstep(.017-soft,.043+soft,rail);
            float id=key21(vec2(seed,floor(along/hall_width)+29.11));
            vec3 hall=business_hall(point,vec2(hall_width,hall_height),ray,id,night,soft);
            float grazing=pow(1.0-clamp(ray.z,0.0,1.0),3.0);
            float influence=1.0-smoothstep(72.0,124.0,dist);
            glow=mix(glow,hall*visible*(1.0-.85*grazing),influence);
            col=mix(col,mix(vec3(.068,.073,.077),vec3(.022,.038,.049),visible),influence);
            glass=mix(glass,visible,influence);
            metal=mix(metal,mix(.68,.206,visible),influence);
            specular=mix(specular,.726,influence);
            surface_rough=mix(surface_rough,mix(.317,.076,visible),influence);
        }
        if(fine>0.0&&glass<.99) {
            float mineral=curtain?1.:.086+.914*masonry;
            delta_n+=wall_detail(int(layout_info.w),m+vec2(seed,0.0),du,dv,across,upwards,
                fine*mineral*(1.0-glass)*(layer==4&&!villa?0.42:0.89),col,surface_rough);
            if(layer==4&&!villa&&!blank) {
                vec3 oak=surface_texture(UV,dx,dy,10);
                delta_n+=((oak.x-.5)*window_axis+(oak.y-.5)*upwards)*1.75*fine*(1.0-glass);
            }
        }
        if(!curtain&&masonry>.001&&detail>.001) {
            // Weather whole elevations in metres, independent of the window
            // atlas repeat. The coarse wash survives when fine relief fades.
            float old=patina(m*vec2(.153,.113)+seed);
            float age=.409+.964*key21(vec2(seed,34.71));
            if(layer==5||layer==11)age*=.69;
            vec2 trace=finish_scan(m,du,dv,vec2(.151,-.093),seed).rg;
            float wear=masonry*detail;
            float stain=smoothstep(.285,.812,trace.r+.19*(old-.5));
            float ledge=1.-smoothstep(.0,1.82,abs(below_eaves));
            float wash=(.185+.355*ledge+wet*.147)*stain+drips*(.128+.341*trace.r);
            float dirt=age*(wash+.118*trace.g+.292*(old-.5));
            col*=1.-wear*min(.71,dirt)*vec3(.93,.975,1.);
            surface_rough+=wear*(.092*(trace.g-.28)-wet*wash*.28);
            if(fine>.001&&(layer==1||layer==13||layer==2||flats||layer==8))
                weathered_render(trace,old,age,drips,wear*fine,wet,across,upwards,col,surface_rough,delta_n);
            if(fine>.0&&(layer==0||layer==9||layer==8||layer==5)) {
                vec2 pitch=historic?(blank?vec2(.925,.428):vec2(.91,.387)):
                    (blank?vec2(1.72,.88):vec2(1.56,.809));
                float strength=blank?fine:fine*masonry*(historic?.81:.59);
                stone_courses(m,pitch,seed,soft,strength,across,upwards,col,delta_n);
            }
            if(y<1.6) {
                // Darker splashback and a narrow, chamfered plinth above
                // pavement level. Never paint across glazed apertures.
                float top=.54+.137*key21(vec2(seed,.927));
                float plinth=wear*(1.-smoothstep(top-soft,top+soft,y));
                vec3 stone=layer==9||layer==3?vec3(.228,.107,.079):vec3(.237,.216,.188);
                vec2 scale=finish_scan(m,du,dv,vec2(.461,-.514),seed).rg;
                col=mix(col,stone*tint*(.71+.55*old-.255*scale.g)+.13*col,plinth);
                splashback(y,scale,wet,wear,col,surface_rough);
                if(plinth>.01)stone_courses(m,vec2(.912,top*.5),seed,soft,plinth,
                    across,upwards,col,delta_n);
                float lip=1.-smoothstep(.0,.021+soft,abs(y-top));
                delta_n+=upwards*(lip*wear*.46);
                shade*=1.-wear*.38*(1.-smoothstep(.01,.038+soft,abs(y-top+.035)));
            }
        }
        shade*=1.0-0.31*(1.0-smoothstep(0.018,0.87,below_eaves))*step(0.0,below_eaves);
        if(y>4.24&&y<12.5&&night>.012&&!blank&&!curtain&&layer!=10) {
            // Grazing light above the projecting shop cornice. Centre
            // each fan on a masonry pier, aligned even on narrow parcels.
            float lamp=key21(vec2(seed,42.4));
            if(lamp<(historic?.377:steel?.31:.079)) {
                float repeats=layer==4?2.:4.;
                float a=abs(fract(UV.x*repeats+.5)-.5)*metres.x/repeats;
                float h=y-4.24;
                float width=.143+h*(.158+.27*lamp);
                vec3 bulb=historic?vec3(1.,.51,.207):vec3(.758,.643,.506);
                float cone=exp(-a*a/(width*width))*(1.-smoothstep(.18,8.26,h));
                glow+=col*bulb*(.76*night*cone*(1.-glass)*smoothstep(.0,.144,h));
            }
        }
    } else if(tag<=32) {
        int style=tag-16;
        int line=30+style;
        vec4 record=texelFetch(layout_map,ivec2(0,line),0);
        vec3 photo=textureGrad(shops,vec3(UV,float(style)),dx,dy).rgb;
        if(style==7) {
            // The original ten-metre survey photo contains a parked bike.
            // Reuse the matching clear brickwork from the opposite basement.
            if(UV.x<.394&&UV.y>.584) {
                vec3 patch=textureGrad(shops,vec3(1.0-UV.x,UV.y,7.0),vec2(-dx.x,dx.y),vec2(-dy.x,dy.y)).rgb;
                float blend=smoothstep(.594,.614,UV.y)*(1.0-smoothstep(.384,.394,UV.x));
                blend*=smoothstep(.162,.181,UV.x);
                photo=mix(photo,patch,blend);
            }
            float exterior=key21(vec2(house.z,seed));
            vec3 render_tint=mix(vec3(1.017,.782,.629),vec3(.767,.883,.977),exterior);
            photo*=mix(vec3(1.0),render_tint,smoothstep(.145,.435,dot(photo,vec3(.23,.59,.18))));
        }
        col=photo;
        surface_rough=0.615;
        float wall=1.;
        float sill_runs=0.;
        float peak=max(col.r,max(col.g,col.b));
        float sign_light=(style==7||style==4)?.0:smoothstep(.22,.82,peak)*smoothstep(1.93,3.36,y);
        glow=photo*sign_light*(.46+night*1.77);
        if(dist<174.0) {
            for(int j=0;j<6;j++) {
                if(j>=int(record.x))break;
                vec4 box=texelFetch(layout_map,ivec2(1+2*j,line),0);
                vec2 size=(box.zw-box.xy)*metres;
                vec2 p=(UV-box.xy)*metres;
                float aperture=nearest_edge(p,size);
                if(style==7&&box.w<.8&&p.y>size.y) {
                    // This ground storey has its own surveyed openings.
                    // Use the same metre-space sill ends as the floor above.
                    float side=max(-p.x,p.x-size.x)-.055*size.x;
                    float apron=p.y-size.y;
                    float track=1.-smoothstep(.013,.126+soft,abs(side));
                    sill_runs=max(sill_runs,track*(1.-smoothstep(.12,.79,apron)));
                }
                if(aperture< -soft)continue;
                vec3 info=texelFetch(layout_map,ivec2(2+2*j,line),0).xyz;
                bool home=style==7;
                bool door=box.w>.847;
                // Frame and hardware project from the street side. Deep
                // recesses are reserved for the older masonry openings.
                float depth=min(info.x,home?.186:door?.098:.079);
                vec2 hit=p+ray.xy*(depth/ray.z);
                float edge=nearest_edge(hit,size);
                float coverage=smoothstep(-soft,soft,aperture);
                float pane=smoothstep(-soft,soft,edge);
                wall=1.-coverage;
                float jamb=coverage*(1.-pane);
                glow*=1.-coverage;
                if(jamb>.001) {
                    float occlusion=reveal_occlusion(p,size,ray,depth,across,upwards,jamb,n);
                    vec3 trim=home?vec3(.36,.29,.221):vec3(.096,.089,.079);
                    col=mix(col,trim*occlusion,jamb);
                }
                if(pane<.001)break;
                vec2 q=clamp(hit/size,vec2(.0),vec2(1.));
                float cut=smoothstep(.016-soft,.101+soft,edge);
                float seal=smoothstep(.012-soft,.032+soft,edge);
                shade*=1.-coverage*pane*(.26*(1.-cut)+.17*(1.-smoothstep(.0,.224,hit.y)));
                // A shutter, a door or a posted notice has no open shop
                // behind it. Leave the photographed surface in its reveal.
                bool niche=info.y<.0;
                // The pharmacy's central sliding door shares its display
                // record with the two floor-to-ceiling side windows.
                bool fixed_front=niche||home||style==5||(style==14&&j==1);
                float display_depth=fixed_front?.0:min(info.z*.54,.385);
                vec2 goods=hit+ray.xy*(display_depth/ray.z);
                float visible=smoothstep(.014-soft,.07+soft,nearest_edge(goods,size));
                vec2 sample_uv=box.xy+clamp(goods/size,vec2(.0),vec2(1.))*(box.zw-box.xy);
                vec3 stock=textureGrad(shops,vec3(sample_uv,float(style)),dx,dy).rgb;
                col=mix(col,mix(vec3(.026,.025,.023),stock,seal),coverage*pane);
                if(niche) {
                    bool solid=style==4||home;
                    bool tint=style==3||style==16;
                    glass=solid?.0:coverage*pane*seal*(tint?.67:.33);
                    surface_rough=solid?(j==0?.42:.61):mix(.52,.092,glass);
                    metal=style==4&&j==0?.52:glass*.13;
                    specular=mix(.37,.682,glass);
                    glow+=stock*glass*(.128+night*(tint?1.19:.64));
                    break;
                }
                float rnd=key21(vec2(seed,style==5?1.:float(j)*3.41));
                // One reception area behind all three bank windows.
                vec2 origin=style==5?hit+(box.xy-vec2(.06,.09))*metres:hit;
                vec2 span=style==5?vec2(.9,.86)*metres:size;
                int room=style==5?11:int(info.y);
                vec3 inside=room_at(origin,span,ray,home?3.5:5.1,room,style!=5&&rnd>.45,
                    clamp(log2(max(1.0,dist/4.0)),0.0,5.0));
                float amount=home?.32+.37*rnd:style==6?.053:style==5?.19:.81;
                vec3 scene=mix(inside,stock,visible*amount);
                float sx=fract(q.x*max(1.0,floor(size.x/1.16+.5)))-.5;
                float cone=exp(-sx*sx*8.6/(.14+.88*q.y))*(1.0-.52*q.y);
                vec3 lamp=mix(vec3(1.0,.77,.53),vec3(.91,.97,1.0),smoothstep(.66,.93,rnd));
                if(quarter&&(style==1||(style>=9&&style<=12))){
                    lamp=mix(lamp,mix(vec3(1.55,.058,.13),vec3(1.19,.084,1.18),rnd),.54+.44*night);
                }
                float spot=(1.0-smoothstep(.008,.028+soft,length(vec2(sx,q.y-.047))))*(home?0.0:1.0);
                vec3 light=scene*lamp*(.57+.63*cone)*(.83+.17*cut);
                light+=spot*lamp*(1.46+1.44*night);
                glass=coverage*pane*seal;
                if(style==6)glass*=smoothstep(.012,.062,stock.b-stock.r);
                if(home) {
                    float rail=abs(hit.y-size.y*.33);
                    if(q.y>.33)rail=min(rail,abs(hit.x-size.x*.5));
                    glass*=smoothstep(.023-soft,.042+soft,rail);
                }
                col=mix(col,vec3(.015,.023,.029)+stock*.045*visible,glass);
                float fresnel=pow(1.0-clamp(ray.z,0.0,1.0),3.0);
                float intensity=home?.205+(.038+.495*step(.48,rnd))*night:.98+1.53*night;
                glow+=light*intensity*(1.-.81*fresnel)*glass;
                surface_rough=mix(.69,.091+wet*.026,glass);
                specular=mix(.31,.677,glass);
                metal=glass*.138;
                delta_n+=across*(patina(m*vec2(.88,.4)+seed)-.5)*.032*glass;
                break;
            }
        }
        if(fine>0.001&&glass<.98) {
            if(style==7||style==5) {
                // The sign, door and timber in the survey image retain
                // their own finish. Only bright mineral surfaces get relief.
                float mineral=smoothstep(.12,.42,dot(photo,vec3(.3,.55,.15)));
                delta_n+=wall_detail(style==5||y<1.1?1:0,m+seed,du,dv,across,upwards,
                    fine*(1.-glass)*mineral*.73,col,surface_rough);
                if(style==7&&wall>.001&&y<1.94) {
                    vec2 marks=finish_scan(m,du,dv,vec2(.412,-.321),house.z).rg;
                    float substrate=fine*wall*smoothstep(.047,.172,peak);
                    col*=1.-substrate*sill_runs*(.073+.25*marks.r);
                    splashback(y,marks,wet,substrate*.61,col,surface_rough);
                }
            } else if(style==6) {
                vec3 pub=surface_texture(UV,dx,dy,11);
                delta_n+=((pub.x-.5)*across+(pub.y-.5)*upwards)*1.52*fine*(1.0-glass);
            } else {
                vec3 marks=surface_texture(m,du,dv,12);
                delta_n+=((marks.x-.5)*across+(marks.y-.5)*upwards)*.187*fine*(1.0-glass);
            }
        }
        shade*=1.0-.36*smoothstep(3.45,4.2,y);
    } else if(tag<40) {
        vec2 st=(world_p.xz-bounds.xy)/bounds.zw;
        bool terrace=tag==35;
        if(south_area.z>0. && world_p.z>=south_area.y && world_p.x>=south_area.x && world_p.x<south_area.x+south_area.z){
            vec2 scale=bounds.zw/south_area.zw;
            vec2 uv_s=(world_p.xz-south_area.xy)/south_area.zw;
            col=textureGrad(south_aerial,uv_s,d_air_x*scale,d_air_y*scale).rgb;
        }else{
            col=textureGrad(aerial,st,d_air_x,d_air_y).rgb;
        }
        col*=terrace?.83:.63;
        surface_rough=terrace?.87:.72;
        if(fine>0.0)delta_n+=wall_detail(terrace?3:4,m,du,dv,across,upwards,fine*(terrace?.52:1.0),col,surface_rough);
        if(!terrace)col=mix(col,col*vec3(1.16,.94,.83),.31);
    } else {
        int layer=tag-40;
        col=parameter(layer,3).rgb*finish_tint(layer,seed);
        col*=house.z>.5?.79:1.07;
        if(layer==6||layer==7) {
            surface_rough=.28;
            metal=.61;
        } else if(fine>0.0) {
            delta_n+=wall_detail(layer==8?3:1,m,du,dv,across,upwards,fine*.72,col,surface_rough);
        }
    }
    float soil=1.0-smoothstep(.025,.77,y);
    shade*=1.0-.36*soil;
    float damp=(1.0-glass)*wet;
    ALBEDO=max(col*shade*(1.0-.176*damp),vec3(.002));
    ROUGHNESS=clamp(surface_rough*(1.0-.33*damp),.056,.992);
    SPECULAR=specular;
    METALLIC=metal;
    vec4 skyDome=ffm_field(world_p+n*.992);
    AO=mix(.55,1.0,shade)*ffm_light(skyDome,n);
    IRRADIANCE=ffm_irradiance(world_p+n*1.18,n);
    AO_LIGHT_AFFECT=.21;
    NORMAL=normalize(mat3(VIEW_MATRIX)*normalize(n+delta_n));
    RADIANCE=vec4(0.);
    if(glass>.015&&dist<44.){
        vec3 refl=reflect(-eye,normalize(n+delta_n));
        vec4 street=street_reflection(world_p+n*.28,refl,dist,surface_rough);
        street.a*=glass*.92;
        RADIANCE=street;
    }
    EMISSION=glow*mix(.69,1.0,shade);
}
"""

const TRIM := """
shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;
""" + SHARED + """
uniform bool modular=false;
// 1 plinth, 2 balcony, 3 entrance, 4 timber, 5 letterboxes, 6 planter,
// 7 carved casings, 8 rendered surrounds, 9 metal casings, 10 string courses.
uniform int profile_kind=0;
varying vec3 finish_colour;
varying flat float house_seed;
varying vec2 section_xy;
varying flat float section_key;
void vertex() {
    world_p=(MODEL_MATRIX*vec4(VERTEX,1.0)).xyz;
    wall_n=normalize(MODEL_NORMAL_MATRIX*NORMAL);
    finish_colour=COLOR.rgb;
    section_xy=VERTEX.xy;
    section_key=0.;
    if(modular) {
        finish_colour*=mix(vec3(1.0),INSTANCE_CUSTOM.rgb,COLOR.a);
        house_seed=INSTANCE_CUSTOM.a;
        if(profile_kind==2||profile_kind==6||profile_kind>=7) {
            vec3 centre=MODEL_MATRIX[3].xyz;
            section_key=key21(centre.xz+centre.y*vec2(.73,.41));
            if(profile_kind==7&&abs(UV.x-.42)<.003) {
                // A painted timber cross sits just inside the surround.
                // Size the mid rail and stile in metres, not as a fraction
                // of a possibly very wide or tall aperture.
                if(abs(VERTEX.x)<.03) {
                    VERTEX.x=sign(VERTEX.x)*.033/max(.6,length(MODEL_MATRIX[0].xyz));
                }else{
                    VERTEX.y=.708+sign(VERTEX.y-.708)*.034/max(.8,length(MODEL_MATRIX[1].xyz));
                }
                VERTEX.z-=.013;
                world_p=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
                if(house_seed<.21)finish_colour=vec3(.132,.093,.062);
                else if(house_seed>.843)finish_colour=vec3(.054,.103,.096);
                else finish_colour*=vec3(.817,.839,.853);
            }else if(profile_kind==7||profile_kind==8||profile_kind==10) {
                // Same quarry for the entire belt, slight stone-to-stone
                // shifts in tone. Sun and rain bleach the exposed profiles.
                finish_colour*=mix(vec3(.907,.839,.741),vec3(.993,1.027,1.094),house_seed);
                finish_colour*=.79+.276*section_key;
            }else if(profile_kind==9) {
                if(house_seed<.36)finish_colour*=vec3(2.28,1.354,.864);
                else if(house_seed>.804)finish_colour*=vec3(1.13,1.826,1.981);
            }
            if(profile_kind==6) {
                // Pigments and foliage density vary per box. Keep upper
                // and lower faces of a leaf in the same colour family.
                if(abs(UV.x-.86)<.002) {
                    if(house_seed<.21)finish_colour=vec3(.183,.216,.205);
                    else if(house_seed>.81)finish_colour=vec3(.362,.315,.27);
                    finish_colour*=.76+.36*section_key;
                }else if(abs(UV.x-.79)<.002) {
                    vec3 flower=section_key<.26?vec3(.7,.57,.316):
                        section_key<.48?vec3(.463,.085,.173):section_key<.72?
                        vec3(.462,.037,.023):vec3(.733,.646,.563);
                    if(section_key>.914)flower=vec3(.086,.139,.043);
                    finish_colour=mix(finish_colour,flower,.88);
                }else if(UV.x>.798&&UV.x<.832) {
                    finish_colour*=mix(vec3(.86,1.,1.24),vec3(1.34,.916,.779),section_key);
                }
            }
        } else if(profile_kind==4) {
            section_key=step(length(MODEL_MATRIX[1].xyz),length(MODEL_MATRIX[0].xyz));
        }
    } else {
        house_seed=0.0;
    }
}
void fragment() {
    vec3 n=normalize(wall_n);
    if(!FRONT_FACING)n=-n;
    vec3 dir=right_axis(n);
    vec3 up=cross(n,dir);
    vec2 p=vec2(dot(world_p,dir),dot(world_p,up));
    vec2 dx=dFdx(p),dy=dFdy(p);
    float footprint=min(length(dx),length(dy));
    float fine=1.0-smoothstep(.032,.068,footprint);
    float detail=1.-smoothstep(.057,.134,footprint);
    vec3 col=finish_colour;
    vec3 glow=finish_colour*max(UV.y,0.0)*(.15+(1.0-daylight)*1.48);
    vec3 delta=vec3(0.0);
    float rough=UV.x;
    float metal=1.0-smoothstep(.29,.48,rough);
    float wet=wetness*(1.0-metal*.8);
    bool wood=(profile_kind==3||profile_kind==4)&&rough>.46&&rough<.66;
    if(fine>.001&&!wood) {
        int material=profile_kind==1||profile_kind==2||profile_kind==8?0:rough>.69?1:3;
        delta=wall_detail(material,p+house_seed*8.,dx,dy,dir,up,
            fine*(rough>.67?.78:.19),col,rough);
    }
    if(detail>.001&&wood) {
        // The long members and the door transom carry horizontal grain.
        // Shift the two leaves independently of each other.
        bool horizontal=section_key>.5||(profile_kind==3&&abs(section_xy.y-.792)<.015);
        vec2 grain_uv=horizontal?p.yx:p;
        float board=profile_kind==3?step(.0,section_xy.x)*.427:0.;
        float fibre=finish_scan(grain_uv,horizontal?dx.yx:dx,horizontal?dy.yx:dy,
            vec2(1.217,-.61),house_seed+board).b-.5;
        vec3 stain=mix(vec3(.36,.6,.77),vec3(1.33,.96,.72),house_seed);
        if(profile_kind==3&&house_seed<.39) {
            vec3 coat=house_seed<.17?vec3(.069,.124,.144):vec3(.059,.121,.092);
            float preserved=smoothstep(-.49,-.19,fibre);
            col=mix(col,coat*(.68+3.45*finish_colour.r),preserved*.93);
            stain=vec3(.97);
        }
        col*=mix(vec3(1.),stain*(1.+fibre*.95),detail);
        rough+=.21*fibre*detail;
        delta+=(horizontal?up:dir)*(.29*fibre*fine);
    }
    if(detail>.001&&modular&&UV.x>.79&&UV.x<.85) {
        vec2 marks=finish_scan(p,dx,dy,vec2(.514,-.431),house_seed*8.).rg;
        float dirt=.091*marks.r+.147*marks.g;
        if(profile_kind==2) {
            // Streaking from the zinc coping and grime on the underside.
            float cap=1.-smoothstep(.0,.32,abs(section_xy.y-.79));
            float lower=1.-smoothstep(-.15,.048,section_xy.y);
            dirt+=.124*section_key+.39*cap*marks.r+.18*lower;
            col*=mix(vec3(1.),vec3(1.06,.96,.857),section_key*detail);
            if(section_xy.y>.0&&abs(n.y)<.2) {
                // Precast apron below the handrail. The recessed fields
                // darken under the coping and collect long wet streaks.
                float seam=abs(fract(section_xy.x*5.+.5)-.5);
                float join=(1.-smoothstep(.018,.056+footprint,seam))*fine;
                vec3 pigment=house_seed>.62?vec3(.752,.576,.45):vec3(.568,.636,.669);
                col*=mix(vec3(1.),pigment,.67*detail);
                dirt+=.19*join+.27*cap+.107*marks.r;
                delta+=dir*(join*.133);
            }
        }
        if(profile_kind==1) {
            float tile=p.x/(.817+house_seed*.23)+house_seed;
            float seam=abs(fract(tile+.5)-.5);
            float joint=1.-smoothstep(.003-footprint,.008+footprint,seam);
            dirt+=.193*marks.g+.105*key21(vec2(floor(tile),house_seed));
            dirt+=.43*joint*fine+.193*(1.-smoothstep(.05,.17,abs(section_xy.y-.89)));
            delta+=dir*(marks.g-.28)*.21*fine;
        }
        if(profile_kind==7||profile_kind==8||profile_kind==10) {
            float under=clamp(-n.y,.0,1.);
            float shoulder=1.-smoothstep(.0,.121,abs(section_xy.y-.93));
            float sill=1.-smoothstep(.0,.14,abs(section_xy.y));
            float edge=profile_kind==10?.41:max(shoulder,sill);
            // Particulate staining under the shelf and greenish run-off
            // on the unwashed lower corners of the painted frame.
            float run=(.14+.39*edge)*marks.r+(.17+.18*section_key)*marks.g;
            dirt+=.217*under+run;
            col*=1.-vec3(.063,.029,.112)*smoothstep(.18,.34,run)*detail;
            delta+=(dir*(marks.g-.31)+up*(marks.r-.38))*.164*fine;
        }
        col*=1.-min(dirt,.73)*detail;
        rough+=.13*detail*(marks.g-.26);
        if(world_p.y<1.3)splashback(world_p.y,marks,wet,detail,col,rough);
    }
    if(profile_kind==9) {
        metal=.63;
        rough=.335+.13*section_key;
    }
    if(profile_kind==3) {
        // A milk-glass transom above the wooden entrance, split by the
        // actual muntins. The brightest part sits behind the middle light.
        float dusk=1.-smoothstep(.161,.83,daylight);
        float on=smoothstep(.058,.54,house_seed+.59*dusk)*(.117+.883*dusk);
        vec2 v=section_xy-vec2(.0,.89);
        vec3 lamp=mix(vec3(1.,.531,.236),vec3(.98,.832,.65),house_seed);
        if(abs(UV.x-.17)<.003) {
            float centre=1./(1.+dot(v*v,vec2(23.,187.)));
            float frost=.5+.5*cos(section_xy.x*217.)*(1.-smoothstep(.005,.019,footprint));
            glow=lamp*on*(.252+.955*centre)*(.87+.22*frost);
            col=mix(col,vec3(.154,.165,.161),.76);
            metal=.087;
            rough=.341;
        }else{
            float pool=1./(1.+dot(v*v,vec2(5.,29.)));
            glow+=lamp*on*(pool*.26)*col;
            if(abs(UV.x-.42)<.002&&section_xy.x<-.39)glow+=lamp*(.18+.65*on);
        }
    }
    if(profile_kind==3&&world_p.y<.57&&fine>.001&&UV.x<.79) {
        // Shoe scuffs on brass kick plates, stone steps and door panels.
        vec2 scuff=finish_scan(p,dx,dy,vec2(1.23,-1.62),house_seed).rg;
        float dust=(1.-smoothstep(.05,.44,world_p.y))*fine;
        col=mix(col,vec3(.113,.087,.063),.38*dust*scuff.g);
        rough+=dust*(.13*scuff.r+.23*scuff.g);
    }
    if(profile_kind==3&&abs(UV.x-.29)<.005&&fine>.001) {
        // Tarnished brass stays bright and smooth where a hand rests.
        float polish=1.-smoothstep(.007,.026,abs(section_xy.y-.43));
        float tarnish=finish_scan(p,dx,dy,vec2(1.7,-2.16),house_seed).g;
        col*=1.+fine*(.24*polish-.51*tarnish*(1.-polish));
        rough+=fine*(.19*tarnish-.145*polish);
    }
    if(profile_kind==5&&abs(UV.x-.39)<.005&&footprint<.022) {
        // The letterbox profile has two columns of four enamel leaves.
        // Locate wear around each cylinder in local, unscaled coordinates.
        vec2 face=vec2(section_xy.x-sign(section_xy.x)*.244,mod(section_xy.y,.236));
        vec2 pin=(face-vec2(.157,.112))*vec2(.61,1.);
        float radius=length(pin);
        float fade=1.-smoothstep(.009,.022,footprint);
        float aa=max(.001,footprint*.57);
        float ring=1.-smoothstep(.014-aa,.016+aa,radius);
        float slot=1.-smoothstep(.001-aa,.003+aa,max(abs(pin.x),abs(pin.y)-.005));
        float wear=(1.-smoothstep(.016,.043,radius))*fade;
        col*=1.+.26*wear-.53*fade*(1.-smoothstep(.0,.008+aa,abs(radius-.017)));
        col=mix(col,vec3(.39,.381,.345)*(1.-.94*slot),ring*fade);
        rough-=.128*wear;
        metal=mix(metal,1.,ring*fade);
        delta+=(dir*pin.x+up*pin.y)*(21.*ring*fade);
    }
    float contact=.66+.34*smoothstep(.01,.52,world_p.y);
    ALBEDO=col*(1.0-.17*wet)*contact;
    AO=ffm_light(ffm_field(world_p+n*.81),n);
    AO_LIGHT_AFFECT=.24;
    IRRADIANCE=ffm_irradiance(world_p+n*.817,n);
    NORMAL=normalize(mat3(VIEW_MATRIX)*normalize(n+delta));
    METALLIC=metal*.62;
    ROUGHNESS=clamp(rough*(1.0-.312*wet),.058,.98);
    EMISSION=glow;
}
"""
