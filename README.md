# VÉRTICE — simulación de conducción (PC, navegador, Android, iOS)

Juego nativo hecho con **Godot 4.8** (GDScript, Vulkan/Metal, Jolt Physics). El mismo proyecto genera las tres versiones.

## Estado: versión 0.27.0

| Fase | Contenido | Estado |
|---|---|---|
| 1 | Conducción, físicas, primer vehículo | Hecha |
| 2 | Circuitos: 7 trazados (permanente, técnico, alta velocidad, urbano, montaña, óvalo, resistencia) | Hecha |
| 3 | Carreras e IA (hasta 11 rivales, 4 niveles, contrarreloj con fantasma) | Hecha |
| 4 | Concesionario (filtros, ficha, comparador, prueba en pista, compra) y garaje (cambiar de coche, pintura, reparación, neumáticos, 3 reglajes guardados, venta) | Hecha |
| 5 | Dinero, premios, medallas, desafíos, logros, nivel y licencias | Hecha |
| 6 | Catálogo ampliado | Hecha: **153 coches**, cada uno con su carrocería, interior, ficha y físicas; 45 sonidos de motor |
| 8 | Mejoras mecánicas y personalización visual (pintura, acabado, vinilos, dorsal, llantas, alerón) | Hecha |
| 7 | Mundo abierto (comarca de Aldamar): tráfico, retos, mapa, navegador, viajes, peatones, túnel, puente, polígono industrial y 27 carreras por sus calles y carreteras | Hecha |
| 9 | Tipos de carrera: normal, eliminación, caza, por equipos, rey de la pista y contra el reloj, en eventos propios y en carrera rápida | Hecha |
| 7 | «Tráfico al límite»: tres tramos de autovía en hora punta, con puntos por pasar cerca, multiplicador y medallas | Hecha |
| 12 | Multijugador real: partida rápida, salas públicas y salas con código, carreras y paseo por el mundo abierto, hasta 8 personas | Hecha |
| 10 | Tres ediciones gráficas (Ultra, Media y Baja) que se eligen dentro del juego | Hecha |
| 9 | Competiciones: 10 campeonatos por puntos, 3 pruebas de resistencia con paradas obligatorias (los rivales también paran), 7 eventos especiales (eliminación, persecución, duelos, tormenta), evento del día y de la semana, y 12 pruebas de habilidad | Hecha |
| 9 | Copas por grupos de coches: 15 monomarca (todos con el mismo modelo), 12 de una casa y 8 por caballos | Hecha |
| 9 | Entrenamiento libre con cualquier coche, solo o contra rivales, sin gastar ni ganar nada | Hecha |
| 9 | Modo fotografía: cámara libre, filtros y guardado en la galería, en cualquier partida | Hecha |
| — | Rally: 15 tramos (30 con los inversos) de tierra, asfalto y nieve, copiloto con voz, preparación de coches propios, modo carrera, patrocinios y equipo de hasta 4 amigos | Hecha |
| 5 | Quedadas de coches en cinco sitios del mundo abierto, con temas que cambian: ficha de cada coche, capós que se abren, tratos con los dueños, concurso, piques de aceleración y voto entre amigos | Hecha |
| 5 | Policía en el mundo abierto: patrullas, multas, persecuciones de cinco niveles, controles y pinchos | Hecha |
| 5 | Carreras ilegales: diez rutas propias de noche y con tráfico, apuestas de 1.000 a 50.000 Cr, respeto por rangos, policía que a veces aparece, coche incautado y depósito municipal | Hecha |
| 5 | Encargos por la ciudad: repartos, viajeros, traslados de coches y capturas | Hecha |
| 6 | Subastas de coches con sala, público, subastador y rivales con su tope; también se vende en ellas | Hecha |
| 9 | Pruebas de derrape: nueve trazados con cadena, multiplicador, zonas pintadas y juez | Hecha |
| 9 | Aceleración: pista propia con semáforo, 201 y 402 metros, torneos por categorías de tiempo, reacción y salidas en rojo | Hecha |
| 8 | Nitro, neumáticos de aceleración, centralita programable, banco de potencia con gráfica y motores que se rompen si se fuerzan | Hecha |
| 6 | Taller propio como negocio: clientes con averías, revisiones, golpes y preparaciones, reseñas y fama, cuatro locales y mecánicos que trabajan mientras corres | Hecha |
| 8 | Editor de vinilos: hasta 60 capas de formas, letras y fundidos en los cinco lados del coche, que se colocan arrastrándolas sobre él; deshacer, simetría, 12 diseños de la casa, lista propia y enlace para compartirlos | Hecha |
| 7 | Repeticiones: cámaras de televisión con realización automática, cámara lenta, rebobinado, mejores momentos, seguir a cualquier coche, modo foto y guardarlas para verlas otro día | Hecha |
| — | Mandos: todo el juego, menús incluidos, con botones reasignables, zona muerta y vibración | Hecha |
| 8 | Cambio de motor: 37 motores (de 2 cilindros a V12, con V4, 5 en línea, bóxer y rotativo) que se montan en los coches donde caben | Hecha |
| — | Desguace y taller de restauración: coches rotos que se compran, se traen en grúa y se arreglan pieza a pieza | Hecha |
| 10 | Pasar la partida de un dispositivo a otro con un código (Ajustes, Partida), de PC a móvil o navegador y al revés | Hecha |
| 10 | Cuenta en la nube (Ajustes, Partida): la misma partida en todos los dispositivos, sin correo ni contraseña. El servidor está en `nube/` (Cloudflare Workers y D1) | Hecha |
| 10 | Entrar con Google en vez de escribir la clave, en todas las versiones. Se enciende al poner el identificador de cliente en la variable `GOOGLE` del servidor (`nube/wrangler.jsonc`) | Hecha, sin encender |
| 9 | Tabla mundial de tiempos por trazado, clase y suelo, con los fantasmas de los diez mejores | Hecha |
| 6 | Mercado entre jugadores: vender y comprar coches con créditos del juego | Hecha |
| 7 | Estaciones en el mundo abierto (la nieve cambia el agarre y hay neumáticos de invierno) y seis retos cada semana con un coche de premio | Hecha |
| 6 | 16 motos con modelo, piloto que se mueve, física y sonido propios | Hecha |
| 7 | Bajarse del coche y caminar: gente con la que hablar, retos, trueques y cosas que hacer a pie | Hecha |
| — | Autoescuela con lecciones y premio; música original y emisoras de radio | Hecha |
| — | Golpes que se ven: chapa hundida, cristales rotos y piezas que se sueltan | Hecha |

