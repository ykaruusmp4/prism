package prism

import "core:fmt"
import "vendor:wgpu"

Color :: [4]f64

GPU :: struct {
	instance:       wgpu.Instance,
	surface:        wgpu.Surface,
	adapter:        wgpu.Adapter,
	device:         wgpu.Device,
	queue:          wgpu.Queue,
	surface_format: wgpu.TextureFormat,
}

Frame :: struct {
	surface_tex: wgpu.SurfaceTexture,
	view:        wgpu.TextureView,
	encoder:     wgpu.CommandEncoder,
	pass:        wgpu.RenderPassEncoder,
	valid:       bool,
}

@(private = "package")
gpu_init :: proc(win: ^Window) -> (gpu: GPU, ok: bool) {
	gpu.instance = wgpu.CreateInstance()
	if gpu.instance == nil {
		return {}, false
	}
	defer if !ok {
		wgpu.InstanceRelease(gpu.instance)
	}

	gpu.surface = glue_create_surface(gpu.instance, win) or_return
	defer if !ok {
		wgpu.SurfaceRelease(gpu.surface)
	}

	Adapter_Result :: struct {
		adapter: wgpu.Adapter,
		status:  wgpu.RequestAdapterStatus,
	}
	adapter_res: Adapter_Result

	wgpu.InstanceRequestAdapter(
		gpu.instance,
		&{compatibleSurface = gpu.surface, powerPreference = .HighPerformance},
		{
			callback = proc "c" (
				status: wgpu.RequestAdapterStatus,
				adapter: wgpu.Adapter,
				message: wgpu.StringView,
				userdata1: rawptr,
				userdata2: rawptr,
			) {
				res := cast(^Adapter_Result)userdata1
				res.status = status
				res.adapter = adapter
			},
			userdata1 = &adapter_res,
		},
	)

	if adapter_res.status != .Success || adapter_res.adapter == nil {
		fmt.eprintln("Prism [wgpu]: falha ao obter Adapter")
		return {}, false
	}
	gpu.adapter = adapter_res.adapter
	defer if !ok {
		wgpu.AdapterRelease(gpu.adapter)
	}

	Device_Result :: struct {
		device: wgpu.Device,
		status: wgpu.RequestDeviceStatus,
	}
	device_res: Device_Result

	wgpu.AdapterRequestDevice(gpu.adapter, nil, {
		callback = proc "c" (
			status: wgpu.RequestDeviceStatus,
			device: wgpu.Device,
			message: wgpu.StringView,
			userdata1: rawptr,
			userdata2: rawptr,
		) {
			res := cast(^Device_Result)userdata1
			res.status = status
			res.device = device
		},
		userdata1 = &device_res,
	})

	if device_res.status != .Success || device_res.device == nil {
		fmt.eprintln("Prism [wgpu]: falha ao obter Device")
		return {}, false
	}
	gpu.device = device_res.device
	gpu.queue = wgpu.DeviceGetQueue(gpu.device)

	gpu.surface_format = glue_configure_surface(
		gpu.surface,
		gpu.adapter,
		gpu.device,
		win.pixel_width,
		win.pixel_height,
	)

	return gpu, true
}

@(private = "package")
gpu_resize :: proc(gpu: ^GPU, width, height: i32) {
	if width <= 0 || height <= 0 do return
	gpu.surface_format = glue_configure_surface(
		gpu.surface,
		gpu.adapter,
		gpu.device,
		width,
		height,
	)
}

@(private = "package")
gpu_begin_frame :: proc(gpu: ^GPU, win: ^Window, clear_color: Color) -> (frame: Frame, ok: bool) {
	if win.pixel_width <= 0 || win.pixel_height <= 0 {
		return {}, false
	}

	tex := wgpu.SurfaceGetCurrentTexture(gpu.surface)
	switch tex.status {
	case .SuccessOptimal, .SuccessSuboptimal:
	case .Occluded:
		if tex.texture != nil do wgpu.TextureRelease(tex.texture)
		return {}, false
	case .Timeout, .Outdated, .Lost:
		if tex.texture != nil do wgpu.TextureRelease(tex.texture)
		gpu_resize(gpu, win.pixel_width, win.pixel_height)
		return {}, false
	case .Error:
		if tex.texture != nil do wgpu.TextureRelease(tex.texture)
		return {}, false
	}

	view := wgpu.TextureCreateView(tex.texture)
	if view == nil {
		wgpu.TextureRelease(tex.texture)
		return {}, false
	}

	encoder := wgpu.DeviceCreateCommandEncoder(gpu.device)
	if encoder == nil {
		wgpu.TextureViewRelease(view)
		wgpu.TextureRelease(tex.texture)
		return {}, false
	}

	color_attachment := wgpu.RenderPassColorAttachment {
		view       = view,
		depthSlice = wgpu.DEPTH_SLICE_UNDEFINED,
		loadOp     = .Clear,
		storeOp    = .Store,
		clearValue = wgpu.Color{clear_color[0], clear_color[1], clear_color[2], clear_color[3]},
	}

	pass := wgpu.CommandEncoderBeginRenderPass(
		encoder,
		&{colorAttachmentCount = 1, colorAttachments = &color_attachment},
	)

	return Frame{surface_tex = tex, view = view, encoder = encoder, pass = pass, valid = true},
		true
}

@(private = "package")
gpu_end_frame :: proc(gpu: ^GPU, frame: ^Frame) {
	if !frame.valid do return

	wgpu.RenderPassEncoderEnd(frame.pass)
	wgpu.RenderPassEncoderRelease(frame.pass)

	cmd := wgpu.CommandEncoderFinish(frame.encoder)
	wgpu.CommandEncoderRelease(frame.encoder)

	wgpu.QueueSubmit(gpu.queue, {cmd})
	wgpu.CommandBufferRelease(cmd)

	wgpu.SurfacePresent(gpu.surface)

	wgpu.TextureViewRelease(frame.view)
	wgpu.TextureRelease(frame.surface_tex.texture)
	frame.valid = false
}

@(private = "package")
gpu_destroy :: proc(gpu: ^GPU) {
	if gpu.queue != nil do wgpu.QueueRelease(gpu.queue)
	if gpu.device != nil do wgpu.DeviceRelease(gpu.device)
	if gpu.adapter != nil do wgpu.AdapterRelease(gpu.adapter)
	if gpu.surface != nil do wgpu.SurfaceRelease(gpu.surface)
	if gpu.instance != nil do wgpu.InstanceRelease(gpu.instance)
}
