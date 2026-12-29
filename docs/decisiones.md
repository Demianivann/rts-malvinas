# Decisiones

Todo lo marcado como provisorio puede cambiar.

| Tema | Elección actual | Estado |
|---|---|---|
| Motor | Godot 4.8, GDScript, renderizador Compatibility | Provisorio: falta medir en celular |
| Cámara | Perspectiva elevada, sin rotación | Provisorio |
| Escala de batalla | Táctica: secciones y armas de apoyo | Provisorio |
| Mapa | Grilla de 48×72 celdas, no está a escala 1:1 | Provisorio |
| Economía | Suministros y combustible; refuerzos con tope de 3 | Provisorio: faltan personal y mando |
| Munición | Se repone desde depósito o camión | Provisorio |
| Construcción | Una sola posición defensiva genérica | Provisorio |
| Victoria | Tomar y sostener el objetivo, o resistir 15 min | Provisorio |
| Simulación | Paso fijo de 0,1 s, separada de la vista | Base para un futuro multijugador |

## Pendiente

- **Relieve real:** importar un modelo de elevación (p. ej. Copernicus GLO-30) y la costa
  de OpenStreetMap, con sus atribuciones.
- **Calidad gráfica:** la referencia es Defilade; lo actual son marcadores.
- **Repositorios a auditar** antes de reutilizar nada: Godot Open RTS y Terrain3D.
  Todavía no se copió código de terceros.
- **Rendimiento:** meta de 30 FPS en Android, sin medir.
- Multijugador, campaña y editor de escenarios.