No hay botones ni menús de lo que aún no existe.

## Coches

| Coche | Tipo | Año | Tracción | Peso | Precio |
|---|---|---|---|---|---|
| Baiyan Dou | Kei | 2021 | RWD | 690 kg | 5.900 Cr |
| Hoshiro Mame 360 | Kei | 1970 | FWD | 475 kg | 6.800 Cr |
| Solenne Famille 2.0 | Monovolumen | 1999 | FWD | 1.470 kg | 6.900 Cr |
| Hoshiro Kumo 660 | Kei | 2020 | FWD | 790 kg | 7.400 Cr |
| Norrland Skog Turbo | Familiar | 1991 | RWD | 1.430 kg | 8.900 Cr |
| Solenne Colline | Clásico | 1962 | FWD | 640 kg | 8.900 Cr |
| Solenne Pico 1.2 | Utilitario | 2019 | FWD | 965 kg | 9.500 Cr |
| Tarvos Passero | Clásico | 1965 | RWD | 510 kg | 9.800 Cr |
| Solenne Mirabel | Clásico | 1958 | RWD | 650 kg | 11.800 Cr |
| Moravik Los 1600 | Todoterreno | 1977 | AWD | 1.150 kg | 11.900 Cr |
| Solenne Porter 2.0 | Furgoneta | 2018 | FWD | 1.720 kg | 12.800 Cr |
| Brennard Hackney FX | Servicio público | 1989 | RWD | 1.620 kg | 13.500 Cr |
| Norrland Trast 96 | Clásico | 1961 | FWD | 820 kg | 13.800 Cr |
| Solenne Rivage GTS | Compacto deportivo | 1986 | FWD | 850 kg | 14.200 Cr |
| Solenne Fourgon 1500 | Furgoneta | 1964 | FWD | 1.480 kg | 14.600 Cr |
| Brennard Imp 1300 S | Clásico | 1967 | FWD | 640 kg | 15.500 Cr |
| Rourke Dingo | Buggy | 1969 | RWD | 640 kg | 16.800 Cr |
| Solenne Midi 16S | Compacto deportivo | 1991 | FWD | 945 kg | 16.900 Cr |
| Arrizu Cierzo 1430 | Clásico | 1971 | RWD | 960 kg | 17.200 Cr |
| Dunmore Marshal Interceptor | Servicio público | 2005 | RWD | 1.880 kg | 17.900 Cr |
| Kessin 130 H | Compacto deportivo | 2007 | RWD | 1.450 kg | 19.800 Cr |
| Brennard Lark 1600 | Clásico | 1966 | RWD | 865 kg | 21.000 Cr |
| Kessin R30 Roadster | Roadster | 1999 | RWD | 1.290 kg | 21.500 Cr |
| Hoshiro Tabi 2.0T | Familiar | 1997 | AWD | 1.455 kg | 21.500 Cr |
| Hoshiro Koi | Kei | 1992 | RWD | 755 kg | 21.500 Cr |
| Hoshiro Daichi 34D | Todoterreno | 1984 | AWD | 1.780 kg | 23.500 Cr |
| Hoshiro Kaze 86 | Coupé deportivo | 1985 | RWD | 940 kg | 24.500 Cr |
| Norrland Vind Turbo | Clásico | 1978 | FWD | 1.190 kg | 24.800 Cr |
| Haneul Nari S | Compacto deportivo | 2022 | FWD | 1.190 kg | 25.800 Cr |
| Dunmore Arroyo CJ | Todoterreno | 1976 | AWD | 1.240 kg | 26.500 Cr |
| Hoshiro Aoi Roadster | Descapotable | 2019 | RWD | 1.035 kg | 26.500 Cr |
| Hoshiro Sori 24 | Coupé deportivo | 2022 | RWD | 1.270 kg | 27.500 Cr |
| Kessin 1800 K | Clásico | 1968 | RWD | 960 kg | 27.800 Cr |
| Dunmore Wayfarer 350 | Furgoneta | 1978 | RWD | 1.860 kg | 28.500 Cr |
| Tarvos Rondò TI | Clásico | 1965 | RWD | 1.000 kg | 29.500 Cr |
| Hoshiro Yama 4x4 | Pick-up | 2017 | AWD | 2.060 kg | 29.500 Cr |
| Brennard Moorland 90 | Todoterreno | 1983 | AWD | 1.700 kg | 31.000 Cr |
| Brennard Skiff 1700 | Ligero de circuito | 1968 | RWD | 540 kg | 31.500 Cr |
| Hoshiro Kanna RS | Compacto deportivo | 2021 | FWD | 1.380 kg | 32.000 Cr |
| Hoshiro Hayate Type S | Coupé deportivo | 1998 | FWD | 1.080 kg | 32.500 Cr |
| Norrland Vinter 1800 | Clásico | 1966 | RWD | 1.130 kg | 33.500 Cr |
| Hoshiro Sazanami Hybrid | Berlina | 2023 | FWD | 1.460 kg | 33.500 Cr |
| Brennard Dunlin 111 | Ligero de circuito | 1998 | RWD | 725 kg | 33.500 Cr |
| Hoshiro Tenzan R4 | Rally | 1999 | AWD | 1.370 kg | 36.000 Cr |
| Solenne Sirène 23 | Clásico | 1972 | FWD | 1.330 kg | 38.500 Cr |
| Solenne Éclair | Eléctrico | 2024 | FWD | 1.450 kg | 38.900 Cr |
| Dunmore Homestead Wagon | Clásico familiar | 1956 | RWD | 1.610 kg | 39.500 Cr |
| Rourke Drover SS | Pick-up deportiva | 2015 | RWD | 1.700 kg | 39.800 Cr |
| Solenne Athis | Berlina | 2021 | AWD | 1.810 kg | 41.800 Cr |
| Tarvos Conchiglia Spider | Clásico | 1966 | RWD | 940 kg | 43.500 Cr |
| Moravik 130 Rallye | Rally | 1979 | RWD | 820 kg | 44.000 Cr |
| Dunmore Palomino 289 | Clásico | 1965 | RWD | 1.320 kg | 44.500 Cr |
| Haneul Sanmaek 7 | SUV | 2021 | AWD | 1.990 kg | 44.900 Cr |
| Kessin Wanderer | Furgoneta | 1967 | RWD | 1.240 kg | 46.000 Cr |
| Haneul Baram EV | Eléctrico | 2022 | AWD | 2.100 kg | 46.500 Cr |
| Hoshiro Ryoma 240 | Clásico | 1971 | RWD | 1.060 kg | 46.500 Cr |
| Norrland Nord E | Eléctrico | 2023 | AWD | 2.130 kg | 46.500 Cr |
| Dunmore Stallard 5.0 | Muscle car | 2021 | RWD | 1.720 kg | 47.500 Cr |
| Arrizu Galerna ST | Familiar deportivo | 2021 | AWD | 1.560 kg | 47.500 Cr |
| Brennard Wisp | Track day | 2020 | RWD | 575 kg | 48.000 Cr |
| Hoshiro Kazoku Grand | Monovolumen | 2019 | FWD | 2.080 kg | 52.000 Cr |
| Hoshiro Shiden RT | Coupé deportivo | 1993 | RWD | 1.270 kg | 52.000 Cr |
| Haneul Taeyang GT | Gran turismo | 2019 | RWD | 1.780 kg | 52.500 Cr |
| Norrland Fjell 35 | SUV | 2021 | AWD | 2.180 kg | 54.000 Cr |
| Dunmore Bison 3500 | Pick-up | 2022 | AWD | 2.480 kg | 57.000 Cr |
| Dunmore Highboy V8 | Hot rod | 1932 | RWD | 1.020 kg | 58.000 Cr |
| Dunmore Rampart 427 | Muscle car | 1970 | RWD | 1.640 kg | 58.000 Cr |
| Baiyan Xing Max | Eléctrico | 2024 | AWD | 2.205 kg | 58.500 Cr |
| Kessin 340 C | Coupé deportivo | 2022 | RWD | 1.560 kg | 59.000 Cr |
| Brennard Fulmar 3000 | Clásico | 1959 | RWD | 1.130 kg | 62.000 Cr |
| Solenne Brise | Deportivo | 2021 | RWD | 1.115 kg | 64.000 Cr |
| Dunmore Eldora | Clásico | 1959 | RWD | 2.140 kg | 68.000 Cr |
| Arrizu Espiral | Eléctrico | 2024 | AWD | 1.820 kg | 69.500 Cr |
| Dunmore Current EV | Pick-up | 2023 | AWD | 2.980 kg | 72.000 Cr |
| Moravik Aero 603 | Clásico de lujo | 1962 | RWD | 1.470 kg | 74.000 Cr |
| Hoshiro Oni D-Spec | Drift | 1996 | RWD | 1.290 kg | 78.000 Cr |
| Kessin 540 S | Berlina | 2023 | RWD | 1.840 kg | 79.000 Cr |
| Dunmore Talon C8 | Deportivo | 2021 | RWD | 1.560 kg | 82.000 Cr |
| Tarvos Ponente Q | Berlina deportiva | 2017 | RWD | 1.580 kg | 82.500 Cr |
| Hoshiro Genbu 30T | Deportivo japonés | 1996 | RWD | 1.510 kg | 84.000 Cr |
| Tarvos Ghiro 4WD Evo | Homologación | 1992 | AWD | 1.300 kg | 86.000 Cr |
| Kessin Förster 55 | Todoterreno | 2009 | AWD | 2.550 kg | 86.000 Cr |
| Dunmore Marquee V | Berlina deportiva | 2017 | RWD | 1.870 kg | 86.500 Cr |
| Dunmore Mesa R | Pick-up | 2021 | AWD | 2.660 kg | 88.000 Cr |
| Kessin 450 Tourer | Familiar deportivo | 2021 | AWD | 1.820 kg | 88.000 Cr |
| Hoshiro Ronin R-S | Deportivo japonés | 1999 | AWD | 1.540 kg | 89.000 Cr |
| Solenne Ventoux 1600 | Rally | 1971 | RWD | 685 kg | 92.000 Cr |
| Rourke Monsoon 351 | Muscle car | 1972 | RWD | 1.520 kg | 96.000 Cr |
| Dunmore Cottonmouth V10 | Superdeportivo | 1996 | RWD | 1.530 kg | 96.000 Cr |
| Kessin 630 L | Clásico de lujo | 1969 | RWD | 1.780 kg | 98.000 Cr |
| Solenne Midi Turbo 2 | Rally | 1985 | RWD | 970 kg | 98.000 Cr |
| Dunmore Vandal Six-Pack | Muscle car | 1971 | RWD | 1.690 kg | 118.000 Cr |
| Edelhorn Firn GT | Gran turismo | 2005 | AWD | 2.320 kg | 118.000 Cr |
| Hoshiro Akatsuki | Superdeportivo | 1991 | RWD | 1.365 kg | 118.000 Cr |
| Arrizu Barqueta CM | Prototipo de montaña | 2016 | RWD | 485 kg | 118.000 Cr |
| Hoshiro Raijin | Gran turismo | 2020 | AWD | 1.740 kg | 122.000 Cr |
| Kessin K90 S | Deportivo | 2022 | RWD | 1.510 kg | 132.000 Cr |
| Kessin 25 Evo II | Homologación | 1990 | RWD | 1.300 kg | 132.000 Cr |
| Haneul Beonge TCR | Turismo de carreras | 2021 | FWD | 1.265 kg | 138.000 Cr |
| Kessin 560 R | Superberlina | 2022 | AWD | 1.950 kg | 142.000 Cr |
| Brennard Regis Super Touring | Turismo de carreras | 1996 | FWD | 975 kg | 145.000 Cr |
| Kessin X7 Performance | SUV deportivo | 2023 | AWD | 2.220 kg | 146.000 Cr |
| Brennard Braemar V8 | SUV de lujo | 2022 | AWD | 2.510 kg | 148.000 Cr |
| Kessin K64 | Clásico | 1964 | RWD | 1.080 kg | 148.000 Cr |
| Baiyan Shan 8 | Todoterreno | 2023 | AWD | 3.460 kg | 148.000 Cr |
| Brennard Kestrel GT | Gran turismo | 2022 | RWD | 1.610 kg | 154.000 Cr |
| Kessin Falke GT | Gran turismo | 2016 | RWD | 1.570 kg | 158.000 Cr |
| Kessin E1 Turbo | Eléctrico | 2024 | AWD | 2.290 kg | 158.000 Cr |
| Brennard Osprey 3.8 | Clásico | 1961 | RWD | 1.220 kg | 172.000 Cr |
| Norrland Rask WR | Rally | 2021 | AWD | 1.230 kg | 192.000 Cr |
| Hoshiro Kogarasu TA | Time attack | 2015 | AWD | 1.120 kg | 210.000 Cr |
| Tarvos Seren GT | Superdeportivo | 2024 | RWD | 1.435 kg | 214.000 Cr |
| Dunmore Nightjar 440 | Muscle car | 1970 | RWD | 1.730 kg | 215.000 Cr |
| Baiyan Ling 9 | Hiperdeportivo | 2024 | AWD | 2.475 kg | 236.000 Cr |
| Tarvos Montagna S | SUV deportivo | 2020 | AWD | 2.200 kg | 236.000 Cr |
| Tarvos Vento V10 | Superdeportivo | 2020 | AWD | 1.480 kg | 238.000 Cr |
| Dunmore Stocker | Stock car | 2022 | RWD | 1.480 kg | 245.000 Cr |
| Tarvos Serrano V12 | Gran turismo | 2023 | RWD | 1.660 kg | 265.000 Cr |
| Norrland Storm RX | Rallycross | 2022 | AWD | 1.210 kg | 268.000 Cr |
| Kessin 340 Tourenwagen | Turismo de carreras | 1994 | RWD | 1.020 kg | 310.000 Cr |
| Tarvos Ardea | Superdeportivo | 2023 | RWD | 1.470 kg | 318.000 Cr |
| Brennard Monarch V12 | Lujo | 2020 | RWD | 2.520 kg | 330.000 Cr |
| Rourke Monsoon Supercar | Turismo de carreras | 2018 | RWD | 1.410 kg | 375.000 Cr |
| Hoshiro Tsuru V10 | Superdeportivo | 2011 | RWD | 1.480 kg | 385.000 Cr |
| Tarvos Stella 300 | Clásico | 1963 | RWD | 980 kg | 395.000 Cr |
| Kessin K90 GT3 | GT3 | 2023 | RWD | 1.290 kg | 420.000 Cr |
| Kessin M35 | Superdeportivo | 1978 | RWD | 1.300 kg | 465.000 Cr |
| Tarvos Fiocina HF | Rally | 1974 | RWD | 960 kg | 545.000 Cr |
| Tarvos Rasoio 500 | Superdeportivo | 1985 | RWD | 1.490 kg | 595.000 Cr |
| Moravik Kolos 4×4 | Camión de raid | 2019 | AWD | 8.700 kg | 640.000 Cr |
| Kessin K55 Spyder | Clásico de carreras | 1955 | RWD | 550 kg | 690.000 Cr |
| Hoshiro Raiden GT | GT de carreras | 2023 | RWD | 1.020 kg | 720.000 Cr |
| Brennard Special R1 | Monoplaza clásico | 1937 | RWD | 720 kg | 780.000 Cr |
| Kessin K86 Allrad | Superdeportivo | 1987 | AWD | 1.450 kg | 890.000 Cr |
| Solenne Éole C | Prototipo | 1992 | RWD | 760 kg | 980.000 Cr |
| Arrizu Zafiro 28 | Clásico | 1953 | RWD | 1.060 kg | 980.000 Cr |
| Brennard Ashdown 4.0 | Clásico | 1964 | RWD | 1.500 kg | 1.050.000 Cr |
| Tarvos LMH-24 | Prototipo | 2024 | AWD | 1.040 kg | 1.150.000 Cr |
| Kessin 290 Schwinge | Clásico | 1955 | RWD | 1.300 kg | 1.150.000 Cr |
| Dunmore Oval One | Monoplaza | 2022 | RWD | 780 kg | 1.250.000 Cr |
| Tarvos Corvo 2 Litri | Clásico de carreras | 1967 | RWD | 740 kg | 1.350.000 Cr |
| Brennard Colossus 8 Litre | Clásico de preguerra | 1930 | RWD | 2.250 kg | 1.450.000 Cr |
| Tarvos Furia | Hiperdeportivo | 2024 | AWD | 1.390 kg | 1.480.000 Cr |
| Edelhorn Lawine S1 | Rally | 1985 | AWD | 1.090 kg | 1.650.000 Cr |
| Tarvos Levriero TT | Superdeportivo | 1987 | RWD | 1.100 kg | 1.680.000 Cr |
| Dunmore GT-7 Litre | Clásico de carreras | 1966 | RWD | 1.090 kg | 1.950.000 Cr |
| Brennard Gyr | Hiperdeportivo | 2023 | RWD | 1.395 kg | 2.350.000 Cr |
| Norrland Valkyr | Hiperdeportivo | 2023 | RWD | 1.420 kg | 2.950.000 Cr |
| Tarvos Monoposto 57 | Monoplaza clásico | 1957 | RWD | 630 kg | 5.400.000 Cr |
| Edelhorn Bergkönig 540 | Clásico de preguerra | 1936 | RWD | 2.280 kg | 6.400.000 Cr |
| Tarvos Barchetta 58 | Clásico de carreras | 1958 | RWD | 800 kg | 6.900.000 Cr |
| Brennard M12 LM | Hiperdeportivo | 1993 | RWD | 1.140 kg | 8.200.000 Cr |
| Brennard FB-24 | Monoplaza | 2024 | RWD | 798 kg | 9.800.000 Cr |

