class_name ShopData
extends Resource
## 상점 (사용자 요청): 몬스터·나무에서 나온 재료를 팔고, 물약 같은 소모품을 산다. 돈은 은화(아이템 id = currency).
## 값은 아이템마다 (ItemData.sell_price · buy_price). 파는 물건 목록·글은 여기 (data/shop.tres).

## 돈으로 쓰는 아이템 id
@export var currency: String = "coin"
## 사는 쪽 목록 (아이템 id, 위에서부터)
@export var stock: Array[String] = []
## 한 화면에 보이는 줄 수 (넘치면 고른 줄을 따라 내려간다)
@export var rows: int = 6
@export var text_title: String = ""
@export var text_buy: String = ""
@export var text_sell: String = ""
## 가진 돈 (%d)
@export var text_money: String = ""
## 산 것·판 것 (%s 이름) · 돈이 모자람 · 팔 것이 없음
@export var text_bought: String = ""
@export var text_sold: String = ""
@export var text_no_money: String = ""
@export var text_nothing_to_sell: String = ""
@export var text_help: String = ""
