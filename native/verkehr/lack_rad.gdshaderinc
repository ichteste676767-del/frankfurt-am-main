// Integrate a periodic set of spokes over a 1/100 s exposure. Each interval
// is centred on the physical wheel angle, including in reverse. This is a
// local material estimate over the visible brake disc, not a screen blur.
uniform int rim_style=0;
float spoke_band(float angle,float count,float breadth,float arc) {
    float step_angle=6.283185/count;
    float width=clamp(breadth/step_angle,.0,1.);
    vec2 ends=(angle+vec2(-.5,.5)*arc)/step_angle+width*.5;
    vec2 area=floor(ends)*width+min(fract(ends),vec2(width));
    return (area.y-area.x)*step_angle/max(.0001,arc);
}
float spoke_exposure(vec2 spoke,float r,float speed) {
    float t=clamp((r-.05)/.168,.0,1.);
    float angle=atan(spoke.y,spoke.x);
    float arc=abs(speed)*.01/axle.y;
    // The five split, ten alternating and seven swept spokes use the
    // polar curves of the fleet's original wheel models, in metres.
    if(rim_style==2) {
        return spoke_band(angle-.30*t*t,7.,(.042+.016*t*t)/r,arc);
    }
    float edge=rim_style==0?.13+.085*t*t:-.10*t*t;
    float width=rim_style==0?.027+.003*t*t:.024+.012*t*t;
    float second=rim_style==0?.0:.62831853;
    return clamp(spoke_band(angle-edge,5.,width/r,arc)+
                 spoke_band(angle+edge-second,5.,width/r,arc),.0,1.);
}
