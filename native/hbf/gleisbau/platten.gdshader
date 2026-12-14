shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
#include "res://hbf/gleisbau/halle.gdshaderinc"
uniform sampler2D footprints : filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D gravel : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform float nose=-420.;

void fragment(){
    vec2 uv=p.xz;
    int k=int(finish.z+.5);
    float px=length(fwidth(uv));
    float near=1.-smoothstep(.013,.109,px);
    vec4 stone=texture(patina,uv*.917);
    vec4 stains=texture(patina,uv*vec2(.144,.273));
    float fleck=stone.b-.493;
    float heel=stains.a-.48;
    float occlusion=texture(footprints,(uv+vec2(240.,27.))/vec2(184.,54.)).r;
    float contact=mix(.105,1.,occlusion*occlusion);
    // Dynamic contact of the arriving MS 71 sweeps over the edge rather
    // than being baked permanently into the empty platform.
    float carriage=smoothstep(nose-149.,nose-144.,p.x)*(1.-smoothstep(nose-2.6,nose+.64,p.x));
    float lateral_shadow=1.-smoothstep(1.48,2.428,abs(p.z-3.68));
    contact*=1.-.786*carriage*lateral_shadow;
    vec3 n=vec3(0.,1.,0.);
    vec3 col=tint.rgb*.581;
    float rough=finish.x;
    float spec=.33;
    float normal_gain=.105;
    float grooves=0.;
    float reflected=.0;
    if(k==18){
        vec3 grit=texture(gravel,uv/2.63).rgb;
        float depression=1.-smoothstep(.1,.532,abs(abs(UV.x)-.751));
        float tie=1.-smoothstep(.119,.27,edge((p.x+74.43)/.653)*.653);
        float side=smoothstep(1.204,1.596,abs(UV.x));
        float aggregate=dot(grit,vec3(.237,.605,.158));
        float oil=1.-smoothstep(.072,.497,abs(UV.x));
        col=mix(col,vec3(aggregate)*vec3(.71,.706,.69)+vec3(.018,.004,.001)*depression,.954);
        col*=max(.064,.612+.47*fleck+.566*heel-.176*depression-.207*oil);
        contact*=.78-.364*tie-.18*side;
        normal_gain=.45;
        spec=.14;
    }else{
        bool across=k==16;
        vec2 tile=across?vec2(1.18,.59):vec2(.918,.459);
        vec2 q=vec2(p.x+74.,p.z-.13)/tile;
        q.x+=.5*mod(floor(q.y),2.);
        float tile_id=hash21(floor(q));
        float traffic=edge(p.x*.5+sin(p.z*.31)*.72);
        float along=across?abs(p.x+69.248):UV.y*.5-abs(UV.x);
        float line=across?along:abs(along-.812);
        float south=abs(p.z);
        float edge_dist=across?min(p.x+74.,-56.-p.x):along;
        float warning=1.-smoothstep(.139,.152,line);
        float curb=1.-smoothstep(.38,.4,edge_dist);
        float groove=max(line_aa(q.x,.00371),line_aa(q.y,.00704));
        float border=1.-smoothstep(.408,.431,edge_dist);
        float diesel=smoothstep(.338,.961,stains.a+.17*fleck);
        float antislip=line_aa(p.x*11.4,.155)*curb*near;
        float rib=line_aa((across?p.x:p.z)*21.5,.249)*warning;
        float way=0.;
        if(across){
            // Branch to each island from the tactile guide on the concourse.
            float lane=min(abs(p.z+.51),min(abs(p.z+15.93),abs(p.z-13.21)));
            float path=1.-smoothstep(.138,.148,lane);
            float dots=(1.-smoothstep(.31,.329,along))*(1.-smoothstep(.31,.329,lane));
            warning=max(warning,max(path,dots));
            rib=max(rib,line_aa(p.z*21.5,.254)*path);
            float knobs=1.-smoothstep(.173,.28,length(fract(uv*16.5)-.5));
            rib=mix(rib,knobs*near,dots);
            way=1.-smoothstep(.118,.133,abs(along-.523));
        }
        // Granite aggregate, isolated replacement slabs, and wheel scuffs.
        vec4 grit=texture(patina,uv*3.407);
        float chips=smoothstep(.6,.862,grit.b+.21*fleck);
        float rub=1.-smoothstep(.007,.036,abs(traffic-.216));
        float skid=.39*rub*smoothstep(.492,.783,stains.a)*near;
        col*=.807+tile_id*.307+fleck*.472+heel*.332-.293*diesel-.22*chips-skid;
        col+=vec3(.039)*smoothstep(.64,.83,grit.a)*near;
        col*=1.-.18*step(.986,tile_id);
        col=mix(col,vec3(.083,.078,.073)*(.921+heel*.331+fleck*.423),border);
        col=mix(col,vec3(.14,.143,.152)*(.938+fleck*.372-.207*antislip),curb);
        col=mix(col,vec3(.517,.498,.417)*(.876+.389*fleck+.197*heel),warning*.98);
        col=mix(col,vec3(.043,.047,.051),way*.89);
        if(across){
            float outer=abs(abs(p.z)-16.82);
            float stripe=(1.-smoothstep(.178,.192,outer));
            stripe=max(stripe,1.-smoothstep(.196,.209,abs(p.x+57.58)));
            stripe=max(stripe,1.-smoothstep(.131,.144,abs(p.x+73.154)));
            col=mix(col,vec3(.041,.045,.054),stripe*.87);
            float trim=1.-smoothstep(.006,.018,abs(outer-.221));
            col=mix(col,vec3(.319,.215,.091),trim);
        }
        grooves=mix(groove,line_aa((p.x+74.)/.963,.0046),curb);
        grooves=max(grooves,.71*line_aa(line-.147,.0036)*(1.-smoothstep(.16,.18,line)));
        col*=1.-.586*grooves-.347*rib;
        if(!across){
            float lip=1.-smoothstep(.048,.056,along);
            col=mix(col,vec3(.625,.604,.517),lip*.91);
            contact*=.94+.06*smoothstep(.015,.782,along);
        }
        float damp=sky.y*clamp(.19+heel*.51+.22*diesel,.0,.63);
        col*=1.-.23*damp;
        rough+=.094*heel+.069*fleck+.121*curb+.145*warning+.23*grooves-.23*damp;
        reflected=(1.-.73*warning)*(1.-.72*grooves)*(1.-.46*curb);
        if(across)n.x+=sin(uv.x*135.088)*.294*warning*near;
        else n.z+=sin(uv.y*135.088)*.294*warning*near;
        n.xz+=vec2(sin(q.x*6.283),sin(q.y*6.283))*grooves*.17;
    }
    n=normalize(n+vec3(stone.r-.5,.0,stone.g-.5)*normal_gain*(near+.151));
    vec3 ray=reflect(normalize(p-eye),n);
    vec3 bounced=hall_light(p,n);
    // Broad reflections in honed stone. Project the luminaire rows at their
    // true height. Filter the opposite gable reflection at shallow angles.
    vec2 lx=uv+ray.xz*(5.36-p.y)/max(.087,ray.y);
    float stripe=abs(lateral(lx.y)-1.588);
    float streak=(1.-smoothstep(.02,.98+px*2.,stripe))*(1.-smoothstep(-75.,-67.,lx.x));
    float gleam=1.-smoothstep(.1,.94,abs(ray.y));
    vec3 shine=vec3(1.,.754,.417)*streak*(.069+.101*lamp_level())*(.363+.637*gleam);
    float high=smoothstep(.01,.9,abs(ray.x));
    // Soft reflection of the fanlight, the guide panels and the white
    // lettering, broken by the polished grain under the vaulted ceiling.
    vec2 gable=vec2(p.z,p.y)+ray.zy*(-56.29-p.x)/max(.091,ray.x);
    float fan=1.-smoothstep(.487,1.26,length((gable-vec2(.7035,16.))/vec2(23.,17.)));
    float radial=1.-smoothstep(.004,.18,edge((gable.x+stains.a*2.7)/3.14));
    float mask=smoothstep(.16,.42,ray.x);
    float panes=fan*mask*smoothstep(8.,18.,gable.y);
    shine+=sky_color()*(.016+.037*high)*(.31+.61*gleam);
    shine+=sky_color()*.163*panes*(.742+.315*radial);
    shine+=vec3(.034,.091,.213)*mask*fan*exp(-abs(gable.y-6.2)*.49);
    shine*=reflected*max(.04,.691+1.094*heel+1.355*fleck+.37*sky.y);
    ALBEDO=max(col,vec3(.003));
    SPECULAR=spec;
    ROUGHNESS=clamp(rough,.21,.989);
    AO=contact;
    AO_LIGHT_AFFECT=.84;
    NORMAL=normalize(mat3(VIEW_MATRIX)*transpose(mat3(hall_inverse))*n);
    IRRADIANCE=vec4(bounced*.741,1.);
    RADIANCE=vec4(hall_reflection(ray)*.236,1.);
    EMISSION=(shine+col*bounced*.256)*contact;
}
void light(){
    if(!LIGHT_IS_DIRECTIONAL){
        DIFFUSE_LIGHT+=max(dot(NORMAL,LIGHT),0.)*LIGHT_COLOR*ATTENUATION*.191;
    }
}
