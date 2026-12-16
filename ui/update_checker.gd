class_name UpdateChecker
extends Node
## 스토리판 Windows exe 업데이트 (사용자 요청): 켤 때 이 컴퓨터에 깔린 버전(project.godot 의 application/config/version)과
## GitHub 릴리스의 스토리판 최신 버전(태그 "story-v<버전>")을 비교한다. 새 버전이 있으면 타이틀에 알리고,
## 고르면 새 exe 를 받아 지금 exe 자리에 바꿔 넣은 뒤 다시 켠다 (저장은 exe 밖 user:// 라 그대로 이어진다).
##  - 실행 중인 exe 는 지울 수 없지만 이름은 바꿀 수 있다 → 지금 exe 를 .old 로 옮기고 새 exe 를 그 이름으로, 다음에 켤 때 .old 를 지운다
##  - 바꿔 넣지 못하면(폴더에 쓸 수 없음 등) 릴리스 페이지를 브라우저로 연다
##  - Windows 로 내보낸 exe 에서만 동작 (에디터·웹·자동 테스트에서는 아무것도 하지 않는다)
## 저장소·태그·파일 이름·글은 data/story.tres 의 update_*

signal changed()

enum State { OFF, CHECKING, LATEST, AVAILABLE, DOWNLOADING, FAILED }

var state: State = State.OFF
## 새 버전 (예: "0.3.0"), 받을 exe 주소, 릴리스 페이지
var latest_version: String = ""
var download_url: String = ""
var page_url: String = ""
## 실패했을 때 까닭 (화면에 보인다)
var message: String = ""
var _http: HTTPRequest
var _new_path: String = ""


## 이 컴퓨터에 깔린 버전
static func current_version() -> String:
	return str(ProjectSettings.get_setting("application/config/version", "0.0.0"))


## 이 실행 파일이 스스로 업데이트할 수 있는지 (Windows 로 내보낸 exe 만)
static func supported() -> bool:
	return OS.has_feature("windows") and OS.has_feature("template") and not DB.story.update_repo.is_empty()


## 버전 비교: a 가 더 새것이면 1, 같으면 0, 옛것이면 -1 ("0.10.0" > "0.9.1")
static func compare(a: String, b: String) -> int:
	var pa := a.split(".")
	var pb := b.split(".")
	for i in maxi(pa.size(), pb.size()):
		var x := int(pa[i]) if i < pa.size() else 0
		var y := int(pb[i]) if i < pb.size() else 0
		if x != y:
			return 1 if x > y else -1
	return 0


## GitHub 릴리스 목록(JSON 배열)에서 스토리판 최신 버전 고르기 → { version, url, page } (없으면 빈 사전)
## 태그가 update_tag_prefix 로 시작하고, 받을 파일(update_asset)이 붙은 정식 릴리스만 (초안 제외)
static func pick_latest(releases: Array) -> Dictionary:
	var best := {}
	for r: Variant in releases:
		if not r is Dictionary or bool(r.get("draft", false)):
			continue
		var tag := str(r.get("tag_name", ""))
		if not tag.begins_with(DB.story.update_tag_prefix):
			continue
		var version := tag.substr(DB.story.update_tag_prefix.length())
		var url := ""
		for asset: Variant in r.get("assets", []):
			if asset is Dictionary and str(asset.get("name", "")) == DB.story.update_asset:
				url = str(asset.get("browser_download_url", ""))
		if url.is_empty():
			continue
		if best.is_empty() or compare(version, best["version"]) > 0:
			best = {"version": version, "url": url, "page": str(r.get("html_url", ""))}
	return best


func _ready() -> void:
	_http = HTTPRequest.new()
	_http.download_chunk_size = 1 << 16
	_http.timeout = 30.0
	add_child(_http)
	_http.request_completed.connect(_on_completed)
	if supported():
		_remove_old()
		check()


func _process(_delta: float) -> void:
	if state == State.DOWNLOADING:
		changed.emit()   # 받은 만큼 다시 그린다


