shader_type canvas_item;
render_mode unshaded;
// A pre-lit picture with a line around it in a darker tone of its own colour, like the cartoon line of the toys.
uniform float line = 2.0;                          // width in texels
uniform float dark : hint_range(0.0, 1.0) = 0.365; // how much darker than the colour beside it
uniform vec4 ink : source_color = vec4(0.94, 0.2, 0.25, 1.0); // a fixed colour for the line, used as much as own is 0
uniform float own : hint_range(0.0, 1.0) = 1.0;    // 1 draws the line in the darker own colour, 0 in ink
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
	vec3 pen = mix(ink.rgb, near.rgb * (1.0 - dark), own);
	float alpha = body.a + near.a * (1.0 - body.a);
	COLOR = vec4((body.rgb * body.a + pen * near.a * (1.0 - body.a)) / max(alpha, 0.001), alpha * tint.a);
}
