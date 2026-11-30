#[vertex]
#version 450
// T-078: full-screen triangle. The pipeline's stencil test (EQUAL to the player's stencil
// reference) keeps only the player's pixels, so this pass turns the stencil into a mask texture.
void main() {
	vec2 p = vec2((gl_VertexIndex << 1) & 2, gl_VertexIndex & 2);
	gl_Position = vec4(p * 2.0 - 1.0, 0.0, 1.0);
}

#[fragment]
#version 450
layout(location = 0) out float mask;
void main() {
	mask = 1.0;
}
