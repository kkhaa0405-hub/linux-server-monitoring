# 요구사항 수행 내역서 (작성자: 김민준)

~~~
Thu Dec 31 05:49:59 KST 2026
x86_64
PRETTY_NAME="Ubuntu 22.04.5 LTS"
~~~

## 필수 증거 자료 체크리스트

- [ ] SSH 포트 20022, Root 원격 접속 차단 (1번)
- [ ] 방화벽 활성화, 20022/tcp·15034/tcp만 허용 (2번)
- [ ] 계정 3개, 그룹 2개 (3번)
- [ ] 디렉토리 구조, 권한, ACL (4번)
- [ ] Boot Sequence 5단계 [OK], Agent READY (6번)
- [ ] monitor.sh 실행 결과, 경고 (7번)
- [ ] monitor.log 누적 기록 (8번)
- [ ] crontab 매분 실행, 1분 후 로그 증가 (9번)

## 1. SSH

~~~
$ sudo sshd -T | grep -E '^(port|permitrootlogin) '
port 20022
permitrootlogin no
~~~

~~~
$ sudo ss -tulnp | grep sshd
tcp   LISTEN 0      128           0.0.0.0:20022      0.0.0.0:*    users:(("sshd",pid=6580,fd=3))            
tcp   LISTEN 0      128              [::]:20022         [::]:*    users:(("sshd",pid=6580,fd=4))            
~~~

## 2. 방화벽

~~~
$ sudo ufw status verbose
Status: active
Logging: on (low)
Default: deny (incoming), allow (outgoing), disabled (routed)
New profiles: skip

To                         Action      From
--                         ------      ----
20022/tcp                  ALLOW IN    Anywhere                  
15034/tcp                  ALLOW IN    Anywhere                  
20022/tcp (v6)             ALLOW IN    Anywhere (v6)             
15034/tcp (v6)             ALLOW IN    Anywhere (v6)             

~~~

## 3. 계정과 그룹

~~~
$ id agent-admin; id agent-dev; id agent-test
uid=1001(agent-admin) gid=1003(agent-admin) groups=1003(agent-admin),1001(agent-common),1002(agent-core)
uid=1002(agent-dev) gid=1004(agent-dev) groups=1004(agent-dev),1001(agent-common),1002(agent-core)
uid=1003(agent-test) gid=1005(agent-test) groups=1005(agent-test),1001(agent-common)
~~~

## 4. 디렉토리, 권한, ACL

~~~
$ sudo ls -ld /home/agent-admin /home/agent-admin/agent-app /home/agent-admin/agent-app/upload_files /home/agent-admin/agent-app/api_keys /home/agent-admin/agent-app/bin /var/log/agent-app
drwxr-x---+ 4 agent-admin agent-admin  4096 Dec 31 05:32 /home/agent-admin
drwxr-x---  5 agent-admin agent-common 4096 Dec 31 04:53 /home/agent-admin/agent-app
drwxrws---+ 2 agent-admin agent-core   4096 Dec 31 04:55 /home/agent-admin/agent-app/api_keys
drwxr-s---  2 agent-dev   agent-core   4096 Dec 31 05:27 /home/agent-admin/agent-app/bin
drwxrws---+ 2 agent-admin agent-common 4096 Dec 31 04:52 /home/agent-admin/agent-app/upload_files
drwxrws---+ 2 agent-admin agent-core   4096 Dec 31 05:27 /var/log/agent-app
~~~

~~~
$ sudo getfacl -p /home/agent-admin /home/agent-admin/agent-app/upload_files /home/agent-admin/agent-app/api_keys /var/log/agent-app
# file: /home/agent-admin
# owner: agent-admin
# group: agent-admin
user::rwx
group::r-x
group:agent-common:--x
mask::r-x
other::---

# file: /home/agent-admin/agent-app/upload_files
# owner: agent-admin
# group: agent-common
# flags: -s-
user::rwx
group::rwx
group:agent-common:rwx
mask::rwx
other::---
default:user::rwx
default:group::rwx
default:group:agent-common:rwx
default:mask::rwx
default:other::---

