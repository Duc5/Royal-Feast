shader_type canvas_item;
// colour-blind mode. a full screen filter over the whole game (daltonize):
// work out what someone with that colour blindness would see, take the
// colours they'd lose, and push that difference into channels they can see.
// so lava vs crust, sun vs moon stones and the gold arrow stay apart.
// mode 1 protanopia (red), 2 deuteranopia (green), 3 tritanopia (blue)

uniform sampler2D screen: hint_screen_texture, filter_nearest;
uniform int mode = 0;

void fragment() {
	vec3 c = texture(screen, SCREEN_UV).rgb;
	vec3 sim = c;

	// simulation matrices (machado et al. 2009, full severity)
	if (mode == 1) {
		sim = mat3(vec3(0.152286, 0.114503, -0.003882), vec3(1.052583, 0.786281, -0.048116), vec3(-0.204868, 0.099216, 1.051998)) * c;
	} else if (mode == 2) {
		sim = mat3(vec3(0.367322, 0.280085, -0.011820), vec3(0.860646, 0.672501, 0.042940), vec3(-0.227968, 0.047413, 0.968881)) * c;
	} else if (mode == 3) {
		sim = mat3(vec3(1.255528, -0.078411, 0.004733), vec3(-0.076749, 0.930809, 0.691367), vec3(-0.178779, 0.147602, 0.303900)) * c;
	}

	// what they can't see, moved into the channels they can
	vec3 lost = c - sim;
	vec3 shift = vec3(0.0, lost.r * 0.7 + lost.g, lost.r * 0.7 + lost.b);
	COLOR = vec4(clamp(c + shift, 0.0, 1.0), 1.0);
}
