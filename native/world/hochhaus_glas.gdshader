shader_type spatial;
render_mode diffuse_burley,specular_schlick_ggx;

uniform sampler2D etagen : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D himmel : filter_linear, repeat_enable;
uniform sampler2D innen : source_color,filter_linear_mipmap,repeat_disable;
uniform sampler2D granit : source_color,filter_linear_mipmap_anisotropic,repeat_enable;
uniform float daylight=1.;
uniform float rain=0.;
uniform sampler2DArray facades : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2DArray shops : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
#include "res://fx/spiegelstadt.gdshaderinc"
#include "res://fx/lichtraum.gdshaderinc"

varying vec3 world_p;
varying flat vec3 wall;
varying flat vec4 panel;

void vertex(){
    world_p=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
    wall=MODEL_NORMAL_MATRIX*NORMAL;
    panel=CUSTOM0;
}

// Box integral of a repeating band, including multiple periods. Averaging
// to the same coverage keeps slender caps stable on distant moving views.
float band(float x,float width,float footprint){
    vec2 ends=fract(x)+.5*width+vec2(-.5,.5)*footprint;
    vec2 area=floor(ends)*width+min(fract(ends),vec2(width));
    return mix(clamp((area.y-area.x)/footprint,0.,1.),width,smoothstep(.57,1.34,footprint));
}

float shelter(vec3 dir,float site,float y){
    float k=dir.z/max(.001,abs(dir.x)+abs(dir.z));
    float angle=.5+sign(dir.x)*.25*(1.-k);
    float row=site*16.+clamp(y/16.,.0,15.)+.5;
    float horizon=textureLod(himmel,vec2(angle,row/float(textureSize(himmel,0).y)),.0).r;
    return smoothstep(.018,.19,horizon)*(1.-smoothstep(horizon-.037,horizon+.05,dir.y));
}

// Ray into a suite shared by four glass bays. The front layer is roughly
// two metres behind the pane. Side walls, a suspended ceiling and an end
// wall close the box. Never slide the artwork over a separate office.
vec3 office(vec2 uv,vec2 size,float sill,vec3 ray,vec2 pixel,float site){
    float row=floor(uv.y);
    vec2 id=floor(vec2(uv.x*.25,uv.y));
    float tile=mod(dot(id,vec2(3.,7.))+site+floor(row*.361),4.);
    vec2 extent=size*vec2(4.,1.-sill);
    vec2 point=vec2(fract(uv.x*.25)*extent.x,(fract(uv.y)-sill*.5)*size.y);
    vec2 travel=ray.xy/max(.075,ray.z);
    vec2 hit=(step(vec2(.0),travel)*extent-point)/max(abs(travel),vec2(.0001))*sign(travel+vec2(.000001));
    float d=max(.0,min(min(hit.x,hit.y),6.2));
    vec2 wall_uv=clamp((point+travel*d)/extent,vec2(.012),vec2(.988));
    float lod=clamp(log2(1.+46.*max(pixel.x,pixel.y)/max(ray.z,.27)),.0,4.);
    vec3 surface=textureLod(innen,vec2((tile+wall_uv.x)*.25,(1.-wall_uv.y)*.125),lod).rgb;
    if(hit.y<min(6.2,hit.x)){
        float u=point.x+travel.x*d;
        if(ray.y>.0){
            // A diffuse pool at each linear fitting keeps its average
            // visible even as the lens can no longer resolve the diffuser.
            vec2 grid=vec2(u/extent.x*3.,d*.448);
            vec2 w=max(pixel*1.35,vec2(.003));
            float strip=band(grid.x-.5,.084,w.x)*band(grid.y-.5,.64,w.y);
            float panel_gap=max(band(grid.y*3.,.019,w.y*3.),band(grid.x*3.,.018,w.x*3.));
            float beam=1.-smoothstep(.0,.54,length((fract(grid)-.5)*vec2(1.,.51)));
            surface=vec3(.409,.396,.364)*(.77+.49*beam-.29*panel_gap)+vec3(2.89)*strip;
        }else{
            surface=vec3(.164,.148,.125)*(.62+.38*wall_uv.x);
        }
    }else if(hit.x<6.2){
        float partition=band(.43*d,.043,max(.007,pixel.x));
        surface=vec3(.322,.298,.257)*(.6+.4*wall_uv.y-.42*partition);
    }
    if(d>2.04){
        vec2 fg=clamp((point+travel*2.04)/extent,vec2(.009),vec2(.991));
        vec4 contents=textureLod(innen,vec2((tile+fg.x)*.25,(2.-fg.y)*.125),lod);
        surface=mix(surface,contents.rgb,contents.a*smoothstep(2.04,2.13,d));
    }
    return surface*(.54+.46*smoothstep(.0,.81,d));
}

