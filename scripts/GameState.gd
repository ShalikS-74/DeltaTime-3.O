extends Node

var player_name: String = "The Investigator"
var player_avatar: int = 0

signal ghost_opened(id: int)
signal ghost_solved(id: int)
signal ghost_wrong(id: int)
signal all_solved
signal mood_changed(id: int, mood: String)
signal chapter_changed(chapter: int)
signal clue_found(clue_text: String)
signal journal_updated(entry: String)
signal restlessness_changed(value: float)   # 0.0 – 1.0
signal ghost_ditched(id: int)               # ghost left due to restlessness/patience
signal restlessness_maxed                   # bar full → game over
signal all_resolved                         # all 9 ghosts solved OR ditched (timer may still run)

# ── RESTLESSNESS ────────────────────────────────────────────────────────────
# Increases when player asks for more dialogue or makes wrong guesses.
# High restlessness reduces every ghost's ditch timer.
var restlessness : float = 0.0   # 0.0 = calm, 1.0 = ghosts are done with you
const REST_PER_NEXT  : float = 0.04   # each Next click
const REST_PER_WRONG : float = 0.10   # each wrong guess
const REST_MAX       : float = 1.0

var current_ghost: int = -1
var selected_tile: String = ""
var solved: Array[bool] = [false,false,false,false,false,false,false,false,false]
var ghost_mood: Array[String] = ["neutral","neutral","neutral","neutral","neutral","neutral","neutral","neutral","neutral"]
var wrong_attempts: Array[int] = [0,0,0,0,0,0,0,0,0]
var dialogue_index: Array[int] = [0,0,0,0,0,0,0,0,0]
var clues_found: Array[bool] = [false,false,false,false,false,false,false,false,false]
var puzzle_solved: Array[bool] = [false,false,false,false,false,false,false,false,false]
var weather: String = "foggy"
var current_chapter: int = 0
var journal_entries: Array[String] = []

# ── MURDER MYSTERY STATE ─────────────────────────────────────────────────────
var pemberton_spoken    : bool = false
var harwick_spoken      : bool = false
var clara_denial        : bool = true
var letter_pieces_found : Array[bool] = [false, false]
var letter_assembled    : bool = false
var deduction_answered  : bool = false
signal deduction_needed
signal letter_assembled_signal
signal clara_cracked

const CHAPTER_GRAVES: Array = [[0,1,2],[3,4,5],[6,7,8]]
const CHAPTER_TITLES: Array = [
	"Night the First\nThe Poisoned Lord  ·  The Guilty Butler  ·  The Ward Who Knew",
	"Night the Second\nThe Fortune Teller  ·  The Academic  ·  The Grandmother",
	"Night the Third\nThe Influencer  ·  The Chef  ·  The Ghost Who Got Lost",
]

