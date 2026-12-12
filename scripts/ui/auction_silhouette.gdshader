shader_type canvas_item;
render_mode unshaded;
varying vec4 ink;
void vertex() {
	ink = COLOR;
}
void fragment() {
	COLOR = vec4(ink.rgb, ink.a * texture(TEXTURE,UV).a);
}
