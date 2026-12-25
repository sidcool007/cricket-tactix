class_name HowTo
extends Control
## Short first-run guide (4 cards). Reopenable from the menu. Pure UI, no engine access.

const PAGES := [
	["YOU ARE THE CAPTAIN", "Win the toss, pick your XI, then make a decision on every ball. The AI captains the other side and cannot see anything you cannot."],
	["BATTING: FIVE INTENTS", "Choose 1, 2, 3, 4 or 6 each ball. It is an intent, not a promise. Bigger intents pay more but risk wickets. Read the bowler, the field and the required rate."],
	["BOWLING: PICK A DELIVERY", "Choose a delivery your bowler can bowl, plus line and plan. Mix it up: batters learn your patterns, and some deliveries suit certain overs."],
	["FIELD AND PLAN", "Set a field preset any time, between balls. Protect boundaries at the death, attack in the powerplay. Watch fatigue and rotate your bowlers."],
]
var page := 0
var title: Label
var body: Label
var dots: HBoxContainer
var next_btn: GButton

static func open(host: Control) -> void:
	var h := HowTo.new()
	h.set_anchors_preset(Control.PRESET_FULL_RECT)
	host.add_child(h)

func _ready() -> void:
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.7)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(dim)
	title = UI.label("", 40, Tok.GOLD, "display", HORIZONTAL_ALIGNMENT_CENTER)
	title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	body = UI.label("", 24, Tok.TEXT, "body", HORIZONTAL_ALIGNMENT_CENTER)
	body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	body.custom_minimum_size = Vector2(520, 120)
	dots = UI.hbox([], 10)
	dots.alignment = BoxContainer.ALIGNMENT_CENTER
	var skip := GButton.make("SKIP", "ghost", 20)
	skip.custom_minimum_size = Vector2(130, UI.TOUCH)
	skip.pressed.connect(queue_free)
	next_btn = GButton.make("NEXT", "primary", 26)
	next_btn.custom_minimum_size = Vector2(200, UI.TOUCH)
	next_btn.pressed.connect(_next)
	var v := UI.vbox([title, body, dots, UI.hbox([skip, UI.spacer(), next_btn], 10)], 22)
	var card := UI.panel(v, Tok.SURFACE, 30, 18, Tok.GOLD_DARK)
	card.custom_minimum_size = Vector2(640, 0)
	var c := CenterContainer.new()
	c.set_anchors_preset(Control.PRESET_FULL_RECT)
	c.add_child(card)
	add_child(c)
	_show()

func _show() -> void:
	title.text = PAGES[page][0]
	body.text = PAGES[page][1]
	next_btn.text = "LET'S PLAY" if page == PAGES.size() - 1 else "NEXT"
	for ch in dots.get_children():
		ch.queue_free()
	for i in PAGES.size():
		var d := ColorRect.new()
		d.custom_minimum_size = Vector2(28 if i == page else 12, 12)
		d.color = Tok.GOLD if i == page else Tok.DIVIDER
		dots.add_child(d)

func _next() -> void:
	if page >= PAGES.size() - 1:
		queue_free()
		return
	page += 1
	_show()
