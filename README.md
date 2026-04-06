# ScrappingBooks

CLI tool para descargar libros en formato SVG (página por página) y convertirlos en un único archivo PDF.

## Características

- **Descarga paralela** — hasta 5 páginas simultáneas usando [`req`](https://hex.pm/packages/req)
- **PDF multi-página** — renderizado con [`chromic_pdf`](https://hex.pm/packages/chromic_pdf) (Chrome headless), sin necesidad de Ghostscript
- **Sin dependencias externas** más allá de Chrome/Chromium
- **Nombre personalizable** del PDF, con timestamp automático como fallback
- **Normalización del URL** — acepta el URL base aunque incluya `/<suffix><N>.<ext>`
- **Indicador de progreso** durante la descarga

## Requisitos del sistema

| Herramienta | Versión mínima | Uso |
|-------------|----------------|-----|
| Elixir      | 1.19+          | Compilar el proyecto |
| Erlang/OTP  | requerido por Elixir | — |
| Chrome / Chromium | cualquier versión reciente | Renderizar SVG a PDF |

### Instalación de dependencias

**macOS**

```bash
brew install elixir
brew install --cask chromium
```

**Ubuntu / Debian**

```bash
# Elixir: seguir https://elixir-lang.org/install.html
apt-get install chromium-browser
```

**Verificar**

```bash
elixir --version
chromium --version   # o google-chrome --version
```

## Instalación

```bash
git clone https://github.com/Ciudad-Valles-Open-Source/scrapping_books.git
cd scrapping_books
mix deps.get
mix escript.build
```

Esto genera el binario `./scrapping_books` en la raíz del proyecto.

## Uso

```
./scrapping_books --url <URL_BASE> --end <N> [--start <N>] [--output <NOMBRE>] [--suffix <PREFIJO>] [--ext <EXTENSIÓN>]
```

### Parámetros

| Parámetro   | Alias | Descripción | Default |
|-------------|-------|-------------|---------|
| `--url`     | `-u`  | URL base del documento (sin `/page_N.svg`) | Requerido |
| `--end`     | `-e`  | Última página a descargar | Requerido |
| `--start`   | `-s`  | Primera página a descargar | `1` |
| `--output`  | `-o`  | Nombre del PDF resultante (sin extensión) | Timestamp |
| `--suffix`  | —     | Prefijo del nombre de página en el URL | `page_` |
| `--ext`     | —     | Extensión del archivo de página | `svg` |
| `--help`    | `-h`  | Muestra la información de uso | — |

### Ejemplos

```bash
# Descargar las primeras 10 páginas
./scrapping_books --url "https://example.com/doc/abc123" --end 10

# Páginas 5 a 20, guardado como mi_libro.pdf
./scrapping_books -u "https://example.com/doc/abc123" -s 5 -e 20 -o mi_libro

# Capturar solo una página
./scrapping_books --url "https://example.com/doc/abc123" --start 7 --end 7 -o pagina_7

# URL con prefijo y extensión personalizados (e.g. /pg1.svg → --suffix pg --ext svg)
./scrapping_books -u "https://example.com/doc/abc123" -e 20 --suffix "pg" --ext "svg"
```

> El PDF se guarda en el directorio desde donde se ejecuta el binario.

## Cómo funciona

1. **Descarga** — Las páginas SVG se obtienen en paralelo construyendo URLs con el patrón `<URL_BASE>/<suffix><N>.<ext>` (por defecto `page_N.svg`, configurable con `--suffix` y `--ext`).
2. **Conversión** — Los SVGs se embeben en un documento HTML único con saltos de página CSS (`page-break-after`) y Chrome los renderiza a PDF.
3. **Guardado** — El PDF resultante se escribe en `<nombre>.pdf` en el directorio de trabajo.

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

```
lib/
  scrapping_books.ex              # Módulo principal y orquestación
  scrapping_books/
    cli.ex                        # Entry point CLI: parseo de argumentos y validación
    downloader.ex                 # Descarga paralela de páginas SVG
    converter.ex                  # Conversión SVG → PDF con ChromicPDF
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