# file: /home/agent-admin/agent-app/api_keys
# owner: agent-admin
# group: agent-core
# flags: -s-
user::rwx
group::rwx
group:agent-core:rwx
mask::rwx
other::---
default:user::rwx
default:group::rwx
default:group:agent-core:rwx
default:mask::rwx
default:other::---

# file: /var/log/agent-app
# owner: agent-admin
# group: agent-core
# flags: -s-
user::rwx
group::rwx
group:agent-core:rwx
mask::rwx
other::---
default:user::rwx
default:group::rwx
default:group:agent-core:rwx
default:mask::rwx
default:other::---

~~~

## 5. 환경 변수와 키 파일

~~~
$ sudo -iu agent-admin env | grep '^AGENT_'
AGENT_UPLOAD_DIR=/home/agent-admin/agent-app/upload_files
AGENT_PORT=15034
AGENT_KEY_PATH=/home/agent-admin/agent-app/api_keys
AGENT_HOME=/home/agent-admin/agent-app
AGENT_LOG_DIR=/var/log/agent-app
~~~

~~~
$ sudo ls -l /home/agent-admin/agent-app/api_keys; sudo cat /home/agent-admin/agent-app/api_keys/t_secret.key
total 4
lrwxrwxrwx  1 root        agent-core 12 Dec 31 04:55 secret.key -> t_secret.key
-rw-r-----+ 1 agent-admin agent-core 19 Dec 31 04:53 t_secret.key
agent_api_key_test
~~~

## 6. Boot Sequence

~~~
$ sudo cat /home/agent-admin/boot.log | sed -r 's/\x1B\[[0-9;]*m//g' | tr -d '\r' | head -n 22
Script started on 2026-12-31 05:30:57+09:00 [TERM="xterm-256color" TTY="/dev/pts/8" COLUMNS="54" LINES="43"]
>>> Starting Agent Boot Sequence...
[1/5] Checking User Account               [OK]
   ... Running as service user 'agent-admin' (uid=1001)
[2/5] Verifying Environment Variables     [OK]
   ... All required Envs correct
[3/5] Checking Required Files             [OK]
   ... Verified 'secret.key' with correct key string.
[4/5] Checking Port Availability          [OK]
   ... Port 15034 is available.
[5/5] Verifying Log Permission            [OK]
   ... Log directory is writable: /var/log/agent-app
------------------------------------------------------------
All Boot Checks Passed!
Agent READY
2026-12-31 05:30:57,760 [INFO] [SafetyGuard] Process priority lowered (nice=10).
2026-12-31 05:30:57,760 [INFO] Agent listening at port 15034
2026-12-31 05:30:57,760 [INFO] === Agent Worker Started ===
2026-12-31 05:30:57,760 [INFO]    > Cycle: 0 -> 256MB/Lv10 -> 0
2026-12-31 05:30:57,760 [INFO] --- Step Info: Mode=UP, CPU Lv=1, Mem=0MB ---
2026-12-31 05:30:57,803 [INFO] [Memory] Increasing... (+25 MB) Total: 25 MB
2026-12-31 05:30:57,803 [INFO] [CPU] Occupy core for 1s (Level 1)
~~~

~~~
$ sudo ss -tlnp | grep 15034
LISTEN 0      1             0.0.0.0:15034      0.0.0.0:*    users:(("agent-app-linux",pid=19733,fd=4))
~~~

![Boot Sequence](6-boot.png)

## 7. monitor.sh 실행

~~~
$ sudo ls -l /home/agent-admin/agent-app/bin/monitor.sh
-rwxr-x--- 1 agent-dev agent-core 3967 Dec 31 05:27 /home/agent-admin/agent-app/bin/monitor.sh
~~~

~~~
$ sudo -u agent-admin /home/agent-admin/agent-app/bin/monitor.sh
====== SYSTEM MONITOR RESULT ======

