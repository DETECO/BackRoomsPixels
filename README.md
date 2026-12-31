# BackRoomsPixels

[Jugar en el navegador](https://deteco.github.io/BackRoomsPixels/)

Prototipo de terror en primera persona. El Nivel 0 tiene doce zonas conectadas. Más allá de la sala del fondo aparecen pasillos repetidos, una sala invertida y un archivo con una fotografía que se puede recoger.

## Inicio y sonido

Desde el menú puedes entrar al Nivel 0 o abrir **Ajustes**. Los controles de volumen general, pasos y ambiente se guardan por separado de la partida. Usa **Probar seca** y **Probar húmeda** para ajustar el nivel de las pisadas antes de entrar. En partida, **Menú** o **P** abren el menú con la opción de continuar.

En **Ajustes → Imagen y control**, elige entre **VHS vintage**, **VHS moderno** y **Moderno nítido**. El estilo cambia en el momento y queda guardado.

**Movimiento reducido** desactiva el giro automático y el balanceo. Con el ajuste normal, la cámara anticipa la trayectoria. Puedes arrastrar para tomar el control de la mirada. Al dejar de moverla, vuelve suavemente al rumbo de marcha.

Las pisadas se sincronizan con la distancia recorrida durante cada desplazamiento. Cambian de textura al entrar en moqueta húmeda. Girar en el sitio deja oír el ambiente sin añadir pisadas.

## Mapa y controles táctiles

Juega en vertical. **VHS vintage**, **VHS moderno** y **Moderno nítido** cambian la imagen y el HUD. El engranaje abre **Ajustes**.

- Con doble toque, arrastra para mirar. Toca una abertura, la caja o la foto para resaltarla y repite sobre el mismo objetivo. En el cruce, el suelo del área central permite un desplazamiento corto.
- Con el joystick virtual, mantén el pulgar y desplázalo en la dirección deseada. La distancia al centro regula la velocidad. En una partida generada puedes cruzar pasillos sin soltar el mando, mirar con otro dedo y detenerte al soltar. Mover el mando cancela la ruta guiada. El mapa original conserva los recorridos de **Acción** y el control de mirada durante los trayectos.
- **Acción** reúne las rutas y los objetos disponibles. En ambos modos puedes volver por el camino anterior o escuchar la caja desde este botón.
- **Sigilo**, **Caminar** y **Correr** ajustan velocidad y pisadas. **Parar** detiene un recorrido y **Regresar** invierte el tramo en curso. El indicador **Ruido** responde a pisadas y acciones del jugador. El cardiograma muestra actividad temporal junto al porcentaje de cordura.

Toca el minimapa para ampliarlo. Desde el mapa ampliado puedes cambiar de mano. El juego guarda la preferencia y refleja los controles inferiores.

Toca **Equipo** y elige la linterna, el sonido o el mapa. También puedes mantener pulsado **Equipo**, deslizar y soltar en una sección de la rueda. El centro cancela la selección.

El mapa registra las zonas exploradas. La primera escucha resta 15 puntos de cordura y abrir la caja resta 30. Entrar en una zona con la linterna apagada resta 20. Con la linterna encendida, el pasillo izquierdo resta 10. Por debajo del 50 % aparece una conexión falsa en ambas vistas.

## Jugar

Importa `project.godot` en Godot 4.7.2 y pulsa F5. Usa el renderizador Forward+ para ver la niebla volumétrica. La imagen se renderiza a 360 × 640, con altura adaptable.

| Control | Acción |
| --- | --- |
| Arrastrar con el botón izquierdo | Mirar alrededor |
| W / A / S / D | Movimiento continuo en mapas generados. La dirección se toma al iniciar el movimiento. |
| ← ↑ → | Recorrer el pasillo elegido |
| ↓ o Esc | Volver al cruce |
| Tab | Ampliar o cerrar el mapa. X o Esc también lo cierran |
| F | Encender o apagar la linterna |
| M | Activar o silenciar el sonido |
| E | Acercarse a la caja desde el cruce |
| 1 / 2 | Escuchar / abrir la caja |
| G | Recoger la fotografía en el archivo |
| R | Alternar caminar, correr y sigilo |
| Espacio | Cancelar el trayecto en mapas generados. Pausar o seguir en el original. |
| C / V / B | Caminar / correr / sigilo |
| I | Mostrar u ocultar Acción |
| O | Abrir Ajustes |
| P | Abrir el menú de pausa |

La caja permanece abierta durante la partida. Recarga la página o reinicia la escena con F8 y F5 para repetir la decisión. La distribución del nivel está diseñada a mano.

## Prototipo procedural de Nivel 0

Desde la web, pasa una semilla entera con `?semilla=42`. En Godot, arranca con `godot --path . -- --semilla=42`. El menú inicial y los controles son los habituales. Al omitir la semilla, se abre el mapa diseñado a mano.

**Nueva partida** crea un Nivel 0 con una semilla al azar. **Continuar partida guardada** recupera la última partida desde el almacenamiento local del dispositivo. El guardado registra la posición en la sala o el pasillo, la mirada y los caminos recorridos. Las semillas 42 y 117 conservan su distribución anterior. Las partidas abiertas directamente por URL tienen su propio recorrido y no alteran el guardado.

**Introducir código** inicia una partida reproducible. Por ejemplo, `BRP-01-6000-032C` abre la semilla 98 del generador 2 con compañero. El botón **Copiar** del menú de pausa comparte el inicio. Para recuperar decisiones, posición y descubrimientos, usa **Continuar partida guardada**. Si el navegador restringe el portapapeles, puedes copiar el texto manualmente. Iniciar por código requiere confirmar el reemplazo de cualquier guardado existente.

El formato BRP-01 codifica la semilla de 31 bits, la revisión del generador (1 o 2) y la presencia inicial del compañero, con un carácter de control para detectar errores de transcripción. Conserva el orden de generación de C2.1 para el plano, la humedad, las luces, los pilares, la salida y las posiciones reservadas. La semilla condiciona los posibles sucesos, pero las respuestas y el recorrido pueden cambiarlos. La identidad futura dispone de una semilla aparte. Los enlaces antiguos con `?semilla=` siguen siendo demostraciones sin guardado.

Cada semilla genera salas de distinto tamaño, pasillos reversibles y reservas de posición para futuras mecánicas. Usa **Acción** o doble toque en un umbral para viajar. Puedes explorar libremente con el joystick o WASD. El mapa muestra las salas visitadas y los pasillos recorridos. La puerta clara de una sala lejana permite salir del Nivel 0.

Comprueba la generación y la escena con `godot --headless --path . --script tests/b1_semillas.gd -- --semilla=42`. Para comprobar el mapa original, ejecuta la misma prueba con `--solo-escena` como único argumento de usuario.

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

### Caché del motor web

Para generar la versión optimizada usa `./web/exportar.sh` con Python 3. El paso final identifica JS, PCK y WASM mediante SHA-256 y comprueba que el precargador siga siendo compatible. Publica juntos los archivos de la misma exportación. Si cambia la plantilla de Godot y falla el proceso, descarta esa exportación.

En HTTPS o localhost, Cache Storage conserva solo el motor verificado. El navegador puede liberar esa copia. La partida sigue en el almacenamiento de Godot. Para comprobar una actualización en un perfil de prueba:

1. Abre el juego, inicia una partida y anota la semilla. Al volver a abrirlo, comprueba que no haya otra petición WASM y que Continuar recupere la semilla.
2. Cambia de exportación. Si solo cambia el paquete, debe reutilizarse el motor. Si cambia el WASM, comprueba que cambie su clave y se retire la anterior después de guardar la nueva.
3. Simula una respuesta WASM dañada en la caché del motor y comprueba que vuelva a descargarla. Bloquea la red para ese archivo sin copia válida, espera el error y restablece la red antes de pulsar Reintentar. Verifica también el arranque con Cache Storage bloqueado.
