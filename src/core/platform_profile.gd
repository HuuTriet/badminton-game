class_name PlatformProfile
extends RefCounted

# Clean single-source platform switch so 1 shared codebase serves pure PC & pure Mobile builds
# without mixing touch UI or mouse reticle logic between targets.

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
	if OS.has_feature("android") or OS.has_feature("ios"):
		return Mode.MOBILE
	return Mode.PC


static func is_mobile() -> bool:
	return resolve_mode() == Mode.MOBILE


static func is_pc() -> bool:
	return resolve_mode() == Mode.PC


static func profile_name() -> String:
	return "mobile" if is_mobile() else "pc"