[HEALTH CHECK]
Checking process 'agent-app'... [OK] (PID: 19733)
Checking port 15034... [OK]
Checking firewall... [OK] (active)

[RESOURCE MONITORING]
CPU Usage : 2.2%
MEM Usage : 14.3%
DISK Used : 1%

[WARNING] MEM threshold exceeded (14.3% > 10%)
[INFO] Log appended: /var/log/agent-app/monitor.log
~~~

![방화벽 꺼짐 경고](7-warning.png)

## 8. monitor.log

~~~
$ sudo tail -n 10 /var/log/agent-app/monitor.log
[2026-12-31 05:41:02] PID:19733 CPU:2.4% MEM:14.2% DISK_USED:1%
[2026-12-31 05:42:02] PID:19733 CPU:1.1% MEM:16.2% DISK_USED:1%
[2026-12-31 05:43:02] PID:19733 CPU:1.4% MEM:13.5% DISK_USED:1%
[2026-12-31 05:44:02] PID:19733 CPU:6.8% MEM:15.5% DISK_USED:1%
[2026-12-31 05:45:02] PID:19733 CPU:0.4% MEM:14.6% DISK_USED:1%
[2026-12-31 05:46:02] PID:19733 CPU:1.0% MEM:14.8% DISK_USED:1%
[2026-12-31 05:47:02] PID:19733 CPU:1.1% MEM:15.7% DISK_USED:1%
[2026-12-31 05:48:02] PID:19733 CPU:2.1% MEM:12.9% DISK_USED:1%
[2026-12-31 05:49:02] PID:19733 CPU:2.0% MEM:16.3% DISK_USED:1%
[2026-12-31 05:50:00] PID:19733 CPU:2.2% MEM:14.3% DISK_USED:1%
~~~

![로그 파일 10개 유지](8-rotate.png)

## 9. cron

~~~
$ sudo crontab -u agent-admin -l
* * * * * /home/agent-admin/agent-app/bin/monitor.sh > /home/agent-admin/cron_last.log 2>&1
~~~

~~~
$ date; sudo wc -l /var/log/agent-app/monitor.log; sleep 70; date; sudo wc -l /var/log/agent-app/monitor.log
Thu Dec 31 05:50:00 KST 2026
22 /var/log/agent-app/monitor.log
Thu Dec 31 05:51:10 KST 2026
24 /var/log/agent-app/monitor.log
~~~

![자동 실행으로 로그 증가](9-cron.png)

## 10. monitor.sh 소스 코드

~~~
$ sudo cat /home/agent-admin/agent-app/bin/monitor.sh
#!/usr/bin/env bash
# monitor.sh : 앱과 서버 상태를 점검하고 monitor.log 에 한 줄을 남긴다.
#   작성자: agent-dev   /   실행자: agent-admin (cron 매분)
#   종료 코드: 0 = 정상(경고 포함), 1 = 앱이 죽었거나 기록 불가

set -u                       # 정의하지 않은 변수를 쓰면 바로 알려준다
export LC_ALL=C              # 명령 출력 형식을 영어로 고정
PATH=/usr/local/sbin:/usr/local/bin:/usr/sbin:/usr/bin:/sbin:/bin   # cron 은 PATH 가 짧다
umask 007                    # 새 파일은 주인과 그룹만 읽고 쓴다

# 0) 환경 변수 (cron 은 로그인 설정을 읽지 않으므로 직접 읽는다)
ENV_FILE=/etc/profile.d/agent-app.sh
if [ -z "${AGENT_HOME:-}" ] && [ -r "$ENV_FILE" ]; then . "$ENV_FILE"; fi

