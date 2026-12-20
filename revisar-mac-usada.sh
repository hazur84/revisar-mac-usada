#!/bin/bash
# Revisión de una MacBook usada antes de comprarla. Solo lee información; no cambia nada.
#
# Desde internet, en la Terminal de la Mac que vas a revisar:
#   bash <(curl -fsSL https://raw.githubusercontent.com/hazur84/revisar-mac-usada/main/revisar-mac-usada.sh)
#   (las opciones van al final, por ejemplo: bash <(curl -fsSL …) --sin-sudo)
#
# Uso:  bash revisar-mac-usada.sh                (pide la contraseña de administrador y pregunta si corre las pruebas)
#       bash revisar-mac-usada.sh --sin-sudo     (se salta las revisiones que piden contraseña)
#       bash revisar-mac-usada.sh --pruebas      (corre las pruebas de CPU y disco sin preguntar)
#       bash revisar-mac-usada.sh --sin-pruebas  (no las corre ni pregunta)
#
# Córrelo dos veces:
#   1. ANTES de que la borren: fallas (kernel panics) y software de empresa solo se ven en ese momento.
#   2. DESPUÉS de borrarla, con internet: MDM, Apple Business Manager y bloqueo de activación.
# Deja una copia del reporte en el Escritorio de esa Mac.
# Sirve para cualquier Mac: muestra lo que trae y califica su estado; la configuración la comparas tú.

# Todo va dentro de main() para que bash lea el script completo antes de correrlo:
# así también funciona con «curl … | bash» sin que ningún comando se coma el resto del script.
main() {

SIN_SUDO=0; PRUEBAS=""
for arg in "$@"; do
  case "$arg" in
    --sin-sudo)    SIN_SUDO=1 ;;
    --pruebas)     PRUEBAS=1 ;;
    --sin-pruebas) PRUEBAS=0 ;;
  esac
done

# Limpieza si se interrumpe a medio camino (procesos de la prueba de CPU y archivos temporales).
TRABAJADORES=""; TMPD=""
limpiar() { [ -n "$TRABAJADORES" ] && kill $TRABAJADORES 2>/dev/null; [ -n "$TMPD" ] && rm -rf "$TMPD"; }
trap 'limpiar; exit 130' INT TERM
trap limpiar EXIT
# Las preguntas se hacen por /dev/tty: así salen aunque el script llegue por una tubería desde curl.
TTY_OK=0; { : </dev/tty; } 2>/dev/null && TTY_OK=1
REPORTE="${REPORTE_DIR:-$HOME/Desktop}/revision-mac-$(date +%Y%m%d-%H%M).txt"
exec > >(tee "$REPORTE") 2>&1

ROJOS=(); AMARILLOS=()
ok()     { echo "  ✅ $1"; }
warn()   { echo "  ⚠️  $1"; AMARILLOS+=("$1"); }
mal()    { echo "  ❌ $1"; ROJOS+=("$1"); }
info()   { echo "     $1"; }
titulo() { echo; echo "== $1 =="; }
# Se usan las salidas en JSON/plist porque no cambian con el idioma de la Mac.
campo()  { plutil -extract "$2" raw -o - - 2>/dev/null <<<"$1"; }
jcampo() { awk -F'"' -v k="$1" '$2==k {print $4; exit}'; }

echo "Revisión de Mac usada · $(date '+%d-%m-%Y %H:%M')"

SUDO_OK=0
if [ $SIN_SUDO -eq 0 ]; then
  echo "Pide la contraseña de administrador de ESTA Mac (para 2 revisiones):"
  sudo -v && SUDO_OK=1
fi
if [ -z "$PRUEBAS" ]; then
  PRUEBAS=0
  if [ $TTY_OK -eq 1 ]; then
    printf "¿Correr también las pruebas de CPU y disco? Tardan unos 4 minutos y ponen la CPU al 100 %%. (s/n) "
    read -r RESP </dev/tty
    case "$RESP" in s|S|si|Si|SI|sí|Sí|SÍ) PRUEBAS=1 ;; esac
  fi
