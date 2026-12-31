package prism

Context :: struct {
	window: Window,
	gpu:    GPU,
}

Config :: struct {
	title:  string,
	width:  i32,
	height: i32,
	flags:  Window_Flags,
}

DEFAULT_CONFIG :: Config {
	title  = "Prism Window",
	width  = 1280,
	height = 720,
	flags  = {.Resizable, .High_DPI},
}

init :: proc(cfg := DEFAULT_CONFIG) -> (ctx: Context, ok: bool) {
	win_cfg := Window_Config {
		title  = cfg.title,
		width  = cfg.width,
		height = cfg.height,
		flags  = cfg.flags,
	}

	ctx.window = window_init(win_cfg) or_return
	ctx.gpu, ok = gpu_init(&ctx.window)
	if !ok {
		window_destroy(&ctx.window)
		return {}, false
	}

	return ctx, true
}

step :: proc(ctx: ^Context) -> bool {
	free_all(context.temp_allocator)
	window_poll(&ctx.window)

	if ctx.window.resized {
		gpu_resize(&ctx.gpu, ctx.window.pixel_width, ctx.window.pixel_height)
	}

	return !ctx.window.should_close
}

begin_frame :: proc(
	ctx: ^Context,
	clear_color := Color{0.08, 0.08, 0.10, 1.0},
) -> (
	frame: Frame,
	ok: bool,
) {
	return gpu_begin_frame(&ctx.gpu, &ctx.window, clear_color)
}

end_frame :: proc(ctx: ^Context, frame: ^Frame) {
	gpu_end_frame(&ctx.gpu, frame)
}

should_close :: proc(ctx: ^Context) -> bool {
	return ctx.window.should_close
}

was_resized :: proc(ctx: ^Context) -> bool {
	return ctx.window.resized
}

size :: proc(ctx: ^Context) -> (width, height: i32) {
	return ctx.window.pixel_width, ctx.window.pixel_height
}

set_title :: proc(ctx: ^Context, title: string) {
	window_set_title(&ctx.window, title)
}

shutdown :: proc(ctx: ^Context) {
	gpu_destroy(&ctx.gpu)
	window_destroy(&ctx.window)
}
