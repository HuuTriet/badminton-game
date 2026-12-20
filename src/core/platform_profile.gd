class_name PlatformProfile
extends RefCounted

# Universal cross-platform detector supporting Windows, macOS, Linux, Android, iOS, AND Web Browsers (Mobile & Desktop)!

enum Mode { PC, MOBILE }


static func resolve_mode() -> Mode:
	for arg: String in OS.get_cmdline_user_args():
		if arg == "--platform=mobile":
			return Mode.MOBILE
		if arg == "--platform=pc":
			return Mode.PC
	for arg: String in OS.get_cmdline_args():
		if arg == "--platform=mobile":
			return Mode.MOBILE
		if arg == "--platform=pc":
			return Mode.PC
	if OS.has_feature("android") or OS.has_feature("ios") or OS.has_feature("web_android") or OS.has_feature("web_ios"):
		return Mode.MOBILE
	if OS.has_feature("web") and DisplayServer.is_touchscreen_available():
		return Mode.MOBILE
	return Mode.PC


static func is_mobile() -> bool:
	return resolve_mode() == Mode.MOBILE


static func is_pc() -> bool:
	return resolve_mode() == Mode.PC


static func is_web() -> bool:
	return OS.has_feature("web")


static func profile_name() -> String:
	if is_web():
		return "web_mobile" if is_mobile() else "web_pc"
	return "mobile" if is_mobile() else "pc"
