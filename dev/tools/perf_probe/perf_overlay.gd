class_name PerfOverlay
extends CanvasLayer
## Dòng chữ nhỏ góc trái trên: FPS, thời gian frame, frame lâu nhất, số lệnh vẽ. PerfProbe gọi show_stats theo chu kỳ.

@onready var _label: Label = $Label


func show_stats(fps: float, avg_ms: float, max_ms: float, draw_calls: float, gpu_ms: float, frames: int) -> void:
	_label.text = "REC %d  |  %.0f FPS  %.1f ms  max %.1f ms  |  %d draw  GPU %.2f ms" % [
		frames, fps, avg_ms, max_ms, draw_calls, gpu_ms]
