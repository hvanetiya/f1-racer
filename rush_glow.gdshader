shader_type canvas_item;
render_mode unshaded, blend_add;

uniform float power;
uniform vec2 left_tail;
uniform vec2 right_tail;

float trail(vec2 p, float side) {
	float y = clamp(p.y, 0.0, 0.4);
	float width = 0.009 + 0.16*y;
	float x = (p.x - side*y*0.43)/width;
	float halo = exp(-x*x*0.17);
	float core = exp(-x*x*4.0);
	return (0.48*halo + core) * smoothstep(-0.035,0.025,p.y) * (1.0 - smoothstep(0.06,0.36,y));
}

void fragment() {
	vec2 p = UV;
	float edge = pow(abs(2.0*p.x - 1.0), 6.0);
	float streak = 0.5 + 0.5*sin(50.0*(p.y-0.46)/(0.22+abs(p.x-0.5)) + TIME*3.0);
	vec3 cyan = vec3(0.43,0.69,0.90);
	vec3 rose = vec3(1.0,0.67,0.35);
	vec3 glow = mix(cyan,rose,p.x)*edge*(0.16+0.12*streak);
	glow += cyan*trail(p-left_tail,-1.0) + rose*trail(p-right_tail,1.0);
	COLOR = vec4(glow,power*0.28);
}
