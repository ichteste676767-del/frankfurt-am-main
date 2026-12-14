extends RefCounted

# Opaque, non-metallic dielectric. Forward+ keeps the bridge silhouettes,
# direct lights, sky and (where enabled) screen-space reflections together.
const SOURCE := """
shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;

uniform sampler2D hydraulic_map : repeat_disable, filter_linear;
uniform sampler2D waves_a : repeat_enable, filter_linear_mipmap;
uniform sampler2D waves_b : repeat_enable, filter_linear_mipmap;
uniform sampler2D froth : repeat_enable, filter_linear_mipmap;
uniform vec4 map_bounds;
uniform vec2 grid_center;
uniform sampler2D mirror_map : source_color, repeat_disable, filter_linear;
uniform mat4 mirror_projection;
uniform float mirror_strength = 0.0;
uniform vec4 modes[4];
uniform vec4 ripples[10];
uniform int ripple_count = 0;
uniform vec2 disturbance;
uniform float time_s = 0.0;
uniform float rain = 0.0;
uniform float daylight = 1.0;
// Position and direction in world XZ. Half length, half beam, power, active.
uniform vec4 vessel;
uniform vec4 hull;
uniform int track_size = 0;
uniform vec4 track[26];

varying vec3 world_p;
varying vec2 grade;
varying float broken;
varying vec3 churn;

#include "res://river/schifffahrt_wasser.gdshaderinc"
#include "res://river/stromspur.gdshaderinc"
void vertex() {
    // A sliding grid changes which part of the world is tessellated, not
    // the velocity of the river. Keep the model transform fixed for TAA.
    VERTEX.xz += grid_center;
    vec2 p = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz;
    float d = distance(p, CAMERA_POSITION_WORLD.xz);
    float h = 0.0;
    grade = vec2(0.0);
    broken = 0.0;
    churn=vec3(0.);
    screw=vec3(0.);
    // Keep the 2 m and coarser rings flat. The short waves are still
    // present in the filtered normal field at longer viewing distances.
    if (d < 108.0) {
        float wind = (1.0 + 0.58 * rain) * (1.0 - smoothstep(56.0,108.0,d));
        for (int i=0; i<4; i++) {
            vec4 m = modes[i];
            float phase = dot(p,m.xy) - time_s*m.z;
            h += m.w * sin(phase);
            grade += m.xy * m.w * cos(phase);
        }
        h *= wind;
        grade *= wind;
        if((hull.w>.5 || track_size>1) && d<86.){
            vec3 wash=vec3(0.);
            vec2 wake_grade=vec2(0.);
            float displacement=.0;
            wake(p,displacement,wake_grade,wash,screw);
            float near_wake=1.-smoothstep(48.,86.,d);
            h+=displacement*near_wake;
            grade+=wake_grade*near_wake;
            churn=wash*near_wake;
        }
        if (ripple_count > 0 && distance(p,disturbance) < 28.0) {
            for (int i=0; i<10; i++) {
                if (i >= ripple_count) { break; }
                vec4 r = ripples[i];
                float age = time_s - r.z;
                vec2 delta = p-r.xy;
                float radius = length(delta);
                float s = radius - age * 2.45;
                if (abs(s)>1.9 || age>3.1 || age<0.0) { continue; }
                float loss = r.w>.09 ? 1.61 : 2.26;
                float gain = r.w * exp(-2.87*s*s - loss*age) * smoothstep(0.0,0.072,age);
                float crest = cos(s*7.9);
                h += gain*crest;
                grade += gain*(-7.9*sin(s*7.9)-5.74*s*crest)*delta/max(radius,0.18);
                broken += gain*(3.25+2.76*crest);
            }
        }
    }
    if (d<235.0 && service_count>0) {
        vec3 ferry=vec3(0.);
        schifffahrt(p,d,h,grade,ferry);
        // Only vertices already inside the narrow contact footprint
        // need the shipyard waterline. Leave the wave height untouched.
        if(ferry.z>.001) ferry.xy+=waterline(p)*(1.-smoothstep(43.,92.,d));
        churn.xy+=ferry.xy*vec2(1.24,.94);
        churn.z=max(churn.z,ferry.z);
    }
    VERTEX.y += clamp(h,-0.36,0.36);
    NORMAL = vec3(0.0,1.0,0.0);
    world_p = (MODEL_MATRIX * vec4(VERTEX,1.0)).xyz;
}

vec3 hash_cell(vec2 p) {
    vec3 a = fract(p.xyx * vec3(0.1031,0.11369,0.13787));
    a += dot(a,a.yzx+19.19);
    return fract((a.xxy+a.yzz)*a.zyx);
}

vec2 raindrop(vec2 cell, float t) {
    vec3 rnd = hash_cell(floor(cell));
    vec2 local = fract(cell)-0.5-(rnd.xy-0.5)*0.22;
    float u = fract(t + rnd.z);
    float d = length(local);
    float ring = d - 0.355*u;
    float envelope = (1.0-u)*(1.0-smoothstep(0.022,0.112,abs(ring)));
    return local/max(0.012,d)*sin(58.0*ring)*envelope;
}

vec2 moving_slope(vec2 p, float t) {
    const mat2 rotation = mat2(vec2(0.61566,0.78801),vec2(-0.78801,0.61566));
    vec2 long_wave = texture(waves_a,(p+vec2(0.24,-0.18)*t)*0.074).rg*2.0-1.0;
    vec2 chop = texture(waves_b,(rotation*p+vec2(-0.19,0.05)*t)*0.235).rg*2.0-1.0;
    return long_wave + (chop*rotation)*0.79;
}

// Recover clipped practical lights per tap, before averaging. A small
// lit window next to a dark wall must retain its energy as ripples pass.
vec3 reflected_light(vec2 uv, float night) {
    vec3 rgb=textureLod(mirror_map,uv,0.).rgb;
    float source=max(rgb.r,max(rgb.g,rgb.b));
    return rgb*(1.+night*(.23+5.73*smoothstep(.031,.38,source)));
}

void fragment() {
    vec2 p = world_p.xz;
    vec2 uv = (p-map_bounds.xy)/map_bounds.zw;
    vec4 flow_data = textureLod(hydraulic_map,uv,0.0);
    float shore = flow_data.b * 26.0 - 2.0;
    // Only the inside of a solid embankment is clipped. The wet mesh
    // continues into the stone, even at the highest point of a wave.
    if (shore < -0.78 || any(lessThan(uv,vec2(0.0))) || any(greaterThan(uv,vec2(1.0)))) {
        discard;
    }
    vec2 flow = flow_data.rg * 2.0 - 1.0;
    float distance_m = distance(world_p,CAMERA_POSITION_WORLD);
    float near_field = 1.0-smoothstep(18.0,92.0,distance_m);
    float far_fade = 1.0-smoothstep(115.0,495.0,distance_m);
    // Narrow, moving stretches of exposed water alternate with slicks.
    // The lee along the stone quay stays smoother than the navigation lane.
    vec2 channel=vec2(p.x-.284*p.y,p.y+.284*p.x);
    vec3 weather=texture(froth,(channel+time_s*vec2(1.47,.16))/vec2(161.,49.)).rgb;
    float fetch=.51+.49*smoothstep(.35,17.,shore);
    float gust=smoothstep(.265,.75,.73*weather.g+.27*weather.b);
    float rip=mix(.28,1.2,gust)*fetch+.42*rain;
    // Cross-fade two advected normal and foam fields so flow shear never
    // stretches a tile or jumps back visibly when the phase wraps.
    float phase_a = fract(time_s/6.4);
    float phase_b = fract(phase_a+0.5);
    float blend = smoothstep(0.,1.,abs(phase_a*2.0-1.0));
    vec2 q = p + (weather.gb-0.5)*.98;
    vec2 a = q - flow * (phase_a-0.5)*6.4;
    vec2 b = q - flow * (phase_b-0.5)*6.4 + vec2(3.13,7.89);
    vec2 slope = mix(moving_slope(a,time_s),moving_slope(b,time_s),blend);
    // Two independent fields lose half their variance at equal weights.
    // Preserve the RMS slope through the handover to avoid a whole river
    // that periodically goes glassy. Foam coverage is a linear mixture.
    slope*=inversesqrt(1.-2.*blend*(1.-blend));
    slope*=(.063+.128*rip)*(.47+.53*far_fade);
    // Longer facets survive the grazing footprint past the fine grid.
    vec2 reach_wave=texture(waves_a,(channel+vec2(1.73,-.47)*time_s)*vec2(.024,.033)).rg-.5;
    slope+=(reach_wave+vec2(.284*reach_wave.y,-.284*reach_wave.x))*
        (.125+.158*rip)*(1.-.72*near_field)*far_fade;
    slope -= grade;
    if (near_field>0.0) {
        vec2 capillary = texture(waves_b,(p + vec2(0.39,-0.192)*time_s)*0.701).rg-0.5;
        vec2 fine = texture(waves_a,(p.yx + vec2(-0.121,0.219)*time_s)*1.733).rg-0.5;
        vec2 cross_wind = vec2(p.x*0.311+p.y*0.081,p.y*1.479-p.x*0.253);
        vec2 comb = texture(waves_b,cross_wind+vec2(0.126,0.218)*time_s).rg-0.5;
        slope += (capillary*.19+fine.yx*.118+comb*vec2(.064,.142))*near_field*rip;
        if (rain>0.001) {
            vec2 drops = raindrop(p*1.94,time_s*1.87);
            drops += raindrop(p.yx*3.35+0.37,time_s*2.73).yx*0.63;
            slope += drops*rain*near_field*0.242;
        }
    }
    float turbulence = flow_data.a;
    float aeration=churn.x+churn.y;
    // The pore textures contribute nothing on open, undisturbed water.
    // Keep a margin outside the wash and contact cuts for interpolation.
    vec3 bubbles=vec3(.5);
    if (shore<2. || turbulence+broken+aeration+churn.z>.0) {
        bubbles=mix(texture(froth,a*.237).rgb,texture(froth,b*.237).rgb,blend);
    }
    float wash = 1.0-smoothstep(0.04,0.58,
                  shore+0.33*(bubbles.b-0.5)+0.074*sin(time_s*1.91+p.y));
    float foam = 0.0;
    if (turbulence+wash+broken+aeration>0.001) {
        // A calm quay has scattered flecks. Reserve the white, aerated
        // peaks for an impact. Two scales suppress the cellular pattern.
        vec3 pores = mix(texture(froth,a.yx*0.817+0.284).rgb,
                         texture(froth,b.yx*0.817+0.284).rgb,blend);
        float patches = smoothstep(0.39,0.73,0.47*bubbles.g+0.53*pores.b);
        float film = smoothstep(0.34,0.86,0.71*pores.r+0.21*bubbles.b+0.23*pores.g);
        float flecks = (0.22+0.78*patches)*(0.21+0.79*film);
        float lapping = 0.865+0.135*sin(dot(p,vec2(0.83,-1.62))+time_s*1.73);
        foam = flecks*(wash*0.445*lapping+turbulence*0.224);
        foam += patches*wash*pow(max(pores.r,0.0),3.0)*0.134;
        foam += (.155+.52*film+.23*patches)*broken*.72;
        if(aeration>.001){
            // Streaks are carried with water, not glued to the hull. The
            // prop wash is aerated throughout and thins to separate beads.
            vec3 grain=mix(texture(froth,a*1.53).rgb,texture(froth,b*1.53).rgb,blend);
            float streak=(.60*bubbles.b+.40*pores.g-.5)*min(1.,aeration*3.);
            float plume=churn.y;
            if (screw.z>.002) {
                // Texture in material coordinates. The second coordinate
                // is the instant this water was left behind, so the streaks
                // stay in the bend once the pilot straightens the wheel.
                vec2 jet=vec2(screw.x/(1.+.26*screw.y),time_s-screw.y);
                jet=jet*vec2(.57,3.54)+vec2(.11,-.29)*screw.y;
                vec3 rolls=texture(froth,jet+.094*(bubbles.bg-.5)).rgb;
                float core=min(1.,screw.z*3.);
                streak+=core*(.49*rolls.g+.34*rolls.b+.17*rolls.r-.46)*.81;
                plume*=1.-.45*core*(1.-rolls.b);
                slope+=screw.z*(rolls.gb-.5)*.36;
            }
            float cloud=smoothstep(.014,.93,plume+streak)*(.42+.51*grain.g+.29*pores.r);
            float lace=clamp(.17+.49*film+.64*patches+.41*(bubbles.b-.5),.03,1.3);
            foam+=cloud+churn.x*lace;
            slope+=clamp(aeration,.0,1.)*((grain.gb-.5)*.34+(pores.gb-.5)*.28);
        }
        foam = clamp(foam*far_fade,0.0,0.95);
    }
    slope += (bubbles.gb-0.5)*(turbulence*0.31+wash*0.14+broken*0.2);
    // Short, reflected chop at a hull, including a moored or drifting one.
    // This uses the shared contact field of MONA and the passenger boats.
    float collar=churn.z*(1.-churn.z);
    slope+=(bubbles.gb-.5)*collar*(.41+.36*rip);
    // Broaden highlights where many wave facets project to one pixel.
    // Use the resolved slope variance, including the wake, before the
    // front-face branch so that shoreline quads use the same derivatives.
    vec2 ux=dFdx(slope),uy=dFdy(slope);
    float variance=min(.0052,.041*(dot(ux,ux)+dot(uy,uy)));
    vec3 n = normalize(vec3(slope.x,1.0,slope.y));
    vec3 eye = normalize(CAMERA_POSITION_WORLD-world_p);
    if (!FRONT_FACING) {
        n = -n;
    }
    NORMAL = normalize((VIEW_MATRIX * vec4(n,0.0)).xyz);

    // Replace only the environment radiance. Godot retains the water
    // Fresnel term, direct highlights and the correct local shadowing.
    RADIANCE = vec4(0.0);
    if (mirror_strength>0.001 && FRONT_FACING) {
        vec3 up = vec3(0.0,1.0,0.0);
        vec3 plane_ray=reflect(-eye,up);
        vec3 ray_delta = reflect(-eye,n)-plane_ray;
        // Reproject beyond the mean plane, to the reflected shore. When
        // the eye moves between captures the distant skyline should move
        // less than a wave under the boat. Keep a piece of the true wave
        // height for local parallax at the hull.
        float reach=mix(min(94.,distance_m*(1.7+.66*far_fade)+5.),1.8,churn.z);
        vec3 point = world_p+plane_ray*reach;
        point.y-=.68*(world_p.y+4.);
        // A smooth angular limit keeps crests from tearing out rectangular
        // patches of skyline. Downward facets cannot see through the bed.
        vec3 deflection=ray_delta*(.274+.106*near_field);
        deflection*=inversesqrt(1.+98.*dot(deflection,deflection));
        deflection.y=max(deflection.y,-.83*plane_ray.y);
        point+=deflection*(distance_m+reach);
        vec4 projected = mirror_projection*vec4(point,1.0);
        vec2 ndc = projected.xy/max(0.001,projected.w);
        vec2 mirror_uv = vec2(0.5+0.5*ndc.x,0.5-0.5*ndc.y);
        float edge = 1.0-smoothstep(0.885,0.998,max(abs(ndc.x),abs(ndc.y)));
        float weight = edge*mirror_strength*(1.0-foam)*step(0.05,projected.w);
        float night=1.-daylight;
        vec3 mirror=reflected_light(mirror_uv,night);
        if (night>.015) {
            // Integrate unresolved vertical variation in the *same* plane
            // image. Project the world up vector so the glints follow roll.
            vec4 vertical=mirror_projection[1];
            vec2 strip=(vertical.xy-ndc*vertical.w)*vec2(.5,-.5);
            strip*=.0031+.0068*rip+.012*sqrt(variance);
            vec3 sides=reflected_light(mirror_uv+strip,night)+reflected_light(mirror_uv-strip,night);
            mirror=mix(mirror,.5*sides,.38*smoothstep(.015,.39,night));
        }
        RADIANCE = vec4(mirror*(1.-.46*churn.z),weight);
    }

    // Low scattering and a green-brown body colour for a working river.
    // The light reflected from the sky and city is provided by the renderer.
    float open_water = smoothstep(.2,12.,shore);
    float rim = pow(1.0-clamp(dot(eye,n),0.0,1.0),4.0);
    float contact=1.-smoothstep(.0,1.43,shore+.21*(bubbles.b-.5));
    vec3 deep = mix(vec3(.016,.022,.013),vec3(.010,.022,.019),open_water);
    deep*=mix(.78,1.19,weather.b)*(1.-.18*rain)*(1.-.57*churn.z);
    // Thin suspended sediment in the shallows, green transmission on
    // tilted faces and a turquoise transition under the churned crests.
    deep += vec3(.022,.014,.004)*(1.-open_water)*(.25+.75*weather.g);
    deep += vec3(.018,.070,.055)*min(1.,aeration)*(.42+.58*bubbles.g);
    deep += vec3(.006,.019,.013)*clamp((world_p.y+4.)*7.,.0,1.)*daylight;
    deep*=1.-.35*contact;
    ALBEDO = mix(deep,vec3(.54,.638,.63),foam);
    AO=1.-.43*contact-.19*churn.z;
    float rr=clamp(.081+.073*gust+.069*rain+.091*turbulence+.17*collar
                            +.038*(1.-far_fade)+.093*min(1.,aeration),.085,.37);
    ROUGHNESS=mix(sqrt(sqrt(rr*rr*rr*rr+variance)),.55,foam);
    METALLIC = 0.0;
    SPECULAR = mix(0.385,0.26,foam);
    EMISSION = vec3(.0026,.0065,.007)*(0.32+0.68*daylight)
               *(0.33+0.67*open_water)*(1.0-rim);
    // Broad skylight scatters in the bubble layer even on the lee side
    // of the boat. Keep the amber direct reflection between the streaks.
    EMISSION+=vec3(.69,.85,.96)*foam*min(1.,aeration)*(.046+.118*daylight);
}
"""
