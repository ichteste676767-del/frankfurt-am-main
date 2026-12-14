shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;

instance uniform vec2 shower;
uniform float roughness_dry=.47;
varying vec2 canopy;

void vertex() {
    canopy=VERTEX.xz;
}

vec3 noise3(vec2 key) {
    vec3 n=fract(key.xyx*vec3(.1031,.103,.0973));
    n+=dot(n,n.yzx+33.33);
    return fract((n.xxy+n.yzz)*n.zyx);
}

void fragment() {
    ALBEDO=COLOR.rgb;
    ROUGHNESS=roughness_dry;
    SPECULAR=.38;
    if(!FRONT_FACING)NORMAL=-NORMAL;
    vec2 dx=dFdx(canopy);
    vec2 dy=dFdy(canopy);
    float pixel=max(length(dx),length(dy));
    float dist=length(VERTEX);
    if(COLOR.a>.5 && dist<18.) {
        float detail=1.-smoothstep(6.,18.,dist);
        float radius=length(canopy);
        float sector=atan(canopy.y,canopy.x)*1.27323954;
        float edge=min(fract(sector),1.-fract(sector))*radius;
        float rib=1.-smoothstep(.0,.005+pixel,edge);
        float silk=sin(376.*edge+sin(28.*radius))*(1.-smoothstep(.002,.009,pixel));
        float wet=shower.y;
        ALBEDO*=.98+.021*silk-.136*rib*detail-.065*wet;
        ROUGHNESS-=.138*wet;
        SPECULAR+=.135*wet;
        if(FRONT_FACING && detail>.01 && pixel<.019) {
            // Sparse stationary beads and larger drops that intermittently
            // slide down one tensioned panel. Coordinates travel with cloth.
            vec2 field=canopy*39.;
            vec3 seed=noise3(floor(field));
            vec2 q=fract(field)-.15-.70*seed.xy;
            float blur=max(.018,pixel*18.);
            float size=.028+.095*seed.z;
            float bead=(1.-smoothstep(size-blur,size+blur,length(q)))*min(1.,size/blur);
            bead*=smoothstep(.26,.57,seed.z)*(.53+.47*sin(seed.x*13.+shower.x*1.73));
            vec2 downhill=canopy/max(.01,radius);
            vec2 across=vec2(downhill.y,-downhill.x);
            float line=sector*9.;
            vec3 lane=noise3(vec2(floor(line),3.7));
            float age=fract(shower.x*(.46+.76*lane.z)+lane.x);
            vec2 slide=vec2((fract(line)-.23-.54*lane.y)*radius*.087,
                radius-(.17+.36*age*age+.094*lane.y));
            float run=(1.-smoothstep(.001,.004+pixel,length(slide*vec2(1.,.53))));
            run*=smoothstep(.31,.44,age)*(1.-smoothstep(.92,1.,age))*step(.59,lane.z);
            float film=wet*detail*(1.-smoothstep(.008,.019,pixel));
            vec2 slope=q*bead/max(.03,size)+(across*slide.x+downhill*slide.y*.38)*run*207.;
            vec2 offset=vec2(dot(dx,slope),-dot(dy,slope))/max(.0001,pixel);
            NORMAL=normalize(NORMAL+vec3(offset*film*.68,.0));
            ROUGHNESS=mix(ROUGHNESS,.097,min(1.,(bead+run)*film));
            EMISSION=vec3(.077,.092,.127)*film*max(.0,-offset.y);
        }
    }
}
