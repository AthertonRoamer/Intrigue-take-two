class_name Jobs

enum {FARMER, MINER, MERCHANT, SMITH, SOLDIER, BUILDER, BREEDER, TEACHER}

const NONE : int = -1

const ALL : Array[int] = [FARMER, MINER, MERCHANT, SMITH, SOLDIER, BUILDER, BREEDER, TEACHER]
const CIVIL : Array[int] = [FARMER, MINER, MERCHANT, SMITH] #those people work in for themselves, with their own equipment
const NAMES : Array[String] = ["farmer", "miner", "merchant", "smith", "soldier", "builder", "breeder", "teacher"]
const TOOLS : Array[String] = ["plow", "pick", "cart", "hammer", "war gear", "", "", ""] #the others need none
const GOOD : Array[int] = [Goods.GRAIN, Goods.IRON, NONE, NONE, NONE, NONE, Goods.HORSE, NONE] #what each job produces (smiths make several, see Goods.FORGED)
const TOOL_GOOD : Array[int] = [Goods.PLOW, Goods.PICK, Goods.IRON, Goods.IRON, Goods.GEAR, NONE, NONE, NONE] #what their equipment is bought as
const LAND : Array[Array] = [[Land.RICH_FIELD, Land.MID_FIELD, Land.FIELD], [Land.RICH_MINE, Land.MINE], [], [], [], [], [Land.PADDOCK], []] #the kinds it is done on, best first


static func base_yield(job : int, settings : GameSettings) -> float:
	match job:
		FARMER:
			return settings.grain_yield
		MINER:
			return settings.iron_yield
		BREEDER:
			return settings.paddock_horses * settings.foals
	return settings.smith_yield


##How many can work at the same location point.
static func most_workers(job : int, settings : GameSettings) -> int:
	return settings.mine_workers if job == MINER else 1 if job == BREEDER else settings.field_workers


##How long new equipment lasts: seasons of work, for a merchant's cart regions crossed, and for war gear seasons as a soldier.
static func tool_life(job : int, settings : GameSettings) -> int:
	match job:
		MERCHANT:
			return settings.cart_regions
		SOLDIER:
			return settings.gear_seasons
	return settings.tool_seasons


##Units of its good that new equipment takes. Merchants and smiths make their own from iron, others buy it ready.
static func tool_units(job : int, settings : GameSettings) -> float:
	match job:
		MERCHANT:
			return settings.cart_iron
		SMITH:
			return settings.tool_iron
	return 1.0