## Circuitos

| Circuito | Tipo | Longitud | Curvas | Desnivel |
|---|---|---|---|---|
| Circuito de Valdoria | Permanente | 4.69 km | 14 | 24 m |
| Circuito de Kurohane | Técnico | 3.10 km | 12 | 24 m |
| Autódromo de Montebravo | Alta velocidad | 5.44 km | 10 | 15 m |
| Urbano de Puerto Escarlata | Urbano | 2.64 km | 12 | 8 m |
| Puerto de Sierra Alta | Montaña | 5.14 km | 18 | 97 m |
| Óvalo del Desierto | Óvalo | 2.59 km | 2 | 0 m |
| Gran Circuito de las Landas | Resistencia | 7.42 km | 14 | 10 m |

Se generan con `tools/new_tracks.py` (trazado), `tools/build_track.py <id>` (geometría, colisión y objetos) y `tools/gen_circuits.py` (menú y rótulos). `tests/track_test.tscn` revisa la calzada con rayos.

## Mundo abierto

Comarca de Aldamar: 6,4 × 6,4 km y 59 km de carreteras (ciudad, polígono industrial, autovía de circunvalación con un túnel de 235 m, puerto de montaña, costa con un puente atirantado, pueblo y aeródromo).

- **Tráfico**: hasta 38 coches según el equipo y lo elegido. Respetan semáforos, distancias y glorietas, y se pueden golpear.
- **Peatones**: hasta 48 personas pasean, charlan, miran el móvil o abren el paraguas si llueve. Solo andan por aceras, plazas y paseos, y se apartan: un coche nunca llega a tocarlas.
- **Retos**: 12 radares, 5 tramos de velocidad media, 4 zonas de derrape y 8 rutas contra el reloj, con bronce, plata y oro. Además, 35 carteles para romper y carreteras por descubrir.
- **Carreras de calle**: 14 (circuitos urbanos, punto a punto, un duelo y un cuarto de milla; 5 de noche), con controles de paso, tráfico al que esquivar y tres niveles de rivales que se abren al ganar. Se empiezan parando en su círculo rojo o desde el mapa. En una sala en red no están disponibles.
- **Mapa** (tecla M, cruceta abajo o tocando el minimapa): fijar destino con navegador, viajar a 8 puntos y empezar rutas.
- La partida guarda dónde dejas el coche, sus daños y su desgaste.

