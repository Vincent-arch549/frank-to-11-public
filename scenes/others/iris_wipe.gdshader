shader_type canvas_item;

uniform float circle_size : hint_range(0.0, 1.5) = 1.5;
uniform vec2 center = vec2(0.5, 0.5);
uniform float screen_ratio = 1.7777; // Automatically updated by script

void fragment() {
	if (circle_size <= 0.001) {
		COLOR = vec4(0.0, 0.0, 0.0, 1.0);
	} else {
		vec2 adjusted_uv = vec2(UV.x * screen_ratio, UV.y);
		vec2 adjusted_center = vec2(center.x * screen_ratio, center.y);
		float dist = distance(adjusted_uv, adjusted_center);
		
		float edge = min(0.01, circle_size * 0.5);
		COLOR = vec4(0.0, 0.0, 0.0, smoothstep(circle_size - edge, circle_size + edge, dist));
	}
}