var ghosts: Array[Dictionary] = [
	# ── CHAPTER 1: THE PEMBERTON MURDER MYSTERY ────────────────────
	# Three souls from the same night. Three versions of the truth.
	# Lord Pemberton was poisoned at his own dinner party.
	# His butler saw everything. His ward knew more than she said.
	{
		"name": "Lord Edmund Pemberton III",
		"emoji": "🎩",
		"title": "The Poisoned Lord",
		"letter": "P",
		"grave_sprite": "res://assets/sprites/graves/grave_0.png",
		"color": Color(0.55, 0.75, 1.0),
		"glow_color": Color(0.4, 0.6, 1.0),
		"grave_color": Color(0.55, 0.55, 0.62),
		"grave_text": "R.I.P.",
		"dialogue": [
			"They said it was the wine. It was not the wine.",
			"Harwick served me that cup. Harwick, who I trusted for twenty years.",
			"Clara was watching from the doorway. She did not look surprised.",
			"The truth is buried with me. Help me get it out.",
		],
		"mood_dialogue": {
			"angry": "Justice! I demand justice from the living AND the dead!",
			"sad":   "I trusted them both. That is what undoes a man.",
			"happy": "Yes. Let it be known. Let them finally answer for it.",
		},
		"clue": "He was poisoned by someone he trusted. He knew it at the end.",
		"journal_clue": "Lord Pemberton — poisoned at dinner. Suspects: butler Harwick, ward Clara. Died knowing.",
		"clue_item": "Lord Pemberton's monogrammed cufflink — found near the wine decanter, not on his body.",
		"scramble_word": "BETRAYED",
		"scramble_hint": "What the Lord felt in his final moments.",
		"tiles": [
			"Pillar of Society",
			"Beloved Master of Pemberton Hall",
			"Poisoned by a Trusted Hand",
			"Distinguished Forever",
			"He Knew at the End",
			"A Lord Who Deserved Better",
		],
		"answer": "Poisoned by a Trusted Hand",
		"wrong": "LORD PEMBERTON rattles the air.\n'You are close — but that is not the whole truth.'",
		"right": "Yes. That is exactly it.\nHarwick. Clara. The cup.\n\nHe dissolves into cold blue light,\nat last, vindicated.",
		"unlock_condition": -1,
		"patience": 0.55,
		"rest_tolerance": 0.65,
	},
	{
		"name": "Harwick",
		"emoji": "🫙",
		"title": "The Guilty Butler",
		"letter": "H",
		"grave_sprite": "res://assets/sprites/graves/grave_1.png",
		"color": Color(0.78, 0.78, 0.98),
		"glow_color": Color(0.6, 0.6, 1.0),
		"grave_color": Color(0.35, 0.35, 0.42),
		"grave_text": "IN SERVICE",
		"dialogue": [
			"She said it would only make him sleep. I believed her.",
			"Clara gave me the powder. Said it was for his headaches.",
			"I served that household for twenty years. Twenty years.",
			"I didn't know. I swear on every year of my service — I didn't know.",
		],
		"mood_dialogue": {
			"angry": "(The air trembles. He cannot even defend himself properly.)",
			"sad":   "I was a fool. A loyal, trusting fool.",
			"happy": "She used me. But I am not the murderer. That matters.",
		},
		"clue": "He served the poison unknowingly. Clara gave it to him as medicine.",
		"journal_clue": "Harwick the butler — unwitting instrument of Clara's plan. Died of guilt, not malice.",
		"clue_item": "A small glass vial with a cork — found tucked beneath Harwick's grave, still faintly bitter.",
		"scramble_word": "UNWITTING",
		"scramble_hint": "The word that separates guilt from innocence.",
		"tiles": [
			"He Served Well",
			"A Fool, Not A Murderer",
			"Twenty Years of Loyal Service, Ended in Betrayal",
			"He Carried the Poison, Not the Intent",
			"In Service To The Last",
			"Loyal To A Fault",
		],
		"answer": "He Carried the Poison, Not the Intent",
		"wrong": "Harwick's ghost shudders.\n'That is not what I need written. Try again.'",
		"right": "...That is all I ever needed someone to say.\n\nHarwick straightens his collar one last time\nand fades quietly into the dark.",
		"unlock_condition": 0,
		# Context-aware dialogue: if pemberton already solved, Harwick opens differently
		"dialogue_if_pemberton": [
			"You've spoken to him, haven't you. Then you know.",
			"Clara gave me the powder. I thought it was for his headaches.",
			"I served that cup in good faith. Twenty years of service, and she knew I would.",
			"Say it plainly. I was used. Say it for me.",
		],
		"patience": 0.85,
		"rest_tolerance": 0.92,
	},
	{
		"name": "Clara Voss",
		"emoji": "🕯️",
		"title": "The Ward Who Knew",
		"letter": "C",
		"grave_sprite": "res://assets/sprites/graves/grave_2.png",
		"color": Color(1.0, 0.7, 0.4),
		"glow_color": Color(1.0, 0.55, 0.2),
		"grave_color": Color(0.52, 0.44, 0.32),
		"grave_text": "SHE KNEW",
		"dialogue": [
			"He was going to cut me from the will. That very week.",
			"I found the letter. His solicitor. The 14th.",
			"Harwick doesn't know what he carried. I made sure of that.",
			"I am not sorry I did it. I am only sorry it followed me here.",
		],
		"mood_dialogue": {
			"angry": "I will not be judged by the living. Only by whatever comes next.",
			"sad":   "I thought I would feel free. I only felt cold.",
			"happy": "Yes. Write it plainly. I am done pretending.",
		},
		"clue": "She planned it. The will, the powder, the butler. All of it was her.",
		"journal_clue": "Clara Voss — the ward. Poisoned Lord Pemberton to secure her inheritance. Used Harwick.",
		"clue_item": "A torn letter in Clara's handwriting — 'He must not reach the solicitor on the 14th.'",
		"scramble_word": "CULPABLE",
		"scramble_hint": "The word Clara spent her life running from.",
		"tiles": [
			"Beloved Ward of Pemberton Hall",
			"She Did What She Had To",
			"She Planned It All",
			"A Woman Wronged, Who Wronged in Return",
			"She Got Away With It — Almost",
			"Guilty, and She Knew It",
		],
		"answer": "Guilty, and She Knew It",
		"wrong": "Clara tilts her head.\n'Half-truths won't do. You know the full story now.'",
		"right": "...Yes.\n\nShe closes her eyes.\nFor the first time since the dinner party,\nClara Voss goes still.",
		"unlock_condition": 1,
		# Clara denial phase — shown before she cracks
		"dialogue_denial": [
			"I don't know what you've been told. Whatever it is, it's not the full picture.",
			"Edmund was unwell. The wine disagreed with him. People do die, you know.",
			"Harwick was always careless. I cannot be responsible for his mistakes.",
			"I was his ward for twelve years. I loved that man like a father.",
		],
		"tiles_denial": [
			"Beloved Ward of Pemberton Hall",
			"She Was Devoted To The End",
			"A Woman Wronged By Rumour",
			"She Cared For Him Deeply",
			"Innocent Of All Accusations",
			"She Was Faithful",
		],
		# Context-aware opening if both Pemberton AND Harwick solved
		"dialogue_if_all_known": [
			"You've spoken to them both. Fine. Fine.",
			"He was going to erase me. Twelve years, and I would have had nothing.",
			"I gave Harwick the powder. He never asked what it was. That is on him too.",
			"I am not sorry I did it. I am only sorry it followed me here.",
		],
		"patience": 0.20,
		"rest_tolerance": 0.30,
	},
	# ── CHAPTER 2 ──────────────────────────────────────────────────
	{
		"name": "Madame Vespera Noir",
		"emoji": "🔮",
		"title": "The Fortune Teller",
		"letter": "V",
		"grave_sprite": "res://assets/sprites/graves/grave_3.png",
		"color": Color(0.78, 0.5, 1.0),
		"glow_color": Color(0.6, 0.3, 1.0),
		"grave_color": Color(0.38, 0.22, 0.50),
		"grave_text": "SHE KNEW",
		"dialogue": [
			"I saw it coming, you know.",
			"Every card. Every sign. Perfectly clear.",
			"I booked twelve readings for that Tuesday.",
			"I simply... forgot to look for myself.",
		],
		"mood_dialogue": {
			"angry": "The cards BURN when you lie about the dead!",
			"sad":   "Even I could not read my own fate.",
			"happy": "Ah. The moon card. It was always the moon card.",
		},
		"clue": "She predicted everything except her own end.",
		"journal_clue": "A prophet who could not see her own fate.",
		"clue_item": "Madame Vespera's appointment book — Tuesday fully booked, her own name conspicuously absent.",
		"scramble_word": "DESTINY",
		"scramble_hint": "The key word in her story.",
		"tiles": [
			"She Saw All Things",
			"The Stars Were Right After All",
			"She Knew Everything Except One Thing",
			"Mystic. Prophet. Reader of Fates.",
			"The Cards Were Clear, Actually",
			"She Predicted This Too, Probably",
		],
		"answer": "She Knew Everything Except One Thing",
		"wrong": "The crystal ball clouds.\n'Incorrect. Even now you misread the signs.'",
		"right": "The one blind spot. We all have one.\n\nThe candles extinguish, one by one, peacefully.",
		"unlock_condition": -1,
		"patience": 0.45,    # Fortune teller — knows time is running out, medium impatience
		"rest_tolerance": 0.55,    # Fortune teller — medium tolerance
	},
	{
		"name": "Professor Ignatius Wren",
		"emoji": "🐝",
		"title": "The Academic",
		"letter": "W",
		"grave_sprite": "res://assets/sprites/graves/grave_4.png",
		"color": Color(0.5, 0.92, 0.65),
		"glow_color": Color(0.3, 0.8, 0.5),
		"grave_color": Color(0.28, 0.45, 0.32),
		"grave_text": "SCHOLAR",
		"dialogue": [
			"I published 47 papers. Forty-seven.",
			"Not one of them was read by anyone I loved.",
			"My wife said: 'When will you write something real?'",
			"The 48th was going to be about bees.",
		],
		"mood_dialogue": {
			"angry": "You cite sources INCORRECTLY and it shows!",
			"sad":   "The bees paper... I had such beautiful data.",
			"happy": "Perhaps the methodology of joy was sound after all.",
		},
		"clue": "47 papers. Zero read by those who mattered.",
		"journal_clue": "Published 47 papers nobody he loved ever read. Last work: bees.",
		"clue_item": "Professor Wren's half-finished manuscript, labelled 'On Bees: A Love Letter' — page one, no more.",
		"scramble_word": "BEEHIVE",
		"scramble_hint": "What he really cared about.",
		"tiles": [
			"47 Papers Published",
			"He Was Very Smart, Apparently",
			"Devoted To Knowledge",
			"He Wrote About Bees (It Was Wonderful)",
			"Scholar. Teacher. Husband.",
			"The Bees Understood",
		],
		"answer": "He Wrote About Bees (It Was Wonderful)",
		"wrong": "The professor shakes his head.\n'You're missing the point entirely.'",
		"right": "Yes. The bees.\n\nHe smiles and fades like a page turning.\nThe 48th paper, finally written.",
		"unlock_condition": -1,
		"patience": 0.70,    # Academic — methodical, will wait but has a limit
		"rest_tolerance": 0.78,    # Academic — patient but has scholarly limits
	},
	{
		"name": "Granny Dot",
		"emoji": "👵",
		"title": "The Grandmother",
		"letter": "D",
		"grave_sprite": "res://assets/sprites/graves/grave_5.png",
		"color": Color(1.0, 0.78, 0.5),
		"glow_color": Color(1.0, 0.65, 0.3),
		"grave_color": Color(0.48, 0.36, 0.20),
		"grave_text": "BELOVED",
		"dialogue": [
			"Ninety-one years old and not one of them quiet.",
			"My daughter says I was 'difficult.' She means interesting.",
			"I complained every single day. Every. Single. Day.",
			"And I outlived three doctors who told me to stop.",
		],
		"mood_dialogue": {
			"angry": "Oh, BORING. That's what boring people write.",
			"sad":   "...I suppose they didn't really know me, did they.",
			"happy": "HA! Now THAT has some life in it!",
		},
		"clue": "She complained constantly. It kept her alive.",
		"journal_clue": "Complained every day for 91 years. Outlived three doctors.",
		"clue_item": "A complaint form filed by Dorothy 'Dot' against the local weather office, dated 1987. Stamped: VOID.",
		"scramble_word": "GRUMBLE",
		"scramble_hint": "Her greatest talent.",
		"tiles": [
			"Beloved Grandmother",
			"She Complained To The Very End And It Kept Her Alive",
			"Gone But Not Quiet",
			"She Made The Best Pie",
			"91 Years Of Strong Opinions",
			"She Was Right About Everything",
		],
		"answer": "She Complained To The Very End And It Kept Her Alive",
		"wrong": "Oh, BORING. That's what boring people write.\nTry something with a BIT of life in it.",
		"right": "HA! Now THAT is an epitaph.\n\nShe cackles, points at you,\nand vanishes in a shower of golden sparks.",
		"unlock_condition": -1,
		"patience": 0.30,    # Granny — impatient, has things to complain about elsewhere
		"rest_tolerance": 0.40,    # Granny — low tolerance, easily annoyed
	},
	# ── CHAPTER 3 ──────────────────────────────────────────────────
	{
		"name": "Braxton.exe",
		"emoji": "📱",
		"title": "The Influencer",
		"letter": "B",
		"grave_sprite": "res://assets/sprites/graves/tombstone_small.png",
		"color": Color(1.0, 0.4, 0.6),
		"glow_color": Color(1.0, 0.2, 0.5),
		"grave_color": Color(0.5, 0.18, 0.28),
		"grave_text": "VIRAL",
		"dialogue": [
			"I had 2.3 million followers.",
			"Not ONE of them came to the funeral.",
			"My last post was a sponsored ad for protein bars.",
			"The engagement was incredible. I died three hours later.",
		],
		"mood_dialogue": {
			"angry": "I want this to go VIRAL. You understand? VIRAL.",
			"sad":   "...I just wanted someone to actually know me.",
			"happy": "Okay. Okay that actually slaps. That's authentic content.",
		},
		"clue": "2.3M followers. Zero real friends. He wants to be actually seen.",
		"journal_clue": "Influencer. Famous to strangers. Unknown to everyone.",
		"clue_item": "Braxton.exe's cracked phone — 47 unread DMs, all from strangers. Zero from anyone who knew his real name.",
		"scramble_word": "CLICKBAIT",
		"scramble_hint": "What he had too many of.",
		"tiles": [
			"2.3 Million Followers",
			"Content Creator. Brand Partner. Nobody's Friend.",
			"He Went Viral Once",
			"Chronically Online",
			"Liked By Everyone, Known By No One",
			"He Was The Algorithm",
		],
		"answer": "Liked By Everyone, Known By No One",
		"wrong": "Braxton shakes his head.\n'That's not going to convert. Try again.'",
		"right": "...Yeah. That's the one.\n\nHe logs off for the last time.\nHis glow fades to a warm, quiet amber.",
		"unlock_condition": -1,
		"patience": 0.15,    # Influencer — zero patience, chronically online, ditches FIRST
		"rest_tolerance": 0.2,    # Influencer — ditches at slightest provocation
	},
	{
		"name": "Chef Renaldo Fuoco",
		"emoji": "👨‍🍳",
		"title": "The Chef",
		"letter": "R",
		"grave_sprite": "res://assets/sprites/graves/tombstone_medium.png",
		"color": Color(1.0, 0.6, 0.2),
		"glow_color": Color(1.0, 0.45, 0.1),
		"grave_color": Color(0.48, 0.26, 0.10),
		"grave_text": "AL DENTE",
		"dialogue": [
			"Thirty-two years as head chef at La Maison Dorée.",
			"Two Michelin stars. One very important enemy.",
			"A food critic. Gerald Fitch. Do NOT put his name on my stone.",
			"He said my risotto was 'adequate.' ADEQUATE.",
		],
		"mood_dialogue": {
			"angry": "ADEQUATE. I will haunt that man's risotto forever.",
			"sad":   "I just wanted someone to taste it and understand.",
			"happy": "Yes. That is the flavour of truth. Perfect seasoning.",
		},
		"clue": "Two Michelin stars. One bad review. The review is what he remembers.",
		"journal_clue": "Master chef. Could not let go of one critic's word: adequate.",
		"clue_item": "A newspaper clipping of Gerald Fitch's review — the word 'adequate' circled forty-seven times in red pen.",
		"scramble_word": "SAFFRON",
		"scramble_hint": "What Gerald Fitch got wrong.",
		"tiles": [
			"Two Michelin Stars",
			"He Fed The World",
			"His Risotto Was Never Adequate",
			"Chef. Artist. Legend.",
			"Gerald Fitch Was Wrong",
			"He Cooked With His Whole Soul",
		],
		"answer": "His Risotto Was Never Adequate",
		"wrong": "Chef Fuoco slams a phantom pan.\n'You season like Gerald Fitch. Start again.'",
		"right": "His risotto was never adequate.\nIt was extraordinary.\n\nHe dissolves in a cloud of saffron and smoke.",
		"unlock_condition": -1,
		"patience": 0.35,    # Chef — proud and hot-tempered, impatient
		"rest_tolerance": 0.45,    # Chef — hot-tempered, low tolerance
	},
	{
		"name": "Derek",
		"emoji": "🗺️",
		"title": "The Ghost Who Got Lost",
		"letter": "D",
		"grave_sprite": "res://assets/sprites/graves/tombstone_large.png",
		"color": Color(0.7, 0.9, 0.7),
		"glow_color": Color(0.5, 0.8, 0.5),
		"grave_color": Color(0.32, 0.42, 0.32),
		"grave_text": "DEREK",
		"dialogue": [
			"I'm not supposed to be here actually.",
			"I was just cutting through. On my way to... somewhere.",
			"I don't think this is my graveyard.",
			"My name is Derek. Has anyone seen a graveyard that way?",
		],
		"mood_dialogue": {
			"angry": "I'm not ANGRY, I'm just quite confused is all.",
			"sad":   "I've been wandering for... I don't know how long.",
			"happy": "Oh! Oh that's lovely. That's genuinely lovely.",
		},
		"clue": "He's in the wrong graveyard. He just wants to be acknowledged before moving on.",
		"journal_clue": "Derek. Wrong graveyard. Deeply confused. Oddly cheerful.",
		"clue_item": "A slightly damp folding map with 'St. Anselm's Graveyard' circled in pencil. This is not St. Anselm's.",
		"scramble_word": "LOSTMAP",
		"scramble_hint": "Where he ended up.",
		"tiles": [
			"Derek",
			"He Meant Well",
			"Wrong Graveyard, Right Attitude",
			"A Good Man, Briefly Confused",
			"He Got There Eventually",
			"Not All Who Wander Are Lost. Derek Was, Though.",
		],
		"answer": "Not All Who Wander Are Lost. Derek Was, Though.",
		"wrong": "Derek squints.\n'That's... not quite right either, is it.'",
		"right": "Ha! Yes. Yes that's me exactly.\n\nDerek waves cheerfully and walks off\nin completely the wrong direction,\nand disappears, smiling.",
		"unlock_condition": -1,
		"patience": 0.90,    # Derek — utterly unbothered, happily wanders, most patient
		"rest_tolerance": 0.95,    # Derek — unbothered, almost never ditches on open
	},
]

