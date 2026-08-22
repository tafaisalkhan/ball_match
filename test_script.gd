extends SceneTree

func _init():
	var exporter = load('res://addons/admob/internal/exporters/android/export_plugin.gd').new()
	var libs = exporter._get_android_libraries(null, false)
	var f = FileAccess.open('res://test_exporter.txt', FileAccess.WRITE)
	f.store_string('Libraries: ' + str(libs) + '\n')
	f.close()
	quit()
