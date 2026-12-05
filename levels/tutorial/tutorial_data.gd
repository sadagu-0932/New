class_name TutorialData
extends Resource
## 튜토리얼 전체 설정. 실제 값은 res://data/tutorial.tres
## 구간 맵 파일 7개를 왼쪽부터 이어 붙여 맵 하나로 만든다 (고정 맵, 랜덤 없음).

@export var sections: Array[TutorialSectionData] = []
## 스토리 트리거 발동 거리 (px)
@export var story_trigger_radius: float = 0.0
## 출발 전(첫 조작 전) 하단 안내 문구. 가장 먼저 스킬 설정 방법을 알려준다
@export_multiline var pre_start_hint: String = ""
## 구간 문이 열린 뒤 통과 조건 줄 대신 보여줄 글 (빈 문자열 = 조건 줄만 지움)
@export var pass_done_text: String = ""
## 통과 조건 줄을 하단 안내 대신 화면 왼쪽 위(목표 줄 자리)에 (하단 안내가 화면을 덜 가리게, 스토리판 프롤로그)
@export var pass_in_corner: bool = false
## 탄약이 0 이 되면 안내 맨 위에 덧붙이는 글 (탄약을 되찾는 방법). 탄약이 생기면 사라진다. 빈 문자열 = 없음
## (탄약을 비우고 시작하는 근접 구간에서는 그 구간 안내가 같은 말을 하므로 띄우지 않는다)
@export var ammo_empty_hint: String = ""
## 타일 그림 (첫 번째가 기본). 스토리판 프롤로그는 연구소 지하라 tiles_lab
@export var tilesets: Array[String] = ["tiles"]
## 표지판 글상자가 보이는 거리 (px)
@export var sign_radius: float = 0.0


## 구간 파일들을 이어 붙인 글자 맵. 맨 왼쪽에 벽 한 줄을 붙인다.
func assemble_text() -> String:
	var blocks: Array[PackedStringArray] = []
	var height := -1
	for i in sections.size():
		var rows := _read_rows(sections[i].map_file)
		if height < 0:
			height = rows.size()
		elif rows.size() != height:
			push_error("구간 %d 맵 높이가 다름: %d (기대 %d)" % [i + 1, rows.size(), height])
		blocks.append(rows)
	var out := PackedStringArray()
	for y in maxi(height, 0):
		var line := "#"
		for rows in blocks:
			line += rows[y] if y < rows.size() else ""
		out.append(line)
	return "\n".join(out)


static func _read_rows(path: String) -> PackedStringArray:
	var rows := PackedStringArray()
	var text := FileAccess.get_file_as_string(path)
	if text.is_empty():
		push_error("구간 맵 파일을 읽지 못함: %s" % path)
	for line in text.split("\n"):
		var row := line.trim_suffix("\r")
		if row.begins_with(";") or row.strip_edges().is_empty():
			continue
		rows.append(row)
	return rows
