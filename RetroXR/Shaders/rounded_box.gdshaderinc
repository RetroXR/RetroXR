// The signed distance from `p` to a box of `half_size` with corners rounded by `r`:
// negative inside, zero on the edge. The loading screen's card and bar draw with it.
float rounded_box(vec2 p, vec2 half_size, float r) {
	vec2 q = abs(p) - half_size + r;
	return length(max(q, 0.0)) + min(max(q.x, q.y), 0.0) - r;
}
