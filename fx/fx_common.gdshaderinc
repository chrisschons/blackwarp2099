// Shared by the effect shaders (port of engine/gfx/shaderlib.js HEAD): where a pixel is in the
// world (so noise sticks to the world, not the screen), and hash / value noise / fbm.
uniform vec2 shift = vec2(0.0);  // where the world's (0, 0) is on screen
uniform float zoom = 1.0;        // screen units per world unit
uniform vec2 view_size = vec2(1280.0, 720.0);
uniform float time = 0.0;        // seconds since the effect began
uniform float progress = 0.0;    // 0..1 across the shader layer's run

vec2 world_at(vec2 screen_uv) { return (screen_uv * view_size - shift) / zoom; }
#include "res://fx/noise.gdshaderinc"
