# Cámara de Windows — corrección 0.6.1

La versión anterior pedía `ResolutionPreset.low` (máximo 240 píxeles de altura en `camera_windows`). El backend Media Foundation devuelve error al buscar formatos si ninguno de los modos nativos de la webcam queda dentro de ese límite.

Ahora Windows intenta VGA, HD y por último la resolución nativa máxima, liberando cada intento fallido. Una denegación explícita de permisos se informa directamente. Android conserva su selección de resolución.

La vista previa aparece en cuanto abre la cámara, antes de cargar los modelos. Así un fallo del reconocimiento no oculta una cámara que sí abrió. El selector muestra el nombre real del dispositivo en Windows, para distinguir webcam USB, cámara virtual o infrarroja. Los errores conservan el código y detalle del controlador, y hay un botón para abrir los ajustes de privacidad de Cámara. La app no cambia esos ajustes automáticamente.

Se verifican los intentos de resolución, liberación, permisos y detalles de error mediante pruebas. El entorno no expone una webcam física, por lo que esta corrección requiere confirmación con el equipo del usuario. Es compatible con Android 0.6.0 experimental; no cambia el intercambio de archivos ni los gestos.
