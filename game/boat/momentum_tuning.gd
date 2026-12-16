class_name MomentumTuning
extends RefCounted
## Réglages du mode élan, repris de la version Kotlin. Distances en demi-rails, temps en secondes.

var base_accel := 0.625 ## Poussée au premier instant.
var boost := 3.0 ## Multiplicateur de la poussée, atteint après `ramp_time` d'appui continu.
var ramp_time := 1.2
var max_speed := 0.75 ## Vitesse de pointe : deux fois celle de l'ancien jeu.
var drag := 5.0 ## Frottement sans appui : la vitesse est divisée par e en 1/drag seconde.
var centering := 8.0 ## Rappel vers le centre sans appui, par demi-rail d'écart. 0 : pas de retour.
var return_speed_ratio := 0.6 ## Vitesse maximale du retour, en fraction de `max_speed`.
var center_snap := 0.005 ## Écart sous lequel le bateau, presque arrêté, se cale au centre.
var counter_brake := 6.0 ## Multiplicateur de poussée à contresens.
var bounce := 0.35 ## Part de la vitesse rendue par le bord.
var input_threshold := 0.05 ## Axe ignoré en dessous (bruit du stick ou de la pose).
var stop_speed := 0.01
