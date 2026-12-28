# Terax 0.6.0 — prueba de gestos en el aire

## Probar en los dos equipos

Instala esta versión en Android y Windows y vincúlalos normalmente en la misma red local. El modo se abre desde **⋯ → Gestos en el aire · Prueba**.

1. En el **receptor**, elige **Soltar y recibir** y **Activar cámara**. La recepción general de Terax debe estar activada. Puedes elegir otra cámara si hay varias.
2. En el **emisor**, elige **Agarrar y enviar**. Selecciona un archivo o conserva la selección actual y activa la cámara.
3. Muestra la palma abierta al emisor y mantenla un momento; después cierra el puño. Cada posición debe ser estable durante al menos 350 ms y aparecer en dos o más lecturas. Se indica **Agarrado**.
4. Tienes **9 segundos** para mostrar el puño a la cámara del receptor y abrir la mano. El receptor debe ver ambas posiciones; abrir una mano de golpe sin mostrar el puño no acepta el archivo.
5. La apertura autoriza la oferta. Sale el archivo por arriba del emisor y aparece desde abajo del receptor, usando la onda y los sonidos existentes. El éxito se confirma después de verificar SHA-256.

Funciona en ambos sentidos. Prueba primero con una foto pequeña, una sola mano bien iluminada y la palma mirando a la cámara, a una distancia donde se vean todos los dedos. La vista de cámara y el texto de gesto permiten ajustar el encuadre. Se puede apagar la cámara, cancelar o preparar otro intento.

## Cómo funciona

- Reconocimiento local con `hand_detection` 4.1.0 y sus cuatro modelos incluidos. Sin descarga de modelos en ejecución ni API remota.
- Cámara frontal preferida en Android; primera cámara disponible en Windows si no hay frontal declarada. Selector de cámara cuando hay varias.
- Sin micrófono. Se procesan capturas de baja resolución en serie, sin acumular fotogramas. Windows `camera_windows` aún no ofrece streaming de imágenes, así que la prueba usa `takePicture` en ambas plataformas. Los JPEG temporales se eliminan tras cada inferencia; no se guardan videos ni se transmiten imágenes de cámara.
- Confianza mínima del clasificador: 0.75. Una mano por lectura; se toleran menos de 650 ms de indecisión al cerrar o abrir los dedos. Una pérdida prolongada o demora excesiva reinicia la secuencia. Una activación por intento.
- La cámara solo se activa con el botón y se cierra al salir, cambiar de rol o pasar a segundo plano. Tras volver se activa de nuevo explícitamente.
- No se sigue físicamente la mano entre cámaras: la oferta pendiente relaciona el agarre y la apertura.

## Integración

Se mantienen HTTPS, el token de autorización, la huella del certificado, vinculación y BLE. No hay nuevos endpoints ni cambios al formato de ofertas, archivos o credenciales. Se agrega una aprobación local opcional antes de responder a `/v1/offer` y antes de emitir `onOffered`/progreso. La respuesta usa el campo de texto existente para indicar que hubo aprobación por gesto; el emisor experimental exige esa confirmación. La transferencia manual mantiene el comportamiento habitual cuando este modo no está activo.

Mientras el receptor tiene una sesión de gestos abierta, las ofertas entrantes esperan su gesto. Apagar la cámara, cancelar, pausar recepción o agotar los 9 segundos rechaza la oferta. El cliente conserva su límite de respuesta de 12 segundos. Cancelar la oferta libera la sesión. No se envían bytes, sonidos de salida ni animaciones de llegada durante la espera. Cerrar el modo mientras se está enviando cancela el envío pendiente.

La pantalla usa los tokens existentes y áreas seguras; el efecto de agarre respeta movimiento reducido. Es una pantalla nueva de laboratorio, sin PNG equivalente en el handoff: se conserva la biblioteca y el diseño normal fuera de este modo. Durante la ruta experimental se desmonta la presentación normal para evitar duplicar la animación de transferencia en el overlay raíz.

## Alcance de validación

Validación automática: 171 pruebas aprobadas, análisis sin incidencias y una prueba adicional del runtime nativo que carga los cuatro modelos y comprueba que un fondo sin manos no activa detecciones. Se corrigió la carga de modelos usando sus buffers explícitos; no se modifica el paquete externo. Las pantallas se prueban a 412×892 y 1280×800, con la cámara inicialmente apagada.

Las pruebas cubren secuencias de gestos, ausencia de envío antes de aprobar, archivo verificado después de aprobar, rechazo de receptores sin modo de gestos, expiración, cancelación y pausa de recepción. No equivalen a medir precisión, latencia o iluminación con cámaras físicas. El entorno de compilación no expone una webcam: queda pendiente validar el reconocimiento con la cámara del usuario y el teléfono.

En Windows, si no abre la cámara, revisa **Configuración → Privacidad y seguridad → Cámara** y el acceso de aplicaciones de escritorio, o cierra otra aplicación que la esté usando. En Android, permite Cámara cuando se solicite. No requiere permiso de micrófono.