Se genera con `tools/gen_world.py` y las carreras con `tools/gen_races.py`. `tests/street_test.tscn` corre todas las carreras con la IA. `tests/world_roads.tscn` revisa todas las carreteras con rayos y `tests/roam_test.tscn` conduce las rutas y vigila el tráfico.

## Multijugador

- Una persona crea una sala y las demás entran con su código de cinco letras o con el enlace de invitación. Navegador, PC y móvil juegan juntos, siempre que tengan la misma versión.
- **Carrera** (circuito, vueltas, clima, hora, choques, y cada uno su coche o todos el mismo prestado), **entrenamiento** en circuito con tabla de vueltas común, **tramo de rally** contra el crono con salidas escalonadas, o **paseo** por el mundo abierto, en el que se puede entrar y salir en cualquier momento.
- En las salas no hay dinero de por medio: ni premios, ni gastos, ni desgaste, ni experiencia. El coche del garaje vuelve como estaba.
- Los juegos se conectan entre sí por WebRTC. Quien crea la sala reparte los datos: si se va, la sala se cierra. Cada juego simula su propio coche y manda su estado 20 veces por segundo.
- Para encontrarse se usa el servidor público y gratuito de PeerJS (`core/net.gd`, `SERVER`). No es nuestro y no tiene garantías; se puede sustituir por un servidor propio con el mismo protocolo (paquete `peer` de npm).
- Algunas redes, sobre todo las de datos móviles, no permiten conexiones directas entre dos dispositivos. En ese caso la sala avisa de que no ha podido conectar.
- **Salas públicas y partida rápida** (`core/open_rooms.gd`, `nube/salas.js`): quien abre una sala puede ponerla en la lista para que entre cualquiera. «Partida rápida» prueba las que tengan sitio y, si no hay, abre una. Con dos o más dentro, la partida empieza sola a los 45 segundos. El servicio solo lleva el tablón; el anfitrión avisa cada 30 segundos y una sala sin avisos deja de verse a los 75.
- No hay chat. Antes de jugar con desconocidos se aceptan las normas y se explica qué se ve de ti. Se puede bloquear, denunciar y echar; a quien denuncian tres personas no se le deja abrir salas públicas durante un mes.

