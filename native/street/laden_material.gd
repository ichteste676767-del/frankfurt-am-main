extends RefCounted

# Per-vertex finishes are shared by all shops. Only actual panes need
# transparency, so an entire street uses a single opaque material.
const SOLID := """
shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;
uniform sampler2D print_sheet : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2DArray layers : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler3D visibility_volume : filter_linear, repeat_disable;
uniform float daylight = 1.0;
uniform float wetness = 0.0;
uniform bool interior = false;
uniform bool market = false;
varying vec3 world_p;
varying vec3 model_p;
varying vec4 finish;
varying float seed;
varying vec2 size_m;

void vertex() {
    finish = CUSTOM0;
    seed = INSTANCE_CUSTOM.w;
    model_p = VERTEX;
    size_m = vec2(length(MODEL_MATRIX[0].xyz),length(MODEL_MATRIX[1].xyz));
    if(finish.w>19.5) {
        finish.w -= 20.0;
        COLOR.rgb *= INSTANCE_CUSTOM.rgb;
        if(abs(finish.w-4.0)<0.1) {
            float t = UV.y;
            float wave = sin(TIME*1.72+VERTEX.x*size_m.x*3.58+seed*23.4)
                       + 0.47*sin(TIME*2.37+VERTEX.x*19.0);
            VERTEX.z += wave*(0.012+0.006*wetness)*smoothstep(0.78,1.0,t);
        }
    }
    if(abs(finish.w-8.0)<0.1) {
        UV = INSTANCE_CUSTOM.xy + UV*INSTANCE_CUSTOM.zw;
    }
    world_p = (MODEL_MATRIX*vec4(VERTEX,1.0)).xyz;
}

float lum(vec3 c) { return dot(c,vec3(0.25,0.63,0.12)); }
float band(float x, float r, float d) {
    return 1.0-smoothstep(r-d,r+d,x);
}

void fragment() {
    vec3 n = normalize(NORMAL);
    if(!FRONT_FACING) n = -n;
    vec3 outside = normalize((INV_VIEW_MATRIX * vec4(n,0.0)).xyz);
    vec3 projected = abs(outside);
    vec2 p = projected.y>0.71 ? world_p.xz :
             (projected.x>projected.z ? world_p.zy : world_p.xy);
    vec2 dx=dFdx(p),dy=dFdy(p);
    vec2 du=dFdx(UV),dv=dFdy(UV);
    float footprint=max(length(dx),length(dy));
    float detail=1.0-smoothstep(0.012,0.109,footprint);
    float near=1.0-smoothstep(15.0,41.0,length(VERTEX));
    float night=1.0-daylight;
    float rain=wetness*(interior?0.0:1.0);
    float ao=1.0;
    float spec=0.46;
    float grain=0.5;
    float bump=0.0;
    float rough=finish.x;
    float metal=finish.y;
    float glow=finish.z;
    vec3 base=COLOR.rgb;
    vec3 lit=vec3(0.0);
    int kind=int(floor(finish.w+0.5));

    // Recesses of the bakery and the market stay dry. Their floor has
    // individual tile joints and a worn centre running towards the till.
    if(kind==6) p=model_p.xz;
    float uvScale = kind==1?0.64:kind==4?1.1:0.43;
    if((kind==1 || kind==2 || kind==3 || kind==4 || kind==6 || kind==10) && detail>0.001) {
        float layer=kind==1?0.0:kind==2||kind==6?1.0:kind==3||kind==10?2.0:3.0;
        vec2 st=p*uvScale;
        vec3 sample_c=textureGrad(layers,vec3(st,layer),dx*uvScale,dy*uvScale).rgb;
        grain=lum(sample_c);
        float contrast=kind==1?0.93:kind==3?0.33:kind==6?0.32:0.48;
        base*=1.0+(grain-0.48)*contrast*detail;
        rough+=(grain-0.5)*0.26*detail;
        bump=(kind==1?0.0027:0.00165)*detail;
    }
    if(kind==4) {
        float u=model_p.x*size_m.x;
        float phase=abs(fract(u/0.49)-0.5);
        float edge=smoothstep(0.224,0.26,phase);
        float line=1.0-smoothstep(0.011,0.036,abs(phase-0.219));
        float tape=smoothstep(0.947,0.986,UV.y);
        float stripe=seed<0.44?edge:seed<0.86?line*0.78:0.0;
        vec3 cloth=vec3(0.72,0.65,0.48)*(0.84+0.34*grain);
        base=mix(base,cloth,mix(stripe,0.52,tape));
        base*=0.933+0.044*cos(u*25.8);
        base*=mix(0.73,1.0,smoothstep(0.01,0.63,UV.y))*(FRONT_FACING?1.0:0.67);
        base*=1.0-rain*0.21;
        rough=0.91-0.18*rain;
    }
    if(kind==1 && detail>.001) {
        vec2 st=p*vec2(.51,.91);
        vec3 grain_n=textureGrad(layers,vec3(st,6.),dx*.6,dy*.6).rgb;
        grain+=.32*(grain_n.r-.5);
        rough+=(grain_n.g-.5)*.24;
    }
    if(kind==6 || kind==11) {
        vec2 q=kind==6?p/(market?0.61:0.39):vec2(p.x/0.27,p.y/0.124);
        if(kind==11)q.x+=floor(q.y)*0.5;
        vec2 edges=min(fract(q),1.0-fract(q));
        float joint=kind==6?0.007:0.017;
        float d=min(edges.x,edges.y);
        float aa=clamp(footprint*(kind==6?1.26:4.2),0.002,0.22);
        float seam=band(d,joint,aa)*(1.0-smoothstep(0.04,0.14,footprint));
        float noise=fract(sin(dot(floor(q),vec2(53.22,17.4)))*237.38);
        base*=0.87+0.19*noise;
        base=mix(base,kind==6?vec3(0.072,0.067,0.061):vec3(0.12,0.126,0.115),0.72*seam);
        rough+=0.22*seam;
        if(kind==6) {
            vec3 soil=textureGrad(layers,vec3(p*.32,4.),dx*.32,dy*.32).rgb;
            float tread=smoothstep(.31,.82,soil.r);
            base*=1.-.235*tread;
            rough+=.133*tread;
        }
        if(kind==6 && !market) {
            vec2 diamond=vec2(abs(fract(q.x)-0.5),abs(fract(q.y)-0.5));
            float corner=1.0-smoothstep(0.112-aa,0.112+aa,1.0-diamond.x-diamond.y);
            base=mix(base,vec3(0.036,0.048,0.043),corner*detail);
        }
        grain-=seam*0.38;
        bump=0.0022*detail;
    }
    if(kind==7 || kind==8) {
        vec3 ink=textureGrad(print_sheet,UV,du,dv).rgb;
        base*=ink;
        grain=lum(ink);
        bump=detail*(glow>0.05?0.00135:0.00022);
        if(glow>0.01) {
            // Light lacquer and lettering separately. Bright backgrounds
            // should read as warm enamel and avoid washing out dark type.
            float pigment=max(ink.r,max(ink.g,ink.b));
            float enamel=smoothstep(0.16,0.61,pigment);
            // The white and coloured lettering transmits light through the
            // enamel. Keep the opaque backplate dark in full daylight.
            float lamp=interior?.096+night*.93:.62+night*1.14;
            lit+=base*glow*lamp*(.31+.69*enamel);
            if(interior)lit+=base*glow*0.18;
            spec=0.531;
        }
    } else if(glow>0.001) {
        lit+=base*glow*(interior?0.84+night*0.17:0.43+night*1.16);
    }
    if(kind==10) {
        vec2 crust_uv=p*vec2(6.83,7.15);
        vec3 crust=textureGrad(layers,vec3(crust_uv,2.),dx*7.,dy*7.).rgb;
        grain=mix(grain,crust.r,.86);
        base*=.51+.91*grain;
        // Toasted crust, flour on top, darker where the bread rested.
        float flour=smoothstep(0.77,0.99,outside.y)*smoothstep(0.38,0.76,grain);
        base=mix(base,vec3(0.89,0.684,0.425),flour*0.48);
        base*=.86+outside.y*.19;
        bump=detail*.005;
    }

    if(!interior) {
        float dirt=0.0;
        if(detail>0.0) {
            vec2 scale=vec2(.51,.32);
            vec3 dust=textureGrad(layers,vec3(p*scale,5.),dx*scale,dy*scale).rgb;
            dirt=1.0-lum(dust);
            if(kind==5 || kind==0) {
                vec3 brushed=textureGrad(layers,vec3(p*.69,7.),dx*.69,dy*.69).rgb;
                grain=brushed.r;
                bump=.0008*detail;
            }
        }
        float low=1.0-smoothstep(.053,.62,world_p.y);
        base*=1.0-(.039+.21*low)*dirt*detail;
        ao-=.34*low;
        float soak=rain*(0.54+0.46*max(outside.y,0.0));
        rough=mix(rough,max(.105,rough*.41),soak);
        base*=1.0-soak*.105;
        spec+=soak*.128;
    } else {
        float border=4.47-abs(model_p.x);
        float back=model_p.z+(market?8.23:7.66);
        float at_floor=1.0-smoothstep(.02,.53,model_p.y);
        float sides=1.0-smoothstep(0.02,.58,min(border,back));
        float roof=smoothstep(3.21,3.98,model_p.y);
        ao-=.22*at_floor+.095*roof+.137*sides;
        vec3 bounce=market?vec3(1.,.945,.84):vec3(1.,.714,.469);
        // Actual stock and furniture cast short-range occlusion across the
        // shelf backs and counter tops. Two distances avoid self-shadowing
        // on the shelf's own surface, including at the voxel boundaries.
        vec3 local_n=transpose(mat3(MODEL_MATRIX))*outside;
        vec3 box=model_p+vec3(4.8,.4,8.75);
        vec3 size=vec3(9.6,4.8,9.6);
        float contact=texture(visibility_volume,(box+local_n*.060)/size).r;
        float spread=texture(visibility_volume,(box+local_n*.145)/size).r;
        float shelter=smoothstep(.19,.769,.62*contact+.38*spread);
        ao*=1.-shelter*.752;
        float indirect=.057+.041*night+.038*max(0.,outside.y);
        float spotDist=min(abs(model_p.x),abs(abs(model_p.x)-2.653));
        float drop=max(0.0,2.77-model_p.y);
        float falloff=abs(mod(model_p.z+2.606,2.467)-1.2335);
        float beam=exp(-(spotDist*spotDist+falloff*falloff)/(.06+drop*drop*.191))*smoothstep(.0,.37,drop);
        if(!market) indirect+=.21*beam;
        if(model_p.z < -6.69) {
            float line=abs(model_p.x-(market?1.013:.243));
            float menu=exp(-pow(line/1.524,4.))*smoothstep(1.86,3.54,model_p.y);
            indirect+=menu*.372;
        }
        lit+=base*bounce*indirect*ao;
        if(glow<.25)lit*=.76+.24*ao;
    }
    // Screen-space relief also works on the curved caps and mitred profiles
    // without storing tangent vectors for the thousands of repeated pieces.
    vec3 a=dFdx(VERTEX),b=dFdy(VERTEX);
    vec3 r=cross(b,n),s=cross(n,a);
    float det=dot(a,r);
    vec3 slope=sign(det)*(r*dFdx(grain)+s*dFdy(grain));
    NORMAL=normalize(max(abs(det),1.0e-10)*n-bump*near*slope);
    ALBEDO=max(vec3(.002),base*ao);
    EMISSION=lit;
    ROUGHNESS=clamp(rough,.077,.985);
    METALLIC=metal;
    SPECULAR=spec;
    AO=ao;
}
"""

