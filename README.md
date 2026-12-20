# Revisar una Mac usada antes de comprarla

Un script para la Terminal que revisa una Mac usada en unos minutos: bloqueos, MDM, estado del disco y la batería, componentes, fallas y, si quieres, pruebas de CPU y disco. Solo lee información; no cambia la configuración de la Mac.

## Cómo correrlo

1. En la Mac que vas a revisar, abre la Terminal: `Cmd + Espacio`, escribe **Terminal** y presiona Enter.
2. Pega este comando y presiona Enter:

```bash
bash <(curl -fsSL https://raw.githubusercontent.com/hazur84/revisar-mac-usada/main/revisar-mac-usada.sh)
```

3. Escribe la contraseña de administrador de esa Mac. No se ven los caracteres al escribirla; es normal.
4. Contesta si quieres las pruebas de CPU y disco (tardan unos 4 minutos).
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

## Córrelo dos veces

1. **Antes de que el vendedor la borre:** las fallas del sistema (kernel panics) y el software de empresa solo se ven en ese momento.
2. **Después de borrarla, conectada a internet:** MDM, Apple Business Manager y el bloqueo de activación.

## Qué revisa

- **Equipo:** modelo, chip, memoria, GPU, disco, versión de macOS y número de serie, para compararlos con lo que te ofrecen.
- **Disco:** estado SMART.
- **Batería:** ciclos, capacidad máxima y condición.
- **Componentes:** si macOS detecta cámara, micrófono, audio, Wi-Fi, Bluetooth, lector SD y puertos.
- **Bloqueo de activación** (Encontrar).
- **MDM y Apple Business Manager:** si la Mac está inscrita a una empresa y si tiene perfiles instalados.
- **Seguridad:** SIP, arranque seguro, Gatekeeper y FileVault.
- **Cuentas:** usuarios y administradores ocultos.
- **Software de empresa y acceso remoto:** Jamf, Kandji, Intune, CrowdStrike, TeamViewer, AnyDesk y similares.
- **Fallas del sistema:** kernel panics de los últimos 90 días.
- **Reparaciones:** dónde ver «Piezas y servicio» en macOS Tahoe 26 o posterior.
- **Pruebas (opcionales):** velocidad de escritura y lectura del disco, y 3 minutos de CPU al 100 % para ver si baja el rendimiento por calor. Escriben un archivo temporal de 4 GB y lo borran al terminar.

Al final hace un resumen de todo lo que salió en ❌ o ⚠️.

## Qué no puede revisar

- Que la cámara, el micrófono, las bocinas, el teclado y la pantalla funcionen bien; solo ve que macOS los detecte.
- La GPU bajo carga. Para modelos de IA locales, prueba un modelo grande unos 10 minutos en LM Studio.
- Apple Diagnostics: apaga la Mac, mantén presionado el botón de encendido hasta ver las opciones y presiona `Cmd + D`.
- El desgaste del SSD: macOS no trae un comando que lo muestre.
- Si la Mac es robada: ningún comando lo sabe. Pide la factura y confirma que el vendedor la quite de su «Encontrar».

## Sin internet

Descarga el script en otra computadora, pásalo en una USB y córrelo con:

```bash
bash revisar-mac-usada.sh
```
