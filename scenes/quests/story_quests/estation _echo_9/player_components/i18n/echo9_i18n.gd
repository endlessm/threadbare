# Textos en español e inglés de Estación Echo 9.
#
# Cómo funciona: el juego busca cada línea de diálogo tal cual está escrita en los archivos .dialogue.
# - ES_TO_EN: líneas escritas en español -> su versión en inglés (se usa si el jugador elige English).
# - EN_TO_ES: líneas que siguen en inglés -> su versión en español (se usa si elige Español).
# Para agregar una línea nueva, copia el texto EXACTO del .dialogue y agrega su traducción aquí.
# Estas traducciones solo existen mientras se juega Estación Echo 9; no afectan a los demás juegos.
extends RefCounted

## Español -> inglés.
const ES_TO_EN: Dictionary = {
	"...Doctora Voss, la estación perdió contacto hace setenta y dos horas... No hay señales vitales.": "...Doctor Voss, the station lost contact seventy-two hours ago... There are no vital signs.",
	"Su tarea es restablecer los tres núcleos de energía biológica y reactivar la IA central.": "Your task is to restore the three bio-energy cores and reactivate the central AI.",
	"evite el contacto con los restos del personal.": "avoid contact with the remains of the staff.",
	"No están... estables.": "They are not... stable.",
	"...Siempre es peor cuando el silencio suena tan fuerte.": "...It's always worse when the silence sounds this loud.",
	"Punto de control alcanzado. Registrando datos biológicos de Elara.": "Checkpoint reached. Recording Elara's biological data.",
	"Bien. No pienso repetir ese último pasillo.": "Good. I'm not planning to repeat that last corridor.",
	"¡Lo tengo! El segundo núcleo está asegurado.": "Got it! The second core is secured.",
	"Señal del segundo núcleo confirmada. Restaurando energía a este sector.": "Second core signal confirmed. Restoring power to this sector.",
	"El camino hacia el segundo núcleo está plagado de movimiento. Pero nada aquí debería moverse.": "The path to the second core is teeming with movement. But nothing here should be moving.",
	"Advertencia: señales de calor corporal… múltiples.": "Warning: body heat signatures… multiple.",
	"Calor corporal… ¿en cadáveres?": "Body heat… in corpses?",
	"Ha llegado a la Cámara de Resonancia.": "You have reached the Resonance Chamber.",
	"Esta sala sincroniza las frecuencias sonoras que mantienen mi estado estable.": "This room synchronizes the sound frequencies that keep my state stable.",
	"La matriz de sonido ha colapsado. Las secuencias están completamente desfasadas.": "The sound matrix has collapsed. The sequences are completely out of phase.",
	"Frente a usted tiene seis paneles, cada uno asignado a una nota musical.": "In front of you are six panels, each assigned to a musical note.",
	"El núcleo de control le mostrará un patrón sonoro.": "The control core will show you a sound pattern.",
	"Complete todas las secuencias para restablecer mi equilibrio.": "Complete all the sequences to restore my balance.",
	"Matriz de resonancia estable.": "Resonance matrix stable.",
	"Núcleo de Energía Biológica... obtenido.": "Bio-Energy Core... obtained.",
	"El equilibrio se restablece.": "Balance is restored.",
	"Proceda al panel central, Doctora Voss, para el Reinicio del Núcleo.": "Proceed to the central panel, Doctor Voss, for the Core Reboot.",
	"Módulo de Resonancia... obtenido.": "Resonance Module... obtained.",
	"Acceso al sector de contención habilitado, Doctora Voss. Avance por los corredores.": "Containment sector access enabled, Doctor Voss. Advance through the corridors.",
	"Primera secuencia: amarillo, verde, azul.": "First sequence: yellow, green, blue.",
	"Compuerta sellada. Repite la clave de sonido para abrirla.": "Hatch sealed. Repeat the sound code to open it.",
	"Progreso guardado automáticamente. Si caes, volverás aquí.": "Progress saved automatically. If you fall, you will come back here.",
	"Registro de seguridad. Estación Echo 9.": "Security log. Echo 9 Station.",
	"El equipo científico dejó de responder. Algo recorre los pasillos.": "The science team stopped answering. Something is roaming the corridors.",
	"Lo que ves llega desde las cámaras de la nave. La señal está dañada.": "What you see comes from the ship's cameras. The signal is damaged.",
	"La doctora Elara Voss es la única que puede restaurarla.": "Doctor Elara Voss is the only one who can restore it.",
	"CONTROLES": "CONTROLS",
	"Moverse: WASD o flechas": "Move: WASD or arrow keys",
	"Correr: Shift": "Run: Shift",
	"Interactuar y avanzar diálogos: Espacio": "Interact and advance dialogue: Space",
	"Defenderte en el combate: Espacio": "Defend yourself in combat: Space",
	"Pausa: Esc o P": "Pause: Esc or P",
	"Espacio: continuar     Tab: saltar": "Space: continue     Tab: skip",
	"Pulsa Espacio para empezar": "Press Space to start",
	"PROGRESO GUARDADO": "PROGRESS SAVED",
	"Punto registrado. Detecto una criatura arriba y un guardia metálico abajo.": "Checkpoint saved. I detect a creature above and a metal guard below.",
	"Entonces espero a que se alejen. Sin prisas.": "Then I wait for them to move away. No rush.",
	"Progreso guardado. Hay dos criaturas dando vueltas, una arriba y otra abajo.": "Progress saved. Two creatures are circling, one above and one below.",
	"Giran sin parar... como si buscaran algo.": "They never stop circling... as if searching for something.",
	"Registro actualizado. Una criatura gira justo debajo de ti.": "Log updated. A creature is circling right below you.",
	"Al oeste veo pasillos largos. Tendré cuidado.": "I see long corridors to the west. I'll be careful.",
	"Datos guardados. Las criaturas se concentran al oeste.": "Data saved. The creatures are gathering to the west.",
	"Rodearé por el lado contrario al suyo.": "I'll go around the opposite side.",
	"Posición guardada. Más arriba patrulla un guardia metálico.": "Position saved. A metal guard patrols further up.",
	"Antes protegían la estación. Ahora me cazan.": "They used to protect the station. Now they hunt me.",
	"Guardado completo. Más abajo, un guardia sube y baja por su pasillo.": "Save complete. Further down, a guard walks up and down its corridor.",
	"Contaré sus pasos y cruzaré detrás de él.": "I'll count its steps and cross behind it.",
	"Punto registrado. Demasiado movimiento en esta zona.": "Checkpoint saved. There is too much movement in this area.",
	"Cruzaré cuando me den la espalda.": "I'll cross when their backs are turned.",
	"Progreso guardado. Tu ritmo cardíaco está muy alto, Elara.": "Progress saved. Your heart rate is very high, Elara.",
	"Puedo correr con Shift, pero no a ciegas.": "I can run with Shift, but not blindly.",
	"Registro listo. El pasillo del este sube hasta la compuerta del chip.": "Log ready. The eastern corridor leads up to the chip hatch.",
	"La clave de sonido... espero recordarla.": "The sound code... I hope I remember it.",
	"Punto registrado. Dos guardias metálicos vigilan Comunicaciones.": "Checkpoint saved. Two metal guards watch over Communications.",
	"Devolveré la voz a esta nave.": "I will give this ship its voice back.",
	"Guardado. Aquí está el sistema de la compuerta.": "Saved. The hatch system is right here.",
	"Escucharé la melodía con atención.": "I'll listen to the melody carefully.",
	"Hablar": "Talk",
	"Correr": "Run",
	"Interactuar": "Interact",
	"Defender": "Defend",
	"NIVEL 4 · NÚCLEO DE LA NAVE": "LEVEL 4 · SHIP CORE",
	"El reactor está apagado. Empieza por Comunicaciones, en el ala oeste.": "The reactor is off. Start with Communications, in the west wing.",
	"Evita a los guardias metálicos y abre la compuerta con la clave de sonido.": "Avoid the metal guards and open the hatch with the sound code.",
	"Módulo de sonido instalado. Las otras alas siguen selladas.": "Sound module installed. The other wings are still sealed.",
	"Arriba ronda una criatura y abajo un guardia metálico sube y baja. Espera tu momento.": "A creature prowls above and a metal guard walks up and down below. Wait for your moment.",
	"Dos criaturas dan vueltas, una arriba y otra abajo. Avanza cuando se alejen.": "Two creatures circle, one above and one below. Move when they drift away.",
	"Una criatura gira justo debajo. Hacia el oeste hay pasillos largos vigilados.": "A creature circles right below. Long guarded corridors lie to the west.",
	"Las criaturas giran al oeste, arriba y abajo. Rodea por el lado contrario al suyo.": "Creatures circle to the west, above and below. Go around the opposite side.",
	"Hay criaturas a ambos lados y, más arriba, un guardia metálico en el pasillo.": "Creatures on both sides and, further up, a metal guard in the corridor.",
	"Criaturas a izquierda y derecha. Más abajo, un guardia sube y baja por su pasillo.": "Creatures left and right. Further down, a guard walks up and down its corridor.",
	"Aquí todo son vueltas. Observa su recorrido y cruza cuando te den la espalda.": "It is all circles here. Watch their path and cross when their back is turned.",
	"Criaturas a ambos lados. Correr con Shift ayuda, pero no te lances a ciegas.": "Creatures on both sides. Running with Shift helps, but don't rush in blindly.",
	"El pasillo largo del este sube hasta la compuerta del chip. Ten lista la clave de sonido.": "The long eastern corridor leads up to the chip hatch. Have the sound code ready.",
	"NIVEL 1 · CÁMARA DE RESONANCIA": "LEVEL 1 · RESONANCE CHAMBER",
	"La radio está muda. El módulo de sonido sigue sellado tras un sistema de notas.": "The radio is silent. The sound module is still sealed behind a system of notes.",
	"Mira el cartel de pista y repite la secuencia tocando los objetos con Espacio.": "Read the hint sign and repeat the sequence by touching the objects with Space.",
	"NIVEL 2 · PASILLOS DE CONTENCIÓN": "LEVEL 2 · CONTAINMENT CORRIDORS",
	"Las criaturas patrullan los pasillos. Recupera el chip de control.": "The creatures patrol the corridors. Recover the control chip.",
	"No dejes que te vean. Shift: correr. Abre la compuerta con la clave de sonido.": "Don't let them see you. Shift: run. Open the hatch with the sound code.",
	"NIVEL 3 · LABORATORIO": "LEVEL 3 · LABORATORY",
	"Aquí se guardan las muestras, y las criaturas atacan.": "The samples are kept here, and the creatures attack.",
	"Espacio: devuelve la baba hacia los tubos de ensayo hasta llenarlos. Shift: correr.": "Space: send the slime back into the test tubes until they are full. Shift: run.",
	"ESTACIÓN ECHO 9": "ECHO 9 STATION",
	"CRÉDITOS": "CREDITS",
	"Continuar": "Continue",
	"Estación Echo 9": "Echo 9 Station",
	"Proyecto del curso Game Lab 5.0 — UTP": "Game Lab 5.0 course project — UTP",
	"Grupo 6 · Equipo 2": "Group 6 · Team 2",
	"Programación y diseño: [Bryan Jeesson Jesus Yman Gonzales , Freddy Gutierrez , Jhan Pierre Becerra , Maria de los Angeles Pasapera Hoyos , Milenka Gutarra Romani]": "Programming and design: [Bryan Jeesson Jesus Yman Gonzales , Freddy Gutierrez , Jhan Pierre Becerra , Maria de los Angeles Pasapera Hoyos , Milenka Gutarra Romani]",
	"Arte y personajes: [Milenka Gutarra Romani]": "Art and characters: [Milenka Gutarra Romani]",
	"Historia y diálogos: [Grupo 2  – ECHO-9]": "Story and dialogue: [Team 2  – ECHO-9]",
	"Basado en Threadbare — The Threadbare Authors (Endless Access)": "Based on Threadbare — The Threadbare Authors (Endless Access)",
	"Hecho con Godot Engine": "Made with Godot Engine",
	"Protocolo de preservación biológica... exitoso.": "Biological preservation protocol... successful.",
	"Cuerpo anfitrión activo.": "Host body active.",
	"La misión ha terminado... pero el proceso apenas comienza.": "The mission is over... but the process has only just begun.",
	"Entidad detectada. Origen: desconocido. Producción de biomasa activa.": "Entity detected. Origin: unknown. Biomass production active.",
	"Perfecto... alguien está cocinando dentro del sistema.": "Perfect... someone is cooking inside the system.",
	"¡Lo tengo! El primer núcleo está asegurado.": "Got it! The first core is secured.",
	"¡Lo tengo! El Tercer núcleo está asegurado.": "Got it! The third core is secured.",
	"Núcleo estabilizado. Restaurando energía a este sector.": "Core stabilized. Restoring power to this sector.",
}

