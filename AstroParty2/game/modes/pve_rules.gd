extends RefCounted

const WAVES := 10
const WAVE_LIMIT := 90*60
const BREAK := 5*60
const BOSS_LIMIT := 180*60
const ENEMY_CAP := 12
const MINION_CAP := 4
const COST := {&"scout":1,&"chaser":2,&"turret":3}

static func budget(wave: int,count: int) -> int:
	return ceili((3+2*(wave-1))*(count+1)/2.0)

static func boss_hp(count: int) -> int:
	return 900+585*(count-1)

static func phase(hp: int,maximum: int) -> int:
	return 3 if hp*100<=maximum*35 else (2 if hp*100<=maximum*70 else 1)

static func result(status: StringName,reason: StringName) -> Dictionary:
	return {"status":status,"reason":reason,"winner":1 if status==&"win" else (2 if status==&"loss" else 0)}

static func survival(alive: bool,wave: int,left: int,enemies: int,elapsed: int) -> Variant:
	if not alive:
		return result(&"loss",&"wipe")
	if left==0 and enemies==0:
		return result(&"win",&"survived") if wave==WAVES else result(&"break",&"clear")
	if elapsed>=WAVE_LIMIT:
		return result(&"loss",&"timeout")
	return null

static func boss(alive: bool,hp: int,tick: int) -> Variant:
	if hp<=0:
		return result(&"win",&"boss_down") if alive else result(&"draw",&"mutual")
	if not alive or tick>=BOSS_LIMIT:
		return result(&"loss",&"wipe" if not alive else &"timeout")
	return null
