shader_type canvas_item;
render_mode unshaded;
// Fills a sprite with the vertex colour, keeping only its shape.
varying vec4 tone;

void vertex() {
	tone = COLOR;
}

void fragment() {
	COLOR = vec4(tone.rgb, tone.a * texture(TEXTURE, UV).a);
}