fi

# ---------------------------------------------------------------------------
titulo "Equipo"
HW=$(system_profiler -json SPHardwareDataType 2>/dev/null)
MODELO=$(sysctl -n hw.model)
NUM_MODELO=$(campo "$HW" SPHardwareDataType.0.model_number)
CHIP=$(campo "$HW" SPHardwareDataType.0.chip_type)
[ -z "$CHIP" ] && CHIP=$(sysctl -n machdep.cpu.brand_string)
RAM_GB=$(( $(sysctl -n hw.memsize) / 1073741824 ))
SERIE=$(ioreg -c IOPlatformExpertDevice -d 2 | awk -F'"' '/IOPlatformSerialNumber/ {print $4; exit}')
DSP=$(system_profiler -json SPDisplaysDataType 2>/dev/null)
GPU_MODELO=$(echo "$DSP" | jcampo sppci_model)
GPU_NUCLEOS=$(echo "$DSP" | jcampo sppci_cores)
DPL=$(diskutil info -plist disk0)
TAM=$(campo "$DPL" Size)
DISCO=$(awk -v b="${TAM:-0}" 'BEGIN { if (b >= 1e12) printf "%.2f TB", b/1e12; else printf "%.0f GB", b/1e9 }')

info "Modelo:   $(campo "$HW" SPHardwareDataType.0.machine_name) ($MODELO${NUM_MODELO:+, $NUM_MODELO})"
info "Chip:     $CHIP"
info "Memoria:  ${RAM_GB} GB"
info "GPU:      ${GPU_MODELO:-?}${GPU_NUCLEOS:+, $GPU_NUCLEOS núcleos}"
info "Disco:    $DISCO"
info "macOS:    $(sw_vers -productVersion)"
info "Serie:    ${SERIE:-?}"
info "Compara todo con lo que te ofrecieron. La serie y el número de modelo deben coincidir con lo"
info "grabado abajo de la carcasa, con la caja y con la factura; la serie, también en checkcoverage.apple.com."

# ---------------------------------------------------------------------------
titulo "Disco"
SMART=$(campo "$DPL" SMARTStatus)
case "$SMART" in
  Verified)            ok "Estado SMART: Verified" ;;
  ""|"Not Supported")  info "Esta Mac no reporta el estado SMART del disco." ;;
  *)                   mal "Estado SMART: $SMART (el disco puede estar fallando)" ;;
esac

# ---------------------------------------------------------------------------
titulo "Batería"
BAT=$(ioreg -r -c AppleSmartBattery)
leer() { echo "$BAT" | awk -v k="\"$1\"" '$1==k && $2=="=" {print $3; exit}'; }
DISENO=$(leer DesignCapacity)
ES_LAPTOP=0
if [ -z "$DISENO" ] || [ "$DISENO" = "0" ]; then
  info "Esta Mac no tiene batería."
