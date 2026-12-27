say(){ echo "$*"; }
N="JBL Tune 670NC"
cp /w/conf/main.conf /etc/bluetooth/main.conf 2>/dev/null
[ -d /w/keys ] && { mkdir -p -m 700 /var/lib/bluetooth; cp -r /w/keys/. /var/lib/bluetooth/; chown -R 0:0 /var/lib/bluetooth; }
mkdir -p /etc/wireplumber/wireplumber.conf.d; cp /w/conf/*jbl*.conf /etc/wireplumber/wireplumber.conf.d/ 2>/dev/null
echo 'wireplumber.profiles = { main = { monitor.bluez.seat-monitoring = disabled } }' > /etc/wireplumber/wireplumber.conf.d/10-vm.conf
dbus-uuidgen --ensure 2>/dev/null; dbus-daemon --system --fork; sleep 1
export DBUS_SESSION_BUS_ADDRESS=unix:path=/run/user/0/bus; dbus-daemon --session --address=$DBUS_SESSION_BUS_ADDRESS --fork
btmon -w $O/bluetooth.btsnoop >/dev/null 2>&1 & 
/usr/libexec/bluetooth/bluetoothd >$O/bluetoothd.txt 2>&1 & sleep 3
pipewire >$O/pipewire.txt 2>&1 & sleep 1; pipewire-pulse >/dev/null 2>&1 & 
wp(){ pkill -x wireplumber; sleep 1; wireplumber >>$O/wireplumber.txt 2>&1 & sleep 5; }; wp
say "driver: $V, Linux $(uname -r), $(cat /sys/module/bluetooth/srcversion), BlueZ $(bluetoothctl --version), sound server: $(pactl info 2>&1 | sed -n 's/^Server Name: //p')"
say "firmware: $(dmesg | grep -oE 'Build Time: [0-9]+' | tail -1)"
H(){ basename "$(ls -d /sys/class/bluetooth/hci? 2>/dev/null | head -1)" 2>/dev/null; }
if [ -z "$(H)" ]; then say "NO BLUETOOTH CHIP in the virtual machine"; [ -e /w/nousb ] && say "software check ok: $(pgrep -c bluetoothd) $(pgrep -xc wireplumber) $(pgrep -xc pipewire)"; exit; fi
A=$(bluetoothctl devices | awk -v n="$N" 'index($0,n){print $2;exit}'); [ -n "$A" ] || { say "headphones not known here"; exit; }
P(){ echo "/org/bluez/$(H)/dev_${A//:/_}"; }; C=bluez_card.${A//:/_}
call(){ dbus-send --system --print-reply --reply-timeout=25000 --dest=org.bluez "$(P)" "$@" 2>&1; }
links(){ ls -d /sys/class/bluetooth/hci*:* 2>/dev/null | wc -l; }
waitl(){ for _ in $(seq $(($2*2))); do n=$(links); { [ $1 = open ] && [ $n -ge 3 ]; } || { [ $1 = closed ] && [ $n -le 1 ]; } && return 0; sleep .5; done; return 1; }
profile(){ pactl set-card-profile $C $1 2>/dev/null; }
try(){ call org.bluez.Device1.Disconnect >/dev/null; sleep 2
 call org.freedesktop.DBus.Properties.Set string:org.bluez.Device1 string:PreferredBearer variant:string:le >/dev/null
 call org.bluez.Bearer.LE1.Connect >/dev/null; sleep 5; call org.bluez.Bearer.BREDR1.Disconnect >/dev/null; sleep 2; profile bap-sink; }
connect(){ local t=$SECONDS; for i in 1 2 3 4 5 6; do try && { say "  connected over LE Audio after $((SECONDS-t)) s (try $i)"; return 0; }
  [ $i = 2 ] && wp; [ $i = 4 ] && { say "  restarting Bluetooth in the virtual machine"; bluetoothctl power off >/dev/null; sleep 3; bluetoothctl power on >/dev/null; sleep 3; wp; }; done; return 1; }
cnt(){ dmesg | grep -cE "$1"; }
python3 -c "
import wave;w=wave.open('/tmp/s.wav','wb');w.setnchannels(2);w.setsampwidth(2);w.setframerate(48000);w.writeframes(bytes(48000*4*8));w.close()"
bluetoothctl power on >/dev/null; sleep 2; connect || { say "could not connect"; dmesg | grep -i bluetooth | tail -5; exit; }
ev=0 good=0
for r in $(seq $ROUNDS); do
  t0=$(cnt 'CIS disconnect timed out'); f0=$(cnt 'Opcode 0x2065 failed'); c0=$(cnt 'coredump end'); r0=$(cnt 'disconnect timed out, resetting')
  s=$(pactl list short sinks | awk '/bluez/{print $2;exit}'); [ -n "$s" ] && { timeout 12 pw-play --target "$s" /tmp/s.wav 2>/dev/null & }
  waitl open 8 && o=opened || o="NOT opened"; sleep 3; profile off; waitl closed 7 && k=closed || k="NOT closed"; sleep 3
  t=$(($(cnt 'CIS disconnect timed out')-t0)) f=$(($(cnt 'Opcode 0x2065 failed')-f0)) c=$(($(cnt 'coredump end')-c0)) x=$(($(cnt 'disconnect timed out, resetting')-r0))
  [ "$o$k" = openedclosed ] && good=$((good+1)); m=ok; [ $((t+f+c)) -gt 0 ] && m="EVENT: missing confirmation caught by patch $t, chip reset by patch $x, Remove CIG refused $f, CRASH $c"
  say "round $r: $o, $k, $m"
  if [ "$m" != ok ]; then ev=$((ev+1)); sleep 8; c=$(($(cnt 'coredump end')-c0)); say "  crashes 8 s later: $c"; connect || { say "  did not recover"; break; }; [ $ev -ge ${EVMAX:-3} ] && break
  else profile bap-sink || connect || { say "lost the headphones"; break; }; fi
done
say "Summary ($V): $good good rounds, $ev events, $(cnt 'CIS disconnect timed out') caught by the patch, $(cnt 'disconnect timed out, resetting') resets, $(cnt 'coredump end') crashes"
dmesg | grep -cE 'BUG|WARNING:|Oops|refcount' | sed 's/^/kernel problems: /'
