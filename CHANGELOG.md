# Changelog

Todos los cambios notables de este proyecto se documentan en este archivo.

El formato sigue [Keep a Changelog](https://keepachangelog.com/es/1.0.0/).
Este proyecto adhiere a [Semantic Versioning](https://semver.org/lang/es/).

## [Unreleased]

### Añadido

- Parámetros `--suffix` y `--ext` para configurar el prefijo y extensión del archivo de página en el URL (default: `page_` y `svg`)
- Normalización del URL generalizada: detecta y elimina `/<suffix><N>.<ext>` del URL base si el usuario lo incluye por error
## [0.1.0] - 2026-04-06

### Añadido

- CLI (`--url`, `--start`, `--end`, `--output`, `--help`) con aliases cortos `-u/-s/-e/-o/-h`
- Descarga paralela de páginas SVG (hasta 5 conexiones simultáneas) con `req`
- Generación de PDF multi-página usando `chromic_pdf` (Chrome headless), sin necesidad de Ghostscript
- Saltos de página CSS (`page-break-after`) para mantener cada SVG en su propia página del PDF
- Nombre del PDF personalizable; genera timestamp automático si no se especifica (`book_YYYYMMDD_HHmmss.pdf`)
- Normalización del URL base: elimina `/page_N.svg` si el usuario lo incluye por error
- Indicador de progreso en consola durante la descarga
- El PDF se guarda en el directorio de trabajo actual (no en rutas del sistema)
- Validaciones de parámetros: URL requerido, `--end` requerido, `start ≤ end`
- Advertencia en stderr si alguna página falla sin abortar el proceso completo
