class_name Gfx
extends RefCounted
## Graphics quality. 2 = high (desktop GPU such as a GTX 1080), 1 = medium (laptops,
## Apple Silicon), 0 = low. Picked automatically, or with --gfx=low|medium|high.

static var level := -1


static func get_level() -> int:
	if level >= 0:
		return level
	level = 2
	var adapter := RenderingServer.get_video_adapter_type()
	if adapter == RenderingDevice.DEVICE_TYPE_INTEGRATED_GPU or adapter == RenderingDevice.DEVICE_TYPE_CPU:
		level = 1
	if OS.get_name() == "macOS":
		level = mini(level, 1)
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--gfx="):
			level = {"low": 0, "medium": 1, "high": 2}.get(a.substr(6), level)
	return level
