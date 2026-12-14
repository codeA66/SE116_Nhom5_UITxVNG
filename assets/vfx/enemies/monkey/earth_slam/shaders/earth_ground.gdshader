shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled;
uniform float age=-1.0;
void fragment(){
	vec2 p=UV*2.0-1.0;
	float r=length(p);
	if(r>1.0){discard;}
	float a=atan(p.y,p.x);
	float ray=abs(sin(a*6.0+sin(r*24.0+a*3.5)*0.22));
	float cracks=(1.0-smoothstep(0.012,0.048,ray))*(1.0-smoothstep(0.42,0.95,r));
	float sub_ray=abs(cos(a*12.0-r*18.0));
	float sub_cracks=(1.0-smoothstep(0.008,0.030,sub_ray))*smoothstep(0.18,0.35,r)*(1.0-smoothstep(0.55,0.90,r))*0.55;
	float flash=exp(-r*8.5)*max(1.0-age*7.0,0.0);
	float ring1=exp(-pow((r-clamp(age*3.6,0.0,1.15))*32.0,2.0))*(1.0-smoothstep(0.18,0.42,age));
	float ring2=exp(-pow((r-clamp(age*2.3-0.06,0.0,1.15))*28.0,2.0))*(1.0-smoothstep(0.30,0.65,age))*0.65;
	float fade=1.0-smoothstep(0.45,1.05,age);
	ALBEDO=vec3(1.0,0.62,0.18);
	EMISSION=vec3(2.1,0.82,0.18);
	ALPHA=((cracks+sub_cracks)*fade*0.85+flash+ring1*0.85+ring2)*(age>=0.0?1.0:0.0);
}
