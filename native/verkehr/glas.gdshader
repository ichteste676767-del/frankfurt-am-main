shader_type spatial;
render_mode cull_disabled, depth_draw_never, specular_schlick_ggx;
instance uniform vec4 paint : instance_index(0);
instance uniform vec4 motion : instance_index(1);
instance uniform vec4 lights : instance_index(2);
instance uniform float fade : instance_index(3);
instance uniform vec2 suspension : instance_index(4);
instance uniform vec4 rolling : instance_index(15);
uniform bool vertical=false;
uniform float radius;
uniform float belt;
uniform float rear_z;
uniform vec3 hinge;
uniform float wet;
uniform vec4 screen_axis=vec4(0.);
#include "res://verkehr/lack_wischer.gdshaderinc"
uniform sampler2DArray shops : source_color,filter_linear_mipmap,repeat_disable;
uniform sampler2DArray facades : source_color,filter_linear_mipmap,repeat_enable;
#include "res://fx/spiegelstadt.gdshaderinc"
#include "res://verkehr/lack_baum.gdshaderinc"
#include "res://fx/gischt_perlen.gdshaderinc"
#include "res://verkehr/blech.gdshaderinc"
varying flat int slot;
varying vec3 local;
varying float rear_pane;
float clean_arc(vec2 q,float blade) {
    float r=length(q);
    float angle=atan(q.y,q.x+.00001)-.2;
    float sector=smoothstep(-.044,.072,angle)*(1.-smoothstep(1.28,1.39,angle));
    float path=smoothstep(.01,.033,r)*(1.-smoothstep(.518,.542,r));
    float edge=1.-smoothstep(.01,.092,abs(angle-blade*1.355));
    return path*sector*(.85+.14*edge);
}
// Radial fissures joined by broken, angular arcs. Work in a sloped
// pane's own plane, not in screen coordinates or a shared UV atlas.
float splinter(vec2 uv,float size,float pixel) {
    float r=length(uv);
    if(r>size) return 0.;
    float a=atan(uv.y,uv.x+.00001);
    float angle=a*1.91+.14*sin(7.*a)+.071*sin(62.*r+5.*a)+.036*sin(212.*r);
    float spoke=abs(fract(angle)-.5)*r*.524;
    float ring=r*(1.+.117*sin(5.*a)+.057*sin(13.*a))+.003*sin(24.*a);
    float web=abs(fract(ring*16.)-.5)*.0625;
    web+=step(.53,chip_hash(floor(vec2(angle,ring*16.))))*.049;
    float line=min(spoke,web+.001);
    float width=.0017+min(.006,pixel*.57);
    return (1.-smoothstep(.0,width,line))*(1.-smoothstep(size*.32,size,r))*min(1.,.017/max(.0001,pixel));
}
float fracture(vec4 m,vec4 c,float pixel) {
    if(m.w<.46) return 0.;
    vec2 uv;
    if(c.x!=0.) {
        if(rear_pane>.0 || local.x*c.x<.0) return 0.;
        uv=vec2(local.z-m.z,local.y-belt-.125);
    } else {
        if(rear_pane<.0 || local.z*c.y<.0) return 0.;
        float anchor=c.y>0.?hinge.z:rear_z;
        float slope=local.y-belt-(c.y>0.?.14:.275)-.68*c.y*(local.z-anchor);
        float x=clamp(m.x*.76+(m.x>=0.?.13:-.13),-.53,.53);
        uv=vec2(local.x-x,slope);
    }
    return splinter(uv,.13+.47*smoothstep(.46,1.,m.w),pixel);
}
mat2 rotation(float a) { return mat2(vec2(cos(a),sin(a)),vec2(-sin(a),cos(a))); }
void vertex() {
    local=VERTEX;
    // The rear door glass slopes too. Classify it before the hinge rotates.
    rear_pane=abs(NORMAL.z)-abs(NORMAL.x);
    slot=int(UV2.x+.5);
    if(bruise_a.w>0.) buckle(VERTEX,NORMAL);
    float side=sign(UV2.y);
    if(abs(UV2.y)==5.) {
        vec2 axis=vec2(hinge.x*side,hinge.z);
        float a=side>0.?motion.z:-motion.w;
        mat2 door=mat2(vec2(cos(a),sin(a)),vec2(-sin(a),cos(a)));
        VERTEX.xz=axis+door*(VERTEX.xz-axis);
        NORMAL.xz=door*NORMAL.xz;
    }
    VERTEX.y-=radius;
    VERTEX.xy=rotation(suspension.y)*VERTEX.xy;
    VERTEX.yz=rotation(suspension.x)*VERTEX.yz;
    NORMAL.xy=rotation(suspension.y)*NORMAL.xy;
    NORMAL.yz=rotation(suspension.x)*NORMAL.yz;
    VERTEX.y+=radius;
}
void fragment() {
    if(!FRONT_FACING) NORMAL=-NORMAL;
    float grazing=1.-abs(dot(NORMAL,VIEW));
    vec3 world_p=(INV_VIEW_MATRIX*vec4(VERTEX,1.)).xyz;
    vec3 n=mat3(INV_VIEW_MATRIX)*NORMAL;
    vec3 ray=reflect(mat3(INV_VIEW_MATRIX)*(-VIEW),n);
    vec4 environment=car_reflection(world_p,ray,length(VERTEX),.082);
    float veil=rain_glare(ray,wet);
    ALBEDO=COLOR.rgb;
    ROUGHNESS=mix(.087+.044*wet,.384,veil);
    METALLIC=.19;
    SPECULAR=mix(.81,.51,veil);
    float opacity=.43+.46*pow(grazing,2.);
    if(slot==14 && COLOR.r>.10) {
        // Baked distance to the true perimeter of this sheet, including
        // both hinged door windows. The small dots are fused ceramic frit
        // and disappear smoothly as the strip becomes sub-pixel.
        float margin=max(.0,(COLOR.r-.125)/3.5);
        float side=step(rear_pane,.0);
        float seam=mix(.018,.005,side);
        float aa=clamp(.65*fwidth(margin),.001,.013);
        float black=1.-smoothstep(seam-aa,seam+aa,margin);
        if(side<.5 && margin<.055 && length(VERTEX)<5.) {
            vec2 grid=vec2(local.x+local.z,local.y-local.z)*135.;
            float dist=length(fract(grid)-.5);
            float radius_ink=.42*(1.-smoothstep(.017,.041,margin));
            float dot_ink=1.-smoothstep(radius_ink-.087,radius_ink+.087,dist);
            black=max(black,dot_ink*(1.-smoothstep(.27,.72,length(fwidth(grid)))));
        }
        float tint=1.-smoothstep(-.32,.07,local.z);
        ALBEDO=mix(vec3(.0065,.021,.033),vec3(.002,.003,.004),black);
        opacity=mix(opacity+.094*tint,.982,black);
        SPECULAR=mix(SPECULAR,.54,black);
    }
    // The thin heater strips are fused to the inside of the rear glass.
    // Fade as the spacing projects below two pixels to avoid moiré.
    float spacing=local.y*28.;
    float width=max(.001,fwidth(spacing));
    if(slot==14 && rear_pane>.0 && local.z<-.6 && abs(n.y)>.18){
        float line=1.-smoothstep(.0,.018+width*.52,abs(fract(spacing)-.5));
        line*=min(1.,.04/width)*(1.-smoothstep(.26,.56,width));
        ALBEDO=mix(ALBEDO,vec3(.27,.094,.035),line);
        opacity+=line*.16;
    }
    if(slot==15) {
        opacity=.16+.18*grazing;
    } else if(slot==16) {
        // The rear covers have local coordinates fitted around the corner
        // of each model. The van's long axis is vertical. Behind a smooth
        // outer lens are two light pipes, separate prism cells and a clear
        // inboard reversing chamber. Filter the cells before they alias.
        vec2 st=vertical?UV.yx:UV;
        vec2 px=max(vec2(.001),fwidth(st));
        float u=st.x;
        float v=st.y;
        float aa=min(.12,px.y*.59);
        float edge=min(min(u,1.-u)*2.4,min(v,1.-v));
        float seal=smoothstep(.006,.057+aa,edge);
        float shape=.03*cos(3.14159*u);
        float top=1.-smoothstep(.047,.076+aa,abs(v-.753-shape));
        float toe=1.-smoothstep(.025,.061+aa,abs(v-.324-shape));
        float hook=(1.-smoothstep(.017,.036+px.x*.45,abs(u-.918)))*
            smoothstep(.255,.324,v)*(1.-smoothstep(.70,.781,v));
        float guide=max(top,max(.83*hook,.75*toe));
        float row=1.-smoothstep(.05,.095+aa,abs(v-.544-shape));
        float ribs=abs(fract(u*16.)-.5);
        float cell=mix(1.-smoothstep(.305,.474,ribs),.76,smoothstep(.01,.055,px.x));
        float shimmer=cos(v*114.)*(1.-smoothstep(.007,.048,px.y));
        float clear=(1.-smoothstep(.051,.089+aa,abs(v-.165)))*
            smoothstep(.048,.089,u)*(1.-smoothstep(.299,.344,u));
        float amber=lights.w>1.5?1.:step(.25,lights.w*local.x);
        float reverse=step(rolling.w,-.055);
        vec3 shell=vec3(.107,.0018,.0029)*(.78+.18*shimmer+.5*guide+.4*cell*row);
        shell=mix(shell,vec3(.34,.32,.29)*(.63+.32*cell+.10*shimmer),clear);
        vec3 lit=vec3(1.,.004,.002)*(guide*(lights.y*1.74+lights.z*2.83)+row*cell*4.35*lights.z);
        lit=mix(lit,vec3(6.,1.18,.007)*(.70+.30*cell),top*amber);
        lit+=vec3(3.28,3.55,3.87)*clear*reverse;
        ALBEDO=mix(vec3(.008,.003,.004),shell,seal);
        EMISSION=lit*seal;
        opacity=.862+.08*grazing;
        ROUGHNESS=.114;
        METALLIC=.09;
        SPECULAR=.56;
    } else if(wet>.025 && length(VERTEX)<10.) {
        vec3 caps=beading(local,paint.w,wet,1.)*(1.-smoothstep(6.,10.,length(VERTEX)));
        if(local.z>.0 && rear_pane>.0 && wash_cycle.y>.0 && lights.x>.5) {
            float v=dot(local.yz,screen_axis.xy);
            float blade=blade_position(paint.w);
            float path=max(clean_arc(vec2(.52-local.x,v-screen_axis.z),blade),
                           clean_arc(vec2(-.08-local.x,v-screen_axis.w),blade));
            caps*=1.-path;
            ROUGHNESS+=.038*(1.-path)*wet;
        }
        NORMAL=normalize(NORMAL+vec3(.106*caps.xy,0.));
        ROUGHNESS+=.108*caps.z;
        opacity+=.115*caps.z;
        environment=wet_reflection(environment,caps,street_light.x);
    }
    if(bruise_a.w>0. && length(VERTEX)<22.) {
        float pixel=max(length(dFdx(local)),length(dFdy(local)));
        float crack;
        if(slot==14) {
            crack=fracture(bruise_a,cut_a,pixel);
            if(bruise_b.w>.46) crack=max(crack,fracture(bruise_b,cut_b,pixel));
            if(bruise_c.w>.46) crack=max(crack,fracture(bruise_c,cut_c,pixel));
            if(bruise_d.w>.46) crack=max(crack,fracture(bruise_d,cut_d,pixel));
        } else {
            float loss=broken_lens(local);
            vec2 tile=local.xy*vec2(4.,6.);
            float chip=chip_hash(floor(tile*vec2(8.,6.)));
            crack=loss*max(splinter((fract(tile)-.5)*.23,.17,pixel),.47*step(.81,chip));
            EMISSION*=1.-loss*.99;
            opacity*=1.-loss*.71;
        }
        ALBEDO=mix(ALBEDO,vec3(.54,.65,.69),crack);
        EMISSION+=vec3(.064,.075,.082)*crack;
        ROUGHNESS+=.43*crack;
        opacity=mix(opacity,.96,crack);
    }
    AO=.22+.78*COLOR.a;
    RADIANCE=environment;
    ALPHA=opacity*fade;
}
