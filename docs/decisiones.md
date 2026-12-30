# Decisiones

Todo lo marcado como provisorio puede cambiar.

| Tema | Elección actual | Estado |
|---|---|---|
| Motor | Godot 4.8, GDScript, renderizador Compatibility | Provisorio: falta medir en celular |
| Cámara | Perspectiva elevada, sin rotación | Provisorio |
| Escala de batalla | Táctica: secciones y armas de apoyo | Provisorio |
| Mapa estratégico | Archipiélago completo con la costa de OpenStreetMap | Base |
| Mapa de batalla | Recorte real del istmo, 48×72 celdas de 125 m | Provisorio |
| Tamaño de tropas | Figuras muy agrandadas respecto del mapa, para que se lean | Provisorio |
| Economía | Suministros y combustible; refuerzos con tope de 3 | Provisorio: faltan personal y mando |
| Munición | Se repone desde depósito o camión | Provisorio |
| Construcción | Una sola posición defensiva genérica | Provisorio |
| Victoria | Tomar y sostener el objetivo, o resistir 15 min | Provisorio |
| Simulación | Paso fijo de 0,1 s, separada de la vista | Base para un futuro multijugador |

## Pendiente

- **Relieve real:** falta un modelo de elevación (p. ej. Copernicus GLO-30). Hoy las lomas
  están puestas a mano.
- **Costa más fina:** la fuente actual tiene un punto cada ~660 m.
- **Sin coordenada documentada:** Boca House, Casa Burntside, Colina Darwin, el aeródromo,
  la traza del sendero y la línea de matorral están ubicados a ojo.
- **Calidad gráfica:** la referencia es Defilade; faltan modelos hechos por artistas.
- **Balance:** es frágil: cambios chicos de despliegue dan vuelta el resultado de la IA.
- **Repositorios a auditar** antes de reutilizar nada: Godot Open RTS y Terrain3D.
  Todavía no se copió código de terceros.
- **Rendimiento:** meta de 30 FPS en Android, sin medir.
- Multijugador, campaña y editor de escenarios.
