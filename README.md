# Revisar una Mac usada antes de comprarla

Un script para la Terminal que revisa una Mac usada en unos minutos: bloqueos, MDM, estado del disco y la batería, componentes, fallas y, si quieres, pruebas de CPU y disco. Solo lee información; no cambia la configuración de la Mac.

## Cómo correrlo

1. En la Mac que vas a revisar, abre la Terminal: `Cmd + Espacio`, escribe **Terminal** y presiona Enter.
2. Pega este comando y presiona Enter:

```bash
bash <(curl -fsSL https://raw.githubusercontent.com/hazur84/revisar-mac-usada/main/revisar-mac-usada.sh)
```

3. Escribe la contraseña de administrador de esa Mac. No se ven los caracteres al escribirla; es normal.
4. Contesta si quieres las pruebas de CPU y disco (tardan unos 4 minutos) y la revisión guiada de carga, pantalla, teclado y bocinas (unos 5 minutos frente a la Mac).
5. Al final te ofrece abrir checkcoverage.apple.com con la serie ya copiada: pégala con `Cmd + V` y resuelve el captcha.

El reporte queda en el Escritorio de esa Mac como `revision-mac-AAAAMMDD-HHMM.txt`.

### Opciones

Van al final del comando:

```bash
bash <(curl -fsSL https://raw.githubusercontent.com/hazur84/revisar-mac-usada/main/revisar-mac-usada.sh) --sin-sudo
```

| Opción | Qué hace |
| --- | --- |
| `--sin-sudo` | No pide contraseña y se salta las revisiones que la necesitan |
| `--pruebas` | Corre las pruebas de CPU y disco sin preguntar |
| `--sin-pruebas` | No corre las pruebas ni pregunta |
| `--guiada` | Hace la revisión guiada sin preguntar |
| `--sin-guiada` | No hace la revisión guiada ni pregunta |

## Córrelo dos veces

1. **Antes de que el vendedor la borre:** las fallas del sistema (kernel panics) y el software de empresa solo se ven en ese momento.
2. **Después de borrarla, conectada a internet:** MDM, Apple Business Manager y el bloqueo de activación.

## Qué revisa

- **Equipo:** modelo, chip, memoria, GPU, disco, versión de macOS y número de serie, para compararlos con lo que te ofrecen.
- **Disco:** estado SMART.
- **Batería:** ciclos, capacidad máxima y condición.
- **Cargador:** watts, nombre y fabricante del que esté conectado; avisa si no es de Apple.
- **Componentes:** si macOS detecta cámara, micrófono, audio, Wi-Fi, Bluetooth, lector SD y puertos.
- **Bloqueo de activación** (Encontrar).
- **MDM y Apple Business Manager:** si la Mac está inscrita a una empresa y si tiene perfiles instalados.
- **Seguridad:** SIP, arranque seguro, Gatekeeper y FileVault.
- **Cuentas:** usuarios y administradores ocultos.
- **Software de empresa y acceso remoto:** Jamf, Kandji, Intune, CrowdStrike, TeamViewer, AnyDesk y similares.
- **Fallas del sistema:** kernel panics de los últimos 90 días.
- **Reparaciones:** dónde ver «Piezas y servicio» en macOS Tahoe 26 o posterior.
- **Pruebas (opcionales):** velocidad de escritura y lectura del disco, y 3 minutos de CPU al 100 % para ver si baja el rendimiento por calor. Escriben un archivo temporal de 4 GB y lo borran al terminar.
- **Revisión guiada (opcional):**
  - **Carga por cada puerto:** te pide conectar el cargador en el MagSafe y en cada USB-C, y confirma que la Mac lo detecta en cada uno.
  - **Pantalla:** abre una página con colores sólidos a pantalla completa (blanco, negro, rojo, verde, azul y gris) para buscar píxeles muertos, manchas y fugas de luz.
  - **Teclado:** abre una página con el dibujo del teclado; cada tecla se pone en verde al presionarla y al final dice cuáles faltan. Sirve con cualquier distribución (latinoamericano, español, EE. UU.) y trae un recuadro para escribir y ver que ninguna letra salga doble.
  - **Bocinas:** dice «bocina izquierda» solo por la izquierda, «bocina derecha» solo por la derecha y luego las dos juntas, para oír si alguna falla o distorsiona.

Al final hace un resumen de todo lo que salió en ❌ o ⚠️.

## Qué no puede revisar

- La cámara y el micrófono: graba un video corto en Photo Booth y reprodúcelo.
- El trackpad: haz clic, arrastra y prueba los gestos.
- Touch ID: registra una huella en Ajustes → Touch ID y contraseña.
- La GPU bajo carga. Para modelos de IA locales, prueba un modelo grande unos 10 minutos en LM Studio.
- Apple Diagnostics: apaga la Mac, mantén presionado el botón de encendido hasta ver las opciones y presiona `Cmd + D`.
- El desgaste del SSD: macOS no trae un comando que lo muestre.
- Si la Mac es robada: ningún comando lo sabe. Pide la factura y confirma que el vendedor la quite de su «Encontrar».

## Sin internet

Descarga el script en otra computadora, pásalo en una USB y córrelo con:

```bash
bash revisar-mac-usada.sh
```