const GLASS := """
shader_type spatial;
render_mode cull_disabled, blend_mix, depth_draw_never, diffuse_burley, specular_schlick_ggx;
uniform sampler2DArray layers : filter_linear_mipmap_anisotropic, repeat_enable;
uniform float daylight = 1.0;
uniform float wetness = 0.0;
uniform bool interior = false;
uniform sampler2D opposite : source_color, filter_linear_mipmap, repeat_disable;
uniform bool has_capture = true;
varying vec3 pane;
void vertex() {
    pane=VERTEX;
}
void fragment() {
    vec3 n=normalize(NORMAL);
    if(!FRONT_FACING) n=-n;
    float fresnel=pow(1.0-clamp(abs(dot(n,VIEW)),0.0,1.0),4.0);
    vec2 p=abs(n.y)>.8?pane.xz:pane.xy;
    if(abs(dFdx(pane.z))+abs(dFdy(pane.z))>abs(dFdx(pane.x))+abs(dFdy(pane.x))) p.x=pane.z;
    float near=1.0-smoothstep(6.0,24.0,length(VERTEX));
    vec3 film=texture(layers,vec3(p*.63,4.)).rgb;
    float smudge=smoothstep(.29,.83,film.r)*near;
    float rain=interior?0.0:wetness;
    vec2 drops=vec2(p.x*3.17,p.y*.68+TIME*.056);
    float stream=smoothstep(.52,.92,texture(layers,vec3(drops,4.)).r)*rain*near;
    float edge=1.0-smoothstep(0.0,0.127,min(min(UV.x,1.0-UV.x),min(UV.y,1.0-UV.y)));
    float rim=0.023*edge+.022*smudge+.104*stream;
    NORMAL=normalize(n+vec3(dFdx(stream),dFdy(stream),0.0)*.087);
    ALBEDO=vec3(.039,.109,.137)+vec3(.12,.13,.106)*rim;
    // The survey views look along local +Z, so screen right is -X.
    // Reflect the incident ray in shop space and intersect a vertical
    // image plane across the road. Fade before the edge of each capture.
    vec3 wo=normalize(transpose(mat3(MODEL_MATRIX))*mat3(INV_VIEW_MATRIX)*VIEW);
    vec3 reflected=vec3(-wo.x,-wo.y,wo.z);
    vec2 sample_p=reflected.xy/max(.145,reflected.z);
    sample_p+=vec2(pane.x,pane.y-1.58)*.039;
    vec2 st=vec2(.5)-sample_p*vec2(.307,.491);
    st.x+=sin(p.x*7.7+p.y)*.0016+stream*.008;
    float boundary=min(min(st.x,1.-st.x),min(st.y,1.-st.y));
    float exposure=(interior||!has_capture)?0.:smoothstep(.0,.13,boundary)*smoothstep(.12,.43,wo.z);
    exposure*=1.-smoothstep(.065,.106,abs(pane.z+.025));
    vec3 image_light=texture(opposite,st).rgb;
    float reflectivity=exposure*daylight;
    ALPHA=clamp((interior?.107:.149)+.39*fresnel+rim+.167*reflectivity,.066,.671);
    SPECULAR=.726;
    ROUGHNESS=.073+.09*smudge+.06*stream;
    METALLIC=.157;
    EMISSION=vec3(.024,.047,.061)*daylight*(1.-edge);
    EMISSION+=image_light*reflectivity*vec3(1.47,1.64,1.68)*(.91+.76*fresnel);
}
"""
