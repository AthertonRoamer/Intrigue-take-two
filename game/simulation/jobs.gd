class_name Jobs

enum {FARMER, MINER, MERCHANT}

const NONE : int = -1

const ALL : Array[int] = [FARMER, MINER, MERCHANT]
const NAMES : Array[String] = ["farmer", "miner", "merchant"]
const GOOD : Array[int] = [Goods.GRAIN, Goods.IRON, NONE] #what each job produces
const LAND : Array[int] = [Land.FIELD, Land.MINE, NONE] #where it is done


static func base_yield(job : int, settings : GameSettings) -> float:
	return settings.grain_yield if job == FARMER else settings.iron_yield


##How long new equipment lasts: seasons of work, or for a merchant's cart, regions crossed.
static func tool_life(job : int, settings : GameSettings) -> int:
	return settings.cart_regions if job == MERCHANT else settings.tool_seasons
