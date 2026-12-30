# BackRoomsPixels

[Jugar en el navegador](https://deteco.github.io/BackRoomsPixels/)

Prototipo de terror en primera persona. El Nivel 0 conecta el cruce y sus tres pasillos con una sala de pilares, una zona de moqueta húmeda, una galería y una sala al fondo.

## Inicio y sonido

Desde el menú puedes entrar al Nivel 0 o abrir **Ajustes**. Los controles de volumen general, pasos y ambiente se guardan por separado de la partida. Usa **Probar seca** y **Probar húmeda** para ajustar el nivel de las pisadas antes de entrar. En partida, **Menú** o **P** abren el menú con la opción de continuar.

Las pisadas se sincronizan con la distancia recorrida durante cada desplazamiento. Cambian de textura al entrar en moqueta húmeda. La cruceta y los giros sobre el mismo sitio dejan oír el ambiente sin añadir pisadas.

## Mapa y controles táctiles

Juega en vertical. Toca un camino o la caja en el panel inferior. También puedes deslizar sobre la fila de caminos para resaltar una opción y confirmarla con un toque aparte. Usa la cruceta para mirar en cualquier dirección. Cuanto más lejos del centro mantengas el pulgar, más rápido gira la cámara. Al soltar se conserva la vista. También puedes arrastrar sobre la escena. Toca **Alejarse** para volver al cruce.

Toca **Mapa** junto a Equipo o en el minimapa. Usa **Cerrar mapa** para volver. Desde el mapa puedes cambiar la mano dominante. El juego guarda la mano elegida y sitúa la cruceta, Equipo, Mapa y Caja en ese lado. Las direcciones de los caminos conservan su orden.

Toca **Equipo** y elige la linterna, el sonido o el mapa. También puedes mantener pulsado **Equipo**, deslizar y soltar en una sección de la rueda. El centro cancela la selección.

El mapa registra las zonas exploradas. La primera escucha resta 15 puntos de cordura y abrir la caja resta 30. Entrar en una zona con la linterna apagada resta 20. Con la linterna encendida, el pasillo izquierdo resta 10. Por debajo del 50 % aparece una conexión falsa en ambas vistas.

## Jugar

Importa `project.godot` en Godot 4.7.2 y pulsa F5. Usa el renderizador Forward+ para ver la niebla volumétrica. La imagen se renderiza a 360 × 640, con altura adaptable.

| Control | Acción |
| --- | --- |
| Arrastrar con el botón izquierdo | Mirar alrededor |
| ← ↑ → | Recorrer el pasillo elegido |
| ↓ o Esc | Volver al cruce |
| Tab | Ampliar o cerrar el mapa. X o Esc también lo cierran |
| F | Encender o apagar la linterna |
| M | Activar o silenciar el sonido |
| E | Acercarse a la caja desde el cruce |
| 1 / 2 | Escuchar / abrir la caja |
| P | Abrir el menú de pausa |

La caja permanece abierta durante la partida. Recarga la página o reinicia la escena con F8 y F5 para repetir la decisión. La distribución del nivel está diseñada a mano.

## Exportar para la web

Con las plantillas de exportación de Godot 4.7.2 instaladas, genera el candidato local con el perfil **Web** desde la raíz del repositorio.

```sh
mkdir -p exports/web
godot --headless --editor --import
godot --headless --export-release Web exports/web/index.html
python3 -m http.server 3000 --bind 127.0.0.1 --directory exports/web
```

Abre `http://127.0.0.1:3000/` en un navegador con WebGL 2. El perfil incluye la pantalla de arranque en español y usa la misma imagen que el arranque nativo.

## Referencia visual

![Concepto de una decisión en el Nivel 0](art/nivel_0.png)
