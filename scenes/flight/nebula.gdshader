shader_type sky;
uniform sampler2D clouds : repeat_enable,filter_linear_mipmap;
#include "res://scenes/flight/nebula.gdshaderinc"

void sky(){
	COLOR=nebula(clouds,normalize(EYEDIR));
}