else
  ES_LAPTOP=1
  CICLOS=$(leer CycleCount)
  PW=$(system_profiler -json SPPowerDataType 2>/dev/null)
  COND=$(echo "$PW" | jcampo sppower_battery_health)
  CAP=$(echo "$PW" | jcampo sppower_battery_health_maximum_capacity | tr -d '%')
  if [ -z "$CAP" ]; then
    RAW=$(leer AppleRawMaxCapacity); [ -z "$RAW" ] && RAW=$(leer NominalChargeCapacity)
    [ -n "$RAW" ] && CAP=$(( RAW * 100 / DISENO ))
  fi
  if [ -z "$CICLOS" ]; then warn "Ciclos: no se pudieron leer"
  elif [ "$CICLOS" -lt 600 ]; then ok "Ciclos: $CICLOS de 1,000"
  elif [ "$CICLOS" -lt 900 ]; then warn "Ciclos: $CICLOS de 1,000 (batería usada; tómalo en cuenta en el precio)"
  else mal "Ciclos: $CICLOS de 1,000 (batería al final de su vida)"; fi
  if [ -z "$CAP" ]; then warn "Capacidad máxima: no se pudo leer"
  elif [ "$CAP" -ge 85 ]; then ok "Capacidad máxima: $CAP %"
  elif [ "$CAP" -ge 80 ]; then warn "Capacidad máxima: $CAP % (cerca del 80 % en que Apple recomienda cambiarla)"
  else mal "Capacidad máxima: $CAP % (Apple recomienda cambiarla)"; fi
  case "$COND" in
    "")          ;;
    Good|Normal) ok "Condición: Normal" ;;
    *)           mal "Condición: $COND" ;;
  esac
  info "Apple calcula las baterías de las MacBook recientes para 1,000 ciclos."
fi

# ---------------------------------------------------------------------------
titulo "Componentes que macOS detecta"
# Que se detecten no prueba que funcionen bien: la cámara, el micrófono y las bocinas se prueban a mano.
falta() { if [ $ES_LAPTOP -eq 1 ]; then warn "$1: macOS no lo detecta"; else info "$1: no se detecta (normal si esta Mac no lo trae)"; fi; }
CAM=$(system_profiler -json SPCameraDataType 2>/dev/null | grep -c '"_name"')
if [ "$CAM" -gt 0 ]; then ok "Cámara: $(system_profiler -json SPCameraDataType 2>/dev/null | jcampo _name)"; else falta "Cámara"; fi
AUD=$(system_profiler -json SPAudioDataType 2>/dev/null)
if [ "$(echo "$AUD" | grep -c '"coreaudio_device_input"')" -gt 0 ]; then ok "Micrófono"; else falta "Micrófono"; fi
if [ "$(echo "$AUD" | grep -c '"coreaudio_device_output"')" -gt 0 ]; then ok "Salida de audio"; else falta "Salida de audio"; fi
WIFI=$(networksetup -listallhardwareports 2>/dev/null | grep -c "Hardware Port: Wi-Fi")
if [ "$WIFI" -gt 0 ]; then ok "Wi-Fi"; else falta "Wi-Fi"; fi
BT=$(system_profiler -json SPBluetoothDataType 2>/dev/null | jcampo controller_state)
case "$BT" in
  attrib_on)  ok "Bluetooth (encendido)" ;;
  attrib_off) ok "Bluetooth (apagado; préndelo y prueba un dispositivo)" ;;
  *)          falta "Bluetooth" ;;
esac
PUERTOS=$(system_profiler -json SPThunderboltDataType 2>/dev/null | grep -c '"receptacle_id_key"')
info "Puertos Thunderbolt/USB-C: $PUERTOS (compáralo con los que tiene el modelo; prueba la carga en cada uno)"
SD=$(system_profiler -json SPCardReaderDataType 2>/dev/null | grep -c '"_name"')
if [ "$SD" -gt 0 ]; then ok "Lector de tarjetas SD"; else info "Lector de tarjetas SD: no detectado (normal si esta Mac no lo trae)"; fi

# ---------------------------------------------------------------------------
titulo "Bloqueo de activación (Encontrar)"
AL=$(campo "$HW" SPHardwareDataType.0.activation_lock_status)
case "$AL" in
  activation_lock_disabled) ok "Bloqueo de activación desactivado" ;;
  activation_lock_enabled)  mal "Bloqueo de activación ACTIVO: el vendedor debe quitarla de su Apple ID (Encontrar) antes de que pagues" ;;
  "")                       info "Esta Mac no reporta el bloqueo de activación (Intel sin chip T2): al configurarla no debe pedir un Apple ID ajeno" ;;
  *)                        warn "Bloqueo de activación en estado desconocido: $AL" ;;
