#!/bin/bash

# IP, default to localhost
host=127.0.0.1
# Port, default to 9030
port=9030
# Database username, default to root
sr_user=root
# Database password
sr_password=""
# Current user executing the script
exe_user=$(whoami)
# Operation to execute
opt_flag=""

if [[ $1 = "--help" ]]; then
    # Output usage information
    echo "----------------------------------------------------------------------------------------------"
    echo "| NOTE: Please execute this script on the manager deployment node                           |"
    echo "----------------------------------------------------------------------------------------------"
    echo "| Input Parameters:                                                                          |"
    echo "----------------------------------------------------------------------------------------------"
    echo "|   -h Specify SR cluster node IP    |  Default: 127.0.0.1                       |  Optional |"
    echo "|   -P Specify SR cluster Query port |  Default: 9030                            |  Optional |"
    echo "|   -u SR cluster username           |  Default: root                            |  Optional |"
    echo "|   -p Specify SR cluster password   |  Default empty, omit if empty             |  Optional |"
    echo "----------------------------------------------------------------------------------------------"
    echo "|   -o Modify cluster node config    |  Default empty (view only),               |  Optional |"
    echo "|                                    |  Specify 'update' to update system params |           |"
    echo "----------------------------------------------------------------------------------------------"
    echo "|   -l Specify nodes to operate      |  Default empty (connect SR to get cluster |  Optional |"
    echo "|                                    |  nodes), separate nodes with space/comma  |           |"
    echo "|                                    |  Example to modify nodes (omit -o to view)|           |"
    echo "|                                    |  ./env_check.sh -l '10.0.0.1 10.0.0.2' -oupdate      |"
    echo "----------------------------------------------------------------------------------------------"
    echo "| Output Information:                                                                        |"
    echo "----------------------------------------------------------------------------------------------"
    echo "|   Green:Passed  Red:Failed  Blue:Requires config file change  Yellow:Title                |"
    echo "----------------------------------------------------------------------------------------------"
    exit 0
fi

while getopts ":h:P:u:p:o:l:" opt; do
    case "$opt" in
    h)
        # Assign IP
        host="$OPTARG"
        ;;
    P)
        # Assign SR cluster query port
        port="${OPTARG}"
        ;;
    u)
        # Assign user
        sr_user="${OPTARG}"
        ;;
    p)
        # Assign password
        sr_password="${OPTARG}"
        ;;
    o)
        # Operation to perform, update executes update operation
        opt_flag="${OPTARG}"
        ;;
    l)
        # Node list
        node_list="${OPTARG}"
        ;;
    ?)
        echo "Unknown parameter"
        exit 1
        ;;
    esac
done

# green:passed red:failed blue:requires config change yellow:title
function echo_color() {
    if [ $1 == "green" ]; then
        echo -e "\033[32;40m$2\033[0m"
    elif [ $1 == "red" ]; then
        echo -e "\033[31;40m$2\033[0m"
    elif [ $1 == "yellow" ]; then
        echo -e "\033[33;40m$2\033[0m"
    elif [ $1 == "blue" ]; then
        echo -e "\033[34;40m$2\033[0m"
    fi
}

# Extract IP address from string, supports formats like 192.168.100.111 or 192.168.100.111_9010_12331212979421794
function extract_ip() {
    # Use regex to match IP address part
    echo "$1" | sed -E 's/^([0-9]{1,3}\.[0-9]{1,3}\.[0-9]{1,3}\.[0-9]{1,3}).*/\1/'
}

# Output table
function echo_table() {
    # Set column delimiter and table border
    delimiter=","
    border=""
    line="-"
    # Convert text to formatted table
    table=$(echo -e "$*" | column -s "$delimiter" -t -o " | ")

    # Add column separators
    separator=$(echo "$table" | head -n 1 | sed 's/[^|]/-/g')
    output=$(echo "$table" | sed "1s/^/$border/; 2s/|$/$border/; s/|$/$border/")

    # Add row separators
    # lines=$(echo "$output" | wc -l)
    # line_separator=$(printf "%-${#separator}s" "$line" | tr " " "$line")
    # final_output=$(echo "$output" | awk -v l="$lines" -v s="$line_separator" 'NR == 2 {print s} {print}')

    # Output table
    echo "$output"
}

