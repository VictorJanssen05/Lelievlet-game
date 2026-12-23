shader_type spatial;
render_mode cull_back;
// Goten, lijsten, windveren, luiken en balkons: geschilderd hout, zink en beton met wat vuil en houtnerf.
uniform sampler2DArray t_lagen : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2DArray t_lagen_n : filter_linear_mipmap, repeat_enable;

varying vec3 v_w;

void vertex() {
	v_w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec3 c = pow(COLOR.rgb, vec3(2.2));
	float q = texture(t_lagen, vec3((v_w.xy + v_w.zz) * 0.45, 10.0)).g * 2.2;
	c *= mix(1.0, q, 0.45);
	ALBEDO = c * 0.94;
	ROUGHNESS = 0.55;
	SPECULAR = 0.4;
}
