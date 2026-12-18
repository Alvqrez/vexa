# Usar Vexa Intelligence con el APK release

El APK release solo acepta direcciones `https://`. Esta guía usa **Tailscale**
para dar a tu PC una dirección HTTPS privada: solo la ven los dispositivos de
tu red de Tailscale, y no abres puertos en tu router.

```
Teléfono (Vexa) ──HTTPS por Tailscale──▶ Tu PC ──▶ uvicorn en 127.0.0.1:8000
```

Los comandos son para **Git Bash en Windows**.

## Una sola vez

### 1. Conecta Tailscale en los dos dispositivos

Inicia sesión **con la misma cuenta** en la PC y en el teléfono. En la PC:

```bash
tailscale status
```

Deben aparecer los dos. Si dice que no has iniciado sesión, abre Tailscale
desde la barra de tareas. Si Git Bash no encuentra el comando, usa
`"/c/Program Files/Tailscale/tailscale.exe"` en lugar de `tailscale`.

### 2. Prepara Python

```bash
cd ~/Documents/Proyectos/Vexa/vexa_finance/intelligence_service
python -m venv .venv
source .venv/Scripts/activate
pip install -r requirements.txt
```

Debe aparecer `(.venv)` en la terminal. Si no aparece, faltó `source`.

### 3. Crea tu token

```bash
mkdir -p var
python -c "import secrets; print(secrets.token_urlsafe(32), end='')" > var/token.txt
cat var/token.txt
```

Es la contraseña entre la app y el servicio. Git ignora la carpeta `var/`, así
que no se sube al repositorio. No lo compartas.

### 4. Publica el servicio en tu red de Tailscale

```bash
tailscale serve --bg 8000
```

La primera vez puede mostrar un enlace para activar HTTPS en tu cuenta. Ábrelo,
acepta y repite el comando. Al terminar verás tu dirección, parecida a esta:

```
https://tu-pc.tu-red.ts.net
```

Puedes volver a verla con `tailscale serve status`. La configuración se
conserva aunque reinicies la PC.

- Usa `serve`, **no** `funnel`: `funnel` lo publica en todo internet.
- Al activar HTTPS, el nombre de tu PC y el de tu red quedan en un registro
  público de certificados. El servicio sigue siendo privado, pero si el nombre
  de tu PC dice algo personal, cámbialo antes en Tailscale.

## Cada vez que lo uses

### 5. Inicia el servicio

**Con doble clic:** abre `intelligence_service/Vexa Intelligence.bat`. Si el
servicio está apagado, lo enciende; si está encendido, lo apaga. La ventana te
dice cuál de las dos hizo, y puedes cerrarla: el servicio sigue en segundo
plano. También revisa Tailscale y, si hace falta, vuelve a publicar la
dirección del paso 4. Si algo falla, el registro está en `var/servicio.log`.

**Con comandos:**

```bash
cd ~/Documents/Proyectos/Vexa/vexa_finance/intelligence_service
source .venv/Scripts/activate
VEXA_INTEL_TOKEN="$(cat var/token.txt)" uvicorn vexa_intel.api:app --port 8000
```

Con comandos, deja esa terminal abierta. No hace falta `--host 0.0.0.0`: Tailscale se conecta
desde tu misma PC.

### 6. Comprueba antes de ir a la app

En el **navegador del teléfono**, con Tailscale encendido, abre:

```
https://tu-pc.tu-red.ts.net/v1/health
```

Debe mostrar `"status":"ok"`. Si no abre aquí, tampoco funcionará en la app.

## Conecta la app (una sola vez)

1. Abre **Invertir → Inteligencia → Conectar servicio**.
2. En **Dirección**, escribe `https://tu-pc.tu-red.ts.net`, sin `:8000` y sin
   `/v1/health`.
3. En **Token**, pega el contenido de `var/token.txt`.
4. Toca **Guardar y probar conexión**. Debe decir **Conectado**.

## Si algo falla

| Qué ves | Qué hacer |
|---|---|
| "Esta versión de la app solo se conecta por https://" | Escribiste `http://`. Usa la dirección `https://…ts.net`. |
| "El servicio responde, pero rechazó el token" | Copia de nuevo `var/token.txt` y revisa que iniciaste el servicio con el comando del paso 5. |
| El navegador del teléfono no abre la dirección | Revisa que Tailscale esté encendido en los dos dispositivos y con la misma cuenta. |
| Error 502 en el navegador | Tailscale funciona, pero `uvicorn` no está corriendo. Repite el paso 5. |
| `must be in format "<module>:<attribute>"` | Es `vexa_intel.api:app`, con dos puntos. |
| El puerto 8000 está ocupado | Ya hay otro `uvicorn` abierto. Haz doble clic en `Vexa Intelligence.bat` para apagarlo, o usa Ctrl+C en su terminal. |
| "Análisis no disponible" con la conexión correcta | CoinGecko limita las llamadas sin clave. Espera un minuto y reintenta. |

## Ten en cuenta

- La PC debe estar encendida, sin suspenderse y con `uvicorn` corriendo. Si no,
  solo deja de funcionar Inteligencia; el resto de la app sigue igual.
- La app solo le envía el activo y la moneda, nunca tus movimientos.
- Para dejar de publicar el servicio: `tailscale serve reset` (borra toda la
  configuración de `serve` de esa PC).
