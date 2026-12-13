extends "res://tests/test_art_conversation_preparation.gd"

# Inherit every current admission, cancellation, redaction, journal and teardown
# predicate unchanged. This host witness forces the compatibility-Web execution
# adapter; it is not actual browser execution or background-worker performance.
func _initialize() -> void:
	ProjectSettings.set_setting("cybersand/web_force_inline_jobs",true)
	if not preload("res://scripts/web_execution_policy.gd").inline_jobs():
		push_error("Compatibility-Web inline preparation policy did not activate")
		quit(1)
		return
	print("WEB_ART_CONVERSATION_ADAPTER ",JSON.stringify({
		"execution_mode":"browser-inline-deferred",
		"inherited_test":"res://tests/test_art_conversation_preparation.gd",
		"scope":"Source-built host native audit writes with compatibility-Web preparation policy. Inherited worker labels describe retained value-job custody; no background thread or browser timing claim."}))
	super._initialize()
