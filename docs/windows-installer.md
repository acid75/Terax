# Instalador Windows

Se genera con `tools/build-installer.ps1` y NSIS (probado con 3.13). No cambia el ejecutable ni el protocolo de Terax.

- Instalación por usuario en `%LOCALAPPDATA%\Programs\Terax`, sin elevación.
- Asistente en español, icono de Terax y acceso en Inicio. Escritorio opcional.
- Registro de versión y desinstalador en Aplicaciones instaladas (HKCU).
- Runtime x64 de Visual C++ incluido de forma local.
- Bloqueo por el mutex existente de Terax durante instalación y desinstalación. Se pide salir desde la bandeja, sin matar la app ni interrumpir transferencias.
- Instalación posterior sobre la misma ruta. Los datos de la app viven fuera de la carpeta de programa y se conservan.
- La desinstalación borra una lista explícita de archivos del paquete; las carpetas solo se eliminan si están vacías. No se usa borrado recursivo de datos del usuario.
- Sin firma Authenticode ni actualizador automático.

## Verificación

Prueba real en una carpeta aislada bajo `tmp/installer-smoke/Terax`:

1. Instalación silenciosa: salida 0, archivos completos, desinstalador, ruta registrada y acceso directo correcto.
2. Inicio del ejecutable instalado: proceso vivo.
3. Intento de reinstalar con Terax abierto: salida 2, sin cerrar la aplicación.
4. Desinstalación: salida 0, ejecutable, registro y accesos eliminados.
5. Archivo de usuario añadido al directorio de prueba: conservado.

La prueba no reemplaza validar SmartScreen o equipos con otra versión de Windows. No se modificó el paquete portátil publicado.
