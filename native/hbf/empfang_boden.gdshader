shader_type spatial;
render_mode ambient_light_disabled, diffuse_burley, specular_schlick_ggx;
#include "res://hbf/empfang_licht.gdshaderinc"

// Contact shadows, warm light and the reach of wet soles from each portal.
uniform sampler2D ground : repeat_disable, filter_linear_mipmap;
uniform sampler2D print_atlas : source_color, repeat_disable, filter_linear_mipmap_anisotropic;
uniform vec4 inlay;
uniform sampler2D patina : repeat_enable, filter_linear_mipmap_anisotropic;
uniform float daylight = .6;
uniform float rain = .0;
varying vec3 hall;
varying vec3 camera_ray;
varying vec3 surface;

void vertex() {
    // Clear the underlying city pavement at y=0. The sloped section
    // finishes flush with the 92 cm platform at the far end.
    VERTEX.y+=.011*(1.-clamp(VERTEX.y/.92,0.,1.));
    hall=VERTEX;
    camera_ray=hall-(CAMERA_POSITION_WORLD-MODEL_MATRIX[3].xyz)*mat3(MODEL_MATRIX);
    surface=NORMAL;
}

float stripe(float d,float w,float pixel) {
    return 1.-smoothstep(max(.0,w-pixel),w+pixel,abs(d));
}

float rectangle(vec2 p,vec2 size,float blur) {
    vec2 d=abs(p)-size;
    return 1.-smoothstep(-blur,blur,max(d.x,d.y));
}

// Blurred local reflection of the real window, gallery and pendant positions.
// The eye ray is intersected with their planes. No additional viewport.
vec3 polish(vec3 p,vec3 ray,float blur) {
    float up=max(ray.y,.018);
    // Intersect in the viewer's half-space only.
    float east=(-p.x)/max(.001,ray.x);
    float west=(56.+p.x)/max(.001,-ray.x);
    float side=(13.-p.z*sign(ray.z))/max(.001,abs(ray.z));
    float top=(10.-p.y)/up;
    float wall=min(min(east,west),min(side,top));
    float smudge=blur*(.62+wall*.116);
    vec3 at=p+ray*wall;
    vec3 sky=mix(vec3(.124,.173,.278),vec3(.923,.836,.641),daylight);
    vec3 light=vec3(.112,.097,.083);
    if(wall==east) {
        float z=abs(mod(at.z+4.535,9.07)-4.535);
        float doors=rectangle(vec2(z,at.y-1.6),vec2(3.12,1.53),smudge);
        float arch=rectangle(vec2(z,at.y-5.74),vec2(3.15,1.19),smudge);
        light+=sky*(doors*.91+arch*.83);
        light+=vec3(.317,.474,.763)*rectangle(vec2(z,at.y-4.1),vec2(2.42,.35),smudge);
    } else if(wall==west) {
        light+=mix(vec3(.224,.286,.369),vec3(1.,.616,.29),daylight)*.73;
    } else if(wall==side) {
        float x=min(abs(at.x+18.),abs(at.x+36.));
        float booth=rectangle(vec2(x,at.y-2.11),vec2(4.,1.68),smudge);
        vec3 hue=(at.z<0.)==(at.x<-26.)?vec3(.29,.571,.772):vec3(1.04,.486,.166);
        light+=hue*booth*(.61+stripe(at.y-3.5,.4,smudge));
        light+=sky*stripe(at.y-5.66,1.12,smudge)*.56;
    } else {
        light+=sky*(.64+.29*stripe(at.z,4.62,smudge));
    }
    float sign_d=(-30.8-p.x)/(abs(ray.x)<.001?.001:ray.x);
    vec3 board=p+ray*sign_d;
    float signs=rectangle(vec2(board.z,board.y-5.88),vec2(4.64,1.38),blur*(.8+abs(sign_d)*.14));
    light=mix(light,vec3(.126,.196,.313),signs*step(.0,sign_d)*step(sign_d,wall)*.88);
    // Arcade piers mask the bright shop fronts on both sides.
    float aisle=(6.22*sign(ray.z)-p.z)/(abs(ray.z)<.001?.001:ray.z);
    vec3 post=p+ray*aisle;
    float pier=abs(mod(post.x+7.86,9.65)-4.825);
    float cut=rectangle(vec2(pier,post.y-2.56),vec2(.539,2.77),blur*(.38+abs(aisle)*.09));
    light=mix(light,vec3(.095,.063,.041),cut*step(.0,aisle)*step(aisle,wall));
    vec3 globes=p+ray*((6.767-p.y)/up);
    float x=min(abs(globes.x+8.2),min(abs(globes.x+26.8),abs(globes.x+46.5)));
    float dist=length(vec2(x,abs(globes.z)-4.35));
    light+=vec3(1.,.723,.426)*2.68*stripe(dist,.43,smudge+.39)*step((6.767-p.y)/up,wall);
    return light;
}

