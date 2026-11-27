// A waterfall sheet that bends what is behind it (FallDef.refract > 0; heat haze for lava).
shader_type canvas_item;
render_mode unshaded;
#define REFRACT
#include "res://fx/fall.gdshaderinc"
