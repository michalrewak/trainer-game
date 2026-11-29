shader_type spatial;
// Ogień widoczny z daleka (pożary twierdzy Barona): nieoświetlony, świecący, nie ginie
// we mgle; wyginany razem z trasą jak reszta świata.
render_mode world_vertex_coords, unshaded, fog_disabled, shadows_disabled;
#include "res://shaders/bend.gdshaderinc"

uniform vec4 color : source_color = vec4(1.0, 0.42, 0.1, 1.0);
uniform float energy = 2.5;

void vertex() {
	VERTEX += bend_offset(VERTEX);
}

void fragment() {
	ALBEDO = color.rgb * energy;
}