func _ready() -> void:
	randomize()
	var weathers: Array[String] = ["foggy", "rain", "foggy", "clear", "storm"]
	weather = weathers[randi() % weathers.size()]

func get_chapter_graves() -> Array:
	return CHAPTER_GRAVES[current_chapter]

func current_ghost_chapter() -> int:
	return current_chapter

func advance_chapter() -> void:
	if current_chapter < 2:
		current_chapter += 1
		emit_signal("chapter_changed", current_chapter)

func open_ghost(id: int) -> void:
	if id < 0 or id >= ghosts.size(): return
	if solved[id]: return
	current_ghost = id
	selected_tile = ""
	emit_signal("ghost_opened", id)

func find_clue(id: int) -> void:
	if id < 0 or id >= ghosts.size(): return
	if clues_found[id]: return
	clues_found[id] = true
	emit_signal("clue_found", ghosts[id]["clue_item"])

func mark_puzzle_solved(id: int) -> void:
	if id < 0 or id >= puzzle_solved.size(): return
	puzzle_solved[id] = true

# ── MURDER MYSTERY HELPERS ───────────────────────────────────────────────────
func find_letter_piece(piece_idx: int) -> void:
	if piece_idx < 0 or piece_idx >= letter_pieces_found.size(): return
	if letter_pieces_found[piece_idx]: return
	letter_pieces_found[piece_idx] = true
	if letter_pieces_found[0] and letter_pieces_found[1] and not letter_assembled:
		letter_assembled = true
		emit_signal("letter_assembled_signal")

