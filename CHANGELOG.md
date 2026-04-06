# Changelog

Todos los cambios notables de este proyecto se documentan en este archivo.

El formato sigue [Keep a Changelog](https://keepachangelog.com/es/1.0.0/).
Este proyecto adhiere a [Semantic Versioning](https://semver.org/lang/es/).

## [0.1.1] - 2026-04-06

- Extracción de `pageCount` desde el RSC payload de Next.js App Router (`self.__next_f.push`)  
  — regex nuevo que captura `\"pageCount\":N` con comillas escapadas con backslash
- Derivación automática del URL base JPG desde el thumbnail del documento  
  (`image.isu.pub/{key}/jpg`) cuando no hay URL SVG disponible en el HTML estático
- `ScrappingBooks.Converter` ahora soporta páginas en formato binario (JPG/PNG):  
  las imágenes se embeben como data URI `base64` en el HTML antes de pasar a Chrome
- La CLI infiere automáticamente `ext_page = "jpg"` cuando el URL base termina en `/jpg`
- Dependencia `jason ~> 1.4` declarada de forma explícita (antes era transitiva)
- 2 tests nuevos para la extracción RSC y la derivación de URL JPG
- `chrome_args/2`: usa `--headless=new` explícito y `--virtual-time-budget=30000`
- Issuu y sitios similares ya **no requieren Chrome** para el modo `--scrape`:  
  título, `pageCount` y URL base se extraen completamente del HTML estático
- Reducción del tiempo de scraping de issuu: de > 120 s (timeout) a ~5 s
- Modo `--scrape` para scraping automático desde páginas de issuu: extrae título, cantidad de páginas y URL base del SVG
- Módulo `ScrappingBooks.Scraper` con múltiples estrategias de extracción (DOM + fallback regex)
- Dependencia `floki ~> 0.37` para parsing HTML
- Tests unitarios para el scraper con fixtures HTML
- Tests para `sanitize_filename/1` y `output_path/2`
- Si no se especifica `--output`, el PDF se guarda en `tmp/pdfs/` del proyecto en lugar del directorio actual
- Si se especifica `--output`, el PDF se guarda en el directorio de trabajo actual
- El nombre automático en modo scrape usa el título del documento (sanitizado) en lugar de un timestamp
- CLI refactorizado para soportar dos modos: `--scrape` (automático) y `--url` (manual)
- Parámetros `--scrape` y `--url` son mutuamente excluyentes
- `--end` es opcional en modo `--scrape` (se extrae automáticamente)

## [0.1.0] - 2026-04-06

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
