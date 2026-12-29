class_name WheelState
extends RefCounted
## Estado dinámico de una rueda.
var idx := 0
var front := false
var side := 1.0           # -1 izquierda, +1 derecha
var anchor := Vector3.ZERO # punto superior del recorrido, en local
var omega := 0.0          # rad/s, positivo hacia delante
var angle := 0.0
var steer := 0.0
var compression := 0.0
var comp_prev := 0.0
var contact := false
var point := Vector3.ZERO
var normal := Vector3.UP
var load_n := 0.0         # N
var surface := 0
var vx := 0.0
var vy := 0.0
var kappa := 0.0
var alpha := 0.0
var fx := 0.0
var fy := 0.0
var slip := 0.0           # deslizamiento combinado normalizado (1 = pico de agarre)
var slide_v := 0.0        # m/s de deslizamiento
var temp := 70.0
var wear := 0.0           # 0 nuevo, 1 gastado
var damage := 0.0
var flat := false         # pinchada
var camber := 0.0         # empuje lateral por ir tumbada (solo motos), en unidades de deslizamiento
var abs_cut := 1.0
var k_spring := 0.0
var c_bump := 0.0
var c_rebound := 0.0
var preload_comp := 0.0
var grip := 1.0
var kp := 0.105           # deslizamientos a los que más agarra en el piso que pisa
var ap := 0.126
var mc := 1.45            # forma de la curva de agarre
var mb := 1.887