func mark_pemberton_spoken() -> void:
	if pemberton_spoken: return
	pemberton_spoken = true

func mark_harwick_spoken() -> void:
	if harwick_spoken: return
	harwick_spoken = true

func try_crack_clara() -> void:
	# Clara cracks if: player got a wrong answer on her denial tiles,
	# OR both Pemberton and Harwick are already solved
	if not clara_denial: return
	clara_denial = false
	emit_signal("clara_cracked")

func get_clara_dialogue() -> Array:
	# Returns the correct dialogue array for Clara based on knowledge state
	var g : Dictionary = ghosts[2]
	if not clara_denial and pemberton_spoken and harwick_spoken:
		return g.get("dialogue_if_all_known", g["dialogue"])
	return g["dialogue"]

func get_harwick_dialogue() -> Array:
	var g : Dictionary = ghosts[1]
	if pemberton_spoken:
		return g.get("dialogue_if_pemberton", g["dialogue"])
	return g["dialogue"]

func get_clara_tiles() -> Array:
	var g : Dictionary = ghosts[2]
	if clara_denial:
		return g.get("tiles_denial", g["tiles"])
	return g["tiles"]

func can_engrave_night1(id: int) -> bool:
	# Returns true if the deduction board has been answered
	if id >= 3: return true   # only Night 1 ghosts (0,1,2) are gated
	return deduction_answered