PORT="${AGENT_PORT:-15034}"
LOG_DIR="${MONITOR_LOG_DIR:-${AGENT_LOG_DIR:-/var/log/agent-app}}"   # MONITOR_* 는 시험용
LOG_FILE="$LOG_DIR/monitor.log"
MAX_BYTES="${MONITOR_MAX_BYTES:-10485760}"   # 10MB
MAX_FILES=10                                 # monitor.log + .1 ~ .9
UFW_CONF="${UFW_CONF:-/etc/ufw/ufw.conf}"

echo "====== SYSTEM MONITOR RESULT ======"
echo
echo "[HEALTH CHECK]"

# 1) 앱 프로세스 (실패하면 종료)
printf "Checking process 'agent-app'... "
PID="$(pgrep -n '^agent-app' || pgrep -n -f 'python[0-9.]* .*agent_app\.py')"
if [ -z "$PID" ]; then
    echo "[FAIL]"
    echo "[ERROR] app process is not running" >&2
    exit 1
fi
echo "[OK] (PID: $PID)"

# 2) 포트 LISTEN (실패하면 종료)
printf "Checking port %s... " "$PORT"
if ! ss -ltn | awk '{print $4}' | grep -qE ":${PORT}\$"; then
    echo "[FAIL]"
    echo "[ERROR] TCP $PORT is not listening" >&2
    exit 1
fi
echo "[OK]"

# 3) 방화벽 (경고만)
#    'ufw status' 는 root 만 실행할 수 있어서, 누구나 읽을 수 있는 설정 파일을 확인한다
printf "Checking firewall... "
if grep -qs '^ENABLED=yes' "$UFW_CONF"; then
    echo "[OK] (active)"
else
    echo "[WARN]"
    echo "[WARNING] Firewall (UFW) is inactive"
fi

# 4) 자원 수집
#    CPU: /proc/stat 는 '부팅 후 누적값'이라 1초 간격으로 두 번 읽어 차이를 계산한다
read_cpu() {
    awk '/^cpu /{t=0; for(i=2;i<=9;i++) t+=$i; printf "%.0f %.0f\n", t, $5+$6; exit}' /proc/stat
}
read -r t1 i1 <<< "$(read_cpu)"
sleep 1
read -r t2 i2 <<< "$(read_cpu)"
CPU="$(awk -v t=$((t2 - t1)) -v i=$((i2 - i1)) 'BEGIN{ if (t <= 0) print "0.0"; else printf "%.1f", (t - i) * 100 / t }')"
MEM="$(awk '/^MemTotal:/{t=$2} /^MemAvailable:/{a=$2} END{printf "%.1f", (t - a) * 100 / t}' /proc/meminfo)"
DISK="$(df -P / | awk 'NR==2{sub("%","",$5); print $5}')"

echo
echo "[RESOURCE MONITORING]"
echo "CPU Usage : ${CPU}%"
echo "MEM Usage : ${MEM}%"
echo "DISK Used : ${DISK}%"
echo

# 5) 임계값 경고 (경고만)
over() { awk -v v="$1" -v l="$2" 'BEGIN{ exit !(v > l) }'; }
if over "$CPU" 20;  then echo "[WARNING] CPU threshold exceeded (${CPU}% > 20%)"; fi
if over "$MEM" 10;  then echo "[WARNING] MEM threshold exceeded (${MEM}% > 10%)"; fi
if over "$DISK" 80; then echo "[WARNING] DISK_USED threshold exceeded (${DISK}% > 80%)"; fi

# 6) 로그 용량 관리: 이번 줄을 쓰면 10MB 를 넘을 때 파일 번호를 하나씩 뒤로 민다
rotate_if_needed() {
    [ -f "$LOG_FILE" ] || return 0
    local size i
    size="$(stat -c %s "$LOG_FILE")"
    [ $((size + $1 + 1)) -gt "$MAX_BYTES" ] || return 0
    i=$((MAX_FILES - 1))
    rm -f "$LOG_FILE.$i"                 # 가장 오래된 파일 삭제
    while [ "$i" -gt 1 ]; do
        if [ -f "$LOG_FILE.$((i - 1))" ]; then mv -f "$LOG_FILE.$((i - 1))" "$LOG_FILE.$i"; fi
        i=$((i - 1))
    done
    mv -f "$LOG_FILE" "$LOG_FILE.1"
}