Las prestaciones que enseña el juego se miden en su propio banco de pruebas (`tests/bench.tscn`). La clase sale del tiempo de vuelta calculado para cada coche.

## Economía

- Se empieza con 25.000 Cr y ningún coche. Cualquiera se puede probar en pista antes de comprarlo; la prueba no da premios.
- Una carrera paga por vueltas, clase, posición, número de rivales y nivel de la IA. Los daños, el servicio en boxes y los neumáticos se pagan.
- El contrarreloj paga medallas (una vez por coche y estado de la pista) y récords mejorados.
- Siempre hay tres desafíos abiertos y 24 logros. Las licencias D a R abren las carreras de cada clase.
- La partida de la 0.3 se convierte sola: conserva el Tarvos Seren GT, los récords y las estadísticas.

## Rally

- **Tramos:** cinco rallies de tres tramos (Olivares y Robledal en tierra, Acantilados y Sarrán en asfalto, Korvanda en nieve), de 3,7 a 5,2 km, en los dos sentidos. Salen de `tools/build_stage.py`; `tests/stage_check.tscn` los revisa con rayos y `tests/rally_test.tscn` los corre.
- **Notas del copiloto** calculadas del propio trazado, con voz y tarjetas en pantalla. Adelanto y volumen ajustables.
- **Preparar tu coche:** jaula, suspensión, cubrecárter, freno de mano hidráulico, faros supletorios, faldillas, toma de techo, segunda rueda de repuesto y neumáticos de tierra, asfalto y nieve. Cada pieza cambia la física y se ve puesta. Sirven 62 de los 153 coches: `core/rally_kit.gd` tiene el reglamento.
- **Carrera de rally:** licencia, campeonatos por clases, inscripción, asistencia con minutos contados entre tramos, abandonos, general y podio. Se paga con los créditos del juego.
- **Equipo:** fundarlo cuesta 1.500.000 Cr y caben cuatro personas. Nombre, colores, caja común, mejoras para todos (mecánicos, inscripciones y recambios), sala propia y un rally semanal contra los demás equipos con coche prestado. Necesita la cuenta en la nube. Las reglas del servidor están en `nube/src.js`.

