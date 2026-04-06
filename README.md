# ScrappingBooks

CLI tool para descargar libros en formato SVG (página por página) y convertirlos en un único archivo PDF.

## Características

- **Scraping automático** — extrae título, páginas y URL del SVG desde una página de issuu con [`floki`](https://hex.pm/packages/floki)
- **Descarga paralela** — hasta 5 páginas simultáneas usando [`req`](https://hex.pm/packages/req)
- **PDF multi-página** — renderizado con [`chromic_pdf`](https://hex.pm/packages/chromic_pdf) (Chrome headless), sin necesidad de Ghostscript
- **Sin dependencias externas** más allá de Chrome/Chromium
- **Nombre personalizable** del PDF, con título extraído o timestamp automático como fallback
- **Normalización del URL** — acepta el URL base aunque incluya `/<suffix><N>.<ext>`
- **Indicador de progreso** durante la descarga

## Requisitos del sistema

| Herramienta       | Versión mínima             | Uso                  |
|-------------------|----------------------------|----------------------|
| Elixir            | 1.19+                      | Compilar el proyecto |
| Erlang/OTP        | requerido por Elixir       |          —           |
| Chrome / Chromium | cualquier versión reciente | Renderizar SVG a PDF |

### Instalación de dependencias

#### macOS

```bash
brew install elixir
brew install --cask chromium
```

#### Ubuntu / Debian

```bash
# Elixir: seguir https://elixir-lang.org/install.html
apt-get install chromium-browser
```

#### Windows

1. Instalar Elixir siguiendo <https://elixir-lang.org/install.html#windows>
2. Instalar [Google Chrome](https://www.google.com/chrome/) o [Chromium](https://www.chromium.org/getting-involved/download-chromium/)

> Tip: Si Chrome no se detecta automáticamente, establece la variable de entorno `CHROME_EXECUTABLE` con la ruta al ejecutable.

#### Verificar

```bash
elixir --version
chromium --version   # o google-chrome --version  (en Windows: chrome.exe --version)
```

## Instalación

```bash
git clone https://github.com/Ciudad-Valles-Open-Source/scrapping_books.git
cd scrapping_books
mix deps.get
mix escript.build
```

Esto genera el binario `./scrapping_books` (en Windows: `scrapping_books.bat`) en la raíz del proyecto.

## Uso

El tool tiene **dos modos** de operación:

### Modo automático (scraping)

Extrae automáticamente el título, la cantidad de páginas y la URL del SVG desde una página de issuu:

```bash
./scrapping_books --scrape "https://book.site/user/docs/mi-documento"
```

El scraper busca en el HTML:

- **Título** — `<h1 data-testid="document-title">` o `<meta property="og:title">`
- **Páginas** — `<div data-testid="page-numbers">` o patrones `Page X of Y` / `"pageCount": N`
- **URL SVG** — `background-image` en `<section class="page">` o búsqueda regex en el HTML

### Modo manual

Especifica directamente la URL del SVG y el rango de páginas:

```bash
./scrapping_books --url <URL_BASE> --end <N> [--start <N>] [--output <NOMBRE>] [--suffix <PREFIJO>] [--ext <EXTENSIÓN>]
```

### Parámetros

| Parámetro   | Alias | Descripción                               | Default                 |
|-------------|-------|-------------------------------------------|-------------------------|
| `--scrape`  | —     | URL de issuu para scraping automático     | —                       |
| `--url`     | `-u`  | URL base del SVG (sin `/page_N.svg`)      | —                       |
| `--end`     | `-e`  | Última página a descargar                 | Requerido (modo manual) |
| `--start`   | `-s`  | Primera página a descargar                | `1`                     |
| `--output`  | `-o`  | Nombre del PDF resultante (sin extensión) | Título o timestamp      |
| `--suffix`  | —     | Prefijo del nombre de página en el URL    | `page_`                 |
| `--ext`     | —     | Extensión del archivo de página           | `svg`                   |
| `--help`    | `-h`  | Muestra la información de uso             | —                       |

> **Nota:** `--scrape` y `--url` son mutuamente excluyentes. Usa uno u otro.

### Ejemplos

```bash
# Scraping automático desde issuu
./scrapping_books --scrape "https://book.site/user/docs/mi-documento"

# Scraping con rango de páginas específico
./scrapping_books --scrape "https://book.site/user/docs/mi-documento" -s 5 -e 20

# Descargar las primeras 10 páginas (modo manual)
./scrapping_books --url "https://example.com/doc/abc123" --end 10

# Páginas 5 a 20, guardado como mi_libro.pdf
./scrapping_books -u "https://example.com/doc/abc123" -s 5 -e 20 -o mi_libro

# Capturar solo una página
./scrapping_books --url "https://example.com/doc/abc123" --start 7 --end 7 -o pagina_7

# URL con prefijo y extensión personalizados (e.g. /pg1.svg → --suffix pg --ext svg)
./scrapping_books -u "https://example.com/doc/abc123" -e 20 --suffix "pg" --ext "svg"
```

> Si no se especifica `--output`, el PDF se guarda en `tmp/pdfs/` del proyecto.
> Si se especifica `--output`, el PDF se guarda en el directorio de trabajo actual.

## Cómo funciona

1. **Descarga** — Las páginas SVG se obtienen en paralelo construyendo URLs con el patrón `<URL_BASE>/<suffix><N>.<ext>` (por defecto `page_N.svg`, configurable con `--suffix` y `--ext`).
2. **Conversión** — Los SVGs se embeben en un documento HTML único con saltos de página CSS (`page-break-after`) y Chrome los renderiza a PDF.
3. **Guardado** — El PDF resultante se escribe en `tmp/pdfs/<nombre>.pdf` (o en el directorio actual si se usa `--output`).

En modo `--scrape`, el paso previo es hacer scraping del HTML de issuu para extraer automáticamente el título, la cantidad de páginas y la URL base del SVG.

## Desarrollo

```bash
# Instalar dependencias
mix deps.get

# Ejecutar pruebas
mix test

# Compilar el binario CLI
mix escript.build
```

## Estructura del proyecto

```scrapping_books/
lib/
  scrapping_books.ex              # Módulo principal y orquestación
  scrapping_books/
    cli.ex                        # Entry point CLI: parseo de argumentos y validación
    downloader.ex                 # Descarga paralela de páginas SVG
    converter.ex                  # Conversión SVG → PDF con ChromicPDF
    scraper.ex                    # Scraping de páginas issuu (título, páginas, URL SVG)
test/
  scrapping_books_test.exs        # Pruebas unitarias
```

## Contribuir

1. Haz un fork del repositorio
2. Crea tu rama de feature: `git checkout -b feature/mi-feature`
3. Realiza tus cambios y añade tests si aplica
4. Abre un Pull Request describiendo el cambio

## Licencia

[MIT](LICENSE) © 2026 Ciudad Valles Open Source
