shader_type canvas_item;
render_mode unshaded;
uniform sampler2D film:hint_screen_texture,filter_linear,repeat_disable;
uniform float stamp;
uniform float fade;
uniform float flash;
uniform float kick;
uniform vec3 lift:source_color=vec3(1.);
void fragment(){
    vec2 c=UV-.5;
    float v=dot(c,c);
    vec2 d=c*(.00095*v+.00023+kick*.0018);
    vec3 rgb=vec3(texture(film,UV+d).r,texture(film,UV).g,texture(film,UV-d).b);
    float y=dot(rgb,vec3(.2126,.7152,.0722));
    rgb=mix(vec3(y),rgb,1.115);
    rgb=(rgb-.32)*1.075+.32;
    rgb*=1.-smoothstep(.065,.52,v)*.54;
    rgb+=vec3(.003,.014,.023)*(1.-y);
    rgb+=.017*(fract(52.982*fract(dot(FRAGCOORD.xy+floor(stamp*105.),vec2(.06711056,.00583715))))-.5);
    rgb=mix(rgb,lift,flash);
    COLOR=vec4(max(rgb,vec3(0.))*fade,1.);
}