El dinero de cada jugador vive en su dispositivo, así que el servidor no puede impedir que alguien modifique su partida; solo rechaza tiempos imposibles.

## Patrocinios

Contratos con marcas inventadas: se elige el hueco de la carrocería, el anuncio se ve en el coche y paga al firmar, por cada salida y por cumplir un objetivo (ganar, subir al podio, no golpear, acabar o hacer tramos). Romper el contrato cuesta dinero. Los anuncios salen de `tools/gen_ads.py`.

## Desguace y taller

- **Desguace:** la oferta cambia cada 5 minutos. Cada coche sale de un sorteo propio: 13 historias (abandonado, inundado, golpe, vuelco, gripado, quemado, desvalijado…), con sus averías, piezas que faltan, óxido y abolladuras. Se puede regatear, girar la llave, encargar una inspección, reservar una hora y comprar piezas sueltas.
- **Traerlo:** grúa normal (tarda según la distancia), urgente, o conduciéndolo si arranca y es seguro.
- **Taller:** elevador, vano motor, bajos, banco de motor, interior y papeles. Cada coche tiene entre 89 y 120 piezas con estado propio, con su orden de desmontaje y sus tornillos. El motor sale con la grúa y se abre hasta el cigüeñal; hay 14 motores modelados (i2, i3, i4, i5, i6, h4, h6, V4, V6, V8, V10, V12, rotativo y eléctrico).
- **Cada pieza** se diagnostica, se repara o se cambia por una usada, nueva o de competición.
- **Chapa:** enderezar el chasis, lavar, quitar bollos, soldar, lijar, imprimar y pintar panel a panel, a mano; o pagar al chapista.
- **Final:** probarlo en pista tal como está, pasar la ITV y quedárselo en el garaje o venderlo en la subasta.
- El código está en `core/scrap.gd` (reglas), `workshop/` (piezas y escenas 3D) y `ui/yard_pages.gd`, `ui/shop_pages.gd`. Los modelos salen de `tools/gen_engines.py`, `tools/gen_shop.py`, `tools/gen_panels.py` y `tools/gen_zones.py`.

