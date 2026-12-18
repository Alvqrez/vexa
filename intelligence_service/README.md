# Servicio Vexa Intelligence

Un servicio pequeño en Python, que ejecutas en tu propio equipo, y que le da a
la app Vexa análisis de mercado y pronósticos **probabilísticos y evaluados**.
Corre aparte del teléfono, así que los modelos, los datos de mercado y
cualquier clave de proveedor quedan fuera del dispositivo.

> Todo lo que devuelve este servicio es informativo. Nunca hace operaciones, y
> la app nunca actúa por su cuenta a partir de sus resultados.

**¿Quieres usarlo con el APK release en tu teléfono?** Sigue la
[guía paso a paso](../docs/intelligence/GUIA_APK_RELEASE.md).

## Qué hace

| Endpoint | Para qué sirve |
|---|---|
| `GET /v1/health` | Indica si está activo, la fuente de datos y la versión del modelo. Sin autenticación. |
| `GET /v1/auth/check` | Confirma que el token es aceptado (`auth_required` indica si el servidor exige uno). No devuelve datos de mercado. Desde la versión 1.1.0. |
| `GET /v1/assets/{asset}/analysis?vs=` | Historial de precios e indicadores (SMA 20/50/200, EMA 12/26, RSI 14, MACD, volatilidad de 30 días, caída desde el máximo), tendencia y régimen de mercado. |
| `GET /v1/assets/{asset}/forecast?vs=&horizon_days=1\|7\|30` | P(precio más alto después de *h* días) con un intervalo de incertidumbre, la tasa base, una evaluación fuera de muestra, un backtest con costos y un veredicto. Cada pronóstico queda en el registro de predicciones. |
| `GET /v1/models/performance?asset=&vs=&horizon_days=` | Desempeño real de los pronósticos pasados según el registro, con un aviso si el modelo se degradó. |

El esquema completo está en
[docs/intelligence/API_CONTRACT.md](../docs/intelligence/API_CONTRACT.md).
El único activo disponible es `btc`. La moneda de cotización (`vs`) es
cualquiera que acepte CoinGecko, por ejemplo `mxn` o `usd`.

## Cómo se hacen los pronósticos, y por qué casi siempre dicen "sin ventaja"

- **Pregunta:** P(cierre[t+h] > cierre[t]).
- **Referencia:** la proporción de subidas en la ventana de entrenamiento. Un
  modelo solo vale la pena si supera esta referencia.
- **Modelo (`logit-v1`):** regresión logística L2 con 7 variables
  estandarizadas que solo miran al pasado (rendimientos de 1/5/20 días, RSI,
  histograma MACD relativo, distancia a la SMA50 y volatilidad de 20 días).
- **Evaluación:** walk-forward con ventana creciente, que empieza con 180 días
  de entrenamiento y avanza de 30 en 30. Las filas de entrenamiento cuya
  ventana de resultado alcanza el periodo de prueba se **eliminan**, para que
  no se filtren datos del futuro. Las métricas son el puntaje de Brier y la
  pérdida logarítmica, cada una comparada con la referencia. La ventaja es
  `1 − Brier_modelo / Brier_referencia`, y su intervalo del 90% sale de un
  bootstrap por bloques móviles.
- **Veredicto:**
  - `insufficient_data` (datos insuficientes): menos de 60 filas de prueba.
  - `evidence_of_skill` (evidencia de ventaja): el límite inferior del
    intervalo de la ventaja es mayor que 0.
  - `inconclusive` (no concluyente): la ventaja es positiva, pero el intervalo
    cruza el 0.
  - `no_skill` (sin ventaja): en cualquier otro caso.
- **Incertidumbre de la probabilidad de hoy:** banda entre los percentiles 10
  y 90 de un conjunto bootstrap de 50 modelos.
- **Backtest:** comprado o en efectivo, en periodos de *h* días que no se
  traslapan, con un cargo de `VEXA_INTEL_COST` (0.5% por defecto) en cada
  entrada **y** salida. Se compara con comprar y mantener en la misma ventana
  de prueba.
- **Registro:** cada pronóstico se guarda una vez por (activo, moneda,
  horizonte, modelo, día) y se resuelve cuando se conoce el resultado. Un
  conjunto se marca como `degraded` (degradado) cuando hay al menos 20
  pronósticos resueltos y el Brier real es más de 5% peor que la referencia.

En un activo tan líquido como BTC, espera `no_skill` o `inconclusive` la mayor
parte del tiempo. La app muestra ese veredicto de forma destacada en lugar de
ocultarlo. Un pronóstico sin ventaja demostrada se presenta como tal, no como
una señal.

## Ejecutarlo en tu computadora

Necesitas Python 3.11 o posterior. La primera vez:

```bash
cd intelligence_service
python -m venv .venv
source .venv/Scripts/activate     # Git Bash en Windows
pip install -r requirements.txt
```

