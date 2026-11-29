shader_type canvas_item;
render_mode unshaded;

uniform vec2 frame_size;
uniform vec2 sample_origin;

varying vec4 tint;

void vertex() {
	tint = COLOR;
}

void fragment() {
	COLOR = tint * texture(TEXTURE, (UV * frame_size + sample_origin) * TEXTURE_PIXEL_SIZE);
}