func complete_deduction() -> void:
	deduction_answered = true

func solve_ghost(id: int) -> void:
	if id < 0 or id >= ghosts.size(): return
	if solved[id]: return  # BUG FIX: guard against double-solve
	solved[id] = true
	ghost_mood[id] = "happy"
	var entry: String = ghosts[id]["name"] + ": " + ghosts[id]["answer"]
	journal_entries.append(entry)
	emit_signal("journal_updated", entry)
	emit_signal("ghost_solved", id)
	# BUG FIX: check chapter completion and all_solved separately with correct logic.
	# Must check all_done BEFORE awaiting, otherwise solved[] state is correct
	# but the chapter_done await could cause all_solved to fire at wrong time.
	var all_done: bool = true
	for s in solved:
		if not s:
			all_done = false
			break
	var chapter_graves: Array = CHAPTER_GRAVES[current_chapter]
	var chapter_done: bool = true
	for gid in chapter_graves:
		if not solved[gid] and not _is_ditched(gid):
			chapter_done = false
			break
	if chapter_done and current_chapter < 2:
		await get_tree().create_timer(3.5).timeout
		advance_chapter()
	if all_done:
		await get_tree().create_timer(4.0).timeout
		emit_signal("all_solved")
		# all_resolved is only for early resolution (ditches before timer) — don't double emit

