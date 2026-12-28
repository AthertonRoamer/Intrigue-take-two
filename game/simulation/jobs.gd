class_name Jobs

enum {FARMER, MINER}

const ALL : Array[int] = [FARMER, MINER]
const NAMES : Array[String] = ["farmer", "miner"]
const GOOD : Array[int] = [Goods.GRAIN, Goods.IRON] #what each job produces
const LAND : Array[int] = [Land.FIELD, Land.MINE] #where it is done


static func base_yield(job : int, settings : GameSettings) -> float:
	return settings.grain_yield if job == FARMER else settings.iron_yield
