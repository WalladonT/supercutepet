shader_type canvas_item;
uniform float flash : hint_range(0.0,1.0) = 0.0;
uniform float glow : hint_range(0.0,1.0) = 0.0;
uniform vec4 glow_color : source_color = vec4(1.0,0.82,0.4,1.0);
uniform float desaturate : hint_range(0.0,1.0) = 0.0;
void fragment(){
 vec4 base = texture(TEXTURE,UV) * COLOR;
 float gray = dot(base.rgb,vec3(0.299,0.587,0.114));
 vec3 rgb = mix(base.rgb,vec3(gray),desaturate);
 rgb = mix(rgb,glow_color.rgb,glow*0.35);
 rgb = mix(rgb,vec3(1.0),flash);
 COLOR=vec4(rgb,base.a);
}
