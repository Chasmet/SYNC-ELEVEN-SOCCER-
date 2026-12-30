extends Node
signal changed
signal update_available(version: String)
const ApkIdentity = preload("res://scripts/apk_identity.gd")
static var VERSION_CODE: int = int(ProjectSettings.get_setting("application/config/android_version_code", 0))
static var VERSION_NAME: String = str(ProjectSettings.get_setting("application/config/version", ""))
const PACKAGE:= "com.sync30.syncelevensoccer.preview"
const REPO:= "Chasmet/SYNC-ELEVEN-SOCCER-"
const RELEASE_API:= "https://api.github.com/repos/" + REPO + "/releases?per_page=30"
const URL_PREFIX:= "https://github.com/" + REPO + "/releases/download/"
const CONFIG:= "user://update_channel.cfg"
const APK_FILE:= "user://football-update.apk"
const PART_FILE:= "user://football-update.part"
const MAX_APK_SIZE:= 600 * 1024 * 1024
var auto_check:= true
var last_check:= ""
var status:= "Aucune vérification effectuée."
var pending: Dictionary = { }
var state:= "idle"
var downloaded_bytes:= 0
var total_bytes:= 0
var progress:= 0.0
var manifest_request: HTTPRequest
var apk_request: HTTPRequest
func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	var cfg:= ConfigFile.new()
	if cfg.load(CONFIG) == OK:
		auto_check = bool(cfg.get_value("update", "automatic", true))
		last_check = str(cfg.get_value("update", "last_check", ""))
	manifest_request = HTTPRequest.new()
	manifest_request.timeout = 20
	manifest_request.body_size_limit = 512 * 1024
	add_child(manifest_request)
	manifest_request.request_completed.connect(on_release)
	apk_request = HTTPRequest.new()
	apk_request.use_threads = true
	apk_request.timeout = 1500
	apk_request.body_size_limit = MAX_APK_SIZE
	apk_request.download_file = PART_FILE
	add_child(apk_request)
	apk_request.request_completed.connect(on_apk)
	var timer:= Timer.new()
	timer.wait_time = 21600
	timer.autostart = true
	timer.timeout.connect(func():
		if auto_check and OS.get_name() == "Android": check_updates(false))
	add_child(timer)
	if auto_check and OS.get_name() == "Android":
		call_deferred("check_updates", false)
func save_config() -> void:
	var cfg:= ConfigFile.new()
	cfg.set_value("update", "automatic", auto_check)
	cfg.set_value("update", "last_check", last_check)
	cfg.save(CONFIG)
func set_automatic(enabled: bool) -> void:
	auto_check = enabled
	save_config()
	changed.emit()
	if enabled: check_updates(false)
func check_updates(manual:= true) -> void:
	if state in ["checking", "downloading", "verifying", "ready"]: return
	state = "checking"
	status = "Recherche de mise à jour…"
	pending.clear()
	changed.emit()
	var err:= manifest_request.request(RELEASE_API, PackedStringArray(["Accept: application/vnd.github+json", "User-Agent: SYNC-ELEVEN-SOCCER/" + VERSION_NAME]))
	if err != OK: fail("Connexion impossible. Réessaie plus tard.")
	elif not manual: status = "Vérification automatique…"
func fail(message: String) -> void:
	state = "error"
	status = message
	changed.emit()
static func semver(value: String) -> Array:
	var v:= value.strip_edges().trim_prefix("v")
	if v.ends_with("-preview"): v = v.trim_suffix("-preview")
	var p:= v.split(".")
	if p.size() != 3: return []
	var numbers: Array = []
	for n in p:
		if not n.is_valid_int() or int(n) < 0: return []
		numbers.append(int(n))
	return numbers
static func newer_version(candidate: String, installed: String) -> bool:
	var a:= semver(candidate)
	var b:= semver(installed)
	if a.size() != 3 or b.size() != 3: return false
	for i in range(3):
		if a [i] != b [i]: return a [i] > b [i]
	return false