esac

# ---------------------------------------------------------------------------
titulo "MDM, Apple Business Manager y perfiles"
EST=$(profiles status -type enrollment 2>&1)
if echo "$EST" | grep -q "Enrolled via DEP: No" && echo "$EST" | grep -q "MDM enrollment: No"; then
  ok "No está inscrita en ningún MDM"
else
  mal "Está inscrita en un MDM: $(echo "$EST" | tr '\n' ' ')"
fi

if [ $SUDO_OK -eq 1 ]; then
  if curl -sI -m 8 https://www.apple.com >/dev/null 2>&1; then
    DEP=$(sudo profiles show -type enrollment 2>&1)
    if echo "$DEP" | grep -qE "ConfigurationURL|OrganizationName"; then
      ORG=$(echo "$DEP" | awk -F' = ' '/OrganizationName/ {print $2; exit}' | tr -d '";')
      mal "Registrada en Apple Business Manager de «${ORG:-una empresa}»: se vuelve a inscribir en su MDM aunque la borren. No la compres."
    elif echo "$DEP" | grep -qi "not DEP enabled"; then
      ok "Apple confirma que no está en Apple Business Manager de ninguna empresa"
    else
      warn "Respuesta de Apple que no reconozco: $(echo "$DEP" | head -3 | tr '\n' ' ')"
    fi
  else
    warn "Sin internet: no se pudo preguntar a Apple por Apple Business Manager. Conéctala y vuelve a correr el script."
  fi
  PERF=$(sudo profiles list -all 2>&1)
  if echo "$PERF" | grep -q "profileIdentifier"; then
    mal "Tiene perfiles de configuración instalados:"
    echo "$PERF" | grep "profileIdentifier" | sed 's/^ */       /'
  else
    ok "Sin perfiles de configuración"
  fi
else
  warn "Se saltaron Apple Business Manager y los perfiles (piden contraseña de administrador)"
fi

# ---------------------------------------------------------------------------
titulo "Seguridad del sistema"
if csrutil status | grep -q "enabled\."; then ok "Protección de integridad del sistema (SIP) activa"
else mal "SIP desactivada: alguien bajó la seguridad. $(csrutil status)"; fi
IB=$(system_profiler -json SPiBridgeDataType 2>/dev/null)
SB=$(echo "$IB" | jcampo ibridge_secure_boot)
KX=$(echo "$IB" | jcampo ibridge_sb_other_kext)
MDM_D=$(echo "$IB" | jcampo ibridge_sb_device_mdm); MDM_M=$(echo "$IB" | jcampo ibridge_sb_manual_mdm)
case "$SB" in
  "Full Security") ok "Arranque seguro: Full Security" ;;
  "")              info "Esta Mac no reporta la política de arranque seguro." ;;
  *)               warn "Arranque seguro: $SB. Pide que la regresen a Seguridad completa desde Recuperación (Utilidad de seguridad de arranque)" ;;
esac
case "$KX" in
  No) ok "No permite extensiones de kernel de terceros" ;;
  "") ;;
  *)  warn "Permite extensiones de kernel de terceros" ;;
esac
if [ -n "$MDM_D$MDM_M" ]; then
  if [ "$MDM_D" = "No" ] && [ "$MDM_M" = "No" ]; then ok "Ningún MDM tiene permisos privilegiados"
  else mal "Un MDM tiene permisos privilegiados sobre el arranque"; fi
fi
if spctl --status 2>/dev/null | grep -q "assessments enabled"; then ok "Gatekeeper activo"; else warn "Gatekeeper desactivado"; fi
info "FileVault: $(fdesetup status | head -1)"