## Inglés -> español (incluye textos de la interfaz que se ven dentro de tu juego).
const EN_TO_ES: Dictionary = {
	"This is a checkpoint that can be used to save player progress.": "Este es un punto de control que sirve para guardar el progreso del jugador.",
	"Thanks!": "¡Gracias!",
	"Select the CollectibleItem node and set \"Next Scene\" and \"Item > Type\" in the Inspector.": "Selecciona el nodo CollectibleItem y configura \"Next Scene\" e \"Item > Type\" en el Inspector.",
	"You're doin' great!": "¡Lo estás haciendo genial!",
	"This simple stealth scene includes guards and a collectible. Use the nodes in the Scene Tree to build a level.": "Esta escena de sigilo incluye guardias y un coleccionable. Usa los nodos del árbol de escena para construir un nivel.",
	"Notice the tile map is built with multiple layers. This makes it easier to make changes to the environment.": "Fíjate en que el mapa de tiles está hecho con varias capas. Así es más fácil modificar el entorno.",
	"Click a node, like \"Player\" or \"Guard1\" and modify their properties in the Inspector, or add new elements.": "Haz clic en un nodo, como \"Player\" o \"Guard1\", y modifica sus propiedades en el Inspector, o agrega elementos nuevos.",
	"Don't be afraid to think outside the box. (Oh, and remove or replace this text!)": "No tengas miedo de pensar fuera de lo común. (Ah, y elimina o reemplaza este texto).",
	"next >": "siguiente >",
	"First melody: yellow, green, blue.": "Primera melodía: amarillo, verde, azul.",
}