## Ejecutar

- **Windows**: abre `Vertice.exe` (64 bits, tarjeta con Vulkan o Direct3D 12). Windows avisará de «editor desconocido»: el ejecutable no está firmado.
- **Android** (7.0 o superior, 64 bits): instala `Vertice.apk` permitiendo orígenes desconocidos. Va firmado con clave de depuración; Google Play exige una clave propia y formato AAB.
- **iPhone / iPad** (iOS 15+): abre `Vertice.xcodeproj` en un Mac con Xcode, pon tu equipo de desarrollo en *Signing & Capabilities* (el proyecto trae `ABCDE12345` como relleno) y pulsa *Run*.
- **Desde el código**: abre `project.godot` con Godot 4.8. `tools/native_build.sh <carpeta de trabajo> <salida>` compila las tres versiones.

### En el navegador

`tools/web_build.sh <carpeta de trabajo>` deja en `dist/web/`:

- `pagina/`: el juego para un servidor web. La base (36 MB) se baja al entrar; cada coche, sonido de motor y circuito, la primera vez que hace falta.

Hace falta `fonttools` en Python. Usa WebGL 2 y un solo hilo: no hay oclusión ambiental, reflejos en pantalla, niebla volumétrica ni TAA,
solo proyectan luz los faros de los dos rivales más cercanos y dentro del coche el motor se atenúa en vez de filtrarse.
La partida se guarda en el navegador. Para llevarla a otro dispositivo: Ajustes, Partida, Pasar la partida.

## Controles

| Acción | Teclado | Mando |
|---|---|---|
| Acelerar / frenar | W / S o flechas | RT / LT |
| Girar | A / D o flechas | Stick izquierdo |
| Freno de mano | Espacio | B |
| Nitro | N o Tab | RB |
| Subir / bajar marcha | E / Q o Mayús / Ctrl | A / X |
| Cámara | C | Y |
| Mirar atrás | V | LB |
| Volver a la pista | R | Back / Select |
| Luces | L | Cruceta arriba |
| Mapa (mundo abierto) | M | Cruceta abajo |
| Modo foto | F | Cruceta derecha |
| Pausa | Esc o P | Start |

Teclas y botones se cambian en *Ajustes → Controles*. Los menús, el taller y el teclado en pantalla también se manejan con el mando.

En el móvil: volante virtual o inclinación, pedales progresivos, freno de mano, cambio manual, cámara, luces y pausa. En
*Ajustes → Controles* se cambian posición, tamaño, opacidad y sensibilidad.

## Estructura

- `vehicle/` física por rueda, motor, transmisión, neumáticos, daños, sonido y aspecto. Los datos de cada coche están en `data/vehicles/*.json`.
- `track/`, `data/tracks/` circuito; se genera con `tools/build_track.py`.
- `race/` cronometraje, reglas de carrera e inteligencia artificial.
- `world/` clima, mundo abierto, red de carreteras, tráfico y retos.
- `core/` partida, cámaras, ajustes, guardado, economía (`career.gd`) y red (`net.gd`, `signaling.gd`). `ui/` menús, HUD y controles táctiles.
- `tests/` pruebas automáticas. `tools/` generadores de coche, circuito, texturas y sonido (Python).

