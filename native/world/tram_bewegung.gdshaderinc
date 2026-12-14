// The same plug-slide movement in the colour, glazing and shadow passes.
// x = door cycle, y = wiper angle, z = axle angle, w = contact wire lift
uniform vec4 travel = vec4(0.);
// x = lighting, y = wet film, z = precipitation, w = daylight
uniform vec4 weather = vec4(0.,0.,0.,1.);
// x = driving lights, y = braking, z = closing warning, w = visibility
uniform vec4 service = vec4(1.,0.,0.,1.);
instance uniform float bend : instance_index(0) = 0.;

mat2 turn(float a){
    return mat2(vec2(cos(a),sin(a)),vec2(-sin(a),cos(a)));
}
void running_gear(inout vec3 p,inout vec3 n,float tag){
    if(tag==0.)return;
    if(abs(tag)<3.){
        float side=sign(p.x);
        p.x+=side*.094*smoothstep(.0,.24,travel.x);
        p.z-=side*sign(tag)*(abs(tag)>1.5?.802:.681)*smoothstep(.17,1.,travel.x);
    }else if(tag==4.||tag==5.){
        vec2 pivot=vec2(0.,1.155);
        vec2 arm=(tag==5.)?vec2(.617,.775):p.xy-pivot;
        vec2 move=turn(travel.y)*arm-arm;
        p.xy+=move;
        p.z-=.115*move.y;
        if(tag==4.)n.xy=turn(travel.y)*n.xy;
    }else if(tag==6.||tag==7.){
        vec2 centre=vec2(.3,tag==6.?.9:-.9);
        p.yz=centre+turn(travel.z)*(p.yz-centre);
        n.yz=turn(travel.z)*n.yz;
    }else if(tag==8.||tag==9.){
        p.y+=travel.w*(tag==9.?1.:clamp((p.y-3.63)/1.86,0.,1.));
    }else if(tag==10.){
        p.z*=1.-bend*p.x;
    }
}