## Nombres de personajes (contexto "dialogue").
const NAMES_ES_TO_EN: Dictionary = {
	"IA": "AI",
	"Narrador": "Narrator",
}
const NAMES_EN_TO_ES: Dictionary = {
	"KnitWitch": "Tejedora",
}

## Pantalla de idioma y créditos. Cambia aquí los nombres del equipo.
const MENU: Dictionary = {
	"es": {
		"title": "ESTACIÓN ECHO 9",
		"choose": "Elige tu idioma",
		"credits_title": "CRÉDITOS",
		"continue": "Continuar",
		"credits": ["Estación Echo 9", "Proyecto del curso Game Lab 5.0 — UTP", "Grupo 6 · Equipo 2", "", "Programación y diseño: [Bryan Jeesson Jesus Yman Gonzales , Freddy Gutierrez , Jhan Pierre Becerra , Maria de los Angeles Pasapera Hoyos , Milenka Gutarra Romani]", "Arte y personajes: [Milenka Gutarra Romani]", "Historia y diálogos: [Grupo 2  – ECHO-9]", "", "Basado en Threadbare — The Threadbare Authors (Endless Access)", "Hecho con Godot Engine"],
	},
	"en": {
		"title": "ECHO 9 STATION",
		"choose": "Choose your language",
		"credits_title": "CREDITS",
		"continue": "Continue",
		"credits": ["Echo 9 Station", "Game Lab 5.0 course project — UTP", "Group 6 · Team 2", "", "Programming and design: [Bryan Jeesson Jesus Yman Gonzales , Freddy Gutierrez , Jhan Pierre Becerra , Maria de los Angeles Pasapera Hoyos , Milenka Gutarra Romani]", "Art and characters: [Milenka Gutarra Romani]", "Story and dialogue: [Team 2  – ECHO-9]", "", "Based on Threadbare — The Threadbare Authors (Endless Access)", "Made with Godot Engine"],
	},
}


## Crea las traducciones que se registran mientras se juega Estación Echo 9.
static func build_translations() -> Array[Translation]:
	var en := Translation.new()
	en.locale = "en"
	for key: String in ES_TO_EN:
		en.add_message(key, ES_TO_EN[key])
	for key: String in NAMES_ES_TO_EN:
		en.add_message(key, NAMES_ES_TO_EN[key], "dialogue")
	for key: String in EN_TO_ES:
		en.add_message(key, key)

	var es := Translation.new()
	es.locale = "es"
	# Las líneas que ya están en español se repiten tal cual, para que no caigan al inglés.
	for key: String in ES_TO_EN:
		es.add_message(key, key)
	for key: String in NAMES_ES_TO_EN:
		es.add_message(key, key, "dialogue")
	for key: String in EN_TO_ES:
		es.add_message(key, EN_TO_ES[key])
	for key: String in NAMES_EN_TO_ES:
		es.add_message(key, NAMES_EN_TO_ES[key], "dialogue")

	var result: Array[Translation] = [en, es]
	return result
