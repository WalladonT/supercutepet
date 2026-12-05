shader_type canvas_item;
// Supplied banners have black corner pixels. Preserve original source assets.
void fragment() {
 vec4 source = texture(TEXTURE, UV);
 float brightness = max(source.r,max(source.g,source.b));
 COLOR *= vec4(source.rgb,source.a * smoothstep(0.015,0.055,brightness));
}
