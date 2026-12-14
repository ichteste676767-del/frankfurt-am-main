shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;

#include "res://club/glanz.gdshaderinc"

uniform sampler2D cloth : source_color, filter_linear_mipmap_anisotropic, repeat_enable, hint_default_white;
uniform sampler2D baked : source_color, filter_linear_mipmap, repeat_disable;
uniform sampler2D grain : hint_normal, filter_linear_mipmap, repeat_enable;
uniform float relief=.0;
uniform vec4 dye : source_color = vec4(1.);
uniform float finish=.42;
uniform float metal=0.;
uniform int material_id=0;
uniform bool baked_surface;
uniform bool glass;
uniform bool prism;
uniform bool enamel;
uniform float polish;
uniform vec3 projector=vec3(1.,0.,0.);

void fragment(){
    vec3 n=normalize(NORMAL);
    if(relief>0.){
        // The studio mesh contains two UV sets, no stored tangent frame.
        vec3 dx=dFdx(VERTEX),dy=dFdy(VERTEX);
        vec2 tx=dFdx(UV),ty=dFdy(UV);
        vec3 a=cross(dy,n),b=cross(n,dx);
        vec3 t=a*tx.x+b*ty.x,bit=a*tx.y+b*ty.y;
        float scale=inversesqrt(max(1.e-18,max(dot(t,t),dot(bit,bit))));
        vec2 bump=texture(grain,UV).xy*2.-1.;
        n=normalize(n+scale*relief*(t*bump.x-bit*bump.y));
        NORMAL=n;
    }
    vec3 color=texture(cloth,UV).rgb*dye.rgb;
    if(enamel){
        vec2 stamp=vec2(fract(UV.x*3.)-.5,UV.y-.5);
        float foil=smoothstep(.35,.38,abs(stamp.y))*(1.-smoothstep(.42,.46,abs(stamp.y)));
        float medallion=1.-smoothstep(.197,.254,length(stamp*vec2(1.38,1.)));
        color=mix(color,vec3(.27,.044,.023),medallion*.91);
        color=mix(color,vec3(.97,.56,.14),foil+medallion*(1.-smoothstep(.05,.074,abs(stamp.x)+abs(stamp.y))));
    }
    float fres=pow(1.-clamp(dot(n,VIEW),0.,1.),2.);
    vec3 refl=mat3(INV_VIEW_MATRIX)*reflect(-VIEW,n);
    float highlight=pow(max(0.,dot(refl,normalize(vec3(.73,.41,.38)))),28.)
        +pow(max(0.,dot(refl,normalize(vec3(-.72,.35,-.65)))),43.);
    float rough=finish;
    if(baked_surface){
        vec3 illumination=texture(baked,UV2).rgb;
        if(material_id==3){
            // Vary the varnish with the parquet grain, retaining the joints.
            float growth=dot(color,vec3(.34,.52,.14));
            rough+=.096-.18*smoothstep(.018,.19,growth);
        }else if(material_id==1 || material_id==2){
            vec3 fibre=texture(cloth,UV*3.71).rgb;
            float nap=clamp(dot(fibre,vec3(1.7,1.,1.5)),.025,1.);
            color*=.81+.38*nap;
            rough+=.12*(nap-.4);
            if(material_id==2)color+=fres*(.22*color+vec3(.024,.009,.016));
        }
        // Let local lights model the cloth. Reserve the studio atlas for
        // indirect light and keep occluded areas between folds dark.
        vec3 indirect=mix(illumination,vec3(dot(illumination,vec3(.27,.58,.15))),.15);
        EMISSION=color*indirect*2.39;
        ALBEDO=color*.55;
    } else {
        ALBEDO=color;
        EMISSION=color*(.04+metal*.105*highlight+.022*fres);
    }
    if(polish>0. || metal>.0){
        float blur=clamp(.73+rough*9.3,.96,4.7);
        vec3 reflection=room_gloss(room_point,refl,blur);
        vec3 spec_tint=mix(vec3(1.),color,metal*.85);
        float strength=polish*(.23+.72*fres)+metal*(.59+.62*fres);
        // The raised stage occludes the back wall for rays from the floor.
        if(material_id==3 && refl.z<0.){
            float along=max(0.,(room_point.z+5.)/max(-refl.z,.01));
            float intercept=room_point.x+along*refl.x;
            float clear=smoothstep(.4,.72,along*refl.y);
            strength*=mix(clear,1.,smoothstep(6.1,6.6,abs(intercept)));
        }
        EMISSION+=reflection*spec_tint*strength;
    }
    if(material_id==3){
        // A rotating cut-glass pattern, projected only onto the parquet.
        // Broad pools fade away under the furniture and off the central aisle.
        vec2 floor_pos=room_point.xz-vec2(0.,.4);
        float radius=length(floor_pos);
        float field=smoothstep(1.69,2.1,radius)*(1.-smoothstep(4.,6.,radius));
        vec2 local=mat2(projector.xy,vec2(-projector.y,projector.x))*floor_pos;
        vec2 grid=local*vec2(2.4,3.8);
        grid.x+=.5*mod(floor(grid.y),2.);
        vec2 cell=fract(grid)-.5;
        float pools=exp(-19.*dot(cell,cell));
        float petals=pow(.5+.5*cos(6.*atan(local.y,local.x+.0001)),3.);
        vec3 gel=mix(vec3(.96,.027,.093),vec3(.99,.48,.21),.54*petals);
        EMISSION+=gel*field*pools*(.05+.19*petals)*projector.z*(.21+color.r);
    }
    if(prism){
        EMISSION+=vec3(.98,.65,.36)*(.085+.71*highlight+.25*fres);
    }
    if(glass){
        EMISSION+=color*(.18+.45*(1.-fres))+vec3(.78,.56,.33)*highlight*.85;
    }
    METALLIC=metal;
    ROUGHNESS=clamp(rough,.045,.97);
    SPECULAR=.39;
}