## 받은 비율 (0~1, 모르면 0)
func progress() -> float:
	var total := _http.get_body_size()
	return clampf(float(_http.get_downloaded_bytes()) / total, 0.0, 1.0) if total > 0 else 0.0


func check() -> void:
	state = State.CHECKING
	changed.emit()
	var url := "https://api.github.com/repos/%s/releases?per_page=30" % DB.story.update_repo
	var err := _http.request(url, _headers())
	if err != OK:
		_fail(DB.story.text_update_check_failed)


func _headers() -> PackedStringArray:
	return PackedStringArray(["User-Agent: demo-story-updater", "Accept: application/vnd.github+json"])


## 새 exe 받기 시작
func download() -> void:
	if state != State.AVAILABLE or download_url.is_empty():
		return
	_new_path = OS.get_executable_path() + ".new"
	DirAccess.remove_absolute(_new_path)
	_http.download_file = _new_path
	state = State.DOWNLOADING
	changed.emit()
	if _http.request(download_url, PackedStringArray(["User-Agent: demo-story-updater"])) != OK:
		_http.download_file = ""
		_fail(DB.story.text_update_failed)


func _on_completed(result: int, code: int, _headers_in: PackedStringArray, body: PackedByteArray) -> void:
	if state == State.CHECKING:
		if result != HTTPRequest.RESULT_SUCCESS or code != 200:
			_fail(DB.story.text_update_check_failed)
			return
		var data: Variant = JSON.parse_string(body.get_string_from_utf8())
		var best := pick_latest(data if data is Array else [])
		if not best.is_empty() and compare(best["version"], current_version()) > 0:
			latest_version = best["version"]
			download_url = best["url"]
			page_url = best["page"]
			state = State.AVAILABLE
		else:
			state = State.LATEST
		changed.emit()
	elif state == State.DOWNLOADING:
		_http.download_file = ""
		if result != HTTPRequest.RESULT_SUCCESS or code != 200 or _file_size(_new_path) < DB.story.update_min_bytes:
			DirAccess.remove_absolute(_new_path)
			_fail(DB.story.text_update_failed)
			return
		_swap_and_restart()


## 지금 exe → .old, 받은 exe → 지금 exe 이름. 그리고 새 exe 를 켜고 끈다
func _swap_and_restart() -> void:
	var exe := OS.get_executable_path()
	var old := exe + ".old"
	DirAccess.remove_absolute(old)
	if DirAccess.rename_absolute(exe, old) != OK:
		DirAccess.remove_absolute(_new_path)
		_fail(DB.story.text_update_failed)
		return
	if DirAccess.rename_absolute(_new_path, exe) != OK:
		DirAccess.rename_absolute(old, exe)   # 되돌린다
		DirAccess.remove_absolute(_new_path)
		_fail(DB.story.text_update_failed)
		return
	OS.create_process(exe, [])
	get_tree().quit()


func _fail(text: String) -> void:
	message = text
	state = State.FAILED
	changed.emit()
	# 받다가 실패했으면 릴리스 페이지를 열어 직접 받을 수 있게
	if not page_url.is_empty() and text == DB.story.text_update_failed:
		OS.shell_open(page_url)


## 지난번 업데이트에서 남은 옛 exe 를 지운다 (켜져 있지 않으니 이제 지울 수 있다)
static func _remove_old() -> void:
	var old := OS.get_executable_path() + ".old"
	if FileAccess.file_exists(old):
		DirAccess.remove_absolute(old)
	var part := OS.get_executable_path() + ".new"
	if FileAccess.file_exists(part):
		DirAccess.remove_absolute(part)


static func _file_size(path: String) -> int:
	var f := FileAccess.open(path, FileAccess.READ)
	return f.get_length() if f != null else 0


## 타이틀에 보일 한 줄 ("" = 안 보임)
func status_text() -> String:
	match state:
		State.AVAILABLE:
			return DB.story.text_update_available % [latest_version, Settings.key_name(&"update_game")]
		State.DOWNLOADING:
			return DB.story.text_update_downloading % roundi(progress() * 100.0)
		State.FAILED:
			return message
	return ""