# ---------------------------------------------------------------------------
titulo "Cuentas"
info "Cuentas: $(dscl . -list /Users UniqueID | awk '$2>=500 {printf "%s ", $1}')"
OCULTOS=0
for a in $(dscl . -read /Groups/admin GroupMembership 2>/dev/null | cut -d: -f2); do
  case "$a" in root|_*) continue ;; esac   # cuentas del sistema (p. ej. _mbsetupuser)
  uid=$(dscl . -read "/Users/$a" UniqueID 2>/dev/null | awk '{print $2}')
  [ -z "$uid" ] && continue
  oculto=$(dscl . -read "/Users/$a" IsHidden 2>/dev/null | awk '{print $2}')
  if [ "$uid" -lt 500 ] || [ "$oculto" = "1" ]; then
    warn "Administrador oculto: $a (típico de equipos de empresa)"; OCULTOS=1
  fi
done
[ $OCULTOS -eq 0 ] && ok "Sin administradores ocultos"

# ---------------------------------------------------------------------------
titulo "Software de empresa y acceso remoto (sirve ANTES de borrarla)"
LUGARES=$( { ls /Library/LaunchDaemons /Library/LaunchAgents "/Library/Application Support" /Applications 2>/dev/null
             systemextensionsctl list 2>/dev/null; } )
EMPRESA=$(echo "$LUGARES" | grep -iE 'jamf|kandji|mosyle|addigy|intune|companyportal|company portal|airwatch|workspace ?one|hexnode|simplemdm|jumpcloud|fleetdm|filewave|munki|manageengine|meraki|kaseya|ninjarmm|datto|crowdstrike|falcon|sentinel|absolute|carbonblack|cylance' | sort -u)
REMOTO=$(echo "$LUGARES" | grep -iE 'teamviewer|anydesk|splashtop|logmein|rustdesk|screenconnect|connectwise|parsec' | sort -u)
if [ -n "$EMPRESA" ]; then
  warn "Software de administración o seguridad de empresa: la laptop probablemente era de una empresa"
  echo "$EMPRESA" | sed 's/^/       /'
else ok "Sin software de administración de empresa"; fi
if [ -n "$REMOTO" ]; then
  warn "Programas de acceso remoto instalados (que desaparezcan al borrarla)"
  echo "$REMOTO" | sed 's/^/       /'
else ok "Sin programas de acceso remoto"; fi

# ---------------------------------------------------------------------------
titulo "Fallas del sistema (sirve ANTES de borrarla)"
S=""; [ $SUDO_OK -eq 1 ] && S="sudo"
DR=/Library/Logs/DiagnosticReports
TOTAL=$($S find "$DR" -iname '*panic*' 2>/dev/null | wc -l | tr -d ' ')
REC=$($S find "$DR" -iname '*panic*' -mtime -90 2>/dev/null | wc -l | tr -d ' ')
if [ "$REC" -eq 0 ]; then ok "Sin kernel panics en los últimos 90 días (en total: $TOTAL)"
elif [ "$REC" -le 2 ]; then warn "$REC kernel panic(s) en los últimos 90 días (en total: $TOTAL)"
else mal "$REC kernel panics en los últimos 90 días (en total: $TOTAL): algo de hardware o software falla seguido"; fi
if [ "$TOTAL" -gt 0 ]; then
  $S find "$DR" -iname '*panic*' -exec ls -lT {} + 2>/dev/null | awk '{print "       " $6, $7, $9}' | sort -k3 | tail -5
fi
info "Si ya la borraron, esta sección sale vacía y no prueba nada."

# ---------------------------------------------------------------------------
titulo "Reparaciones"
ARM=$(sysctl -n hw.optional.arm64 2>/dev/null)
MAC_MAYOR=$(sw_vers -productVersion | cut -d. -f1)
if [ "$ARM" = "1" ] && [ "$MAC_MAYOR" -ge 26 ]; then
  info "Ninguna herramienta de la Terminal lo dice. Abre Ajustes → General → Información:"
  info "si aparece «Piezas y servicio» (Parts & Service), la Mac fue reparada. Cada pieza debe decir"
  info "«Original» (Genuine); «Desconocida» (Unknown) es pieza no original o que falla."
