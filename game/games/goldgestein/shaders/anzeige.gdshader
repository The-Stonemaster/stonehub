shader_type spatial;
render_mode unshaded, shadows_disabled, cull_disabled; // die Fläche ist offen, ihre Richtung ist im Modell nicht festgelegt
// Anzeige im Führerhaus: Ausschnitt eines Livebilds, über die Fläche des Teils gelegt
uniform sampler2D bild : source_color, filter_linear;
uniform vec4 feld = vec4(0.0, 0.0, 1.0, 1.0);  // x, y, Breite, Höhe in lokalen Metern
uniform vec4 teil = vec4(0.0, 0.0, 1.0, 1.0);  // Ausschnitt im Bild
varying vec2 q;
void vertex() { q = (VERTEX.xy - feld.xy) / feld.zw; }
void fragment() { ALBEDO = texture(bild, teil.xy + vec2(q.x, 1.0 - q.y) * teil.zw).rgb; }
