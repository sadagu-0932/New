class_name ObjectiveData
extends Resource
## 지금 해야 할 일 하나 (화면 왼쪽 위 "목표" 줄 + 그 자리를 가리키는 화살표). 목록은 data/story.tres 의 objectives.
## 목록 순서대로 진행한다: 뒤쪽 목표가 이미 끝났으면 앞쪽은 끝난 것으로 본다 (길을 건너뛰어도 목표가 뒤처지지 않게).
## 숨은 테크는 여기 글에도 절대 넣지 않는다.

@export var id: String = ""
## 화면에 보이는 글
@export var text: String = ""
## 이 진행도(Story 깃발)가 있어야 보인다 ("" = 언제나)
@export var requires_flag: String = ""
## 이 진행도가 생기면 끝 ("" = target 에 닿으면 끝: "obj:<id>" 깃발을 남긴다)
@export var done_flag: String = ""
## 가리킬 곳 ("" = 화살표 없음):
##   landmark:<이름>  지역 데이터의 이름 붙은 지점 (바깥 세상)
##   prop:<종류>      레벨의 소품 (ladder 사다리 · golem 골렘)
##   item:<아이템 id> 땅에 떨어진 그 아이템
@export var target: String = ""
