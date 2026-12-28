class_name Jobs

enum {FARMER, MINER, MERCHANT, SMITH, SOLDIER}

const NONE : int = -1

const ALL : Array[int] = [FARMER, MINER, MERCHANT, SMITH, SOLDIER]
const CIVIL : Array[int] = [FARMER, MINER, MERCHANT, SMITH] #those people work in for themselves, with equipment made from iron
const NAMES : Array[String] = ["farmer", "miner", "merchant", "smith", "soldier"]
const TOOLS : Array[String] = ["plow", "pick", "cart", "hammer", "war gear"]
const GOOD : Array[int] = [Goods.GRAIN, Goods.IRON, NONE, Goods.GEAR, NONE] #what each job produces
const LAND : Array[Array] = [[Land.RICH_FIELD, Land.FIELD], [Land.RICH_MINE, Land.MINE], [], [], []] #the kinds it is done on, best first


static func base_yield(job : int, settings : GameSettings) -> float:
	match job:
		FARMER:
			return settings.grain_yield
		MINER:
			return settings.iron_yield
	return settings.gear_yield


##How long new equipment lasts: seasons of work, for a merchant's cart regions crossed, and for war gear seasons as a soldier.
static func tool_life(job : int, settings : GameSettings) -> int:
	match job:
		MERCHANT:
			return settings.cart_regions
		SOLDIER:
			return settings.gear_seasons
	return settings.tool_seasons


##Iron it takes to make equipment for a civil job.
static func iron_cost(job : int, settings : GameSettings) -> float:
	return settings.cart_iron if job == MERCHANT else settings.tool_iron
