shader_type canvas_item;
// 完整版：多了去色波、空间冲击波、裂纹错位、碎屏、失色区；平时用 optical_lite，出现其中一种时 render/optical.gd 才换过来
#define OPTICAL_FULL
#include "res://shaders/optical_core.gdshaderinc"
