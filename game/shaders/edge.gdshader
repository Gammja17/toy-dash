shader_type canvas_item;
render_mode unshaded;
// A pre-lit picture with a line around it in a darker tone of its own colour, like the cartoon line of the toys.
uniform float line = 2.0;                          // width in texels
uniform float dark : hint_range(0.0, 1.0) = 0.365; // how much darker than the colour beside it
varying vec4 tint;

void vertex() {
	tint = COLOR;
}

void fragment() {
	vec4 body = texture(TEXTURE, UV);
	vec4 near = vec4(0.0);
	for (int i = 0; i < 8; i++) {
		float a = float(i) * PI / 4.0;
		vec4 s = texture(TEXTURE, UV + vec2(cos(a), sin(a)) * line * TEXTURE_PIXEL_SIZE);
		if (s.a > near.a) {
			near = s;
		}
	}
	vec3 ink = near.rgb * (1.0 - dark);
	float alpha = body.a + near.a * (1.0 - body.a);
	COLOR = vec4((body.rgb * body.a + ink * near.a * (1.0 - body.a)) / max(alpha, 0.001), alpha * tint.a);
}
