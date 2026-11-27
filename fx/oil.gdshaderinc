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

// A churn on an oily pool (where a fall lands): (world x, radius, strength). 0..1: 1 at the landing
// point, still full out to half the radius, gone at the radius. Water.churn_at.
float oil_churn(vec2 w, vec3 churn) {
	if (churn.z <= 0.0) {
		return 0.0;
	}
	return churn.z * (1.0 - smoothstep(churn.y * 0.5, max(churn.y, 1.0), abs(w.x - churn.x)));
}

// An oily pool's top at world point w over its own colour `base`: the film, broken up and darkened
// near a churn (freshly fallen oil is thick and dark), with slow glossy ripple rings bending the film
// out to twice the radius. The water draws this, and the oil fall's seam blends into the same thing.
vec3 oily_top(vec3 base, vec2 w, vec3 churn) {
	float ck = oil_churn(w, churn);
	float ring = 0.0;
	if (churn.z > 0.0) {
		float cd = abs(w.x - churn.x);
		ring = churn.z * sin(cd / 16.0 - TIME * 1.4) * (1.0 - smoothstep(0.0, max(churn.y * 2.0, 1.0), cd));
	}
	vec3 f = film_color(film_thickness(w + vec2(ring * 7.0, ring * 3.0), TIME));
	vec3 c = mix(base, f, 1.0 - 0.85 * ck);
	return mix(c, base * 0.35, 0.7 * ck);
}