elif [ "$ARM" = "1" ]; then
  info "Con macOS $(sw_vers -productVersion) no se ve el historial de piezas: hace falta macOS Tahoe 26 o posterior."
else
  info "Las Mac Intel no guardan historial de piezas."
fi
info "Señal física: tornillos barridos o rayados en la tapa de abajo quieren decir que la abrieron."

# ---------------------------------------------------------------------------
if [ "$PRUEBAS" = "1" ]; then
  TMPD=$(mktemp -d /private/tmp/revisar-mac.XXXXXX)

  titulo "Prueba de disco (escribe y lee 4 GB, luego los borra)"
  LIBRE_KB=$(df -k /private/tmp | awk 'NR==2 {print $4}')
  if [ "${LIBRE_KB:-0}" -lt 10000000 ]; then
    info "Hay menos de 10 GB libres: me salto la prueba de disco."
  else
    F="$TMPD/prueba.bin"
    T=$( { /usr/bin/time -p sh -c "dd if=/dev/zero of='$F' bs=8m count=512 2>/dev/null; sync"; } 2>&1 | awk '/^real/ {print $2}')
    MBW=$(awk -v t="$T" 'BEGIN { if (t > 0) printf "%.0f", 4096/t; else print 0 }')
    if [ $SUDO_OK -eq 1 ]; then
      sudo purge   # vacía la caché para medir el disco y no la memoria
      T=$( { /usr/bin/time -p dd if="$F" of=/dev/null bs=8m 2>/dev/null; } 2>&1 | awk '/^real/ {print $2}')
      MBR=$(awk -v t="$T" 'BEGIN { if (t > 0) printf "%.0f", 4096/t; else print 0 }')
    fi
    rm -f "$F"
    calif_disco() {   # $1 = etiqueta, $2 = MB/s
      if [ "$ARM" = "1" ]; then
        if [ "$2" -ge 1500 ]; then ok "$1: $2 MB/s"
        else warn "$1: $2 MB/s (lento para Apple silicon, que suele dar varios miles)"; fi
      else
        info "$1: $2 MB/s (referencia: SSD NVMe > 1,500; SSD SATA ~500; disco duro ~100)"
      fi
    }
    calif_disco "Escritura" "$MBW"
    if [ -n "$MBR" ]; then calif_disco "Lectura" "$MBR"
    else info "Lectura: no se midió (necesita la contraseña de administrador para vaciar la caché)"; fi
  fi

  titulo "Prueba de CPU (3 minutos al 100 %)"
  [ "$(pmset -g | awk '/lowpowermode/ {print $2}')" = "1" ] && \
    info "El modo de bajo consumo está activo: conéctala al cargador o apágalo para una prueba justa."
  N=$(sysctl -n hw.logicalcpu)
  info "Cargando los $N núcleos. Escucha que los ventiladores suban y que no haga ruidos raros."
  for i in $(seq 1 "$N"); do
    ( while :; do j=0; while [ $j -lt 100000 ]; do j=$((j+1)); done; echo >> "$TMPD/w$i"; done ) &
    TRABAJADORES="$TRABAJADORES $!"
  done
  total() { cat "$TMPD"/w* 2>/dev/null | wc -l | tr -d ' '; }
  SEG=${VENTANA_S:-20}   # 9 ventanas de 20 s = 3 minutos
  VENTANAS=""; PREV=$(total)
  for v in 1 2 3 4 5 6 7 8 9; do
    sleep "$SEG"
    ACT=$(total); W=$((ACT - PREV)); PREV=$ACT; VENTANAS="$VENTANAS $W"
    printf "     %3d s: %s unidades de trabajo\n" $((v * SEG)) "$W"
  done
  TH=$(pmset -g therm 2>/dev/null)
  PRESION=""
  [ $SUDO_OK -eq 1 ] && PRESION=$(sudo powermetrics -n 1 -i 1000 --samplers thermal 2>/dev/null | awk -F': ' '/[Pp]ressure level/ {print $2; exit}')
  kill $TRABAJADORES 2>/dev/null; wait $TRABAJADORES 2>/dev/null; TRABAJADORES=""

  # Rendimiento: segunda ventana (ya estable) contra el promedio de las dos últimas.
  read -r INI FIN <<<"$(echo $VENTANAS | awk '{print $2, int(($(NF-1) + $NF) / 2)}')"
  CAIDA=$(awk -v a="$INI" -v b="$FIN" 'BEGIN { if (a > 0) printf "%.0f", (a - b) * 100 / a; else print 0 }')
  if [ "$CAIDA" -le 10 ]; then ok "Rendimiento estable bajo carga (varió ${CAIDA#-} %)"
  elif [ "$CAIDA" -le 25 ]; then warn "El rendimiento bajó $CAIDA % con el calor: revisa ventiladores y que no esté tapada"
  else mal "El rendimiento bajó $CAIDA % con el calor: problema de enfriamiento probable"; fi
  LIM=$(echo "$TH" | awk -F'= ' '/CPU_Speed_Limit/ {print $2 + 0; exit}')
  if [ -n "$LIM" ] && [ "$LIM" -lt 100 ]; then warn "macOS limitó la CPU al $LIM % por temperatura"
  elif echo "$TH" | grep -qi "warning level" && ! echo "$TH" | grep -q "No thermal warning level"; then
    warn "macOS registró un aviso de temperatura: $(echo "$TH" | tr '\n' ' ')"
  else ok "Sin avisos de temperatura de macOS"; fi
  case "$PRESION" in
    "")              ;;
    Nominal|Moderate) ok "Presión térmica al final: $PRESION" ;;
    Heavy)           warn "Presión térmica al final: Heavy (se calienta de más)" ;;
    *)               mal "Presión térmica al final: $PRESION" ;;
  esac
  info "Si recién la borraron, macOS indexa en segundo plano y eso puede mover estas cifras."
