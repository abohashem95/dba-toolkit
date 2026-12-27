#!/bin/bash
#
# rac_19c_node_prep.sh
#
# Purpose : Prepares a Linux node for Oracle 19c RAC: packages, OS groups and users, directories and shell environment.
# Tested  : 19c on RHEL / Oracle Linux 8
# Changes : Installs packages, creates groups/users/directories. SELinux and firewall changes are opt-in.
# Usage   : As root on every node:
#             ./rac_19c_node_prep.sh              # dry run, prints the commands
#             APPLY=yes NODE_NUMBER=1 ./rac_19c_node_prep.sh
#           Optional: SELINUX_PERMISSIVE=yes DISABLE_FIREWALL=yes
#
# Author  : Mohamed Abouhashem

set -euo pipefail

APPLY="${APPLY:-no}"
NODE_NUMBER="${NODE_NUMBER:-1}"
DB_NAME="${DB_NAME:-orcl}"
GRID_BASE="${GRID_BASE:-/grid/base}"
GRID_HOME="${GRID_HOME:-/grid/home}"
ORACLE_BASE="${ORACLE_BASE:-/oracle/base}"
ORACLE_HOME="${ORACLE_HOME:-/oracle/base/home}"
SELINUX_PERMISSIVE="${SELINUX_PERMISSIVE:-no}"
DISABLE_FIREWALL="${DISABLE_FIREWALL:-no}"

run() {
    if [[ "$APPLY" == "yes" ]]; then
        "$@"
    else
        printf 'DRY-RUN: %s\n' "$*"
    fi
}

[[ "$APPLY" != "yes" || $EUID -eq 0 ]] || { echo "Run as root." >&2; exit 1; }

# --- 1. Packages -------------------------------------------------------------
# On Oracle Linux the preinstall RPM also sets kernel parameters and limits.
# On RHEL it is not in the default repositories: the list below covers the
# packages only, so set kernel parameters and limits yourself (cluvfy shows gaps).
if [[ -f /etc/oracle-release ]]; then
    run dnf install -y oracle-database-preinstall-19c
else
    run dnf install -y bc binutils elfutils-libelf elfutils-libelf-devel \
        fontconfig-devel glibc glibc-devel ksh libaio libaio-devel libXrender \
        libXrender-devel libX11 libXau libXi libXtst libgcc libibverbs librdmacm \
        libnsl libstdc++ libstdc++-devel libxcb make policycoreutils \
        policycoreutils-python-utils smartmontools sysstat
fi
run dnf install -y net-tools nfs-utils bind-utils xorg-x11-xauth unzip

# --- 2. Groups and users -----------------------------------------------------
# Same numeric IDs on every node, otherwise shared storage permissions break.
for entry in oinstall:54321 dba:54322 oper:54323 backupdba:54324 dgdba:54325 \
             kmdba:54326 asmdba:54327 asmoper:54328 asmadmin:54329 racdba:54330; do
    getent group "${entry%:*}" >/dev/null || run groupadd -g "${entry#*:}" "${entry%:*}"
done

id oracle >/dev/null 2>&1 || run useradd -u 54321 -g oinstall oracle
run usermod -g oinstall -aG dba,oper,backupdba,dgdba,kmdba,asmdba,racdba oracle

id grid >/dev/null 2>&1 || run useradd -u 54322 -g oinstall grid
run usermod -g oinstall -aG dba,asmadmin,asmdba,asmoper,racdba grid

# --- 3. Directories ----------------------------------------------------------
run mkdir -p "$GRID_BASE" "$GRID_HOME" "$ORACLE_BASE" "$ORACLE_HOME"
run chown -R grid:oinstall "$GRID_BASE" "$GRID_HOME"
run chown -R oracle:oinstall "$ORACLE_BASE" "$ORACLE_HOME"
run chmod -R 775 "$GRID_BASE" "$GRID_HOME" "$ORACLE_BASE" "$ORACLE_HOME"

# --- 4. Shell environment ----------------------------------------------------
# One environment per owner: mixing grid and database homes in a single profile
# means the last ORACLE_HOME silently wins.
write_profile() {
    local user="$1" base="$2" home="$3" sid="$4" file
    file="/home/${user}/.oracle_env"
    if [[ "$APPLY" != "yes" ]]; then
        echo "DRY-RUN: write ${file} (ORACLE_HOME=${home}, ORACLE_SID=${sid})"
        return
    fi
    cat > "$file" <<EOF
export ORACLE_BASE=${base}
export ORACLE_HOME=${home}
export ORACLE_SID=${sid}
export PATH=\$ORACLE_HOME/bin:/usr/sbin:/usr/local/bin:\$PATH
export LD_LIBRARY_PATH=\$ORACLE_HOME/lib:/lib:/usr/lib
# Lets the 19.3 installer run on an EL8 release it does not recognise
export CV_ASSUME_DISTID=OEL8.1
EOF
    chown "${user}:oinstall" "$file"
    grep -q '\.oracle_env' "/home/${user}/.bash_profile" ||
        echo '. ~/.oracle_env' >> "/home/${user}/.bash_profile"
}

write_profile grid   "$GRID_BASE"   "$GRID_HOME"   "+ASM${NODE_NUMBER}"
write_profile oracle "$ORACLE_BASE" "$ORACLE_HOME" "${DB_NAME}${NODE_NUMBER}"

# --- 5. Optional OS security settings ----------------------------------------
# Only if your security policy allows it; otherwise keep them on and open the
# required ports between the cluster nodes instead.
if [[ "$SELINUX_PERMISSIVE" == "yes" ]]; then
    run sed -i 's/^SELINUX=.*/SELINUX=permissive/' /etc/selinux/config
    run setenforce 0
fi
if [[ "$DISABLE_FIREWALL" == "yes" ]]; then
    run systemctl disable --now firewalld
fi

# --- Manual steps ------------------------------------------------------------
cat <<'EOF'

Next, by hand:
  1. Set passwords:           passwd grid ; passwd oracle
  2. /etc/hosts (every node):
       <PUBLIC_IP_NODE1>    <NODE1>
       <PUBLIC_IP_NODE2>    <NODE2>
       <VIP_NODE1>          <NODE1>-vip
       <VIP_NODE2>          <NODE2>-vip
       <PRIVATE_IP_NODE1>   <NODE1>-priv
       <PRIVATE_IP_NODE2>   <NODE2>-priv
     Register the SCAN name in DNS with three addresses, not in /etc/hosts.
  3. SSH equivalence, as grid and then as oracle, from each node:
       ssh-keygen -t rsa -b 4096
       ssh-copy-id <NODE1>
       ssh-copy-id <NODE2>
  4. OpenSSH 8 can make the 19.3 installer fail while copying files. If it does,
     wrap scp for the duration of the install only, then restore it:
       cp -p /usr/bin/scp /usr/bin/scp.orig
       printf '#!/bin/sh\n/usr/bin/scp.orig -T "$@"\n' > /usr/bin/scp
       # after installation
       mv /usr/bin/scp.orig /usr/bin/scp
  5. Configure shared storage for ASM, then run cluvfy before the installer:
       ./runcluvfy.sh stage -pre crsinst -n <NODE1>,<NODE2> -verbose
EOF