func _is_ditched(id: int) -> bool:
	# Graveyard tracks ditched — we check via ghost_ditched signal already emitted
	# Use a simple tracking array here
	return _ditched_ids.has(id)

var _ditched_ids : Array = []        # ids confirmed ditched
var _rest_ditched_count : int = 0    # ditched specifically due to restlessness

func mark_ditched(id: int, reason: String = "patience") -> void:
	if not _ditched_ids.has(id):
		_ditched_ids.append(id)
	if reason == "restlessness":
		_rest_ditched_count += 1
	emit_signal("ghost_ditched", id)
	_check_chapter_after_ditch()
	# Check if ALL 9 ghosts are now resolved (solved or ditched)
	var all_res : bool = true
	for i in ghosts.size():
		if not solved[i] and not _ditched_ids.has(i):
			all_res = false
			break
	if all_res:
		emit_signal("all_resolved")

func get_ditched_count() -> int:
	return _ditched_ids.size()

func get_rest_ditched_count() -> int:
	return _rest_ditched_count

func register_wrong(id: int) -> void:
	if id < 0 or id >= ghosts.size(): return
	wrong_attempts[id] += 1
	var angry_threshold : int = 3 if player_avatar == 2 else 2
	ghost_mood[id] = "angry" if wrong_attempts[id] >= angry_threshold else "sad"
	emit_signal("mood_changed", id, ghost_mood[id])
	emit_signal("ghost_wrong", id)