void fragment() {
    vec3 n=normalize(surface);
    vec2 p=hall.xz;
    vec3 field=texture(ground,(p+vec2(56.,17.))/vec2(56.,34.)).rgb;
    vec4 chip=texture(patina,p*.79);
    vec4 fleck=texture(patina,p*3.7);
    vec4 mottled=texture(patina,p*.157);
    float fine=fleck.b-.5;
    float grit=chip.b-.5;
    vec2 fw=max(fwidth(p),vec2(.0001));
    float px=max(fw.x,fw.y);
    float near=1.-smoothstep(.012,.077,px);
    float width=abs(p.y);
    vec2 tile=p*vec2(1./1.2,1./.8);
    vec2 lines=abs(fract(tile+.5)-.5)*vec2(1.2,.8);
    vec2 visible=1.-smoothstep(vec2(.016),vec2(.232),fw);
    vec2 joints=vec2(stripe(lines.x,.0045,.5*fw.x),stripe(lines.y,.0045,.5*fw.y));
    joints*=visible*min(vec2(1.),.01/fw);
    float seam=max(joints.x,joints.y);
    float border=min(min(abs(width-4.8),abs(width-7.2)),abs(width-12.));
    float crosswalk=min(abs(p.x+9.6),min(abs(p.x+26.4),abs(p.x+46.8)));
    float trim=min(border,crosswalk);
    float band=stripe(trim,.276,px);
    float line=stripe(trim-.308,.023,px)*visible.y;
    float inset=stripe(trim,.071,px);
    float code=fract(sin(dot(floor(tile),vec2(13.313,2.246)))*792.29);
    float tone=.76+.235*code+.163*mottled.a;
    vec3 base=mix(vec3(.358,.294,.239),vec3(.094,.082,.074),band);
    base=mix(base,vec3(.371,.21,.115),inset);
    base=mix(base,vec3(.714,.482,.209),line);
    base*=tone*(.899+.169*chip.a+.31*grit+.54*fine);
    float spark=smoothstep(.71,.93,fleck.a+fine*.4);
    base+=vec3(.093,.081,.072)*spark*near;
    // The light guide has longitudinal ribs and crosswise attention fields.
    float trail=min(abs(width-1.97),abs(width-9.07));
    float path=stripe(trail,.153,fw.y);
    float dot_field=stripe(crosswalk,.295,fw.x)*stripe(trail,.305,fw.y);
    vec2 dots=fract(p*20.)-.5;
    float tactile=(1.-smoothstep(.19,.32,length(dots)))*dot_field;
    float relief=sin(125.664*trail)*near*path*(1.-dot_field);
    base=mix(base,vec3(.666,.624,.513)*(.83+grit*.33+.18*relief+.24*tactile),max(path,dot_field));
    // Inlaid flight wheel, polished high points and stone dust in the cuts.
    vec2 disc=vec2(-p.y,-p.x-21.62)/1.613;
    float medallion=1.-smoothstep(.988-px,.988+px,length(disc));
    if(medallion>.001) {
        vec2 st=mix(inlay.xy,inlay.zw,clamp(disc*.5+.5,vec2(.0),vec2(1.)));
        vec3 crest=texture(print_atlas,st).rgb;
        base=mix(base,crest*(.86+.33*chip.a+.53*fine),medallion);
        line=max(line,medallion*smoothstep(.22,.53,crest.r));
        seam*=1.-medallion;
    }
    float joint=min(abs(p.x+55.83),abs(p.x+48.));
    float metal_rim=stripe(joint,.128,fw.x);
    float expansion=stripe(joint,.036,fw.x);
    vec3 plate=mix(vec3(.32,.288,.241),vec3(.044,.041,.039),expansion);
    base=mix(base,plate*(.91+.22*grit),metal_rim*(1.-path));
    float slope=smoothstep(47.85,55.94,-hall.x);
    base=mix(base,base*vec3(.604,.676,.775),slope);
    base*=1.-.52*seam;
    float threshold=abs(mod(p.y+4.535,9.07)-4.535);
    float mat=rectangle(vec2(p.x+1.837,threshold),vec2(1.584,2.61),px);
    base=mix(base,vec3(.059,.055,.05)*(.95+.43*near*sin(p.x*214.)),mat);
    float walked=exp(-.173*width*width)+.79*exp(-.16*pow(abs(width-9.07),2.));
    float wet=field.b*smoothstep(.21,.828,chip.a+.236*mottled.a)*(.33+.61*rain);
    float buff=clamp(.17+.47*walked+.18*band+.31*mottled.a+.27*chip.a+wet,.0,1.1);
    // Abrasion at the entrance and dragging suitcase wheels in the main aisle.
    vec4 scar=texture(patina,p*vec2(.28,6.1));
    float scratches=smoothstep(.68,.92,scar.a+.187*fine)*walked*near;
    float dirt=smoothstep(.65,.97,mottled.a*.71+chip.a*.46+grit*.37);
    base*=1.-.154*dirt-.19*scratches-.224*wet;
    buff=clamp(buff-.19*dirt-.41*scratches-.38*slope,.0,1.1);
    float smoothness=(1.-mat)*(1.-max(path,dot_field)*.86)*(1.-seam*.82);
    vec2 perturb=(chip.rg-.5)*.064+(fleck.rg-.5)*.053+(mottled.rg-.5)*.019;
    perturb.y+=relief*.144;
    n=normalize(n+vec3(perturb.x,0.,perturb.y)*(.24+.76*near));
    vec3 eye=normalize(camera_ray);
    vec3 ray=reflect(eye,n);
    float grazing=pow(1.-clamp(-dot(eye,n),0.,1.),3.);
    vec3 mirror=polish(hall,ray,.72-.38*buff);
    vec3 ambient=vec3(.127,.146,.191)*(.77+daylight*.99)+vec3(.138,.098,.061);
    ambient+=vec3(.73,.424,.183)*(field.g*.572+field.b*.3);
    float distance_to_roof=hall.x+56.;
    float west=1.-smoothstep(-1.,18.,distance_to_roof);
    ambient+=vec3(.49,.29,.129)*daylight*west+borrowed_light(hall,n);
    float occlusion=field.r*(1.-.16*seam);
    ALBEDO=base*.66*occlusion;
    EMISSION=occlusion*(base*ambient+mirror*(.023+.078*buff+.245*grazing)*smoothness);
    ROUGHNESS=clamp(.531-.27*buff+.075*grit+.29*seam+.31*(1.-smoothness),.147,.9);
    METALLIC=.018+.36*line+.33*metal_rim;
    SPECULAR=.41;
    AO=occlusion;
    AO_LIGHT_AFFECT=.78;
    NORMAL=normalize(mat3(VIEW_MATRIX)*mat3(MODEL_MATRIX)*n);
}
