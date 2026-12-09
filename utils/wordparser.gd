@tool
extends Node
class_name WordParser
class Word:
	extends RefCounted
	enum Type {CHINESE, ENGLISH}
	var type: Type = Type.ENGLISH
	var childrens: Array[StringName] = []
	var forms: Dictionary[StringName, StringName] = {}
var words: Dictionary[StringName, Word] = {}
var running: bool = false
var referencePath: String = "."
func createMap(src: String) -> Dictionary[StringName, Word]:
	"
	C/放:take,put,lay
	E/take:放,拿,递送
	E/put:放,张贴
	F/take:过去式=took,过去分词=taken,现在分词=taking,三单形式=takes
	R/:reference.txt
	"
	var result: Dictionary[StringName, Word] = {}
	var lines = src.split("\n")
	for line in lines:
		if line.strip_edges().is_empty(): continue
		var parts = line.split("/")
		var command = parts[0].to_lower().strip_edges()
		var rest = "/".join(parts.slice(1))
		parts = rest.split(":")
		var wordName = parts[0].strip_edges()
		rest = ":".join(parts.slice(1))
		var childrens: Array[StringName] = []
		childrens.assign(Array(rest.split(",")).map(func(e: String): return e.strip_edges()))
		match command:
			"r":
				var newparser = WordParser.new()
				if newparser.parseFile(referencePath.path_join(rest.strip_edges())) == OK:
					result.merge(newparser.words, true)
				newparser.free()
			"f":
				if not result.has(wordName):
					result[wordName] = Word.new()
				for pair in rest.split(","):
					var kv = pair.split("=")
					if kv.size() < 2: continue
					result[wordName].forms[StringName(kv[0].strip_edges())] = StringName(kv[1].strip_edges())
			_:
				var word = Word.new()
				match command:
					"c":
						word.type = Word.Type.CHINESE
					"e":
						word.type = Word.Type.ENGLISH
				word.childrens = childrens
				result[wordName] = word
	return result
func getFormableWords() -> Array[StringName]:
	var result: Array[StringName] = []
	for key in words:
		if not words[key].forms.is_empty():
			result.append(key)
	return result
func parseText(txt: String, basePath: String = ".") -> Error:
	if running:
		return ERR_ALREADY_IN_USE
	running = true
	referencePath = basePath
	words.merge(createMap(txt), true)
	running = false
	return OK
func parseFile(fp: String) -> Error:
	if running:
		return ERR_ALREADY_IN_USE
	running = true
	var f = FileAccess.open(fp, FileAccess.ModeFlags.READ)
	if !is_instance_valid(f) || f.get_error() != OK:
		running = false
		return ERR_FILE_CANT_OPEN
	referencePath = fp.get_base_dir()
	words.merge(createMap(f.get_as_text()), true)
	running = false
	return OK
