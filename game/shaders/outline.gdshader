shader_type canvas_item;
render_mode unshaded;
// One animation cell with a flat outline, drawn in a single pass.
// UV runs 0 to 1 over the cell and past it at the rim.
// Vertex colour: r = white flash, g = outline width in cell units, b = frame / 8, a = opacity.
uniform vec4 rim : source_color = vec4(0.914, 0.294, 0.271, 1.0);
varying vec4 info;

void vertex() {
	info = COLOR;
}

// Where a point of the cell sits on the sheet.
vec2 sheet(vec2 at, float frame) {
	return vec2((clamp(at.x, 0.004, 0.996) + frame) / 6.0, at.y);
}

// Nothing is drawn outside the cell, so neighbours never leak in.
float inside(vec2 at) {
	return at.x > 0.0 && at.x < 1.0 && at.y > 0.0 && at.y < 1.0 ? 1.0 : 0.0;
}

void fragment() {
	float frame = floor(info.b * 8.0 + 0.5);
	vec4 body = texture(TEXTURE, sheet(UV, frame)) * inside(UV);
	float edge = 0.0;
	for (int i = 0; i < 8; i++) {
		float a = float(i) * PI / 4.0;
		vec2 at = UV + vec2(cos(a), sin(a)) * info.g;
		edge = max(edge, textureLod(TEXTURE, sheet(at, frame), 1.0).a * inside(at));
	}
	vec3 tone = mix(body.rgb, vec3(1.0), info.r);
	float alpha = body.a + edge * (1.0 - body.a);
	COLOR.rgb = (tone * body.a + rim.rgb * edge * (1.0 - body.a)) / max(alpha, 0.001);
	COLOR.a = alpha * info.a;
}
