class_name Land

##One location point of a region.

##Nothing can be done with desert. Desert and the rich kinds are only there if somebody puts them on the map.
enum {FIELD, PASTURE, FOREST, MINE, BUILT, DESERT, RICH_FIELD, RICH_MINE, PADDOCK, MID_FIELD}

const NAMES : Array[String] = ["field", "pasture", "forest", "mine", "built-up", "desert", "high quality field", "high quality mine", "horse pasture", "mid quality field"]
const CLEARABLE : Array[int] = [PASTURE, FOREST] #can become field or mine, easiest first
const RICH : Array[int] = [RICH_FIELD, RICH_MINE]
const BETTER : Dictionary = {FIELD: MID_FIELD, MID_FIELD: RICH_FIELD, MINE: RICH_MINE} #what builders make of each kind

var kind : int
var workers : int = 0
var becoming : int = FIELD #what people are turning it into, or last were: field, mine or horse pasture
var is_protected : bool = false #by the lord, so nobody makes or works a field or mine there
var herd : int = 0 #wild horses living there
var cleared : float = 0.0 #work already done on that
var improved : float = 0.0 #seasons builders have worked on making it better
var tended : bool = false #somebody farmed or mined it this season
var idle_seasons : int = 0 #since somebody last did


func _init(new_kind : int = PASTURE) -> void:
	kind = new_kind


##What becomes of the land once a season's work is done: land that took all the work it needs turns into field or mine, and those left alone
##for too long into pasture. Those that were made better stay.
func change_with_use(settings : GameSettings) -> void:
	idle_seasons = 0 if tended else idle_seasons + 1
	tended = false
	if kind in CLEARABLE and cleared >= effort(kind, becoming, settings):
		_become(becoming)
	elif kind in [FIELD, MINE, PADDOCK] and idle_seasons >= settings.fallow_seasons:
		_become(PASTURE)


func _become(new_kind : int) -> void:
	kind = new_kind
	herd = 0
	cleared = 0.0
	improved = 0.0
	idle_seasons = 0


##The first to work on it clears away what was there.
func start_making(into : int) -> void:
	if not kind in CLEARABLE:
		kind = PASTURE
	becoming = into
	cleared = 0.0


##Seasons of one person's work to turn one kind of land into another.
static func effort(from_kind : int, into : int, settings : GameSettings) -> float:
	return (settings.forest_effort if from_kind == FOREST else settings.pasture_effort) * (settings.mine_effort if into == MINE else settings.paddock_effort if into == PADDOCK else 1.0)


##Whether people who want to make this of it can start here, or join those who do. A field, mine or horse
##pasture nobody works can become one of the others. On protected land there can only be horse pasture, and not where a herd lives.
func can_become(into : int) -> bool:
	if is_protected and (into != PADDOCK or herd > 0):
		return false
	if kind in [FIELD, MINE, PADDOCK]:
		return workers == 0 and kind != into
	return kind in CLEARABLE and (workers == 0 or becoming == into)


func is_started(into : int) -> bool:
	return kind in CLEARABLE and becoming == into and (workers > 0 or cleared > 0.0)


##How much more than usual somebody working there produces.
static func quality(of_kind : int, settings : GameSettings) -> float:
	return settings.rich_boost if of_kind in RICH else settings.mid_boost if of_kind == MID_FIELD else 1.0
