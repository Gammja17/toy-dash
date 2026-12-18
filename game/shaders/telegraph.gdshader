// An attack warning lane (art/vfx/telegraph). The corner colours carry data, not colour:
// r how far along the lane (0 at the monster, 1 at the far end), g the fill before the red snap (2 once it is red),
// b 1 where the arrows show and 0 where a cut tile hands them back to the floor, a the alpha.
shader_type canvas_item;

const vec3 ORANGE = vec3(1.0, 0.592, 0.337);
const vec3 RED = vec3(0.961, 0.325, 0.314);
const float FLOOR = 0.549;

// In fragment() COLOR already carries the texture, so the corner data comes through on its own.
varying vec4 data;

void vertex() {
	data = COLOR;
}

void fragment() {
	vec4 c = texture(TEXTURE, UV);
	float u = data.r;
	float q = data.g;
	// The floor is 55 % and the arrows are solid, so whatever lies above the floor is arrow.
	float arrow = smoothstep(FLOOR, 1.0, c.a);
	vec4 floor_tone = vec4(q > 1.5 ? RED : ORANGE, FLOOR);
	c = mix(c, floor_tone, (1.0 - data.b) * smoothstep(0.5, FLOOR, c.a));
	arrow *= data.b;
	// The colour comes in along the attack: the floor is pale ahead of the fill and full behind it. Arrows stay as drawn.
	float k = clamp((q - u) * 9.0 + 0.5, 0.0, 1.0);
	c.a *= mix(0.72 + 0.46 * k, 1.0, arrow);
	COLOR = vec4(c.rgb, min(c.a, 1.0) * data.a);
}
