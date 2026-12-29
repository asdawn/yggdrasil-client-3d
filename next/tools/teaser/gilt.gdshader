shader_type canvas_item;
render_mode unshaded;
uniform float stamp;
uniform float factor;
void fragment(){
    vec2 p=SCREEN_UV;
    float s=exp(-abs(p.x+.18*p.y-(stamp*.38-.16))*38.);
    float d=fract(sin(dot(floor(FRAGCOORD.xy*.82),vec2(82.69,11.87)))*2537.87);
    vec3 base=mix(vec3(.99,.97,.84),vec3(.87,.57,.22),smoothstep(.36,.55,p.y));
    base=mix(base,vec3(1.,.925,.68),smoothstep(.55,.646,p.y));
    COLOR=vec4(COLOR.rgb*base+COLOR.rgb*(s*.43+.102*(d-.44)),COLOR.a*factor);
}
