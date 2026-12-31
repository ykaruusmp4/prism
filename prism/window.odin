package prism

import "core:strings"
import sdl "vendor:sdl3"

Window_Flag :: enum {
	Resizable,
	Fullscreen,
	Borderless,
	High_DPI,
}

Window_Flags :: bit_set[Window_Flag]

Window_Config :: struct {
	title:  string,
	width:  i32,
	height: i32,
	flags:  Window_Flags,
}

Window :: struct {
	handle:       ^sdl.Window,
	width:        i32,
	height:       i32,
	pixel_width:  i32,
	pixel_height: i32,
	should_close: bool,
	resized:      bool,
}

@(private = "package")
window_init :: proc(cfg: Window_Config) -> (win: Window, ok: bool) {
	if !sdl.Init({.VIDEO}) {
		return {}, false
	}

	sdl_flags: sdl.WindowFlags
	if .Resizable in cfg.flags do sdl_flags += {.RESIZABLE}
	if .Fullscreen in cfg.flags do sdl_flags += {.FULLSCREEN}
	if .Borderless in cfg.flags do sdl_flags += {.BORDERLESS}
	if .High_DPI in cfg.flags do sdl_flags += {.HIGH_PIXEL_DENSITY}

	c_title := strings.clone_to_cstring(cfg.title, context.temp_allocator)

	handle := sdl.CreateWindow(c_title, cfg.width, cfg.height, sdl_flags)
	if handle == nil {
		sdl.Quit()
		return {}, false
	}

	win.handle = handle
	win.width = cfg.width
	win.height = cfg.height
	sdl.GetWindowSizeInPixels(handle, &win.pixel_width, &win.pixel_height)

	return win, true
}

@(private = "package")
window_poll :: proc(win: ^Window) {
	win.resized = false

	event: sdl.Event
	for sdl.PollEvent(&event) {
		#partial switch event.type {
		case .QUIT:
			win.should_close = true

		case .WINDOW_CLOSE_REQUESTED:
			if event.window.windowID == sdl.GetWindowID(win.handle) {
				win.should_close = true
			}

		case .WINDOW_RESIZED, .WINDOW_PIXEL_SIZE_CHANGED:
			if event.window.windowID == sdl.GetWindowID(win.handle) {
				sdl.GetWindowSize(win.handle, &win.width, &win.height)
				sdl.GetWindowSizeInPixels(win.handle, &win.pixel_width, &win.pixel_height)
				win.resized = true
			}
		}
	}
}

@(private = "package")
window_set_title :: proc(win: ^Window, title: string) {
	c_title := strings.clone_to_cstring(title, context.temp_allocator)
	sdl.SetWindowTitle(win.handle, c_title)
}

@(private = "package")
window_destroy :: proc(win: ^Window) {
	if win.handle != nil {
		sdl.DestroyWindow(win.handle)
		win.handle = nil
	}
	sdl.Quit()
}