static func select_asset(release: Dictionary) -> Dictionary:
	if release.get("draft", false) or not release.get("prerelease", false): return { }
	if not str(release.get("tag_name", "")).ends_with("-preview"): return { }
	var version:= str(release.get("tag_name", "")).trim_prefix("v").trim_suffix("-preview")
	if semver(version).size() != 3: return { }
	var assets: Variant = release.get("assets", [])
	if not assets is Array: return { }
	for asset in assets:
		if not asset is Dictionary: continue
		var expected:= "SYNC-ELEVEN-SOCCER-" + version + "-Preview-arm64.apk"
		var url:= str(asset.get("browser_download_url", ""))
		var sha:= str(asset.get("digest", "")).trim_prefix("sha256:").to_lower()
		var bytes:= int(asset.get("size", 0))
		if str(asset.get("name", "")) == expected and url == URL_PREFIX + "v" + version + "-preview/" + expected and sha.length() == 64 and sha.is_valid_hex_number(false) and bytes > 0 and bytes <= MAX_APK_SIZE:
			return { "version": version, "url": url, "sha256": sha, "size": bytes }
	return { }
func on_release(result: int, code: int, _headers: PackedStringArray, body: PackedByteArray) -> void:
	last_check = Time.get_datetime_string_from_system(false, true).replace("T", " ")
	save_config()
	if result != HTTPRequest.RESULT_SUCCESS:
		fail("Connexion indisponible. Le jeu reste utilisable hors ligne.")
		return
	if code == 404:
		fail("Aucune version publiée sur le canal GitHub.")
		return
	if code != 200:
		fail("Canal indisponible (HTTP %d). Réessaie plus tard." % code)
		return
	var releases: Variant = JSON.parse_string(body.get_string_from_utf8())
	if not releases is Array:
		fail("Réponse du canal Preview invalide.")
		return
	var best: Dictionary = { }
	for release in releases:
		if not release is Dictionary: continue
		var candidate:= select_asset(release)
		if candidate.is_empty(): continue
		if best.is_empty() or newer_version(str(candidate.version), str(best.version)):
			best = candidate
	if best.is_empty():
		fail("Aucune version Preview vérifiable publiée.")
		return
	if not newer_version(str(best.version), VERSION_NAME):
		state = "current"
		status = "Aucune version plus récente sur GitHub (Preview %s)." % best.version
		changed.emit()
		return
	pending = best
	state = "available"
	status = "Nouvelle version disponible : " + str(pending.version)
	changed.emit()
	update_available.emit(str(pending.version))
func download_or_install() -> void:
	if state == "ready":
		install_apk()
		return
	if state != "available" or pending.is_empty(): return
	DirAccess.remove_absolute(PART_FILE)
	DirAccess.remove_absolute(APK_FILE)
	state = "downloading"
	progress = 0.0
	total_bytes = int(pending.size)
	downloaded_bytes = 0
	status = "Téléchargement : 0 %"
	changed.emit()
	if apk_request.request(str(pending.url)) != OK:
		state = "available"
		status = "Téléchargement impossible. Réessaie."
		changed.emit()
func _process(_delta: float) -> void:
	if state != "downloading": return
	var bytes:= apk_request.get_downloaded_bytes()
	if bytes == downloaded_bytes: return
	downloaded_bytes = bytes
	progress = clampf(float(bytes) / float(maxi(total_bytes, 1)) * 100.0, 0, 100)
	status = "Téléchargement : %.0f %%  •  %.1f / %.1f Mo" % [progress, bytes / 1000000.0, total_bytes / 1000000.0]
	changed.emit()
func cancel_download() -> void:
	if state != "downloading": return
	apk_request.cancel_request()
	DirAccess.remove_absolute(PART_FILE)
	state = "available"
	status = "Téléchargement annulé."
	changed.emit()
