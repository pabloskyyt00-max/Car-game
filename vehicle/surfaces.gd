class_name Surfaces
extends RefCounted
## Propiedades de cada superficie. El índice se guarda en el metadato "surface" del cuerpo estático.
enum { ASPHALT, KERB, GRASS, GRAVEL, RUNOFF, CONCRETE, DIRT, SNOW }
const NAMES := ["Asfalto", "Piano", "Hierba", "Grava", "Escapatoria", "Hormigón", "Tierra", "Nieve"]
const GRIP_DRY: PackedFloat64Array = [1.0, 0.93, 0.48, 0.42, 0.94, 0.95, 0.56, 0.17]
const GRIP_WET: PackedFloat64Array = [0.70, 0.52, 0.28, 0.36, 0.66, 0.66, 0.38, 0.15]
const ROLLING: PackedFloat64Array = [0.012, 0.014, 0.070, 0.17, 0.014, 0.013, 0.021, 0.028]   ## coef. de rodadura
const ROUGH: PackedFloat64Array = [0.0008, 0.006, 0.018, 0.022, 0.002, 0.002, 0.0075, 0.0045]     ## amplitud de baches (m)
## Lo suelto que está el piso: el neumático necesita resbalar más para agarrar, y pasado ese punto casi no pierde
const SOFT: PackedFloat64Array = [0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.75, 0.9]


static func grip(surface: int, wetness: float) -> float:
	return lerpf(GRIP_DRY[surface], GRIP_WET[surface], wetness)


## Agarre de una calzada para quien no lleva un neumático concreto (tráfico, policía)
static func road(wetness: float, snow: float) -> float:
	return lerpf(lerpf(1.0, GRIP_WET[ASPHALT], wetness), 0.36, snow)


static func loose(surface: int) -> bool:
	return surface == DIRT or surface == SNOW