## Cambio de motor

- **Taller, pestaña Motor:** 37 motores de casas inventadas, cada uno con su curva de par, peso, tamaño, sonido, caja y precio.
- **Si cabe o no** se decide midiendo: el hueco sale de la carrocería de cada coche (largo, ancho y alto) y se compara con el motor. Hasta 5 cm de más se arreglan con chapa, que se paga; más, no cabe y se dice cuánto falta. Los eléctricos, los monoplazas y los prototipos no admiten otro motor.
- **Lo que cambia:** potencia, peso, reparto entre ejes, altura del centro de gravedad, dureza de la suspensión, embrague, marchas, desarrollo, sonido, índice del coche y lo que se ve al abrir el capó. La ficha compara antes y después; el 0-100 y la punta son calculados (error típico del 3 %).
- **Almacén:** el motor que sale se guarda con sus mejoras y sus daños, y se puede montar en otro coche o vender.
- Vale en carreras, copas (las monomarca exigen el de serie), mundo abierto, quedadas y multijugador.
- El código está en `core/engines.gd` (reglas), `ui/engine_pages.gd` y `vehicle/engine_demo.gd`; los datos, en `data/motores.json`, salen de `tools/gen_swaps.py`.

## Pruebas

```bash
godot --headless --fixed-fps 60 res://tests/physics_test.tscn
godot --headless --fixed-fps 60 res://tests/ui_test.tscn -- menus
godot --headless --fixed-fps 60 res://tests/ui_test.tscn -- partida     # también: compra
godot --headless --fixed-fps 60 res://tests/ui_test.tscn -- mundo
godot --headless --max-fps 60 res://tests/net_test.tscn -- rol=crea …         # una copia por jugador; ver la cabecera de tests/net_test.gd
godot --headless res://tests/economy_test.tscn
godot --headless res://tests/engine_test.tscn                               # motores: reglas; con «-- parte=0..3», todas las parejas
godot --headless --fixed-fps 60 res://tests/engine_drive.tscn -- fuertes=0/3      # motores: cada coche conducido con el más potente que le cabe
godot --headless res://tests/world_roads.tscn                               # con «-- flujo» mide la carga de losetas
godot --headless --fixed-fps 60 res://tests/roam_test.tscn -- prueba=trafico    # también: prueba=retos, prueba=rutas ruta=0,3
godot --headless --fixed-fps 60 res://tests/session_test.tscn -- crono      # también: boxes, teclado, adelantar, varios, salidas
godot --headless --max-fps 60 res://tests/photo_test.tscn -- modo=pista     # también: tramo, mundo
godot --headless --max-fps 60 res://tests/cloud_test.tscn -- paso=… comun=… nube=http://127.0.0.1:8788      # cuenta y equipos; ver la cabecera
godot --headless --fixed-fps 60 res://tests/ai_test.tscn -- 8 3 2 290       # coches, nivel, vueltas, segundos
```

Una compilación exportada se comprueba sola con `Vertice.exe -- --autoprueba`. Con `motor` detrás hace un cambio de motor entero y corre con él (solo si la partida está vacía).

## Licencias

- Geometría del Tarvos Seren GT, y neumáticos, discos y pinzas de los demás coches, derivados de **«Car Concept»**, de Eric Chadwick y Darmstadt Graphics Group GmbH para Khronos (glTF Sample Assets), licencia **CC BY 4.0** (https://creativecommons.org/licenses/by/4.0/), basado en un modelo CC0 de Unity Fan. Cambios: proporciones, logotipos eliminados, piezas reagrupadas, luces traseras, matrícula, escapes y materiales nuevos. Esta atribución es obligatoria si distribuyes el juego.
- Multijugador en PC y móvil: webrtc-native 1.1.0 (MIT) con libdatachannel, libjuice (MPL 2.0), usrsctp, libsrtp (BSD), Mbed TLS (Apache 2.0) y plog (MIT). Los textos están en `addons/webrtc/`.
- Música de la radio y de los menús: original, compuesta y sintetizada con `tools/musica/` para este juego.
- Voces del copiloto, la instructora, la radio, la emisora de la policía y el subastador sintetizadas con SVOX Pico, de SVOX AG (Apache 2.0).
- Letras de los vinilos: Racing Sans One, Black Ops One, Bebas Neue, Audiowide, Bungee, Pacifico, UnifrakturCook y Press Start 2P (SIL OFL 1.1) y Permanent Marker (Apache 2.0). Los textos completos están en `assets/fonts/vinilos/LICENCIAS.txt`.
- Tipografía Inter (SIL OFL 1.1). Godot Engine y Jolt Physics (MIT).
- Los demás coches son diseños originales, generados con `tools/cars/`.
- Marcas, modelos, circuitos y patrocinadores son ficticios. Antes de publicar comercialmente hay que comprobar que ninguno de los nombres esté registrado. Circuito, texturas y sonidos se generaron por código para este juego.
