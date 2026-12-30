# BackRoomsPixels

[Jugar en el navegador](https://deteco.github.io/BackRoomsPixels/)

Prototipo de terror en primera persona. El Nivel 0 tiene doce zonas conectadas. Más allá de la sala del fondo aparecen pasillos repetidos, una sala invertida y un archivo con una fotografía que se puede recoger.

## Inicio y sonido

Desde el menú puedes entrar al Nivel 0 o abrir **Ajustes**. Los controles de volumen general, pasos y ambiente se guardan por separado de la partida. Usa **Probar seca** y **Probar húmeda** para ajustar el nivel de las pisadas antes de entrar. En partida, **Menú** o **P** abren el menú con la opción de continuar.

En **Ajustes → Imagen y control**, elige entre **VHS vintage**, **VHS moderno** y **Moderno nítido**. El estilo cambia en el momento y queda guardado.

**Movimiento reducido** desactiva el giro automático y el balanceo. Con el ajuste normal, la cámara anticipa la trayectoria. Arrastrar o usar la cruceta toma el control de la mirada de inmediato. Al dejar de moverla, vuelve suavemente al rumbo de marcha.

Las pisadas se sincronizan con la distancia recorrida durante cada desplazamiento. Cambian de textura al entrar en moqueta húmeda. La cruceta y los giros sobre el mismo sitio dejan oír el ambiente sin añadir pisadas.

## Mapa y controles táctiles

Juega en vertical. El primer toque o clic marca un camino, la caja o un objeto interactivo. Repite sobre el mismo objetivo para ejecutar la acción. Puedes desactivar la doble pulsación en **Imagen y control**. El menú, Equipo y Mapa se abren con un toque. Un deslizamiento sobre la fila resalta una opción y mantiene el gesto de confirmación elegido.

Usa la cruceta para mirar en cualquier dirección. Cuanto más lejos del centro mantengas el pulgar, más rápido gira la cámara. Al soltar se conserva la vista. También puedes arrastrar sobre la escena. **Alejarse** vuelve a la zona anterior.

Con doble toque, arrastra la vista y toca dos veces una abertura, la caja o la foto. El primer toque resalta brevemente el punto elegido. Abre **Acciones** para escuchar la caja, regresar o elegir un camino fuera de cuadro. En el cruce se puede apuntar al suelo del área central para hacer un desplazamiento corto. **Caminar**, **Correr** y **Sigilo** cambian la velocidad y la intensidad de las pisadas. **Parar** detiene el tramo y **Regresar** invierte el recorrido en curso. El minimapa sigue visible y muestra la mirada real. El cardiograma indica actividad temporal y el mapa ampliado conserva la cifra de cordura.

Toca **Mapa** junto a Equipo o en el minimapa. Usa **Cerrar mapa** para volver. Desde el mapa puedes cambiar la mano dominante. El juego guarda la mano elegida y sitúa Equipo, Mapa y Acciones en ese lado. En modo clásico también sitúa allí la cruceta. Las direcciones de los caminos conservan su orden.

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
| G | Recoger la fotografía en el archivo |
| R | Alternar caminar, correr y sigilo |
| Espacio | Detener o seguir durante un tramo |
| I | Mostrar u ocultar Acciones en modo doble toque |
| P | Abrir el menú de pausa |

La caja permanece abierta durante la partida. Recarga la página o reinicia la escena con F8 y F5 para repetir la decisión. La distribución del nivel está diseñada a mano.

## Exportar para la web

Con las plantillas de exportación de Godot 4.7.2 instaladas, genera el candidato local con el perfil **Web** desde la raíz del repositorio.

```sh
mkdir -p exports/web
godot --headless --editor --import
./web/exportar.sh
python3 -m http.server 3000 --bind 127.0.0.1 --directory exports/web
```

Abre `http://127.0.0.1:3000/` en un navegador con WebGL 2. El perfil incluye la pantalla de arranque en español y usa la misma imagen que el arranque nativo.

## Referencia visual

![Concepto de una decisión en el Nivel 0](art/nivel_0.png)
