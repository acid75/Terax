# Reconocimiento de mano 0.6.2

La detección de mano y la clasificación de gestos son etapas distintas. Se reprodujo un caso con las imágenes públicas de referencia `fist.jpg` y `right_hands.jpg` de MediaPipe: el modelo encontraba los puntos de ambas manos abiertas, pero el clasificador devolvía `unknown` con puntuaciones de aproximadamente 0.52 y 0.60. La versión anterior descartaba esas manos.

Ahora se interpreta la geometría de los 21 puntos: ángulos de las articulaciones, rectitud de cada dedo y distancia de las puntas a la muñeca, normalizados por la palma. Los cuatro dedos principales deben coincidir como extendidos o flexionados; la posición del pulgar es libre. La lectura usa distancias y ángulos, por lo que tolera espejo, rotación y cambio de tamaño. Una mano demasiado de canto, puntos inválidos o una pose ambigua no activan un gesto. Se mantienen la confianza mínima de detección de mano, la exigencia de una sola mano y la secuencia temporal de agarre/apertura.

La vista muestra la imagen que acaba de ser analizada, con sus 21 puntos y conexiones superpuestos, el número de dedos leídos y el tiempo por imagen. No se superponen puntos atrasados sobre un fotograma nuevo. Las imágenes permanecen en memoria; se evita acumularlas en la caché de imágenes. El clasificador anterior queda visible como diagnóstico, pero ya no veta una palma geométricamente válida.

En Windows, perder el foco de teclado sin minimizar la ventana ya no bloquea el procesamiento del gesto. Minimizar u ocultar la aplicación sigue cerrando la cámara.

Pruebas de regresión con puntos extraídos de las referencias públicas, transformaciones de escala/rotación/espejo y datos inválidos. `test/fixtures/air_hand_landmarks.json` contiene únicamente las coordenadas inferidas y los enlaces de procedencia; no redistribuye las fotografías. La inferencia nativa de referencia confirmó puño y ambas manos abiertas. Esto no reemplaza la validación con la webcam del usuario ni demuestra precisión universal.