fi

# ---------------------------------------------------------------------------
titulo "Resumen"
if [ ${#ROJOS[@]} -eq 0 ] && [ ${#AMARILLOS[@]} -eq 0 ]; then
  echo "  ✅ Todo en orden en lo que se puede revisar desde la Terminal."
fi
for r in "${ROJOS[@]}"; do echo "  ❌ $r"; done
for w in "${AMARILLOS[@]}"; do echo "  ⚠️  $w"; done

echo
echo "Falta revisar a mano:"
echo "  • Apple Diagnostics: apágala, mantén presionado el botón de encendido hasta ver las opciones y presiona Cmd+D."
echo "  • Pantalla en blanco y en negro, teclado, trackpad, carga por MagSafe y por cada USB-C, HDMI, SD,"
echo "    bocinas, micrófono, cámara, Touch ID, Wi-Fi y Bluetooth."
echo "  • Que al encender no pida un PIN (Modo Perdido) y que desaparezca de «Encontrar» en el iPhone del vendedor."
echo
echo
if [ -n "$SERIE" ] && [ $TTY_OK -eq 1 ]; then
  printf "¿Abrir checkcoverage.apple.com con la serie %s ya copiada? (s/n) " "$SERIE"
  read -r RESP </dev/tty
  case "$RESP" in
    s|S|si|Si|SI|sí|Sí|SÍ)
      printf "%s" "$SERIE" | pbcopy
      open "https://checkcoverage.apple.com/"
      echo "La serie está en el portapapeles: pégala con Cmd+V y resuelve el captcha."
      echo "Revisa que el modelo coincida con lo que te ofrecieron y que diga «Fecha de compra válida»." ;;
  esac
  echo
fi
echo "Reporte guardado en: $REPORTE"
sleep 1
}

main "$@"
