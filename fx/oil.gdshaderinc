// The oil film (plans/oil-and-tears.md OS1): the rainbow film on oil, swirled like marbled paper.
// Domain-warped fbm (two warp levels, each drifting at its own slow rate) is the film's thickness
// (0..1); thickness → colour: near-black where it's thin, gold-brown just above, then repeating
// interference colours (a cosine palette). With film_tones > 0 the thickness is cut into that many
// flat steps first, so the film is flat bands in the house style. Called with world positions and
// TIME by everything that shows it (water, OilSlick, the oil fall), so where they meet the pattern
// lines up. The settings are an OilFilmDef's (OilFilmDef.apply). GDScript twin: OilFilmDef.
#include "res://fx/noise.gdshaderinc"

uniform float film_scale = 220.0;          // world px per swirl
uniform float film_speed = 0.02;
uniform float film_warp = 1.6;
uniform float film_bands = 1.6;            // rainbow cycles across the thickness
uniform vec3 film_phase = vec3(0.0, 0.15, 0.3);
uniform float film_dark = 0.3;             // thinner than this fades to ink
uniform float film_gold = 0.6;             // gold-brown just above the dark
uniform int film_tones = 5;                // flat steps (0: smooth)
uniform vec2 film_stretch = vec2(1.0);     // > 1: longer that way (streaks)

const vec3 FILM_INK = vec3(0.03, 0.025, 0.04);   // OilFilmDef.INK
const vec3 FILM_GOLD = vec3(0.55, 0.38, 0.13);   // OilFilmDef.GOLD

// OilFilmDef.thickness.
float film_thickness(vec2 w, float t) {
	vec2 p = w / (film_scale * max(film_stretch, vec2(0.01)));
	float s = t * film_speed;
	vec2 q = vec2(fbm(p + vec2(0.0, s)), fbm(p + vec2(5.2, 1.3) - vec2(s * 0.7)));
	vec2 r = vec2(fbm(p + film_warp * q + vec2(1.7, 9.2) + vec2(s * 1.3)),
		fbm(p + film_warp * q + vec2(8.3, 2.8) - vec2(s * 0.9)));
	return clamp((fbm(p + film_warp * r) - 0.2) / 0.6, 0.0, 1.0);
}

// OilFilmDef.stepped.
float film_step(float th) {
	if (film_tones <= 0) {
		return th;
	}
	float n = float(film_tones);
	return (min(floor(th * n), n - 1.0) + 0.5) / n;
}

// OilFilmDef.color_of.
vec3 film_color(float th) {
	th = film_step(th);
	vec3 c = (0.5 + 0.5 * cos(6.28318 * (th * film_bands + film_phase))) * 0.85;
	float g = film_gold * smoothstep(film_dark * 0.5, film_dark, th) * (1.0 - smoothstep(film_dark, film_dark + 0.2, th));
	c = mix(c, FILM_GOLD, g);
	return mix(FILM_INK, c, smoothstep(0.0, max(film_dark, 0.001), th));
}

// The film at world point w, time t: colour and thickness.
vec4 oil_film(vec2 w, float t) {
	float th = film_thickness(w, t);
	return vec4(film_color(th), th);
}
