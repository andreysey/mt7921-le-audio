say(){ echo "$*"; }
N="JBL Tune 670NC"
cp /w/conf/main.conf /etc/bluetooth/main.conf 2>/dev/null
[ -d /w/keys ] && { mkdir -p -m 700 /var/lib/bluetooth; cp -r /w/keys/. /var/lib/bluetooth/; chown -R 0:0 /var/lib/bluetooth; }
mkdir -p /etc/wireplumber/wireplumber.conf.d; cp /w/conf/*jbl*.conf /etc/wireplumber/wireplumber.conf.d/ 2>/dev/null
echo 'wireplumber.profiles = { main = { monitor.bluez.seat-monitoring = disabled } }' > /etc/wireplumber/wireplumber.conf.d/10-vm.conf
dbus-uuidgen --ensure 2>/dev/null; dbus-daemon --system --fork; sleep 1
export DBUS_SESSION_BUS_ADDRESS=unix:path=/run/user/0/bus; dbus-daemon --session --address=$DBUS_SESSION_BUS_ADDRESS --fork
btmon -w $O/bluetooth.btsnoop >/dev/null 2>&1 & 
export ASAN_OPTIONS=detect_leaks=0:halt_on_error=1:log_path=$O/asan:malloc_context_size=25
bt(){ /opt/bluetoothd-$V -n -d >>$O/bluetoothd.txt 2>&1 & BP=$!; sleep 4; }; bt
pipewire >$O/pipewire.txt 2>&1 & sleep 1; pipewire-pulse >/dev/null 2>&1 & 
wp(){ pkill -x wireplumber; sleep 1; wireplumber >>$O/wireplumber.txt 2>&1 & sleep 5; }; wp
say "driver: $V $(cat /sys/module/bluetooth/srcversion), BlueZ under test $(/opt/bluetoothd-$V --version), sound server: $(pactl info 2>&1 | sed -n 's/^Server Name: //p')"
say "firmware: $(dmesg | grep -oE 'Build Time: [0-9]+' | tail -1)"
H(){ basename "$(ls -d /sys/class/bluetooth/hci? 2>/dev/null | head -1)" 2>/dev/null; }
[ -e /w/nousb ] && { kill -SEGV $BP; sleep 3; say "software crash record: $(ls $O/asan.* 2>/dev/null | wc -l), restart: $(bt; kill -0 $BP && echo yes)"; }
if [ -z "$(H)" ]; then say "NO BLUETOOTH CHIP in the virtual machine"; [ -e /w/nousb ] && say "software check ok: $(pgrep -c bluetoothd) $(pgrep -xc wireplumber) $(pgrep -xc pipewire)"; exit; fi
A=$(timeout 10 bluetoothctl devices | awk -v n="$N" 'index($0,n){print $2;exit}'); [ -n "$A" ] || { say "headphones not known here"; exit; }
P(){ echo "/org/bluez/$(H)/dev_${A//:/_}"; }; C=bluez_card.${A//:/_}
call(){ dbus-send --system --print-reply --reply-timeout=25000 --dest=org.bluez "$(P)" "$@" 2>&1; }
links(){ ls -d /sys/class/bluetooth/hci*:* 2>/dev/null | wc -l; }
waitl(){ for _ in $(seq $(($2*2))); do n=$(links); { [ $1 = open ] && [ $n -ge 3 ]; } || { [ $1 = closed ] && [ $n -le 1 ]; } && return 0; sleep .5; done; return 1; }
profile(){ pactl set-card-profile $C $1 2>/dev/null; }
try(){ call org.bluez.Device1.Disconnect >/dev/null; sleep 2
 call org.freedesktop.DBus.Properties.Set string:org.bluez.Device1 string:PreferredBearer variant:string:le >/dev/null
 call org.bluez.Bearer.LE1.Connect >/dev/null; sleep 5; call org.bluez.Bearer.BREDR1.Disconnect >/dev/null; sleep 2; profile bap-sink; }
up(){ kill -0 $BP 2>/dev/null; }
connect(){ local t=$SECONDS; for i in 1 2 3 4 5 6; do up || { say "  bluetoothd is not running"; bt; timeout 10 bluetoothctl power on >/dev/null; wp; }; try && { say "  connected over LE Audio after $((SECONDS-t)) s (try $i)"; return 0; }
  [ $i = 2 ] && wp; [ $i = 4 ] && { say "  restarting Bluetooth in the virtual machine"; timeout 10 bluetoothctl power off >/dev/null; sleep 3; timeout 10 bluetoothctl power on >/dev/null; sleep 3; wp; }; done; return 1; }
cnt(){ dmesg | grep -cE "$1"; }
python3 -c "
import wave;w=wave.open('/tmp/s.wav','wb');w.setnchannels(2);w.setsampwidth(2);w.setframerate(48000);w.writeframes(bytes(48000*4*8));w.close()"
timeout 10 bluetoothctl power on >/dev/null; sleep 2; connect || { say "could not connect"; dmesg | grep -i bluetooth | tail -5; exit; }

revive(){ wait $BP; say "  bluetoothd ended with code $?"; bt; timeout 10 bluetoothctl power on >/dev/null; sleep 1; wp; connect; }
n=0; crashes=0
for r in $(seq $ROUNDS); do for k in single double duplex; do
  n=$((n+1)); case $k in
   single) wp ;;                                              # one WirePlumber restart
   double) pkill -x wireplumber; sleep .5; wireplumber >>$O/wireplumber.txt 2>&1 & sleep 3; wp ;;   # second restart 3 s later
   duplex) profile bap-duplex; sleep 8; profile bap-sink; sleep 6 ;;
  esac; sleep 4
  if up; then say "round $n ($k): ok"; else crashes=$((crashes+1)); say "round $n ($k): BLUETOOTHD CRASH"; revive || { say "  did not recover"; break 2; }; continue; fi
  pactl list short cards 2>/dev/null | grep -q bluez && [ $(links) -ge 1 ] || { connect || { if up; then say "lost the headphones"; break 2; else crashes=$((crashes+1)); say "  BLUETOOTHD CRASH while reconnecting"; revive || break 2; fi; }; }
done; done
say "Summary ($V): $n rounds, $crashes bluetoothd crashes, $(ls $O/asan.* 2>/dev/null | wc -l) memory reports, $(cnt 'coredump end') chip crashes"
echo "kernel problems: $(dmesg | grep -cE 'BUG|WARNING:|Oops|refcount')"
