extends Node

#  Daily Evening Notification Manager 
# Schedules local reminder notifications every evening (7:30 PM) so players
# return to play daily.

const EVENING_TARGET_HOUR: int = 19   # 7:00 PM
const EVENING_TARGET_MINUTE: int = 30 # 7:30 PM

# Engaging rotating evening messages for Matching Ball Challenge
var reminder_messages: Array = [
	{
		"title": "?? Evening Sorting Time!",
		"body": "Relax and unwind tonight by sorting some colorful balls!"
	},
	{
		"title": "? Your Daily Puzzle Awaits!",
		"body": "Can you beat today's matching challenge? Jump back in!"
	},
	{
		"title": "?? Sharpen Your Brain!",
		"body": "Take a cozy break and complete a tricky sorting level!"
	},
	{
		"title": "?? Ready for a Challenge?",
		"body": "Step back into the game and beat your high score today!"
	}
]

func _ready() -> void:
	# Request Android 13+ notification permissions if needed
	_request_notification_permission()
	# Schedule today/tomorrow evening reminder on app startup
	schedule_daily_evening_notification()

func _request_notification_permission() -> void:
	if OS.get_name() == "Android":
		if OS.has_feature("android"):
			# In Android 13+ (API 33+), runtime POST_NOTIFICATIONS is requested
			if OS.has_method("request_permissions"):
				OS.request_permissions()

## Calculates seconds until next evening 7:30 PM and schedules notification
func schedule_daily_evening_notification() -> void:
	var now_dict = Time.get_datetime_dict_from_system()
	var now_unix = int(Time.get_unix_time_from_system())
	
	# Compute target time for today 19:30:00
	var target_dict = now_dict.duplicate()
	target_dict["hour"] = EVENING_TARGET_HOUR
	target_dict["minute"] = EVENING_TARGET_MINUTE
	target_dict["second"] = 0
	
	var target_unix = int(Time.get_unix_time_from_datetime_dict(target_dict))
	
	# If 7:30 PM has already passed today, schedule for tomorrow evening (+24h)
	if target_unix <= now_unix:
		target_unix += 86400 # 24 hours in seconds
		
	var delay_seconds = target_unix - now_unix
	
	# Pick a random engaging notification message
	var msg_index = randi() % reminder_messages.size()
	var selected_msg = reminder_messages[msg_index]
	
	# Trigger scheduling via Godot notification or Android plugin if available
	_schedule_local_notification(selected_msg["title"], selected_msg["body"], delay_seconds)
	print("[NotificationManager] Daily evening notification scheduled in ", delay_seconds / 3600.0, " hours.")

func _schedule_local_notification(title: String, body: String, delay_seconds: int) -> void:
	# 1. If an Android Notification singleton plugin exists (e.g. LocalNotification)
	if Engine.has_singleton("LocalNotification"):
		var local_notif = Engine.get_singleton("LocalNotification")
		if local_notif.has_method("show_repeating"):
			local_notif.show_repeating(title, body, delay_seconds, 86400)
		elif local_notif.has_method("show"):
			local_notif.show(title, body, delay_seconds)
	elif Engine.has_singleton("GodotNotification"):
		var godot_notif = Engine.get_singleton("GodotNotification")
		if godot_notif.has_method("schedule"):
			godot_notif.schedule(1, title, body, delay_seconds)
	else:
		# Fallback in-engine log / simulation
		print("[NotificationManager] Android Notification Simulated: '", title, "' - '", body, "' in ", delay_seconds, "s")
