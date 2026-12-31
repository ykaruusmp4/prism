package main

import "core:fmt"
import prism "shared:prism"

main :: proc() {
	ctx, ok := prism.init(
		{title = "Prism Test", width = 960, height = 540, flags = {.Resizable, .High_DPI}},
	)
	if !ok {
		fmt.eprintln("Falha ao iniciar o Prism")
		return
	}
	defer prism.shutdown(&ctx)

	for prism.step(&ctx) {
		if prism.was_resized(&ctx) {
			w, h := prism.size(&ctx)
			fmt.printfln("Janela redimensionada: %dx%d", w, h)
		}

		if frame, ok := prism.begin_frame(&ctx, {0.11, 0.10, 0.13, 1.0}); ok {
			prism.end_frame(&ctx, &frame)
		}
	}
}
