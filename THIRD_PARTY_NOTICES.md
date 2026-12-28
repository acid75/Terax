# Recursos y avisos de terceros

La licencia MIT de la raíz cubre el código original y la documentación propia de Terax. No sustituye las licencias ni los derechos de los componentes y recursos de terceros.

## Dependencias

Flutter y los paquetes identificados en `pubspec.yaml`/`pubspec.lock` conservan sus licencias. Las distribuciones Flutter incluyen su catálogo de avisos en `NOTICES.Z` dentro de `flutter_assets`. Los componentes y bibliotecas de las plataformas conservan los avisos de sus respectivos titulares.

El modo experimental de gestos utiliza `camera`/`camera_windows` (BSD-3-Clause), `hand_detection` 4.1.0 (Apache-2.0), y sus dependencias LiteRT y OpenCV. Los modelos MediaPipe de detección de palma, puntos de la mano y clasificación de gestos se incluyen mediante los assets del paquete `hand_detection`; no se presentan como modelos propios. Se conservan sus licencias en el catálogo de avisos de Flutter. Fuente y documentación: [hand_detection](https://pub.dev/packages/hand_detection/versions/4.1.0), [flutter_litert](https://pub.dev/packages/flutter_litert), [opencv_dart](https://pub.dev/packages/opencv_dart).

## Tipografía

- Figtree: SIL Open Font License 1.1. Texto completo: [Figtree-OFL.txt](assets/fonts/Figtree-OFL.txt).
- Geist Mono: SIL Open Font License 1.1. Texto completo: [GeistMono-OFL.txt](assets/fonts/GeistMono-OFL.txt).

## Audios suministrados para el proyecto

- `assets/audio/terax-departure-v6.mp3`: archivo original `soundreality-short-notification-619509.mp3`.
- `assets/audio/terax-arrival-v6.mp3`: archivo original `universfield-new-notification-033-480571.mp3`.

Son recursos aportados por el propietario del proyecto y se conservan sin modificaciones. No se presentan como composiciones propias ni se relicencian bajo MIT. La procedencia y los hashes están en [assets/audio/README.md](assets/audio/README.md); los derechos sobre las grabaciones permanecen con sus respectivos titulares. Este repositorio no concede permisos adicionales sobre estas piezas.

## Material de referencia visual

El paquete de diseño `design/terax-handoff/` fue suministrado para implementar la interfaz. Los recursos de referencia exportados del archivo comunitario de Figma se documentan en [assets/motion/README.md](assets/motion/README.md), que conserva el enlace de origen y los identificadores de las capas. Estos materiales de terceros quedan fuera de la concesión MIT del código. No se afirma que Terax sea propietario de los recursos originales ni que la publicación sustituya sus condiciones de uso.

## Marca y material promocional

La aplicación se llama Terax. La licencia del código no concede derechos de marca ni implica respaldo para versiones derivadas. El video promocional fue suministrado por el propietario del proyecto. Las capturas públicas se renderizan con datos de demostración y fondos de ejemplo creados para el repositorio.

## Runtime de Microsoft Visual C++ en el instalador Windows

El instalador incluye las DLL x64 del runtime redistribuible de Microsoft Visual C++ suministrado con Visual Studio. Son componentes de Microsoft, sujetos a sus condiciones de redistribución; no están cubiertos por la licencia MIT de Terax. Se incluyen de forma local junto al ejecutable, sin modificar el runtime del sistema.
