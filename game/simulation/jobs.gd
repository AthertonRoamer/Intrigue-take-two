class_name Jobs

enum {FARMER, MINER, MERCHANT}

const NONE : int = -1

const ALL : Array[int] = [FARMER, MINER, MERCHANT]
const NAMES : Array[String] = ["farmer", "miner", "merchant"]
const TOOLS : Array[String] = ["plow", "pick", "cart"]
const GOOD : Array[int] = [Goods.GRAIN, Goods.IRON, NONE] #what each job produces
const LAND : Array[Array] = [[Land.RICH_FIELD, Land.FIELD], [Land.RICH_MINE, Land.MINE], []] #the kinds it is done on, best first


static func base_yield(job : int, settings : GameSettings) -> float:
	return settings.grain_yield if job == FARMER else settings.iron_yield


##How long new equipment lasts: seasons of work, or for a merchant's cart, regions crossed.
static func tool_life(job : int, settings : GameSettings) -> int:
	return settings.cart_regions if job == MERCHANT else settings.tool_seasons


##Iron it takes to make equipment for a job.
static func iron_cost(job : int, settings : GameSettings) -> float:
	return settings.cart_iron if job == MERCHANT else settings.tool_iron
