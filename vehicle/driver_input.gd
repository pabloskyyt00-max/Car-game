class_name DriverInput
extends RefCounted
## Órdenes de un piloto. Las rellenan igual el jugador (teclado, mando, volante, pantalla táctil) y la IA.
var throttle := 0.0
var brake := 0.0
var steer := 0.0          ## -1 izquierda, +1 derecha
var handbrake := 0.0
var nitro := false
var shift_up := false     ## se consume al leerse
var shift_down := false
var analog_steer := false ## true con volante/inclinación: no se aplica filtrado de teclado
