# Agarrar, sostener y soltar — 0.8.0

## Flujo visible

Activa **Gestos** en ambos equipos. Abre un archivo en Android o selecciónalo en Windows. Muestra la palma y cierra el puño: aparece una tarjeta **En tu mano** con miniatura, nombre y cancelación. La foto se atenúa suavemente y la tarjeta se convierte en el origen visual del envío.

Lo sostenido se conserva al retirar la mano y no cambia al abrir otra foto. Ya no hay una cuenta atrás de nueve segundos. Al mostrar el puño al receptor, la tarjeta cambia a **Listo para soltar** y recibe un brillo suave; abre la mano para comenzar la transferencia. Después continúan la salida por arriba, llegada por abajo, onda, sonido y progreso normales. Solo se confirma éxito después de verificar integridad.

El estilo usa los colores, tipografía, radios y duraciones de Terax. Las transiciones respetan movimiento reducido. Se comprobaron la tarjeta en 200 y 320 píxeles y el texto ampliado. Las diferencias frente al handoff original son intencionales: una tarjeta compacta de contenido sostenido en la barra lateral/biblioteca y en la vista previa, en lugar de la pantalla de laboratorio.

## El switch se conserva

**Gestos** se guarda como preferencia en el directorio de soporte de la app. Minimizar Windows, cambiar de app en Android o cerrar y volver a abrir Terax ya no guarda el switch como apagado. La cámara se pausa cuando la app queda oculta y se reanuda al regresar si la preferencia sigue activada. El permiso de cámara del sistema sigue siendo necesario.

El contenido sostenido permanece durante la sesión, incluso si se pausa la cámara. No se persiste como una cola después de terminar el proceso de Terax. Apagar el switch o cancelar la tarjeta descarta el gesto, sin borrar el archivo original.

## Coordinación

Se separa la preparación del archivo de su transferencia. El emisor congela la referencia al archivo, nombre, tamaño, miniatura y destino. Envía metadatos mediante mensajes cortos `prepare/status/cancel` a `/v1/air`, sobre el mismo HTTPS con el token y la huella fijada existentes. No se mantiene una petición de subida esperando la mano.

El receptor mantiene una reserva temporal asociada al identificador y equipo vinculado. La señal de apertura se produce únicamente en su reconocimiento local; ningún mensaje remoto ordena «soltar». El emisor comprueba el estado con consultas separadas y solo inicia el envío de bytes cuando el receptor ha autorizado esa reserva. La oferta de archivo incorpora `air: true` y el mismo identificador. El receptor exige coincidencia de identificador, nombre y tamaño y una apertura reciente antes de aceptar esa oferta.

La autorización de apertura dura 20 segundos para iniciar el envío. Los metadatos inactivos caducan en dos minutos; las consultas renuevan la preparación mientras está esperando. Si se pierde la conexión, la tarjeta local se mantiene y puede volver a anunciarse al regresar el receptor. Estas caducidades internas limpian reservas abandonadas; no imponen un reloj de nueve segundos al contenido sostenido.

Es una extensión opcional del protocolo de coordinación: se actualizan **ambos equipos**. No se cambian el transporte de bytes, la vinculación, las credenciales, BLE ni la verificación SHA-256. Las transferencias manuales permanecen automáticas aunque Gestos esté activado.

## Validación y límites

Pruebas de ida y vuelta sobre HTTPS local: conservar el contenido más de nueve segundos, retirar la mano, cambiar la selección sin cambiar el archivo, liberar la reserva con la apertura, recibir exactamente los bytes originales y cancelar sin subirlos. También se comprueban pausa/reanudación, preferencia persistente, rechazo de subidas de gesto sin reserva liberada y recepción manual habitual.

El reconocimiento y la captura no cambian en esta entrega: Windows continúa analizando capturas sucesivas, no vídeo continuo a 30 FPS. Las referencias de manos y las pruebas automáticas no sustituyen comprobar latencia y precisión con las cámaras físicas.