Para activar el entorno en otras terminales:

| Terminal | Comando |
|---|---|
| Git Bash (Windows) | `source .venv/Scripts/activate` |
| PowerShell | `.venv\Scripts\Activate.ps1` |
| macOS / Linux | `source .venv/bin/activate` |

Si se activó bien, aparece `(.venv)` en la terminal. Para iniciar el servicio:

```bash
uvicorn vexa_intel.api:app --port 8000
```

En Windows también puedes encenderlo y apagarlo con doble clic en
`Vexa Intelligence.bat` (necesita el token de la guía, en `var/token.txt`).

Ojo: es `api:app`, con dos puntos. Para comprobar que responde, abre
<http://127.0.0.1:8000/v1/health>.

## Conectar la app

En **Invertir → Inteligencia → Conectar servicio**, escribe la dirección y, si
usas uno, el token. Toca **Guardar y probar conexión**. La app valida la
dirección, llama a `/v1/health` y `/v1/auth/check`, y guarda el token en el
almacenamiento seguro de Android.

La dirección depende de cómo ejecutes la app:

| Caso | Dirección |
|---|---|
| **APK release** | Solo `https://`. Ver la [guía](../docs/intelligence/GUIA_APK_RELEASE.md). |
| Debug en el teléfono, con `adb reverse tcp:8000 tcp:8000` | `http://127.0.0.1:8000` |
| Debug en el emulador de Android | `http://10.0.2.2:8000` |
| Debug en el teléfono, por tu Wi-Fi | `http://192.168.x.y:8000` (la IP de tu PC) |

Para el caso de la Wi-Fi, el servicio debe escuchar en toda la red, así que
usa un token:

```bash
VEXA_INTEL_TOKEN=cambia-esto uvicorn vexa_intel.api:app --host 0.0.0.0 --port 8000
```

`http://` sin cifrar solo se permite en compilaciones **debug**
(`android/app/src/debug/AndroidManifest.xml`), y solo para direcciones locales
o privadas. En release la app rechaza cualquier `http://`.

Como alternativa para desarrollo, puedes fijar los valores al compilar:

```bash
flutter run --dart-define=VEXA_INTELLIGENCE_URL=http://10.0.2.2:8000 \
            --dart-define=VEXA_INTELLIGENCE_TOKEN=cambia-esto
```

No lo hagas en un APK que vayas a compartir: el token quedaría dentro.

Si no hay una dirección configurada, la pantalla Inteligencia dice que el
servicio no está conectado. Nunca muestra números de relleno.

## Configuración (variables de entorno)

| Variable | Por defecto | Significado |
|---|---|---|
| `VEXA_INTEL_DATA_DIR` | `var` | Carpeta de `candles.sqlite` y `ledger.sqlite`. |
| `VEXA_INTEL_SOURCE` | `coingecko` | `coingecko` o `csv`. |
| `VEXA_INTEL_CSV_DIR` | `data` | Para la fuente `csv`: archivos `<activo>_<moneda>.csv` con columnas `date,close`. |
| `VEXA_INTEL_COINGECKO_KEY` | ninguno | Clave demo de CoinGecko, opcional. Solo se envía desde el servidor. |
| `VEXA_INTEL_TOKEN` | ninguno | Si se define, todos los endpoints excepto health exigen `Authorization: Bearer <token>`. |
| `VEXA_INTEL_COST` | `0.005` | Costo por operación (cada entrada y cada salida) en el backtest. |

### Límites de los datos de mercado

La API de CoinGecko sin clave permite unas 5 llamadas por minuto y entrega como
máximo 365 días de historial diario
([documentación](https://docs.coingecko.com/docs/keyless-public-api)). El
servicio guarda los precios en SQLite y los combina en cada actualización, así
que con el tiempo el historial supera los 365 días. Descarta el día UTC que aún
no cierra. Si la fuente no está disponible, entrega los datos guardados con un
`stale_warning`, y devuelve 503 cuando no tiene ningún dato.

## Pruebas

```bash
.venv/Scripts/python -m pytest -q
```

Las pruebas cubren:

- los indicadores, comparados con valores calculados a mano;
- la eliminación de filas, para que ningún resultado de entrenamiento alcance
  la ventana de prueba;
- las métricas y el cálculo de costos del backtest;
- el registro: que no duplique, que resuelva y que detecte la degradación;
- el contrato de la API, la autenticación y los casos de datos viejos o no
  disponibles;
- una prueba de regresión de que las conexiones SQLite se cierran.

### Respuestas de ejemplo para el cliente Flutter

`test/intelligence/intelligence_api_test.dart` interpreta respuestas reales de
este servicio. Regenéralas después de cualquier cambio en el esquema:

```bash
.venv/Scripts/python scripts/export_contract_fixtures.py
```

Los ejemplos usan una caminata aleatoria sintética, no datos de mercado.
