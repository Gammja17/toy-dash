shader_type canvas_item;
render_mode unshaded;
// Cartoon light for the 3D toys and arenas. TEXTURE holds the plain colours without any light.
// `guide` is the same picture again: red is how much sun a point gets, cast shadows included,
// green is the distance to the camera. Two flat tones meet at one clean border, the shadow leans
// to violet, and a line follows the outside and the places where one part stands before another.
// The values live in art/toon.json. Open the sliders with 툰조절.bat or F1.
uniform sampler2D guide : filter_linear_mipmap;
uniform float border = 0.34;                       // sunlight below this is shadow
uniform float soft = 0.02;                         // blur of the border
uniform float ease = 0.0;                          // smooths the border, in mipmap steps
uniform vec4 shade : source_color = vec4(0.6, 0.5, 0.75, 1.0); // the shadow multiplies by this
uniform float deep : hint_range(0.0, 1.0) = 0.8;   // how much of it
uniform float glow = 0.1;                          // a little more light where the sun hits straight
uniform float colour = 1.0;                        // saturation
uniform float line = 0.0;                          // width of the line in texels, 0 turns it off
uniform vec4 ink : source_color = vec4(0.15, 0.11, 0.2, 1.0);
uniform float own : hint_range(0.0, 1.0) = 1.0;    // 0 draws with ink, 1 with a darker tone of the part beside it
uniform float dark : hint_range(0.0, 1.0) = 0.5;   // how dark that tone is
uniform float inner : hint_range(0.0, 1.0) = 0.8;  // strength of the lines inside the toy
uniform float silhouette = 0.0;                    // 1 paints the whole shape and its line in ink, for a pass drawn underneath
const float FOLD = 0.018;                          // jump in distance that counts as an edge
varying vec4 tint;

void vertex() {
	tint = COLOR;
}

// Blue turns navy, orange turns burnt orange, white turns a violet grey.
vec3 pen_of(vec3 c) {
	vec3 rich = pow(c, vec3(2.0)) * mix(0.95, 0.2, dark);
	return mix(ink.rgb, rich * vec3(0.96, 0.9, 1.06) + vec3(0.02, 0.01, 0.035), own);
}

void fragment() {
	vec4 body = texture(TEXTURE, UV);
	float sun = texture(guide, UV, ease).r;
	float w = max(fwidth(sun) * 0.75, soft);
	float lit = smoothstep(border - w, border + w, sun);
	vec3 c = body.rgb * mix(vec3(1.0), mix(shade.rgb, vec3(1.0), lit), deep);
	c += c * glow * smoothstep(border, 1.0, sun);
	c = max(mix(vec3(dot(c, vec3(0.3, 0.59, 0.11))), c, colour), vec3(0.0));
	float a = body.a;
	if (line > 0.0) {
		float most = a;
		float jump = 0.0;
		float near = texture(guide, UV).g;
		vec4 beside = vec4(0.0);
		for (int i = 0; i < 8; i++) {
			float t = float(i) * PI / 8.0;
			vec2 o = vec2(cos(t), sin(t)) * line * TEXTURE_PIXEL_SIZE;
			vec4 p = texture(TEXTURE, UV + o);
			vec4 q = texture(TEXTURE, UV - o);
			most = max(most, max(p.a, q.a));
			beside += vec4(p.rgb * p.a, p.a) + vec4(q.rgb * q.a, q.a);
			if (p.a > 0.95 && q.a > 0.95) {
				jump = max(jump, 2.0 * near - texture(guide, UV + o * 0.6).g - texture(guide, UV - o * 0.6).g);
			}
		}
		c = mix(c, pen_of(body.rgb), smoothstep(FOLD, FOLD * 2.0, jump) * a * inner);
		// Outside the toy the line takes the colour of whatever it touches.
		c = mix(pen_of(beside.rgb / max(beside.a, 0.001)), c, a);
		a = max(a, smoothstep(0.3, 0.7, most));
		if (silhouette > 0.5) {
			c = mix(pen_of(beside.rgb / max(beside.a, 0.001)), pen_of(body.rgb), body.a);
		}
	}
	COLOR = vec4(min(c, vec3(1.0)) * tint.rgb, a * tint.a);
}