func try_answer() -> void:
	var id: int = current_ghost
	if id < 0: return
	if selected_tile == ghosts[id]["answer"]:
		solve_ghost(id)
	else:
		register_wrong(id)

func is_ghost_unlocked(id: int) -> bool:
	if id < 0 or id >= ghosts.size(): return false
	var cond: int = ghosts[id]["unlock_condition"]
	if cond == -1: return true
	# Clara (id=2) also requires the letter to be assembled
	if id == 2:
		return solved[cond] and letter_assembled
	return solved[cond]

func advance_dialogue(id: int) -> void:
	if id < 0 or id >= ghosts.size(): return
	var g: Dictionary = ghosts[id]
	dialogue_index[id] = (dialogue_index[id] + 1) % (g["dialogue"] as Array).size()

func get_solved_count() -> int:
	var c: int = 0
	for s in solved:
		if s: c += 1
	return c

func _check_chapter_after_ditch() -> void:
	var chapter_graves: Array = CHAPTER_GRAVES[current_chapter]
	var chapter_done: bool = true
	for gid in chapter_graves:
		if not solved[gid] and not _ditched_ids.has(gid):
			chapter_done = false
			break
	if chapter_done and current_chapter < 2:
		advance_chapter()

func add_restlessness(amount: float) -> void:
	var was_below_max : bool = restlessness < REST_MAX
	var actual_amount : float = amount * 0.4 if player_avatar == 2 else amount
	restlessness = min(restlessness + actual_amount, REST_MAX)
	emit_signal("restlessness_changed", restlessness)
	if was_below_max and restlessness >= REST_MAX:
		emit_signal("restlessness_maxed")

func get_chapter_progress() -> String:
	var chapter_graves: Array = CHAPTER_GRAVES[current_chapter]
	var done: int = 0
	for gid in chapter_graves:
		if solved[gid]: done += 1
	return str(done) + " / " + str(chapter_graves.size())

func reset() -> void:
	solved           = [false,false,false,false,false,false,false,false,false]
	ghost_mood       = ["neutral","neutral","neutral","neutral","neutral","neutral","neutral","neutral","neutral"]
	wrong_attempts   = [0,0,0,0,0,0,0,0,0]
	dialogue_index   = [0,0,0,0,0,0,0,0,0]
	clues_found      = [false,false,false,false,false,false,false,false,false]
	puzzle_solved    = [false,false,false,false,false,false,false,false,false]
	current_chapter  = 0
	current_ghost    = -1
	journal_entries  = []
	selected_tile    = ""
	restlessness        = 0.0
	_ditched_ids        = []
	_rest_ditched_count = 0
	# Murder mystery reset
	pemberton_spoken    = false
	harwick_spoken      = false
	clara_denial        = true
	letter_pieces_found = [false, false]
	letter_assembled    = false
	deduction_answered  = false

var skip_select : bool = false   # set true by Try Again to skip avatar screen
