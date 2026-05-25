class_name XRUtils

static func get_controller_tracker(name: StringName) -> XRControllerTracker:
	var tracker = XRServer.get_tracker(name)

	if tracker is XRControllerTracker:
		return tracker

	return null
