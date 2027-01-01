extends RefCounted
## Languages as data: UI tables, bilingual pairs, player name validation, number grouping, key caps and Keep trouble messages.
## Keep the key or pair and its arguments until draw time. Bind `changed` to redraw.
##
##   var loc := Loc.new({
##       "languages": ["de", "fr"],
##       "tables": "res://data/loc/ui_%s.json",
##       "variables": ["amount", "item", "who"],
##       "money": ["amount"],
##       "grouping": {"de": ".", "fr": " "},
##       "caps": {"[E]": "use", "[Esc]": "skip"},
##       "default_name": "Alex",
##       "name_pattern": "\\A(?=\\S)[\\p{L} '-]{1,16}(?<! )\\z",
##       "saving": {"Could not save": "save.failed"},
##   })

signal changed(lang: String)

var languages: Array = []
var language: String = "":
	set(lang):
		if lang in languages and lang != language:
			language = lang
			changed.emit(lang)
var player_name: String = "":
	set(value):
		if valid_name(value):
			player_name = value

var _ui := {}
var _variables := {}
var _money := {}
var _grouping := {}
var _caps := {}
var _saving := {}
var _name: RegEx
var _tokens: RegEx


func _init(config: Dictionary = {}) -> void:
	languages = config.get("languages", []).duplicate()
	for name in config.get("variables", []): _variables[str(name)] = true
	for name in config.get("money", []):
		_money[str(name)] = true
		_variables[str(name)] = true
	_grouping = config.get("grouping", {}).duplicate(true)
	_caps = config.get("caps", {}).duplicate()
	_saving = config.get("saving", {}).duplicate()
	var pattern := str(config.get("name_pattern", ""))
	if not pattern.is_empty(): _name = RegEx.create_from_string(pattern)
	var default_name := str(config.get("default_name", ""))
	if not default_name.is_empty(): player_name = default_name
	var parts: Array = _caps.keys()
	parts.sort_custom(func(a, b): return str(a).length() > str(b).length())
	var token_pattern := ""
	for raw in parts: token_pattern += _escape(str(raw)) + "|"
	token_pattern += r"\{([a-z][a-z0-9_]*)\}"
	_tokens = RegEx.create_from_string(token_pattern)
	var tables = config.get("tables", {})
	for lang in languages:
		var code := str(lang)
		if tables is Dictionary:
			_ui[code] = tables.get(code, {})
		elif tables is String and not tables.is_empty():
			var path: String = tables % code if "%s" in tables else tables.path_join("%s.json" % code)
			var data = JSON.parse_string(FileAccess.get_file_as_string(path)) if FileAccess.file_exists(path) else null
			if not data is Dictionary:
				push_error("Missing or invalid %s" % path)
				data = {}
			_ui[code] = data
		else:
			_ui[code] = {}
	if not languages.is_empty():
		var first := str(config.get("language", languages[0]))
		language = first if first in languages else str(languages[0])


static func _escape(text: String) -> String:
	var out := ""
	for ch in text:
		if ch in "\\.^$*+?()[]{}|": out += "\\"
		out += ch
	return out


func set_language(lang: String) -> void:
	language = lang


func valid_name(value: String) -> bool:
	if _name == null: return not value.strip_edges().is_empty()
	return _name.search(value.to_lower()) != null


func set_player_name(value: String) -> bool:
	if not valid_name(value): return false
	player_name = value
	return true


## Formats an integer with the active (or given) language's digit grouping.
## A grouping entry is a separator String (groups of 3) or {separator, size} / {separator, first, rest}.
func format_number(amount: int, lang := "") -> String:
	var code := lang if not lang.is_empty() else language
	var rule = _grouping.get(code, ",")
	var sep := ","
	var first := 3
	var rest := 3
	if rule is String:
		sep = rule
	elif rule is Dictionary:
		sep = str(rule.get("separator", ","))
		first = int(rule.get("first", rule.get("size", 3)))
		rest = int(rule.get("rest", first))
	var digits := str(amount).trim_prefix("-")
	if not sep.is_empty() and first > 0 and digits.length() > first:
		var i := digits.length() - first
		while i > 0:
			digits = digits.insert(i, sep)
			if rest <= 0: break
			i -= rest
	return ("-" if amount < 0 else "") + digits


func t(key: String, vars := {}, action_resolver := Callable()) -> String:
	var table: Dictionary = _ui.get(language, {})
	return _render(str(table.get(key, key)), vars, action_resolver)


func pick(pair: Dictionary, vars := {}, action_resolver := Callable()) -> String:
	var fallback: String = str(languages[0]) if not languages.is_empty() else ""
	var line: String = str(pair.get(language, pair.get(fallback, "")))
	return _render(line, vars, action_resolver)


func _render(template: String, vars: Dictionary, resolve: Callable) -> String:
	# Keep action slots separate so neither missing variables nor inserted text
	# can accidentally become bindings.
	var pieces := PackedStringArray()
	var slots := {}
	var start := 0
	for token in _tokens.search_all(template):
		pieces.append(template.substr(start, token.get_start() - start))
		start = token.get_end()
		var raw := token.get_string()
		var key := token.get_string(1)
		if key == "player":
			pieces.append(player_name)
		elif not key.is_empty() and _variables.has(key):
			var value = vars.get(key, raw)
			if _money.has(key) and (value is int or value is float):
				value = format_number(int(value))
			pieces.append(str(value))
		else:
			slots[pieces.size()] = _caps.get(raw, key)
			pieces.append(raw)
	pieces.append(template.substr(start))
	if resolve.is_valid():
		for i in slots:
			var cap: String = resolve.call(slots[i])
			if not cap.is_empty():
				pieces[i] = "[%s]" % cap if pieces[i] in _caps and pieces[i].begins_with("[") and pieces[i].ends_with("]") else cap
	return "".join(pieces)


## Translates a trouble message from addons/anka_world/interface/keep.gd through the configured keys.
func saving(trouble: String) -> String:
	return t(str(_saving[trouble])) if _saving.has(trouble) else trouble