# 7) 로그 한 줄 기록
LINE="[$(date '+%Y-%m-%d %H:%M:%S')] PID:$PID CPU:${CPU}% MEM:${MEM}% DISK_USED:${DISK}%"
rotate_if_needed "${#LINE}"
if ! echo "$LINE" >> "$LOG_FILE"; then
    echo "[ERROR] cannot write $LOG_FILE" >&2
    exit 1
fi
echo "[INFO] Log appended: $LOG_FILE"
~~~

## 11. 설정 명령 기록

~~~bash
# SSH
printf 'Port 20022\nPermitRootLogin no\n' | sudo tee /etc/ssh/sshd_config.d/00-agent.conf
sudo sed -i -E 's/^[[:space:]]*Port[[:space:]]/#&/' /etc/ssh/sshd_config
sudo sshd -t
sudo systemctl enable ssh
sudo systemctl restart ssh
# 방화벽
sudo ufw default deny incoming
sudo ufw default allow outgoing
sudo ufw allow 20022/tcp
sudo ufw allow 15034/tcp
sudo ufw --force enable
# 계정, 그룹
sudo groupadd -f agent-common
sudo groupadd -f agent-core
for u in agent-admin agent-dev agent-test; do id $u >/dev/null 2>&1 || sudo useradd -m -s /bin/bash $u; done
sudo usermod -aG agent-common,agent-core agent-admin
sudo usermod -aG agent-common,agent-core agent-dev
sudo usermod -aG agent-common agent-test
# 디렉토리, 권한, ACL
H=/home/agent-admin/agent-app
sudo setfacl -m g:agent-common:--x /home/agent-admin
sudo install -d -o agent-admin -g agent-common -m 750  $H
sudo install -d -o agent-admin -g agent-common -m 2770 $H/upload_files
sudo install -d -o agent-admin -g agent-core   -m 2770 $H/api_keys
sudo install -d -o agent-dev   -g agent-core   -m 2750 $H/bin
sudo install -d -o agent-admin -g agent-core   -m 2770 /var/log/agent-app
sudo setfacl -m g:agent-common:rwx,d:g:agent-common:rwx,d:o::--- $H/upload_files
sudo setfacl -m g:agent-core:rwx,d:g:agent-core:rwx,d:o::--- $H/api_keys /var/log/agent-app
# 환경 변수, 키 파일, 앱
sudo tee /etc/profile.d/agent-app.sh   # 저장한 값은 5번 참고
echo agent_api_key_test | sudo tee $H/api_keys/t_secret.key
sudo chown agent-admin:agent-core $H/api_keys/t_secret.key
sudo chmod 640 $H/api_keys/t_secret.key
sudo install -o agent-admin -g agent-common -m 750 ~/mission/agent-app-linux-* $H/
# 제공 앱에 맞춘 키 경로 조정
sudo sed -i 's|^export AGENT_KEY_PATH=.*|export AGENT_KEY_PATH=$AGENT_HOME/api_keys|' /etc/profile.d/agent-app.sh
sudo ln -sfn t_secret.key $H/api_keys/secret.key
# monitor.sh 배치, cron
sudo install -o agent-dev -g agent-core -m 750 ~/mission/monitor.sh $H/bin/monitor.sh
echo '* * * * * /home/agent-admin/agent-app/bin/monitor.sh > /home/agent-admin/cron_last.log 2>&1' | sudo crontab -u agent-admin -
sudo systemctl enable --now cron
~~~

## 12. 과제 명세와 다르게 조정한 점

과제 명세의 AGENT_KEY_PATH는 키 파일 경로지만, 제공 앱은 폴더 경로와 secret.key를 요구했다. 환경 변수를 폴더 경로로 바꾸고 secret.key → t_secret.key 링크를 추가했다.
