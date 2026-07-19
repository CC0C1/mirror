shader_type canvas_item;
render_mode unshaded;

// 描边shader - 解决纯色部件重叠融合问题
uniform vec4 outline_color : source_color = vec4(0.08, 0.08, 0.12, 1.0);
uniform float outline_width : hint_range(0.0, 4.0) = 1.2;
uniform vec4 tint_color : source_color = vec4(0.75, 0.78, 0.82, 1.0);

void fragment() {
    vec4 base = texture(TEXTURE, UV);
    vec2 px = TEXTURE_PIXEL_SIZE * outline_width;
    
    // 采样四方向alpha
    float outline_a = 0.0;
    outline_a += texture(TEXTURE, UV + vec2(-px.x, 0.0)).a;
    outline_a += texture(TEXTURE, UV + vec2(px.x, 0.0)).a;
    outline_a += texture(TEXTURE, UV + vec2(0.0, -px.y)).a;
    outline_a += texture(TEXTURE, UV + vec2(0.0, px.y)).a;
    outline_a += texture(TEXTURE, UV + vec2(-px.x, -px.y)).a * 0.7;
    outline_a += texture(TEXTURE, UV + vec2(px.x, -px.y)).a * 0.7;
    outline_a += texture(TEXTURE, UV + vec2(-px.x, px.y)).a * 0.7;
    outline_a += texture(TEXTURE, UV + vec2(px.x, px.y)).a * 0.7;
    outline_a = clamp(outline_a, 0.0, 1.0);
    
    // 本体着色 + 描边
    vec4 body = vec4(tint_color.rgb, base.a);
    vec4 outline = vec4(outline_color.rgb, outline_a * (1.0 - base.a));
    COLOR = mix(outline, body, base.a);
}
