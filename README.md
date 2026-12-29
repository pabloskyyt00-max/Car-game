# VÉRTICE

Simulador de conducción y carreras en 3D para el navegador. Esta es la versión compilada; se juega desde la página web del repositorio.

Necesita un navegador con WebGL 2, como Chrome. 153 coches, 7 circuitos, un mundo abierto de 59 km de carreteras con ciudad, peatones, túnel, puente y polígono industrial y 14 carreras de calle, 10 carreras ilegales con apuesta y policía, campeonatos, 35 copas por grupos de coches (monomarca, de una casa y por caballos), resistencia, eventos y pruebas de habilidad, rally de tierra, asfalto y nieve con copiloto, preparación de coches, modo carrera y equipos de hasta cuatro amigos, patrocinios, quedadas de coches, policía con persecuciones, encargos por la ciudad, subastas, pruebas de derrape, pista de aceleración con semáforo, torneos, nitro y banco de potencia, entrenamiento libre, modo foto, un desguace con coches rotos que cambian cada 5 minutos y un taller para restaurarlos pieza a pieza, un taller propio abierto al público con clientes, averías que diagnosticar, reseñas y mecánicos, cambio de motor (37 motores, de 2 cilindros a V12, que se montan en los coches donde caben), primavera, verano, otoño e invierno en el mundo abierto con seis retos cada semana, tabla mundial de tiempos, mercado entre jugadores, autoescuela con instructora, golpes que se ven en la chapa y los cristales, radio con cuatro emisoras y música original y multijugador con salas de hasta 8 personas. La primera carga descarga unos 46 MB; después, el mundo abierto (15 MB), cada circuito (5–18 MB), cada coche (1–3 MB), el taller (4 MB) y cada motor (0,5–5 MB) se descarga la primera vez que lo eliges. Tiene tres ediciones que se eligen dentro del juego: **Ultra** (los mejores gráficos), **Media** y **Baja** (para móviles y ordenadores flojos). Si va a tirones, elige la Baja en Ajustes › Gráficos. La partida se guarda en el propio navegador.

**A pie:** en el mundo abierto, con el coche parado, G para bajarte. Puedes andar, correr y saltar, hablar con la gente, aceptar retos y recados, hacer fotos por encargo y buscar coches olvidados bajo una lona.

**Radio:** T cambia de emisora mientras conduces. En Ajustes, Sonido se elige la de las carreras, que empieza apagada, y el volumen de la música de los menús.

**Vinilos:** en Garaje, Personalizar, Vinilos se decora el coche por capas de formas y letras, arrastrándolas sobre él, y el diseño se comparte con un enlace.

**Repeticiones:** cada carrera se puede volver a ver con cámaras de televisión, a cámara lenta y hacia atrás, y guardar.

**Multijugador:** crea una sala y pasa el enlace o el código. Los juegos se conectan directamente entre sí por WebRTC, así que quien esté en la sala puede ver tu dirección IP; [PeerJS](https://peerjs.com), un servicio gratuito ajeno al juego, solo hace las presentaciones. Si quien creó la sala se va, la sala se cierra.

En las salas se puede correr, entrenar, hacer tramos de rally o pasear, y nada de eso da ni quita dinero.

**Pasar la partida:** la partida se guarda en tu navegador. Para llevarla a otro dispositivo, abre el juego en los dos y entra en Ajustes, Partida, Pasar la partida: uno enseña un código y el otro lo escribe. Va directamente de un dispositivo a otro; PeerJS solo hace las presentaciones y no la ve.

**Cuenta en la nube:** en Ajustes, Partida, Cuenta en la nube se crea una clave. Con ella, la misma partida se guarda sola y aparece en todos tus dispositivos. No pide nombre, correo ni contraseña. El servidor (Cloudflare) guarda la partida, el tipo de dispositivo que la subió y la fecha; de la clave solo guarda una huella, así que si la pierdes nadie puede recuperarla. Desde el mismo sitio puedes borrar la cuenta y su partida.

**Tabla mundial de tiempos:** necesita la cuenta en la nube y es voluntaria: si te apuntas, tus mejores vueltas de contrarreloj y tus tramos sueltos se publican solos. Todo el mundo ve tu apodo, el coche, su aspecto, el tiempo y el recorrido de esa vuelta, que sirve de fantasma. Puedes borrar los tuyos desde el juego.

**Mercado entre jugadores:** necesita la cuenta en la nube. Se compra y se vende con créditos del juego, nunca con dinero real. Los demás ven tu apodo y el coche que vendes.

Qué guarda el servidor, durante cuánto tiempo y cómo borrarlo: [privacidad](https://pabloskyyt00-max.github.io/Car-game/privacidad.html).

**Equipos de rally:** necesitan la cuenta en la nube. El servidor guarda el nombre y los colores del equipo, el apodo de cada piloto, lo que ha puesto en la caja y sus tiempos de la semana. Los demás equipos ven el nombre, los colores y los tiempos; los apodos, solo tu equipo. Al dejar el equipo se borran tu ficha y tus tiempos de esa semana; al borrar la cuenta, todo lo tuyo.

**Mandos:** se puede jugar entero con mando, también los menús.

**Controles:** W/S acelerar y frenar · A/D girar · Espacio freno de mano · E/Q marchas · C cámara · N nitro · R volver a pista · M mapa (mundo abierto) · G bajar y subir del coche · T radio · H claxon · F modo foto · P pausa. En el taller: arrastrar para girar la vista, rueda o pellizco para acercarse, clic en una pieza para elegirla y mantener pulsado para aflojar o apretar.

## Créditos y licencias

- Geometría del Tarvos Seren GT, y neumáticos, discos y pinzas de los demás coches, derivados de **«Car Concept»**, de Eric Chadwick y Darmstadt Graphics Group GmbH para Khronos (glTF Sample Assets), licencia [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/), basado en un modelo CC0 de Unity Fan. Cambios: proporciones, logotipos eliminados, piezas reagrupadas, luces traseras, matrícula, escapes y materiales nuevos.
- Música de la radio y de los menús: original, compuesta y sintetizada para este juego.
- Voces del copiloto, la instructora, la radio, la policía y el subastador: SVOX Pico, de SVOX AG (Apache 2.0).
- Tipografía Inter, SIL OFL 1.1 (`LICENCIA_Inter.txt`).
- Letras de los vinilos: Racing Sans One, Black Ops One, Bebas Neue, Audiowide, Bungee, Pacifico, UnifrakturCook y Press Start 2P (SIL OFL 1.1) y Permanent Marker (Apache 2.0). Textos en `LICENCIAS_vinilos.txt`.
- [Godot Engine](https://godotengine.org/license) y Jolt Physics, licencia MIT.
- Marcas, modelos, circuitos y patrocinadores son ficticios.