# Process if using comma delimiter
if [[ -n $(echo $node_list | grep ',') ]]; then
    node_list=${node_list//,/ }
fi

if [[ ! -n $node_list ]]; then
    # Add logic check
    if [[ -n $sr_password ]]; then
        checkBeIpCol=$(mysql -h ${host} -u ${sr_user} -P ${port} -p${sr_password} -e "show backends;" 2>/dev/null | awk 'NR==2{print $2}' 2>/dev/null)
    else
        checkBeIpCol=$(mysql -h ${host} -u ${sr_user} -P ${port} -e "show backends;" | awk 'NR==2{print $2}')
    fi

    # BE column location, default to second column
    if [[ $checkBeIpCol == "default_cluster" ]]; then
        if [[ -n $sr_password ]]; then
            # Extract IP address part
            feIps=$(mysql -h ${host} -u ${sr_user} -P ${port} -p${sr_password} -e "show frontends;" 2>/dev/null | awk 'NR!=1{print $2}' | while read ip_str; do extract_ip "$ip_str"; done)
            beIps=$(mysql -h ${host} -u ${sr_user} -P ${port} -p${sr_password} -e "show backends;" 2>/dev/null | awk 'NR!=1{print $3}' | while read ip_str; do extract_ip "$ip_str"; done)
        else
            # Extract IP address part
            feIps=$(mysql -h ${host} -u ${sr_user} -P ${port} -e "show frontends;" | awk 'NR!=1{print $2}' | while read ip_str; do extract_ip "$ip_str"; done)
            beIps=$(mysql -h ${host} -u ${sr_user} -P ${port} -e "show backends;" | awk 'NR!=1{print $3}' | while read ip_str; do extract_ip "$ip_str"; done)
        fi
    else
        if [[ -n $sr_password ]]; then
            # Extract IP address part
            feIps=$(mysql -h ${host} -u ${sr_user} -P ${port} -p${sr_password} -e "show frontends;" 2>/dev/null | awk 'NR!=1{print $2}' | while read ip_str; do extract_ip "$ip_str"; done)
            beIps=$(mysql -h ${host} -u ${sr_user} -P ${port} -p${sr_password} -e "show backends;" 2>/dev/null | awk 'NR!=1{print $2}' | while read ip_str; do extract_ip "$ip_str"; done)
        else
            # Extract IP address part
            feIps=$(mysql -h ${host} -u ${sr_user} -P ${port} -e "show frontends;" | awk 'NR!=1{print $2}' | while read ip_str; do extract_ip "$ip_str"; done)
            beIps=$(mysql -h ${host} -u ${sr_user} -P ${port} -e "show backends;" | awk 'NR!=1{print $2}' | while read ip_str; do extract_ip "$ip_str"; done)
        fi
    fi
    # If no results found based on input cluster information, prompt user to check
    if [[ -z $feIps && -z $beIps ]]; then
        echo_color yellow "No node information found, please check if the input parameters (IP, user, port, password) are correct!"
        exit 1
    fi
fi

# Execute command on other nodes
function sshcheck() {
    echo -e $(ssh ${exe_user}@${1} ${2})
}

# Execute update on other nodes
function sshUpdate() {
    ssh ${exe_user}@${1} ${2}
}

## Check if SWAPPINESS is disabled on each node
function check_swap() {
    if [[ "0" = $(sshcheck $1 "cat /proc/sys/vm/swappiness | grep ^0$") && (-n $(sshcheck $1 'cat /etc/sysctl.conf | grep "^vm.swappiness=0$"') || -n $(sshcheck $1 'cat /etc/sysctl.conf | grep "^vm.swappiness = 0$"')) ]]; then
        echo_color green "swp check pass"
    elif [[ "0" = $(sshcheck $1 "cat /proc/sys/vm/swappiness | grep ^0$") && !(-n $(sshcheck $1 'cat /etc/sysctl.conf | grep "^vm.swappiness=0$"') || -n $(sshcheck $1 'cat /etc/sysctl.conf | grep "^vm.swappiness = 0$"')) ]]; then
        echo_color red "/etc/sysctl.conf"
    else
        echo_color red "$(sshcheck $1 "cat /proc/sys/vm/swappiness")"
    fi
}

# Check file descriptor limit
function check_ulimitn() {
    ulimitnNum=$(sshcheck $1 "ulimit -n")
    if [[ "655350" -le $ulimitnNum ]]; then
        echo_color green "ulimit -n: $ulimitnNum"
    else
        echo_color red "ulimit -n: $ulimitnNum"
        echo_color red "/etc/security/limits.conf"
    fi
}

# Check JAVA_HOME and JDK version
function jdk_check() {
    if [ -z $(sshcheck $1 'source /etc/profile && echo $JAVA_HOME') ]; then
        echo_color red "JAVA_HOME not set"
    else
        jdk_version=$(sshcheck $1 'source /etc/profile && echo $JAVA_HOME')
        echo_color green ${jdk_version##*/}
    fi

}

# Check overcommit
function check_overcommit() {
    if [[ "1" = $(sshcheck $1 "cat /proc/sys/vm/overcommit_memory" | grep "^1$") && (-n $(sshcheck $1 'cat /etc/sysctl.conf | grep "^vm.overcommit_memory=1$"') || -n $(sshcheck $1 'cat /etc/sysctl.conf | grep "^vm.overcommit_memory = 1$"')) ]]; then
        echo_color green "ome check pass"
    elif [[ "1" = $(sshcheck $1 "cat /proc/sys/vm/overcommit_memory" | grep "^1$") && !(-n $(sshcheck $1 'cat /etc/sysctl.conf | grep "^vm.overcommit_memory=1$"') || -n $(sshcheck $1 'cat /etc/sysctl.conf | grep "^vm.overcommit_memory = 1$"')) ]]; then
        echo_color red "/etc/sysctl.conf"
    else
        echo_color red "$(sshcheck $1 "cat /proc/sys/vm/overcommit_memory")"
    fi
}

# Check cpu
function cpu_check() {
    if [[ -n $(sshcheck $1 "cat /proc/cpuinfo" | grep "avx2") ]]; then
        echo_color green "$(sshcheck $1 "cat /proc/cpuinfo | grep -c processor") vcpu"
    else
        echo_color red "cpu not support avx2"
    fi
}

# Check max process number
function check_ulimitu() {
    ulimituNum=$(sshcheck $1 "ulimit -u")
    if [[ "65535" -le $ulimituNum ]]; then
        echo_color green "ulimit -u: $ulimituNum"
    else
        echo_color red "ulimit -u: $ulimituNum"
        echo_color red "/etc/security/limits.conf"
    fi
    # if [[ -n $(cat /etc/security/limits.conf | grep -w "^soft nofile 65536$") && -n $(cat /etc/security/limits.conf | grep -w"^hard nofile 65536$") ]]; then
    #   NUM_LIMIT=1
    # else
    #   NUM_LIMIT=2
    # fi

    # if [[ (-n $(cat /etc/sysctl.conf | grep "^vm.max_map_count=655360$") || -n $(cat /etc/sysctl.conf | grep "vm.max_map_count = 655360$")) ]]; then
    #   NUM_LIMIT=1
    # else
    #   NUM_LIMIT=2
    # fi
}

# Check Huge Pages. This interferes with the memory allocator and causes performance degradation.
function hugepage_check() {
    if [[ -n $(sshcheck $1 "cat /sys/kernel/mm/transparent_hugepage/enabled | grep '\[madvise\]'") ]]; then
        echo_color green "$(sshcheck $1 "cat /sys/kernel/mm/transparent_hugepage/enabled")"
    else
        echo_color red "$(sshcheck $1 "cat /sys/kernel/mm/transparent_hugepage/enabled")"
    fi
}

# Check somaxconn socket listen backlog limit
function check_somaxconn() {
    if [[ 1024 -le $(sshcheck $1 "cat /proc/sys/net/core/somaxconn") && (-n $(sshcheck $1 'cat /etc/sysctl.conf | grep -E "^net.core.somaxconn=[0-9]{4,}$"')) ]]; then
        echo_color green "som check pass"
    elif [[ 1024 -le $(sshcheck $1 "cat /proc/sys/net/core/somaxconn") && !(-n $(sshcheck $1 'cat /etc/sysctl.conf | grep -E "^net.core.somaxconn=[0-9]{4,}$"')) ]]; then
        echo_color red "/etc/sysctl.conf"
    else
        echo_color red "$(sshcheck $1 "cat /proc/sys/net/core/somaxconn")"
    fi
}

# Check tcp_abort_on_overflow, expected value is 1
# 0: If accept queue is full, the server drops the ack from the client;
# 1: If accept queue is full, server sends a RST packet to client, indicating to discard this handshake process and this connection;
function check_tcp_overflow() {
    if [[ "1" = $(sshcheck $1 "cat /proc/sys/net/ipv4/tcp_abort_on_overflow") ]]; then
        echo_color green "tcp check pass"
    else
        echo_color red "$(sshcheck $1 "cat /proc/sys/net/ipv4/tcp_abort_on_overflow")"
    fi
}

# Check clock synchronization
function check_clock() {
    echo " $(sshcheck $1 "date +'%Y-%m-%d %H:%M:%S'") "
}

# check SELINUX setenforce 0
check_selinux() {
    if [[ "Disabled" = $(sshcheck $1 "$(which getenforce)") && (-n $(sshcheck $1 'grep -i "^SELINUX=disabled" /etc/selinux/config')) ]]; then
        echo_color green "selinux check pass"
    elif [[ "Disabled" = $(sshcheck $1 "$(which getenforce)") && !(-n $(sshcheck $1 'grep -i "^SELINUX=disabled" /etc/selinux/config')) ]]; then
        echo_color red "/etc/selinux/config"
    else
        echo_color red "$(sshcheck $1 "$(which getenforce)")"
    fi
}

# check FE process max processes
check_FE_pid_ulimitu() {
    pid=$(sshcheck $1 "ps -ef | grep com.starrocks.StarRocksFE |grep -v grep| awk -F\" \" '{print \$2}'  |head -n 1")
    result=$(sshcheck $1 "cat /proc/$pid/limits | grep \"Max processes\" |grep -v grep| awk '{print \"Soft Limit:\"\$3,\"Hard Limit:\"\$4}'")
    if [ -z "$result" ]; then
        echo_color red "No process limits found"
        return
    fi
    
    # Extract soft limit value
    soft_limit=$(echo $result | awk '{print $2}' | sed 's/Limit://')
    if [ "$soft_limit" = "unlimited" ]; then
        echo_color green "$result"
    elif [ "$soft_limit" -lt 65535 ]; then
        echo_color red "$result"
    else
        echo_color green "$result"
    fi
}

# check FE process max open files
check_FE_pid_ulimitn() {
    pid=$(sshcheck $1 "ps -ef | grep com.starrocks.StarRocksFE |grep -v grep| awk -F\" \" '{print \$2}'  |head -n 1")
    result=$(sshcheck $1 "cat /proc/$pid/limits | grep \"Max open files\" |grep -v grep| awk '{print \"Soft Limit:\"\$4,\"Hard Limit:\"\$5}'")
    if [ -z "$result" ]; then
        echo_color red "No process limits found"
        return
    fi
    
    # Extract soft limit value
    soft_limit=$(echo $result | awk '{print $2}' | sed 's/Limit://')
    if [ "$soft_limit" = "unlimited" ]; then
        echo_color green "$result"
    elif [ "$soft_limit" -lt 655350 ]; then
        echo_color red "$result"
    else
        echo_color green "$result"
    fi
}

# check BE process max processes
check_BE_pid_ulimitu() {
    pid=$(sshcheck $1 "ps -ef  | grep /lib/starrocks_be |grep -v grep| awk -F\" \" '{print \$2}'  |head -n 1")
    if [ -z "$pid" ]; then
        pid=$(sshcheck $1 "ps -ef | grep /bin/start_be.sh |grep -v grep| awk -F\" \" '{print \$2}'  |head -n 1")
    fi
    
    if [ -z "$pid" ]; then
        echo_color red "BE process not found"
        return
    fi
    
    if ! sshcheck $1 "test -f /proc/$pid/limits" >/dev/null 2>&1; then
        echo_color red "Cannot access process limits"
        return
    fi
    
    result=$(sshcheck $1 "cat /proc/$pid/limits | grep \"Max processes\" |grep -v grep| awk '{print \"Soft Limit:\"\$3,\"Hard Limit:\"\$4}'")
    if [ -z "$result" ]; then
        echo_color red "No process limits found"
        return
    fi
    
    # Extract soft limit value
    soft_limit=$(echo $result | awk '{print $2}' | sed 's/Limit://')
    if [ "$soft_limit" = "unlimited" ]; then
        echo_color green "$result"
    elif [ "$soft_limit" -lt 65535 ]; then
        echo_color red "$result"
    else
        echo_color green "$result"
    fi
}

# check BE process max open files
check_BE_pid_ulimitn() {
    pid=$(sshcheck $1 "ps -ef  | grep /lib/starrocks_be |grep -v grep| awk -F\" \" '{print \$2}'  |head -n 1")
    if [ -z "$pid" ]; then
        pid=$(sshcheck $1 "ps -ef | grep /bin/start_be.sh |grep -v grep| awk -F\" \" '{print \$2}'  |head -n 1")
    fi
    
    if [ -z "$pid" ]; then
        echo_color red "BE process not found"
        return
    fi
    
    if ! sshcheck $1 "test -f /proc/$pid/limits" >/dev/null 2>&1; then
        echo_color red "Cannot access process limits"
        return
    fi
    
    result=$(sshcheck $1 "cat /proc/$pid/limits | grep \"Max open files\" |grep -v grep| awk '{print \"Soft Limit:\"\$4,\"Hard Limit:\"\$5}'")
    if [ -z "$result" ]; then
        echo_color red "No process limits found"
        return
    fi
    
    # Extract soft limit value
    soft_limit=$(echo $result | awk '{print $2}' | sed 's/Limit://')
    if [ "$soft_limit" = "unlimited" ]; then
        echo_color green "$result"
    elif [ "$soft_limit" -lt 655350 ]; then
        echo_color red "$result"
    else
        echo_color green "$result"
    fi
}

# FE node check JVM configuration size ps -ef |grep "com.starrocks.StarRocksFE" |grep -v grep| awk '{for(i=1;i<=NF;i++) if ($i ~ /-Xmx[0-9]*m/) print $i}'
check_Xmx() {
    xmx=$(sshcheck $1 "ps -ef | grep "com.starrocks.StarRocksFE"|grep -v grep| awk '{for(i=1;i<=NF;i++) if (\$i ~ /-Xmx[0-9]*m/) print \$i}'|head -n 1 ")
    echo_color green "$xmx"
}

# Check node memory
check_sys_mem() {
    sys_mem=$(sshcheck $1 "free -h | awk 'NR==2{print \"total:\"\$2,\"used:\"\$3}' ")
    echo_color green "$sys_mem"
}

# Check OOM
check_oom_error() {
    if [[ -z $(sshcheck $1 'dmesg -T|grep "Out of memory: Kill process" | grep "starrocks"') ]]; then
        echo_color green "No OOM"
    else
        echo_color red "OOM has occurred!"
    fi
}

# Check for memory fault
check_mem_error() {
    if [[ -z $(sshcheck $1 'dmesg -T|grep -i "DRAM ECC error detected"') ]]; then
        echo_color green "No memory fault"
    else
        echo_color red "Need to check mem"
    fi
}

# Check disk properties
check_disk_prop() {
    hdd_num=$(sshcheck $1 " lsblk -d -o name,rota | grep -c '1$'")
    ssd_num=$(sshcheck $1 " lsblk -d -o name,rota | grep -c '0$'")
    sum_disk=$((hdd_num + ssd_num))
    echo_color green "sum_disk:$sum_disk hdd_num:$hdd_num ssd_num:$ssd_num"
}

# Check the number of VMAs (virtual memory areas) that a process can have
function check_max_map_count() {
    # Get total memory in GB
    total_mem_gb=$(sshcheck $1 "free -g | awk 'NR==2{print \$2}'")
    
    # Determine required max_map_count based on memory size
    required_max_map_count=262144  # Default for 32GB
    if [ $total_mem_gb -ge 1000 ]; then
        required_max_map_count=8388608
    elif [ $total_mem_gb -ge 500 ]; then
        required_max_map_count=4194304
    elif [ $total_mem_gb -ge 240 ]; then
        required_max_map_count=2097152
    elif [ $total_mem_gb -ge 120 ]; then
        required_max_map_count=1048576
    elif [ $total_mem_gb -ge 60 ]; then
        required_max_map_count=524288
    fi

    current_max_map_count=$(sshcheck $1 "$(which sysctl) -a 2>/dev/null|grep -w 'vm.max_map_count'"|awk -F '[= ]+' '{print $2}')
    
    if [[ $current_max_map_count -ge $required_max_map_count && (-n $(sshcheck $1 "cat /etc/sysctl.conf | grep -E '^vm.max_map_count=[0-9]+$'")) ]]; then
        echo_color green "max_map_count check pass (${current_max_map_count} >= ${required_max_map_count})"
    elif [[ $current_max_map_count -ge $required_max_map_count && !(-n $(sshcheck $1 "cat /etc/sysctl.conf | grep -E '^vm.max_map_count=[0-9]+$'")) ]]; then
        echo_color red "check max_map_count in /etc/sysctl.conf"
    else
        echo_color red "current: ${current_max_map_count}, required: ${required_max_map_count}"
    fi
}

# Add system parameter check
function checkVariables() {
    sr_version=$(mysql -h ${host} -u ${sr_user} -P ${port} -p${sr_password} -e "select current_version();" 2>/dev/null | awk 'NR==2{print $1}' 2>/dev/null)
    enable_pipeline=$(mysql -h ${host} -u ${sr_user} -P ${port} -p${sr_password} -e "show variables like 'enable_pipeline_engine';" 2>/dev/null | awk 'NR==2{print $2}' 2>/dev/null)
    dop=$(mysql -h ${host} -u ${sr_user} -P ${port} -p${sr_password} -e "show variables like 'pipeline_dop';" 2>/dev/null | awk 'NR==2{print $2}' 2>/dev/null)
    para=$(mysql -h ${host} -u ${sr_user} -P ${port} -p${sr_password} -e "show variables like 'parallel_fragment_exec_instance_num';" 2>/dev/null | awk 'NR==2{print $2}' 2>/dev/null)
    release_version="2.5.0"
    # Compare version numbers
    if [[ $(echo -e "$sr_version\n$release_version" | sort -V | tail -n1) == $sr_version ]]; then
        enable_profile=$(mysql -h ${host} -u ${sr_user} -P ${port} -p${sr_password} -e "show variables like '%enable_profile%';" 2>/dev/null | awk 'NR==2{print $2}' 2>/dev/null)
    else
        enable_profile=$(mysql -h ${host} -u ${sr_user} -P ${port} -p${sr_password} -e "show variables like '%is_report_success%';" 2>/dev/null | awk 'NR==2{print $2}' 2>/dev/null)
    fi
    echo_color yellow "System parameter check:"
    echo_color green "starrocks version: $sr_version "
    echo_color green "enable_pipeline_engine: $enable_pipeline "
    echo_color green "pipeline_dop: $dop "
    echo_color green "parallel_fragment_exec_instance_num: $para "
    echo_color green "enable_profile: $enable_profile "
}

# Modify parameters
# SELINUX setenforce 0
change_selinux() {
    sshUpdate $1 'setenforce 0'
    if [[ -z $(sshUpdate $1 'grep "^SELINUX=" /etc/selinux/config') ]]; then
        sshUpdate $1 'echo "SELINUX=disabled" >> /etc/selinux/config'
    else
        sshUpdate $1 'sed -i "s/^SELINUX *=.*/SELINUX=disabled/" /etc/selinux/config'
    fi
    if [[ -n $(sshUpdate $1 'grep "^SELINUXTYPE" /etc/selinux/config') ]]; then
        sshUpdate $1 'sed -i "s/^SELINUXTYPE *=.*/#SELINUXTYPE/" /etc/selinux/config'
    fi
    SELINUX=$(sshUpdate $1 'grep "^SELINUX=" /etc/selinux/config')
    echo -e "SELINUX:"${SELINUX##*=}
}

# hugepage madvise
function change_huge() {
    sshUpdate $1 'echo madvise > /sys/kernel/mm/transparent_hugepage/defrag'
    sshUpdate $1 'echo madvise > /sys/kernel/mm/transparent_hugepage/enabled'
    sshUpdate $1 'chmod +x /etc/rc.d/rc.local'
    sshUpdate $1 'echo "echo madvise > /sys/kernel/mm/transparent_hugepage/defrag" >> /etc/rc.local'
    sshUpdate $1 'echo "echo madvise > /sys/kernel/mm/transparent_hugepage/enabled" >> /etc/rc.local'
    echo -e "hugepage:"$(sshUpdate $1 'cat /sys/kernel/mm/transparent_hugepage/defrag')
}

#swappiness 0
function change_swap() {
    sshUpdate $1 'echo "0" > /proc/sys/vm/swappiness'
    if [[ -z $(sshUpdate $1 'grep "vm.swappiness" /etc/sysctl.conf') ]]; then
        sshUpdate $1 'echo "vm.swappiness=0" >> /etc/sysctl.conf'
    else
        sshUpdate $1 'sed -i "s/^vm.swappiness *=.*/vm.swappiness=0/" /etc/sysctl.conf'
    fi
}

# overcommit_memory 1
function change_overcommit() {
    sshUpdate $1 'echo "1" >> /proc/sys/vm/overcommit_memory'
    if [[ -z $(sshUpdate $1 'grep "vm.overcommit_memory" /etc/sysctl.conf') ]]; then
        sshUpdate $1 'echo "vm.overcommit_memory=1" >> /etc/sysctl.conf'
    else
        sshUpdate $1 'sed -i "s/^vm.overcommit_memory *=.*/vm.overcommit_memory=1/" /etc/sysctl.conf'
    fi
}

# somaxconn 1024
function change_somaxconn() {
    sshUpdate $1 'echo "1024" >> /proc/sys/net/core/somaxconn'
    if [[ -z $(sshUpdate $1 'grep "net.core.somaxconn" /etc/sysctl.conf') ]]; then
        sshUpdate $1 'echo "net.core.somaxconn=1024" >> /etc/sysctl.conf'
    else
        sshUpdate $1 'sed -i "s/^net.core.somaxconn *=.*/net.core.somaxconn=1024/" /etc/sysctl.conf'
    fi
}

#tcp_abort_on_overflow 1
function change_tcp() {
    sshUpdate $1 'echo "1" >> /proc/sys/net/ipv4/tcp_abort_on_overflow'
    if [[ -z $(sshUpdate $1 'grep "net.ipv4.tcp_abort_on_overflow" /etc/sysctl.conf') ]]; then
        sshUpdate $1 'echo "net.ipv4.tcp_abort_on_overflow=1" >> /etc/sysctl.conf'
    else
        sshUpdate $1 'sed -i "s/^net.ipv4.tcp_abort_on_overflow *=.*/net.ipv4.tcp_abort_on_overflow=1/" /etc/sysctl.conf'
    fi
}

# Set max_map_count parameter 1
function change_mmc() {
    # Get total memory in GB
    total_mem_gb=$(sshcheck $1 "free -g | awk 'NR==2{print \$2}'")
    
    # Determine required max_map_count based on memory size
    required_max_map_count=262144  # Default for 32GB
    if [ $total_mem_gb -ge 1000 ]; then
        required_max_map_count=8388608
    elif [ $total_mem_gb -ge 500 ]; then
        required_max_map_count=4194304
    elif [ $total_mem_gb -ge 240 ]; then
        required_max_map_count=2097152
    elif [ $total_mem_gb -ge 120 ]; then
        required_max_map_count=1048576
    elif [ $total_mem_gb -ge 60 ]; then
        required_max_map_count=524288
    fi
    
    sshUpdate $1 "echo \"$required_max_map_count\" > /proc/sys/vm/max_map_count"
    # Config file /etc/sysctl.conf, set max_map_count parameter
    if [[ -z $(sshUpdate $1 'grep "vm.max_map_count" /etc/sysctl.conf') ]]; then
        sshUpdate $1 "echo \"vm.max_map_count=$required_max_map_count\" >> /etc/sysctl.conf"
    else
        sshUpdate $1 "sed -i \"s/^vm.max_map_count *=.*/vm.max_map_count = $required_max_map_count/\" /etc/sysctl.conf"
    fi
}

# Resource limits
function change_limit() {
    # Temporarily modify this parameter
    sshUpdate $1 'ulimit -n 655350'
    sshUpdate $1 'ulimit -u 65535'
    # Add configuration in file /etc/security/limits.conf
    if [[ -z $(sshUpdate $1 'grep "^*.*soft.*nproc" /etc/security/limits.conf') ]]; then
        sshUpdate $1 'echo "* soft nproc 65535" >> /etc/security/limits.conf'
    else
        sshUpdate $1 'sed -i "s/^* *soft *nproc.*/* soft nproc 65535/" /etc/security/limits.conf'
    fi

    if [[ -z $(sshUpdate $1 'grep "^*.*hard.*nproc" /etc/security/limits.conf') ]]; then
        sshUpdate $1 'echo "* hard nproc 65535" >> /etc/security/limits.conf'
    else
        sshUpdate $1 'sed -i "s/^* *hard *nproc.*/* hard nproc 65535/" /etc/security/limits.conf'
    fi

    if [[ -z $(sshUpdate $1 'grep "^*.*soft.*nofile" /etc/security/limits.conf') ]]; then
        sshUpdate $1 'echo "* soft nofile 655350" >> /etc/security/limits.conf'
    else
        sshUpdate $1 'sed -i "s/^* *soft *nofile.*/* soft nofile 655350/" /etc/security/limits.conf'
    fi

    if [[ -z $(sshUpdate $1 'grep "^*.*hard.*nofile" /etc/security/limits.conf') ]]; then
        sshUpdate $1 'echo "* hard nofile 655350" >> /etc/security/limits.conf'
    else
        sshUpdate $1 'sed -i "s/^* *hard *nofile.*/* hard nofile 655350/" /etc/security/limits.conf'
    fi

    if [[ -z $(sshUpdate $1 'grep "^*.*soft.*stack" /etc/security/limits.conf') ]]; then
        sshUpdate $1 'echo "* soft stack unlimited" >> /etc/security/limits.conf'
    else
        sshUpdate $1 'sed -i "s/^* *soft *stack.*/* soft stack unlimited/" /etc/security/limits.conf'
    fi

    if [[ -z $(sshUpdate $1 'grep "^*.*hard.*stack" /etc/security/limits.conf') ]]; then
        sshUpdate $1 'echo "* hard stack unlimited" >> /etc/security/limits.conf'
    else
        sshUpdate $1 'sed -i "s/^* *hard *stack.*/* hard stack unlimited/" /etc/security/limits.conf'
    fi

    if [[ -z $(sshUpdate $1 'grep "^*.*soft.*memlock" /etc/security/limits.conf') ]]; then
        sshUpdate $1 'echo "* soft memlock unlimited" >> /etc/security/limits.conf'
    else
        sshUpdate $1 'sed -i "s/^* *soft *memlock.*/* soft memlock unlimited/" /etc/security/limits.conf'
    fi

    if [[ -z $(sshUpdate $1 'grep "^*.*hard.*memlock" /etc/security/limits.conf') ]]; then
        sshUpdate $1 'echo "* hard memlock unlimited" >> /etc/security/limits.conf'
    else
        sshUpdate $1 'sed -i "s/^* *hard *memlock.*/* hard memlock unlimited/" /etc/security/limits.conf'
    fi

    # Config file /etc/security/limits.d/20-nproc.conf, set soft nproc parameter
    if [[ -z $(sshUpdate $1 'grep "^*.*soft.*proc" /etc/security/limits.d/20-nproc.conf') ]]; then
        sshUpdate $1 'echo "* soft nproc 65535" >> /etc/security/limits.d/20-nproc.conf'
    else
        sshUpdate $1 'sed -i "s/^* *soft *nproc.*/* soft nproc 65535/" /etc/security/limits.d/20-nproc.conf'
    fi

    # Config file /etc/security/limits.d/20-nproc.conf, set soft nproc parameter
    if [[ -z $(sshUpdate $1 'grep "^root.*soft.*proc" /etc/security/limits.d/20-nproc.conf') ]]; then
        sshUpdate $1 'echo "root soft nproc 65535" >> /etc/security/limits.d/20-nproc.conf'
    else
        sshUpdate $1 'sed -i "s/^root *soft *nproc.*/root soft nproc 65535/" /etc/security/limits.d/20-nproc.conf'
    fi

    echo -e "ulimit -u:"$(sshUpdate $1 'ulimit -u')
    echo -e "ulimit -n:"$(sshUpdate $1 'ulimit -n')
}

# Check specified node information
function node_check() {
    # Check nodes
    node_check_predata="$(echo_color yellow "Node IP"),$(echo_color yellow " Max Open Files"),$(echo_color yellow " SWAPPINESS Switch"),$(echo_color yellow " JDK Check"),$(echo_color yellow " OVERCOMMIT_MEMORY"),$(echo_color yellow " CPU"),$(echo_color yellow " Max Processes"),$(echo_color yellow " Huge Pages"),$(echo_color yellow " Somaxconn"),$(echo_color yellow " tcp_abort_on_overflow"),$(echo_color yellow " selinux check"),$(echo_color yellow " Node Memory"),$(echo_color yellow " OOM Occurred"),$(echo_color yellow " Memory Fault"),$(echo_color yellow " Disk Properties"),$(echo_color yellow " VMA Count"),$(echo_color yellow " Max Threads"),$(echo_color yellow " Max PID"),$(echo_color yellow " clock check"),$(echo_color yellow " Disk Space")\n"

    for hostname in $*; do
        {
            $(ssh -o ConnectTimeout=3 -o PasswordAuthentication=no -o NumberOfPasswordPrompts=0 ${exe_user}@$hostname "pwd" &>/dev/null)
            if [ $? != 0 ]; then
                node_disconnect+=("$hostname")
                continue
            else
                #echo $hostname
                nodeConn=$(echo_color green $hostname)
                # Check swappiness
                nodeSwap=$(check_swap $hostname)
                # Check max open files
                nodeUlimitn=$(check_ulimitn $hostname)
                # Check jdk
                nodeJDK=$(jdk_check $hostname)
                # Check overcommit_memory
                nodeOvercommit=$(check_overcommit $hostname)
                # Check cpu
                nodeCpu=$(cpu_check $hostname)
                # Check single user max process limit
                nodeUlimitu=$(check_ulimitu $hostname)
                # Check hugepage, disabled by default
                nodeHuge=$(hugepage_check $hostname)
                # Check socket listen backlog limit
                nodeSomaxconn=$(check_somaxconn $hostname)
                # Check tcp_abort_on_overflow
                nodeCheck_tcp_overflow=$(check_tcp_overflow $hostname)
                # Check firewall status
                nodeCheck_selinux=$(check_selinux $hostname)
                # Check node memory
                nodeCheck_sys_mem=$(check_sys_mem $hostname)
                # Check if OOM occurred
                nodeCheck_oom_error=$(check_oom_error $hostname)
                # Check if memory fault exists
                nodeCheck_mem_error=$(check_mem_error $hostname)
                # Check node disk properties
                nodeCheck_disk_prop=$(check_disk_prop $hostname)
                # Clock check
                nodeCheck_clock=$(check_clock $hostname)
                # Check the number of VMAs (virtual memory areas) that a process can have
                check_max_map_count=$(check_max_map_count $hostname)

                # Add disk space check
                disk_space_info=$(check_fe_disk_space $hostname)

                # Check max threads
                nodeCheck_threads_max=$(check_threads_max $hostname)
                # Check max PID
                nodeCheck_pid_max=$(check_pid_max $hostname)
                
                detail="$nodeConn,$nodeUlimitn,$nodeSwap,$nodeJDK,$nodeOvercommit,$nodeCpu,$nodeUlimitu,$nodeHuge,$nodeSomaxconn,$nodeCheck_tcp_overflow,$nodeCheck_selinux,$nodeCheck_sys_mem,$nodeCheck_oom_error,$nodeCheck_mem_error,$nodeCheck_disk_prop,$check_max_map_count,$nodeCheck_threads_max,$nodeCheck_pid_max,$nodeCheck_clock,$disk_space_info"
                node_check_predata="${node_check_predata}${detail}\n"
            fi
        }
    done

    for dis_host in "${node_disconnect[@]}"; do
        detail="$(echo_color red ${dis_host}" node passwordless SSH not configured"),"
        node_check_predata="${node_check_predata}${detail}\n"
    done

    echo_table $node_check_predata
}

# fe_check_predata=""
# be_check_predata=""
# fe_disconnect=()
# be_disconnect=()
# be_checked=()
# FE node check
function fe_check() {
    fe_check_predata="$(echo_color yellow "Node IP"),$(echo_color yellow " Max Open Files"),$(echo_color yellow " SWAPPINESS Switch"),$(echo_color yellow " JDK Check"),$(echo_color yellow " OVERCOMMIT_MEMORY"),$(echo_color yellow " CPU"),$(echo_color yellow " Max Processes"),$(echo_color yellow " Huge Pages"),$(echo_color yellow " Somaxconn"),$(echo_color yellow " tcp_abort_on_overflow"),$(echo_color yellow " selinux check"),$(echo_color yellow " Node Memory"),$(echo_color yellow " OOM Occurred"),$(echo_color yellow " Memory Fault"),$(echo_color yellow " Disk Properties"),$(echo_color yellow " VMA Count"),$(echo_color yellow " Max Threads"),$(echo_color yellow " Max PID"),$(echo_color yellow " clock check"),$(echo_color yellow " Disk Space")\n"
    for hostname in ${feIps}; do
        {
            $(ssh -o ConnectTimeout=3 -o PasswordAuthentication=no -o NumberOfPasswordPrompts=0 ${exe_user}@$hostname "pwd" &>/dev/null)
            if [ $? != 0 ]; then
                fe_disconnect+=("$hostname")
                continue
            else
                # echo $hostname
                feconn=$(echo_color green $hostname)
                # Check swappiness
                feswap=$(check_swap $hostname)
                # Check max open files
                feUlimitn=$(check_ulimitn $hostname)
                # Check jdk
                feJDK=$(jdk_check $hostname)
                # Check Xmx size
                fe_check_Xmx=$(check_Xmx $hostname)
                # Check overcommit_memory
                feOvercommit=$(check_overcommit $hostname)
                # Check cpu
                feCpu=$(cpu_check $hostname)
                # Check single user max process limit
                feUlimitu=$(check_ulimitu $hostname)
                # Check hugepage, disabled by default
                feHuge=$(hugepage_check $hostname)
                # Check socket listen backlog limit
                feSomaxconn=$(check_somaxconn $hostname)
                # Check tcp_abort_on_overflow
                feCheck_tcp_overflow=$(check_tcp_overflow $hostname)
                # Check firewall status
                feCheck_selinux=$(check_selinux $hostname)
                # Check node memory
                feCheck_sys_mem=$(check_sys_mem $hostname)
                # Check if OOM occurred
                feCheck_oom_error=$(check_oom_error $hostname)
                # Check if memory fault exists
                feCheck_mem_error=$(check_mem_error $hostname)
                # Check node disk properties
                feCheck_disk_prop=$(check_disk_prop $hostname)
                # Check the number of VMAs (virtual memory areas) that a process can have
                check_max_map_count=$(check_max_map_count $hostname)

                # Add disk space check
                disk_space_info=$(check_fe_disk_space $hostname)

                # Check max threads
                feCheck_threads_max=$(check_threads_max $hostname)
                # Check max PID
                feCheck_pid_max=$(check_pid_max $hostname)
                
                detail="$feconn,$feUlimitn,$feswap,$feJDK,$fe_check_Xmx,$feOvercommit,$feCpu,$feUlimitu,$feHuge,$feSomaxconn,$feCheck_tcp_overflow,$feCheck_selinux,$feCheck_sys_mem,$feCheck_oom_error,$feCheck_mem_error,$feCheck_disk_prop,$check_max_map_count,$feCheck_threads_max,$feCheck_pid_max,$feCheck_clock,$disk_space_info"
                fe_check_predata="${fe_check_predata}${detail}\n"
            fi
        } #&
    done

    for fehost in "${fe_disconnect[@]}"; do
        detail="$(echo_color red ${fehost}" node passwordless SSH not configured"),"
        fe_check_predata="${fe_check_predata}${detail}\n"
    done
    echo_table $fe_check_predata
}

function be_check() {
    # BE node check
    be_check_predata="$(echo_color yellow "Node IP"),$(echo_color yellow " Max Open Files"),$(echo_color yellow " SWAPPINESS Switch"),$(echo_color yellow " JDK Check"),$(echo_color yellow " OVERCOMMIT_MEMORY"),$(echo_color yellow " CPU"),$(echo_color yellow " Max Processes"),$(echo_color yellow " Huge Pages"),$(echo_color yellow " Somaxconn"),$(echo_color yellow " tcp_abort_on_overflow"),$(echo_color yellow " selinux check"),$(echo_color yellow " Node Memory"),$(echo_color yellow " OOM Occurred"),$(echo_color yellow " Memory Fault"),$(echo_color yellow " Disk Properties"),$(echo_color yellow " VMA Count"),$(echo_color yellow " Max Threads"),$(echo_color yellow " Max PID"),$(echo_color yellow " clock check"),$(echo_color yellow " Disk Space")\n"

    for hostname in ${beIps}; do
        {
            $(ssh -o ConnectTimeout=3 -o PasswordAuthentication=no -o NumberOfPasswordPrompts=0 ${exe_user}@$hostname "pwd" &>/dev/null)
            if [ $? != 0 ]; then
                be_disconnect+=("$hostname")
                continue
            else
                for checked_ip in ${feIps}; do
                    {
                        if [[ $checked_ip == $hostname ]]; then
                            be_checked+=("$checked_ip")
                            continue 2
                        fi
                    }
                done
                #echo $hostname
                beconn=$(echo_color green $hostname)
                # Check swappiness
                beswap=$(check_swap $hostname)
                # Check max open files
                beUlimitn=$(check_ulimitn $hostname)
                # Check jdk
                beJDK=$(jdk_check $hostname)
                # Check overcommit_memory
                beOvercommit=$(check_overcommit $hostname)
                # Check cpu
                beCpu=$(cpu_check $hostname)
                # Check single user max process limit
                beUlimitu=$(check_ulimitu $hostname)
                # Check hugepage, disabled by default
                beHuge=$(hugepage_check $hostname)
                # Check socket listen backlog limit
                beSomaxconn=$(check_somaxconn $hostname)
                # Check tcp_abort_on_overflow
                beCheck_tcp_overflow=$(check_tcp_overflow $hostname)
                # Check firewall status
                beCheck_selinux=$(check_selinux $hostname)
                # Check node memory
                beCheck_sys_mem=$(check_sys_mem $hostname)
                # Check if OOM occurred
                beCheck_oom_error=$(check_oom_error $hostname)
                # Check if memory fault exists
                beCheck_mem_error=$(check_mem_error $hostname)
                # Check node disk properties
                beCheck_disk_prop=$(check_disk_prop $hostname)
                # Check the number of VMAs (virtual memory areas) that a process can have
                check_max_map_count=$(check_max_map_count $hostname)

                # Add disk space check
                disk_space_info=$(check_be_disk_space $hostname)

                # Check max threads
                beCheck_threads_max=$(check_threads_max $hostname)
                # Check max PID
                beCheck_pid_max=$(check_pid_max $hostname)
                
                detail="$beconn,$beUlimitn,$beswap,$beJDK,$beOvercommit,$beCpu,$beUlimitu,$beHuge,$beSomaxconn,$beCheck_tcp_overflow,$beCheck_selinux,$beCheck_sys_mem,$beCheck_oom_error,$beCheck_mem_error,$beCheck_disk_prop,$check_max_map_count,$beCheck_threads_max,$beCheck_pid_max,$beCheck_clock,$disk_space_info"
                be_check_predata="${be_check_predata}${detail}\n"
            fi
        } #&
    done

    for be_checked_host in "${be_checked[@]}"; do
        detail="$(echo_color green $be_checked_host" node already checked"),"
        be_check_predata="${be_check_predata}${detail}\n"
    done

    for be_dis_host in "${be_disconnect[@]}"; do
        detail="$(echo_color red ${be_dis_host}" node passwordless SSH not configured"),"
        be_check_predata="${be_check_predata}${detail}\n"
    done

    echo_table $be_check_predata
}

# FE process parameter check
function fe_pid_check() {
    fe_check_predata="$(echo_color yellow "FE Node IP"),$(echo_color yellow " FE_PID ulimit -u"),$(echo_color yellow " FE_PID ulimit -n"),$(echo_color yellow " clock check")\n"
    for hostname in ${feIps}; do
        {
            $(ssh -o ConnectTimeout=3 -o PasswordAuthentication=no -o NumberOfPasswordPrompts=0 ${exe_user}@$hostname "pwd" &>/dev/null)
            if [ $? != 0 ]; then
                fe_disconnect+=("$hostname")
                continue
            else
                # echo $hostname
                feconn=$(echo_color green $hostname)
                # check FE process max processes
                check_FE_pid_ulimitu=$(check_FE_pid_ulimitu $hostname)
                # check FE process max open files
                check_FE_pid_ulimitn=$(check_FE_pid_ulimitn $hostname)
                # Clock check
                feCheck_clock=$(check_clock $hostname)

                detail="$feconn,$check_FE_pid_ulimitu,$check_FE_pid_ulimitn,$feCheck_clock"
                fe_check_predata="${fe_check_predata}${detail}\n"
            fi
        } #&
    done

    for fehost in "${fe_disconnect[@]}"; do
        detail="$(echo_color red ${fehost}" node passwordless SSH not configured"),"
        fe_check_predata="${fe_check_predata}${detail}\n"
    done
    echo_table $fe_check_predata
}

# BE node process property check
function be_pid_check() {
    be_check_predata="$(echo_color yellow "BE Node IP"),$(echo_color yellow " BE_PID ulimit -u"),$(echo_color yellow " BE_PID ulimit -n"),$(echo_color yellow " clock check")\n"

    for hostname in ${beIps}; do
        {
            $(ssh -o ConnectTimeout=3 -o PasswordAuthentication=no -o NumberOfPasswordPrompts=0 ${exe_user}@$hostname "pwd" &>/dev/null)
            if [ $? != 0 ]; then
                be_disconnect+=("$hostname")
                continue
            else
                #echo $hostname
                beconn=$(echo_color green $hostname)
                # check BE process max processes
                check_BE_pid_ulimitu=$(check_BE_pid_ulimitu $hostname)
                # check BE process max open files
                check_BE_pid_ulimitn=$(check_BE_pid_ulimitn $hostname)
                # Clock check
                beCheck_clock=$(check_clock $hostname)

                detail="$beconn,$check_BE_pid_ulimitu,$check_BE_pid_ulimitn,$beCheck_clock"
                be_check_predata="${be_check_predata}${detail}\n"
            fi
        } #&
    done

    for be_dis_host in "${be_disconnect[@]}"; do
        detail="$(echo_color red ${be_dis_host}" node passwordless SSH not configured"),"
        be_check_predata="${be_check_predata}${detail}\n"
    done

    echo_table $be_check_predata
}

# Batch modify configuration
function change_opt() {
    change_selinux $1
    change_huge $1
    change_swap $1
    change_limit $1
    change_overcommit $1
    change_somaxconn $1
    change_tcp $1
    change_mmc $1
    change_threads_max $1
    change_pid_max $1
    # Refresh configuration
    sshUpdate $1 'sysctl -p'
}

# Modify node configuration
function node_change() {
    echo "********************************************************************************************$(echo_color green "Start modifying node system configuration")***************************************************************************************************"
    for hostname in $*; do
        {
            echo "******************************************************************************************$(echo_color green "Start modifying $hostname node properties")***********************************************************************************************"
            change_opt $hostname
            echo "******************************************************************************************$(echo_color green "Completed modifying $hostname node properties")***********************************************************************************************"
        }
    done
    echo "********************************************************************************************$(echo_color green "Node system parameter modification completed")***************************************************************************************************"
}

# FE node configuration modification
function fe_change() {
    echo "********************************************************************************************$(echo_color green "Start modifying FE node properties")***************************************************************************************************"
    for hostname in ${feIps}; do
        {
            echo "******************************************************************************************$(echo_color green "Start modifying $hostname node properties")***********************************************************************************************"
            change_opt $hostname
            echo "******************************************************************************************$(echo_color green "Completed modifying $hostname node properties")***********************************************************************************************"
        }
    done
    echo "********************************************************************************************$(echo_color green "FE node parameter modification completed")****************************************************************************************************"
    echo -e "\n"
}

# BE node modification, skip if node has already been modified

function be_change() {
    echo "********************************************************************************************$(echo_color yellow "Start modifying BE node properties")***************************************************************************************************"
    for be_hostname in ${beIps}; do
        {
            for checked_ip in ${feIps}; do
                {
                    if [[ $checked_ip == $be_hostname ]]; then
                        echo "******************************************************************************************$(echo_color green "Start modifying $be_hostname node properties")***********************************************************************************************"
                        echo_color green "$be_hostname  has been checked"
                        echo "******************************************************************************************$(echo_color green "Completed modifying $be_hostname node properties")***********************************************************************************************"
                        continue 2
                    fi
                }
            done
            echo "******************************************************************************************$(echo_color yellow "Start modifying $be_hostname node properties")***********************************************************************************************"
            change_opt $be_hostname
            echo "******************************************************************************************$(echo_color yellow "Completed modifying $be_hostname node properties")***********************************************************************************************"
        }
    done
    echo "********************************************************************************************$(echo_color yellow "BE node parameter modification completed")****************************************************************************************************"
}

# Check disk space
function check_disk_space() {
    local hostname=$1
    local mount_point=$2
    # Exclude tmpfs and devtmpfs, only show physical disk space
    local space_info=$(sshcheck $hostname "df -h $mount_point | grep -v 'tmpfs\|devtmpfs' | awk 'NR==2{print \$4}'")
    if [ -z "$space_info" ]; then
        echo "No physical disk found"
        return
    fi

    # Extract numeric part and convert to GB
    local space_num=$(echo $space_info | sed 's/[^0-9.]//g')
    local space_unit=$(echo $space_info | sed 's/[0-9.]//g')

    # Convert to GB for comparison
    if [ "$space_unit" = "T" ]; then
        space_num=$(echo "$space_num * 1024" | bc)
    elif [ "$space_unit" = "M" ]; then
        space_num=$(echo "scale=2; $space_num / 1024" | bc)
    elif [ "$space_unit" = "K" ]; then
        space_num=$(echo "scale=2; $space_num / 1024 / 1024" | bc)
    fi
    
    if (( $(echo "$space_num >= 10" | bc -l) )); then
        echo "$mount_point: $space_info"
    else
        echo "$mount_point: $space_info"
    fi
}

# Check FE node disk space
function check_fe_disk_space() {
    local hostname=$1
    local explicit_http_port=$2 # New optional argument
    local disk_info=""

    # Check root directory
    root_space=$(check_disk_space $hostname "/")
    if [ "$root_space" != "No physical disk found" ]; then
        disk_info="${disk_info}${root_space};"
    fi

    local fe_ip=$hostname
    local fe_http_port="$explicit_http_port" # Use explicit port if provided

    # If no explicit port was provided, and we are NOT in manual node list mode, then try to get from cluster
    if [ -z "$fe_http_port" ] && [[ -z "$node_list" ]]; then
        # Get FE's IP and HTTP port from show frontends
        if [[ -n $sr_password ]]; then
            fe_info=$(mysql -h ${host} -u ${sr_user} -P ${port} -p${sr_password} -e "show frontends\G" 2>/dev/null | grep -E "IP|HttpPort" | awk '{print $2}')
        else
            fe_info=$(mysql -h ${host} -u ${sr_user} -P ${port} -e "show frontends\G" 2>/dev/null | grep -E "IP|HttpPort" | awk '{print $2}')
        fi

        # Get current FE's IP and port
        local found_fe_ip=""
        local found_fe_http_port_from_db=""
        while read -r line; do
            if [[ "$line" == "$hostname" ]]; then
                found_fe_ip=$line
            elif [[ -n "$found_fe_ip" && -z "$found_fe_http_port_from_db" ]]; then
                found_fe_http_port_from_db=$line
                break
            fi
        done <<< "$fe_info"
        fe_http_port="$found_fe_http_port_from_db" # Set the port from DB if found
    fi

    # Get meta_dir from FE's varz
    if [ ! -z "$fe_ip" ] && [ ! -z "$fe_http_port" ]; then
        if [[ -n $sr_password ]]; then
            meta_dir=$(curl -s -u "${sr_user}:${sr_password}" "http://${fe_ip}:${fe_http_port}/variable" | grep "meta_dir" | awk -F'=' '{print $2}' | tr -d ' ')
        else
            meta_dir=$(curl -s -u "${sr_user}:" "http://${fe_ip}:${fe_http_port}/variable" | grep "meta_dir" | awk -F'=' '{print $2}' | tr -d ' ')
        fi
        
        if [ ! -z "$meta_dir" ]; then
            meta_space=$(check_disk_space $hostname "$meta_dir")
            if [ "$meta_space" != "No physical disk found" ]; then
                disk_info="${disk_info}${meta_space};"
            fi
        fi
    fi
    
    echo "$disk_info"
}

# Check BE node disk space
function check_be_disk_space() {
    local hostname=$1
    local explicit_http_port=$2 # New optional argument
    local disk_info=""

    # Check root directory
    root_space=$(check_disk_space $hostname "/")
    if [ "$root_space" != "No physical disk found" ]; then
        disk_info="${disk_info}${root_space};"
    fi

    local be_ip=$hostname
    local be_http_port="$explicit_http_port" # Use explicit port if provided

    # If no explicit port was provided, and we are NOT in manual node list mode, then try to get from cluster
    if [ -z "$be_http_port" ] && [[ -z "$node_list" ]]; then
        # Get BE's IP and HTTP port from show backends
        if [[ -n $sr_password ]]; then
            be_info=$(mysql -h ${host} -u ${sr_user} -P ${port} -p${sr_password} -e "show backends\G" 2>/dev/null | grep -E "IP|HttpPort" | awk '{print $2}')
        else
            be_info=$(mysql -h ${host} -u ${sr_user} -P ${port} -e "show backends\G" 2>/dev/null | grep -E "IP|HttpPort" | awk '{print $2}')
        fi


        # Get current BE's IP and port
        local found_be_ip=""
        local found_be_http_port_from_db=""
        while read -r line; do
            if [[ "$line" == "$hostname" ]]; then
                found_be_ip=$line
            elif [[ -n "$found_be_ip" && -z "$found_be_http_port_from_db" ]]; then
                found_be_http_port_from_db=$line
                break
            fi
        done <<< "$be_info"
        be_http_port="$found_be_http_port_from_db" # Set the port from DB if found
    fi

    # Get storage_root_path from BE's varz
    if [ ! -z "$be_ip" ] && [ ! -z "$be_http_port" ]; then
        storage_paths=$(curl -s "http://${be_ip}:${be_http_port}/varz" | grep "storage_root_path" | awk -F'=' '{print $2}' | tr -d ' ')

        if [ ! -z "$storage_paths" ]; then
            # Handle multiple storage paths (separated by semicolons)
            IFS=';' read -ra paths <<< "$storage_paths"
            for path in "${paths[@]}"; do
                if [ ! -z "$path" ]; then
                    storage_space=$(check_disk_space $hostname "$path")
                    if [ "$storage_space" != "No physical disk found" ]; then
                        disk_info="${disk_info}${storage_space};"
                    fi
                fi
            done
        fi
    fi
    
    echo "$disk_info"
}

# Check max threads
function check_threads_max() {
    threads_max=$(sshcheck $1 "cat /proc/sys/kernel/threads-max")
    if [[ $threads_max -ge 120000 && (-n $(sshcheck $1 'cat /etc/sysctl.conf | grep -E "^kernel.threads-max=[0-9]+$"')) ]]; then
        echo_color green "threads-max check pass ($threads_max)"
    elif [[ $threads_max -ge 120000 && !(-n $(sshcheck $1 'cat /etc/sysctl.conf | grep -E "^kernel.threads-max=[0-9]+$"')) ]]; then
        echo_color red "check kernel.threads-max in /etc/sysctl.conf ($threads_max)"
    else
        echo_color red "current: ${threads_max}, required: 120000"
    fi
}

# Check max PID
function check_pid_max() {
    pid_max=$(sshcheck $1 "cat /proc/sys/kernel/pid_max")
    if [[ $pid_max -ge 200000 && (-n $(sshcheck $1 'cat /etc/sysctl.conf | grep -E "^kernel.pid_max=[0-9]+$"')) ]]; then
        echo_color green "pid-max check pass ($pid_max)"
    elif [[ $pid_max -ge 200000 && !(-n $(sshcheck $1 'cat /etc/sysctl.conf | grep -E "^kernel.pid_max=[0-9]+$"')) ]]; then
        echo_color red "check kernel.pid_max in /etc/sysctl.conf ($pid_max)"
    else
        echo_color red "current: ${pid_max}, required: 200000"
    fi
}

# Add modification for kernel.threads-max parameter
function change_threads_max() {
    sshUpdate $1 'echo "120000" > /proc/sys/kernel/threads-max'
    if [[ -z $(sshUpdate $1 'grep "kernel.threads-max" /etc/sysctl.conf') ]]; then
        sshUpdate $1 'echo "kernel.threads-max=120000" >> /etc/sysctl.conf'
    else
        sshUpdate $1 'sed -i "s/^kernel.threads-max *=.*/kernel.threads-max = 120000/" /etc/sysctl.conf'
    fi
}

# Add modification for kernel.pid_max parameter
function change_pid_max() {
    sshUpdate $1 'echo "200000" > /proc/sys/kernel/pid_max'
    if [[ -z $(sshUpdate $1 'grep "kernel.pid_max" /etc/sysctl.conf') ]]; then
        sshUpdate $1 'echo "kernel.pid_max=200000" >> /etc/sysctl.conf'
    else
        sshUpdate $1 'sed -i "s/^kernel.pid_max *=.*/kernel.pid_max = 200000/" /etc/sysctl.conf'
    fi
}

if [[ -n $node_list ]]; then
    if [[ "update" = $opt_flag ]]; then
        NOW=$(date +"%Y%m%d")
        cp -r /etc/ /etc.bak.${NOW}
        # Modify node configuration
        node_change $node_list
    else
        echo_color red "--------------------------------------------------------------------------------------------------"
        echo_color red "| Please Note:                                                                                   |"
        echo_color red "|   Disk scheduling algorithm is currently not supported for detection in the program, need to   |"
        echo_color red "|   check manually. Clock synchronization check may have differences due to different node       |"
        echo_color red "|   execution times. If time difference between adjacent nodes is large, check clock sync        |"
        echo_color red "--------------------------------------------------------------------------------------------------"
        # View corresponding node configuration information
        node_check $node_list
    fi
else
    # Not manually specifying nodes, specify connection information, perform related operations on the cluster
    if [[ "update" = $opt_flag ]]; then
        NOW=$(date +"%Y%m%d")
        cp -r /etc/ /etc.bak.${NOW}
        # FE node configuration modification
        fe_change
        # BE node configuration modification
        be_change
    else
        echo_color red "--------------------------------------------------------------------------------------------------"
        echo_color red "| Please Note:                                                                                   |"
        echo_color red "|   Disk scheduling algorithm is currently not supported for detection in the program, need to   |"
        echo_color red "|   check manually. Clock synchronization check may have differences due to different node       |"
        echo_color red "|   execution times. If time difference between adjacent nodes is large, check clock sync        |"
        echo_color red "--------------------------------------------------------------------------------------------------"
        # FE node check
        echo_color red "############################################################################################################################ System Parameter Check ############################################################################################################################"
        fe_check
        echo -e "\n"
        # BE node check
        be_check
        echo -e "\n"
        echo_color red "############################################################### Process Parameter Check ###############################################################"
        # Check FE process parameters
        fe_pid_check
        echo -e "\n"
        # Check BE process parameters
        be_pid_check
        echo -e "\n"
        # Check cluster parameters
        checkVariables
    fi
fi

exit 0

#sed -i 's/\r//g' env_check.sh