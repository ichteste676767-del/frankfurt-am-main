extends RefCounted

const SOURCE := """
shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

uniform sampler2D stone : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D relief : repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D noise_map : repeat_enable, filter_linear_mipmap;
uniform float time_s = 0.0;
uniform float rain = 0.0;
uniform float daylight = 1.0;
uniform vec4 modes[4];

varying vec3 world_p;
varying vec3 world_n;

void vertex() {
    world_p = (MODEL_MATRIX * vec4(VERTEX,1.0)).xyz;
    world_n = (MODEL_MATRIX * vec4(NORMAL,0.0)).xyz;
}

float seam(float x, float width, float feather) {
    float q = abs(fract(x+0.5)-0.5);
    float aa = max(fwidth(x)*0.63,feather);
    return 1.0-smoothstep(width-aa,width+aa,q);
}

void fragment() {
    vec3 n = normalize(world_n);
    bool top = abs(n.y)>0.68;
    vec3 tangent = top?vec3(1.0,0.0,0.0):normalize(vec3(n.z,0.0,-n.x));
    vec3 down = top?vec3(0.0,0.0,1.0):vec3(0.0,-1.0,0.0);
    float along = dot(world_p,tangent);
    vec2 st = vec2(along,dot(world_p,down));
    float material_id = COLOR.a;
    vec3 base = COLOR.rgb;
    float rough = 0.62;
    float metal = 0.0;
    float ao = 1.0;
    float wet = rain*0.68;
    vec3 low = texture(noise_map,world_p.xz/27.0+world_p.y*0.034).rgb;
    float waterline = world_p.y + 4.0;
    float film = 0.0;
    float runoff = 0.0;
    float glint = 0.0;
    if (waterline < 1.36) {
        // Contact follows the four waves used by swimmers and the river
        // mesh. Thin sheets linger above the falling water for a moment.
        float level = 0.0;
        float fall = 0.0;
        for (int i=0; i<4; i++) {
            vec4 m = modes[i];
            float phase = dot(world_p.xz,m.xy)-time_s*m.z;
            level += m.w*sin(phase);
            fall += m.w*m.z*cos(phase);
        }
        waterline -= level*(1.0+rain*0.58);
        vec2 wet_uv = vec2(along*0.73,world_p.y*0.19+0.07);
        float channel = texture(noise_map,wet_uv).g;
        vec3 drain = texture(noise_map,vec2(along*1.17,
                        world_p.y*0.64+time_s*0.185+channel*0.24)).rgb;
        float edge = waterline-0.089-0.068*drain.b
                    -0.094*(channel-0.5)-max(fall,0.0)*0.62;
        runoff = smoothstep(0.41,0.79,channel*0.54+drain.g*0.46)
                    *(1.0-smoothstep(0.04,0.57,edge));
        film = 1.0-smoothstep(-0.027,0.08,edge);
        glint = (1.0-smoothstep(0.006,0.048,abs(edge)))*drain.b;
        film = max(film,runoff*0.84);
        wet = max(wet,1.0-smoothstep(0.074,0.54,edge-0.145*(channel-0.5)));
    }
    if (material_id>0.6) {
        // Vertically coursed red sandstone, jointed coping and granite
        // pavement share one draw call but have distinct surface scales.
        bool blocks = material_id>0.93;
        bool paving = material_id<0.745;
        bool aligned = dot(abs(UV),vec2(1.0))>0.001;
        if (!top && aligned) {
            st.x = UV.x;
        }
        vec2 texcoord = st;
        if (blocks) {
            texcoord.x += 0.047*sin(st.x*1.164)+0.167*sin(st.x*0.273);
            texcoord.y += 0.007*sin(st.x*1.25)+0.002*sin(st.x*3.1);
        }
        texcoord /= 2.63;
        vec3 sample_c = texture(stone,texcoord).rgb;
        vec2 bump = texture(relief,texcoord).rg - vec2(0.615);
        vec3 grain = texture(noise_map,st*0.58).rgb;
        float warmth = dot(sample_c,vec3(0.32,0.54,0.14));
        float erosion = smoothstep(0.44,0.81,low.r*0.4+low.g*0.7);
        float mortar = 1.0-smoothstep(0.028,0.105,warmth);
        if (blocks) {
            base *= mix(sample_c,vec3(warmth)*vec3(1.13,0.97,0.88),0.49*erosion);
            base *= (0.72+0.45*low.b+0.065*grain.g)*(1.0-mortar*0.27);
            ao *= 1.0-mortar*0.37;
            rough = 0.87;
        } else {
            // Cut coping is less rough and has fewer visible mortar joints.
            float joint = 0.0;
            if (aligned && !paving) {
                joint = seam(UV.x/1.186,0.0045,0.0025);
            }
            if (aligned && paving && top) {
                vec2 stones = UV/vec2(0.524,0.315);
                stones.x += 0.5*mod(floor(stones.y),2.0);
                joint = max(seam(stones.x,0.012,0.007),seam(stones.y,0.016,0.005));
                base *= 0.92+0.16*fract(dot(floor(stones),vec2(0.618034,0.381966)));
            }
            float distance_m = distance(world_p,CAMERA_POSITION_WORLD);
            joint *= 1.0-smoothstep(9.0,39.0,distance_m);
            base *= (0.65+0.28*grain.g+0.31*warmth)*(1.0-0.51*joint);
            ao *= 1.0-0.37*joint;
            bump *= paving?0.31:0.21;
            rough = 0.76;
        }
        if (!top) {
            float streak = texture(noise_map,vec2(st.x/4.7,st.y/37.0)).g;
            float soot = smoothstep(0.46,0.78,streak)*(0.55+0.45*low.b);
            base *= 1.0-0.38*soot;
            ao *= 0.74+0.26*smoothstep(0.18,0.61,abs(world_p.y));
            // Lichen stays in mortar lines above the damp band. Pale old
            // water marks and green growth break up the contact silhouette.
            float damp = world_p.y+4.0+0.32*(grain.b-0.53)+0.19*(low.b-0.47);
            float algae = 1.0-smoothstep(0.48,0.88,damp+0.22*(streak-0.5));
            float lichen = mortar*smoothstep(0.52,0.81,grain.g+0.19*streak);
            base = mix(base,vec3(0.046,0.057,0.024)*(0.75+0.71*grain.r),
                       clamp(0.82*algae+0.31*lichen,0.0,0.92));
            float mark = 1.0-smoothstep(0.013,0.073,
                                       abs(world_p.y+3.16+0.11*(grain.b-0.5)));
            base = mix(base,vec3(0.255,0.207,0.154),mark*0.55*grain.g);
        }
        // A thin smooth film softens the grit without erasing masonry relief.
        float film_depth = film*(1.0-0.54*mortar);
        bump *= 1.0-0.41*film_depth;
        n = normalize(n+(tangent*bump.x-down*bump.y)*1.23);
        base *= 1.0-wet*0.37;
        base *= 1.0-0.193*runoff;
        rough = mix(mix(rough,0.324,wet),0.127,film_depth);
    } else {
        vec2 grit_uv = world_p.xz+world_p.y*vec2(0.416,-1.023);
        vec3 finish = texture(noise_map,grit_uv*2.7).rgb;
        bool bare_metal = material_id<0.33;
        float patina = smoothstep(0.67,0.86,finish.b+0.18*low.r);
        base *= 0.81+0.31*finish.g;
        if (bare_metal) {
            base = mix(base,vec3(0.108,0.044,0.018),patina*0.74);
            metal = mix(0.66,0.17,patina);
        }
        rough = mix(bare_metal?0.4:0.57,0.225,wet)+0.19*patina;
    }
    SPECULAR = 0.5+0.19*film;
    CLEARCOAT = film*0.86;
    CLEARCOAT_ROUGHNESS = 0.19;
    // Small amount of bounced skylight, limited to water on the rock.
    EMISSION = vec3(0.036,0.06,0.065)*daylight*(0.095*film+0.51*glint+0.098*runoff);
    NORMAL = normalize((VIEW_MATRIX * vec4(n,0.0)).xyz);
    ALBEDO = base;
    AO = ao;
    ROUGHNESS = rough;
    METALLIC = metal;
}
"""
