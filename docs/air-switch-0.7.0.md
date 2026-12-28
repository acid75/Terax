# Gestos integrados — 0.7.0

El modo se activa con **Gestos en el aire** en la interfaz normal de ambos equipos. Ya no requiere elegir un rol ni entrar en la pantalla de laboratorio.

- **Android:** abre la foto o documento y activa **Gestos** en la cabecera de la vista previa. También hay un interruptor en la biblioteca.
- **Windows:** el interruptor está en el menú lateral. En **Enviar al teléfono**, selecciona un archivo para agarrarlo. En **Recibir**, queda esperando al teléfono.
- Cuando llega una oferta, se da prioridad al gesto de recepción: mostrar el puño y abrir la mano. Para enviar, se exige un archivo visible seleccionado y la secuencia de palma y puño.
- Los gestos usan el envío, las animaciones, sonidos, progreso e historial normales. La recepción solo confirma éxito después de verificar integridad.
- **Ver cámara** es opcional y usa la misma sesión, con puntos, conteo de dedos, selector de webcam y error de permisos. No abre una segunda cámara. Con el diálogo de comprobación abierto no se puede agarrar un archivo oculto detrás.

## Cámara y estado

El switch empieza apagado al iniciar la app. No se recuerda como permiso para abrir la cámara automáticamente en próximos arranques. Al activarlo se pide el permiso de cámara cuando corresponde; no se usa micrófono. La sesión continúa al pasar de biblioteca a vista previa o entre secciones de Terax.

Apagarlo, minimizar/ocultar Windows o mandar Android a segundo plano cierra la cámara y rechaza una oferta de gestos pendiente. Volver a la app requiere activarlo otra vez. Perder únicamente el foco de teclado en Windows no apaga la sesión.

Mientras esté activado, las ofertas de recepción esperan el gesto. Para recibir automáticamente mediante el flujo manual, apaga Gestos. No cambia el protocolo ni el transporte; ambos equipos necesitan tener Gestos activado para un envío con la mano.

## Integración y validación

`AirSession` coordina una cámara y una aprobación local de recepción. La biblioteca suministra el archivo que realmente está visible. No se agarra el último archivo de una vista cerrada, ni una carpeta, ni se cambia el destino durante la preparación. El modo no arranca envíos de la cola ni muestra éxito anticipado.

Cambios visuales intencionales frente al handoff original: interruptor y estado en la biblioteca/barra lateral; control compacto en la cabecera de vista previa Android. La pantalla de laboratorio deja de ser la entrada del producto. Se conservan los tokens de tema y el comportamiento de movimiento reducido.

Pruebas específicas de encendido/apagado, rechazo de ofertas al apagar, ausencia de envío sin archivo visible y un agarre por intento. Las pruebas de tamaños pequeños, texto ampliado, biblioteca y flujo normal siguen siendo necesarias. La validación con cámaras físicas queda a cargo de la prueba en el equipo del usuario.
