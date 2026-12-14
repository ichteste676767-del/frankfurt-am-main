shader_type spatial;
render_mode cull_disabled;
uniform float seconds;
uniform float flood;
uniform float cheer;
uniform sampler2D people: source_color, repeat_disable, filter_linear_mipmap;
varying vec4 details;
varying float raised;
varying float spill;
void vertex(){
    details=INSTANCE_CUSTOM;
    float rnd=details.x;
    float phase=rnd*63.1;
    float row=MODEL_MATRIX[3].x*.027+MODEL_MATRIX[3].z*.014;
    float height=MODEL_MATRIX[3].y;
    spill=(.89-.45*smoothstep(9.,31.,height))*(.86+.12*cos(5.4*row));
    float wave=smoothstep(.77,1.,sin(seconds*1.13-row));
    float jump=max(cheer,wave*.81);
    raised=smoothstep(.18,.91,jump+float(details.z==1.)*.37+.26*sin(seconds*1.5+phase));
    float rhythm=sin(seconds*(5.2+rnd)+phase);
    float lift=jump*max(.0,rhythm)*.19;
    VERTEX.y=VERTEX.y*(.72+.06*rnd+.20*raised+.17*step(.9,details.z))+lift;
    VERTEX.x+=sin(seconds*2.7+phase)*.046*UV.y;
    VERTEX.y+=.028*rhythm*UV.y;
}
void fragment(){
    vec2 tile=vec2(details.w,floor(raised+.5));
    vec4 a=texture(people,(tile+UV)/vec2(8.,2.));
    if(a.a<.46)discard;
    vec3 kit=vec3(.036,.039,.044);
    if(details.y==2.)kit=vec3(.61,.021,.027);
    if(details.y==3.)kit=vec3(.83,.82,.77);
    if(details.y==4.)kit=vec3(.034,.12,.43);
    if(details.y==5.)kit=vec3(.80,.64,.04);
    vec3 c=a.rgb;
    if(a.b>a.r*1.19&&a.b>a.g*1.27&&details.y>.5)c=kit*min(1.3,.12+a.b*1.55);
    c*=(.51+.57*details.x)*spill*(.54+.46*smoothstep(.12,.77,1.-UV.y));
    ALBEDO=c*.72;
    EMISSION=c*vec3(.95,.94,1.)*(.029+.257*flood);
    ROUGHNESS=.84;
    NORMAL=FRONT_FACING?NORMAL:-NORMAL;
}