func on_apk(result: int, code: int, _headers: PackedStringArray, _body: PackedByteArray) -> void:
	if state != "downloading": return
	if result != HTTPRequest.RESULT_SUCCESS or code != 200 or not FileAccess.file_exists(PART_FILE):
		DirAccess.remove_absolute(PART_FILE)
		state = "available"
		status = "Téléchargement interrompu. Réessaie."
		changed.emit()
		return
	state = "verifying"
	status = "Vérification de l’intégrité de l’APK…"
	changed.emit()
	await get_tree().process_frame
	var file:= FileAccess.open(PART_FILE, FileAccess.READ)
	var size_ok:= file != null and file.get_length() == int(pending.size)
	var magic_ok:= file != null and file.get_buffer(4) == PackedByteArray([80, 75, 3, 4])
	if file: file.close()
	if not size_ok or not magic_ok or FileAccess.get_sha256(PART_FILE).to_lower() != str(pending.sha256):
		DirAccess.remove_absolute(PART_FILE)
		state = "available"
		status = "Fichier invalide ou incomplet. Installation bloquée."
		changed.emit()
		return
	var identity:= ApkIdentity.read_apk(PART_FILE)
	if not valid_identity(identity, str(pending.version)):
		DirAccess.remove_absolute(PART_FILE)
		state = "available"
		status = "APK incompatible : paquet ou version incorrecte."
		changed.emit()
		return
	if DirAccess.rename_absolute(PART_FILE, APK_FILE) != OK:
		fail("Impossible d’enregistrer l’APK.")
		return
	state = "ready"
	progress = 100
	status = "Mise à jour prête à être installée."
	changed.emit()
	install_apk()
static func valid_identity(identity: Dictionary, expected_version: String) -> bool:
	return str(identity.get("package", "")) == PACKAGE and str(identity.get("versionName", "")) == expected_version and int(identity.get("versionCode", 0)) > VERSION_CODE and newer_version(expected_version, VERSION_NAME)
func install_apk() -> void:
	if state != "ready" or not FileAccess.file_exists(APK_FILE): return
	if OS.get_name() != "Android":
		status = "APK vérifié. Installation disponible sur Android."
		changed.emit()
		return
	var runtime: Object = Engine.get_singleton("AndroidRuntime") if Engine.has_singleton("AndroidRuntime") else null
	var wrapper: Object = Engine.get_singleton("JavaClassWrapper") if Engine.has_singleton("JavaClassWrapper") else null
	if runtime == null or wrapper == null:
		status = "Installateur indisponible sur ce moteur Android."
		changed.emit()
		return
	var activity: Variant = runtime.getActivity()
	if activity == null:
		status = "Activité Android indisponible."
		changed.emit()
		return
	var manager: Variant = activity.getPackageManager()
	var Intent: Variant = wrapper.wrap("android.content.Intent")
	var Uri: Variant = wrapper.wrap("android.net.Uri")
	var File: Variant = wrapper.wrap("java.io.File")
	var Provider: Variant = wrapper.wrap("androidx.core.content.FileProvider")
	if activity == null or manager == null or Intent == null or Uri == null or File == null or Provider == null:
		status = "Impossible d’accéder à l’installateur Android."
		changed.emit()
		return
	if not bool(manager.canRequestPackageInstalls()):
		var permission_intent: Variant = Intent.Intent()
		permission_intent.setAction("android.settings.MANAGE_UNKNOWN_APP_SOURCES")
		permission_intent.setData(Uri.parse("package:" + PACKAGE))
		activity.startActivity(permission_intent)
		status = "Autorise l’installation depuis ce jeu, puis appuie de nouveau sur Installer."
		changed.emit()
		return
	var path:= ProjectSettings.globalize_path(APK_FILE)
	var apk_info: Variant = manager.getPackageArchiveInfo(path, 0)
	if apk_info == null or wrapper.get_exception() != null:
		status = "Android ne reconnaît pas cet APK."
		changed.emit()
		return
	var identity:= ApkIdentity.read_apk(APK_FILE)
	if not valid_identity(identity, str(pending.get("version", ""))):
		status = "L’APK ne correspond pas à une mise à jour de ce jeu."
		changed.emit()
		return
	var android_file: Variant = File.File(path)
	var content_uri: Variant = Provider.getUriForFile(activity, PACKAGE + ".fileprovider", android_file)
	if content_uri == null or wrapper.get_exception() != null:
		status = "Impossible de partager l’APK avec l’installateur."
		changed.emit()
		return
	var intent: Variant = Intent.Intent()
	intent.setAction("android.intent.action.VIEW")
	intent.setDataAndType(content_uri, "application/vnd.android.package-archive")
	intent.addFlags(1)
	activity.startActivity(intent)
	status = "Confirme la mise à jour dans Android."
	if wrapper.get_exception() != null: status = "Android n’a pas ouvert l’installateur."
	changed.emit()
