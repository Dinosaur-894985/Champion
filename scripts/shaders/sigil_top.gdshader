shader_type spatial;
// 벽에 가려도 보이는 문양 (표식)
render_mode unshaded, cull_disabled, depth_draw_never, depth_test_disabled, blend_mix, shadows_disabled;
#include "res://scripts/shaders/sigil.gdshaderinc"
