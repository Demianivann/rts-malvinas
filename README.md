# RTS Malvinas (nombre provisional)

Prototipo de estrategia en tiempo real sobre la Guerra de Malvinas de 1982, para Android y PC.
Primer escenario: **Darwin y Pradera del Ganso**. Hecho con **Godot 4.8**.

La costa es la real. El relieve, la vegetación y varios puntos del campo de batalla son
aproximados; los modelos se generan por código y los números de las unidades son valores de
juego, no datos históricos.

## Qué incluye

- Partida de un jugador contra la máquina, eligiendo defender (Argentina) o atacar (Reino Unido).
- Mapa estratégico con el archipiélago completo y sus lugares.
- Terreno 3D sobre la costa real, línea punteada de las órdenes, niebla de guerra, cobertura, supresión y antiaérea.
- Suministros y combustible: depósito, camión de abastecimiento y refuerzos.
- Posiciones defensivas que cava la infantería y granadas de humo.
- Sonido sintetizado y modo de gráficos bajos.
- Apoyo aéreo: Pucará o Harrier GR.3.

**Objetivo:** el atacante gana si toma Pradera del Ganso y la sostiene 30 segundos; el
defensor gana si resiste 15 minutos.

## Controles

| Acción | Celular | PC |
|---|---|---|
| Elegir una unidad | tocarla, o su tarjeta | clic |
| Elegir varias | botón *Recuadro* y arrastrar, o *Todos* | arrastrar |
| Mover o atacar | tocar terreno o enemigo | clic derecho |
| Mover la cámara | arrastrar, o tocar el minimapa | WASD, botón central |
| Zoom | dos dedos | rueda |
| Pausa / alto / cavar | botones | Espacio / H / T |

## Cómo probarlo

**En el celular:** en GitHub, pestaña *Actions* → última ejecución de *APK Android* →
descargar `rts-malvinas-apk`, descomprimir e instalar (hay que permitir apps de origen
desconocido). Sin una clave de firma propia, para instalar una versión nueva hay que
desinstalar la anterior.

**En PC:** abrir la carpeta con Godot 4.8 y apretar F5.

## Pruebas

```bash
godot --headless --path . --import
godot --headless --path . -s res://tests/correr.gd     # reglas del juego
godot --headless --path . -s res://tests/balance.gd    # 12 partidas máquina contra máquina
xvfb-run -a godot --path . -s res://tests/pantalla.gd -- /tmp   # toques, clics y capturas
```

## Carpetas

- `datos/` fichas de unidades, costa y coordenadas.
- `scripts/sim/` reglas, mapa e IA, sin nada visual.
- `scripts/view/` cámara, terreno, unidades, interfaz y controles.
- `docs/` decisiones provisorias y estado del catálogo histórico.

## Datos y atribuciones

- Costa: © colaboradores de [OpenStreetMap](https://www.openstreetmap.org/copyright), licencia
  ODbL, obtenida del paquete `@geo-maps/earth-lands-1m` 0.6.0 (datos de 2017). Se conservaron
  solo los contornos exteriores de las islas.
- Coordenadas de lugares: fuentes web secundarias, ver `datos/lugares.json`.