void fragment(){
    vec3 n=normalize(wall);
    vec3 right=vec3(n.z,0.,-n.x);
    vec3 V=CAMERA_POSITION_WORLD-world_p;
    float dist=length(V);
    vec3 eye=V/max(dist,.001);
    float incidence=clamp(dot(eye,n),.001,1.);
    float edge=pow(1.-incidence,4.);
    vec2 meters=panel.xy;
    int style=int(panel.w+.5);
    vec2 fp=max(vec2(.001),fwidth(UV));
    vec2 p=fract(UV);
    float closeup=1.-smoothstep(66.,145.,dist);
    float sharp=1.-smoothstep(.085,.56,max(fp.x,fp.y));
    vec2 coord=(UV+vec2(.0,17.*panel.z))/vec2(128.,256.);
    vec4 tenant=texture(etagen,coord);
    float pane=tenant.a-.56;
    float evening=max(1.-daylight,street_light.y*.71);
    float night=smoothstep(.018,.85,evening);
    float gold=4.*daylight*(1.-daylight);
    vec3 coat=pow(COLOR.rgb,vec3(2.2));
    vec3 trim=vec3(.243,.28,.295);
    float sill=.161;
    float post=.055;
    float pier=.0;
    float strong=.0;
    float stone=.0;
    if(style==1){
        // Commerzbank. Double-skin garden galleries sit between the cores.
        trim=vec3(.49,.505,.479);
        sill=.253;
        post=.081;
    }else if(style==2){
        trim=vec3(.115,.159,.178);
        sill=.126;
        post=.042;
    }else if(style==3){
        trim=vec3(.54,.51,.442);
        sill=.32;
        strong=.25;
        post=.086;
        stone=.74;
    }else if(style==4){
        trim=vec3(.235,.133,.094);
        sill=.283;
        post=.143;
        pier=band(UV.x*.333333,.129,fp.x*.333333);
        strong=.73;
        stone=.94;
    }else if(style==5){
        trim=vec3(.065,.092,.091);
        sill=.084;
        post=.041;
    }else if(style==6){
        trim=vec3(.484,.526,.521);
        sill=.15;
        pier=band(UV.x*.25,.068,fp.x*.25);
        strong=.72;
    }else if(style==7){
        trim=vec3(.391,.426,.414);
        sill=.152;
        post=.092;
        pier=band(UV.x*.5,.087,fp.x*.5);
        strong=.47;
    }else if(style==8){
        trim=vec3(.291,.299,.271);
        sill=.198;
        post=.055;
        strong=.4;
    }else if(style==9){
        trim=vec3(.39,.381,.349);
        sill=.249;
        post=.072;
        pier=band(UV.x*.5,.128,fp.x*.5);
        strong=.74;
        stone=.28;
    }else{
        trim=vec3(.352,.378,.363);
        sill=.205;
        post=.134;
        strong=.91;
    }
    float horizontal=band(UV.y,sill,fp.y);
    float vertical=max(pier,band(UV.x,post,fp.x));
    float cap=band(UV.y-sill*.44,.027,fp.y);
    float lower=band(UV.y+sill*.39,.017,fp.y);
    float glass=(1.-horizontal)*(1.-vertical);
    float frame=max(lower,max(cap,vertical));
    float division=band(UV.y,.012,fp.y);
    vec3 sheen=trim*(.4+strong*.49);
    vec3 sheet=mix(coat*.72,sheen,strong);
    vec3 structure=mix(sheet,trim*(.58+.42*cap),frame);
    structure*=1.-.49*division;
    vec3 diff=textureLod(etagen,coord,4.6).bgr;
    vec3 incoming=reflect(-eye,n);
    float occluded=shelter(incoming,panel.z,world_p.y)*smoothstep(24.,65.,dist);
    float facing=max(.0,dot(n,street_sun.xyz));
    float shadow=shelter(street_sun.xyz,panel.z,world_p.y)*facing;
    float sky=smoothstep(.012,.43,-eye.y);
    float open_sky=smoothstep(12.,102.,world_p.y);
    float line=smoothstep(-.04,.15,-eye.y);
    float shade=tenant.b;
    float cover=band(UV.y+.5*(shade+sill-shade*sill),shade*(1.-sill),fp.y);
    // Roller shades are just behind the glazing. Keep their blades out
    // of the signal when their projected pitch drops below a pixel.
    float blind=cover*(.8+.2*band(UV.y*42.,.71,fp.y*42.));
    float glint=.62+.42*sky+.13*line+.31*pane+.33*(diff.x-.24);
    vec3 reflected=coat*(.29+.48*open_sky+.19*daylight)*glint*(1.-.52*occluded);
    vec3 col=mix(structure,reflected+vec3(.042,.044,.043)*blind,glass);
    float fresnel=1.-.82*edge;
    vec3 ambient=vec3(.018,.046,.078)*daylight*(.19+.81*sky)*(.12+open_sky);
    float skyline=exp(-abs(eye.y+.088)*6.);
    ambient+=vec3(.113,.064,.029)*max(gold,.54*street_light.y*daylight)*skyline;
    ambient*=1.-.83*occluded;
    ambient+=vec3(.003,.008,.014)*(1.-daylight)*open_sky;
    vec3 warm=vec3(1.,.537,.231),cool=vec3(.628,.818,1.);
    vec3 lights=warm*tenant.r+cool*tenant.g;
    // The frosted ceiling fascia is brighter than the work surface. A
    // ribbon survives in the mip average when the whole floor is tiny.
    float ceiling=band(UV.y-.72,.197,fp.y);
    vec3 inside=lights*(.59+.87*ceiling+.23*mix(.5,p.y,sharp))*(1.-.62*blind);
    inside*=.027+.96*night;
    vec3 ray=vec3(-dot(eye,right),-eye.y,incidence);
    float recess=1.;
    if(closeup>.0){
        vec3 room=office(UV,meters,sill,ray,fp,panel.z);
        float active=smoothstep(.064,.217,tenant.r+tenant.g);
        vec3 lit=room*(vec3(.007,.012,.017)+daylight*(.017+.051*active)+(.17+night*2.16)*lights);
        inside=mix(inside,mix(lit,lights*(.068+.24*night),blind),closeup);
        // The metal cap and stone are proud of the window, slightly
        // occluding its view into the room at glancing angles.
        vec2 lip=vec2(post,sill)*.5;
        vec2 reach=ray.xy/max(.064,incidence)*(.049+.145*stone)/meters;
        vec2 edge_dist=min(p+reach,1.-p-reach)-lip;
        vec2 clear=smoothstep(-fp*.64,.034+fp*.64,edge_dist);
        float occlusion=1.-clear.x*clear.y;
        recess=1.-.91*closeup*occlusion;
        col=mix(col,trim*vec3(.213,.231,.284),glass*closeup*occlusion);
        inside*=recess;
        if(stone>.1){
            vec2 stone_uv=UV*meters*vec2(.65,.48);
            vec3 fleck=textureLod(granit,stone_uv,clamp(log2(1.+dist*1.14),.0,7.)).rgb;
            float joint=max(band(UV.x+.5,.009,fp.x),band(UV.y*3.,.012,fp.y*3.));
            col*=mix(vec3(1.),vec3(.73)+fleck*1.37-.27*joint,stone*(1.-glass)*closeup);
        }
    }
    vec3 glow=(inside*fresnel+ambient)*glass;
    float visibility=1.-smoothstep(.36,1.3,fp.x);
    vec2 bend=(p-.5)*vec2(.018,.013)*sharp+vec2(.017,.005)*pane*visibility;
    vec3 N=normalize(n+(right*bend.x+vec3(.0,bend.y,.0))*glass);
    float rough=mix(.319+stone*.363,.126+.041*pane+.032*rain,glass*recess);
    ALBEDO=max(col,vec3(.002))*(1.-rain*.18*(1.-glass))*(1.-.49*shadow);
    METALLIC=mix(.49*(1.-stone),.419,glass*recess);
    SPECULAR=mix(.39,.571,glass*recess)*(1.-.63*occluded);
    ROUGHNESS=rough;
    EMISSION=glow;
    NORMAL=normalize(mat3(VIEW_MATRIX)*N);
    AO=mix(.83,1.,open_sky)*(1.-.43*occluded);
    IRRADIANCE=ffm_irradiance(world_p+n*1.18,n);
    RADIANCE=vec4(0.);
    if(dist<44.&&glass>.01){
        vec4 street=street_reflection(world_p+n*.28,reflect(-eye,N),dist,rough);
        street.a*=glass*.92*recess;
        RADIANCE=street;
    }
}
