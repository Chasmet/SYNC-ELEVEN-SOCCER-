extends VBoxContainer

signal update_available(version: String)

# A user-selected HTTPS channel. No public hosting or personal data upload is assumed.
const VERSION_CODE := 4
const VERSION_NAME := "0.3.0"
const PACKAGE := "com.sync30.footballlab"
const CONFIG := "user://update_channel.cfg"
const APK_FILE := "user://football-update.apk"
var manifest_request: HTTPRequest
var apk_request: HTTPRequest
var channel: LineEdit
var update_status: Label
var install_button: Button
var pending: Dictionary = {}
var downloaded := false

func _ready() -> void:
	add_theme_constant_override("separation",8)
	var heading := Label.new()
	heading.text = "MISES À JOUR • "+VERSION_NAME
	heading.add_theme_font_size_override("font_size",22)
	add_child(heading)
	channel = LineEdit.new()
	channel.placeholder_text = "URL HTTPS du canal de mise à jour"
	channel.custom_minimum_size.y = 48
	channel.add_theme_font_size_override("font_size",18)
	add_child(channel)
	var row := HBoxContainer.new()
	add_child(row)
	var check := Button.new()
	check.text = "Vérifier"
	check.custom_minimum_size = Vector2(140,50)
	check.pressed.connect(save_and_check)
	row.add_child(check)
	install_button = Button.new()
	install_button.text = "Télécharger / installer"
	install_button.disabled = true
	install_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	install_button.pressed.connect(download_or_install)
	row.add_child(install_button)
	update_status = Label.new()
	update_status.text = "Aucun canal configuré"
	update_status.clip_text = true
	update_status.add_theme_font_size_override("font_size",17)
	add_child(update_status)
	manifest_request = HTTPRequest.new()
	manifest_request.timeout = 15
	manifest_request.body_size_limit = 32768
	add_child(manifest_request)
	manifest_request.request_completed.connect(on_manifest)
	apk_request = HTTPRequest.new()
	apk_request.timeout = 240
	apk_request.body_size_limit = 350*1024*1024
	apk_request.download_file = APK_FILE
	add_child(apk_request)
	apk_request.request_completed.connect(on_apk)
	var cfg := ConfigFile.new()
	if cfg.load(CONFIG) == OK:
		channel.text = cfg.get_value("update","url","")
		if not channel.text.is_empty():
			call_deferred("check_updates")
	var timer := Timer.new()
	timer.wait_time = 21600
	timer.autostart = true
	timer.timeout.connect(check_updates)
	add_child(timer)

func save_and_check() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("update","url",channel.text.strip_edges())
	cfg.save(CONFIG)
	check_updates()

func check_updates() -> void:
	var url := channel.text.strip_edges()
	if not url.begins_with("https://"):
		update_status.text = "Canal HTTPS requis (non configuré)"
		return
	update_status.text = "Recherche de mise à jour…"
	pending.clear()
	downloaded = false
	install_button.disabled = true
	var err := manifest_request.request(url)
	if err != OK:
		update_status.text = "Impossible de vérifier le canal"

func valid_manifest(data: Variant) -> bool:
	if not data is Dictionary: return false
	var hash: String = str(data.get("sha256","")).to_lower()
	var version := int(data.get("version_code",0))
	return str(data.get("package","")) == PACKAGE and version > VERSION_CODE and str(data.get("apk_url","")).begins_with("https://") and hash.length() == 64 and hash.is_valid_hex_number(false)

func on_manifest(result: int, code: int, _headers: PackedStringArray, body: PackedByteArray) -> void:
	if result != HTTPRequest.RESULT_SUCCESS or code != 200:
		update_status.text = "Canal indisponible • vérifie la connexion"
		return
	var data: Variant = JSON.parse_string(body.get_string_from_utf8())
	if data is Dictionary and str(data.get("package","")) == PACKAGE and int(data.get("version_code",0)) <= VERSION_CODE:
		update_status.text = "Version à jour : "+VERSION_NAME
		return
	if not valid_manifest(data):
		update_status.text = "Manifeste invalide ou autre application"
		return
	pending = data
	update_status.text = "Nouvelle version : "+str(data.get("version_name",data.get("version_code")))
	install_button.disabled = false
	update_available.emit(str(data.get("version_name",data.get("version_code"))))

func download_or_install() -> void:
	if downloaded:
		# Android retains authority over package/signature/version verification and confirmation.
		var err := OS.shell_open(ProjectSettings.globalize_path(APK_FILE))
		if err != OK:
			update_status.text = "Ouvre le téléchargement dans le navigateur"
			OS.shell_open(str(pending.apk_url))
		return
	if pending.is_empty():
		return
	install_button.disabled = true
	update_status.text = "Téléchargement de la mise à jour…"
	if apk_request.request(str(pending.apk_url)) != OK:
		update_status.text = "Téléchargement impossible"
		install_button.disabled = false

func on_apk(result: int, code: int, _headers: PackedStringArray, _body: PackedByteArray) -> void:
	if result != HTTPRequest.RESULT_SUCCESS or code != 200 or not FileAccess.file_exists(APK_FILE):
		update_status.text = "Téléchargement interrompu"
		install_button.disabled = false
		return
	if FileAccess.get_sha256(APK_FILE).to_lower() != str(pending.get("sha256","")).to_lower():
		DirAccess.remove_absolute(APK_FILE)
		update_status.text = "Empreinte invalide • installation bloquée"
		install_button.disabled = false
		return
	downloaded = true
	install_button.text = "Installer la mise à jour"
	install_button.disabled = false
	update_status.text = "APK vérifié • confirmation Android requise"
