package prism

import "vendor:wgpu"
import "vendor:wgpu/sdl3glue"

@(private = "package")
glue_create_surface :: proc(
	instance: wgpu.Instance,
	win: ^Window,
) -> (
	surface: wgpu.Surface,
	ok: bool,
) {
	surface = sdl3glue.GetSurface(instance, win.handle)
	if surface == nil {
		return nil, false
	}
	return surface, true
}

@(private = "package")
glue_configure_surface :: proc(
	surface: wgpu.Surface,
	adapter: wgpu.Adapter,
	device: wgpu.Device,
	width, height: i32,
) -> wgpu.TextureFormat {
	caps, status := wgpu.SurfaceGetCapabilities(surface, adapter)
	defer wgpu.SurfaceCapabilitiesFreeMembers(caps)

	format := wgpu.TextureFormat.BGRA8UnormSrgb
	if status == .Success && caps.formatCount > 0 {
		format = caps.formats[0]
		for i in 0 ..< caps.formatCount {
			f := caps.formats[i]
			if f == .BGRA8UnormSrgb || f == .RGBA8UnormSrgb {
				format = f
				break
			}
		}
	}

	w := max(u32(width), 1)
	h := max(u32(height), 1)

	config := wgpu.SurfaceConfiguration {
		device      = device,
		format      = format,
		usage       = {.RenderAttachment},
		width       = w,
		height      = h,
		presentMode = .Fifo,
		alphaMode   = .Auto,
	}
	wgpu.SurfaceConfigure(surface, &config)

	return format
}
