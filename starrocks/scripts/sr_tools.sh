#!/bin/bash

exe_user=$(whoami)

function echo_color() {
    case "$1" in
        "green")  echo -e "\033[32;40m$2\033[0m" ;;
        "red")    echo -e "\033[31;40m$2\033[0m" ;;
        "yellow") echo -e "\033[33;40m$2\033[0m" ;;
        "blue")   echo -e "\033[34;40m$2\033[0m" ;;
        *)        echo "$2" ;;
    esac
}

# Execute the command on other nodes and return the results.
function sshcheck() {
    ssh -o ConnectTimeout=3 -o PasswordAuthentication=no -o NumberOfPasswordPrompts=0 "${exe_user}@${1}" "${2}" 2>/dev/null
}

# Execute the command on other nodes without returning results(for update operations).
function sshUpdate() {
    ssh -o ConnectTimeout=3 -o PasswordAuthentication=no -o NumberOfPasswordPrompts=0 "${exe_user}@${1}" "${2}" >/dev/null 2>&1
}

function check_node_connection() {
    if ! sshcheck "$1" "pwd" &>/dev/null; then
        echo_color red "SSH passwordless authentication not configured for node ${1}"
        return 1
    fi
    return 0
}

function recheck() {
    local hostname=$1
    local pid=$2

    echo_color yellow "Checking core dump switch on node ${hostname}:"
    echo_color blue "Current process limits:"
    sshcheck "$hostname" "cat /proc/$pid/limits | grep \"Max core file size\" | grep -v grep | awk '{print \"Soft Limit:\" \$5, \"Hard Limit:\" \$6}'"

    echo_color blue "limits.conf settings:"
    sshcheck "$hostname" 'grep "^.*soft.*core" /etc/security/limits.conf | grep -v \#'
    sshcheck "$hostname" 'grep "^.*hard.*core" /etc/security/limits.conf | grep -v \#'
}

# Toggle the core printing switch
function change_core_set() {
    local hostname=$1

    echo_color yellow "Changing core dump switch on node ${hostname}..."

    # Get BE process ID
    local be_pid=$(sshcheck "$hostname" "ps -ef | grep /lib/starrocks_be | grep -v grep | awk -F\" \" '{print \$2}' | head -n 1")
    local super_pid=$(sshcheck "$hostname" "ps -ef | grep /lib/starrocks_be | grep -v grep | awk -F\" \" '{print \$3}' | head -n 1")

    # If BE process not found, try to find start_be.sh process
    if [ -z "$be_pid" ]; then
        be_pid=$(sshcheck "$hostname" "ps -ef | grep /bin/start_be.sh | grep -v grep | awk -F\" \" '{print \$2}' | head -n 1")
        super_pid=$(sshcheck "$hostname" "ps -ef | grep /bin/start_be.sh | grep -v grep | awk -F\" \" '{print \$3}' | head -n 1")
    fi

    # Verify that process ID was found
    if [ -z "$be_pid" ]; then
        echo_color red "BE process or start_be.sh process not found"
        return 1
    fi

    # Dynamically modify core output limit for BE process and supervisor process
    sshUpdate "$hostname" "prlimit -p ${be_pid} --core=0"
    sshUpdate "$hostname" "prlimit -p ${super_pid} --core=0"

    # Backup and modify configuration file
    sshUpdate "$hostname" 'sudo cp /etc/security/limits.conf /etc/security/limits.conf.bak'
    
    if [[ -z $(sshcheck "$hostname" 'grep "^.*soft.*core" /etc/security/limits.conf') ]]; then
        sshUpdate "$hostname" 'echo "* soft core 0" | sudo tee -a /etc/security/limits.conf'
    else
        sshUpdate "$hostname" 'sudo sed -i "/soft.*core/s/unlimited/0/" /etc/security/limits.conf'
    fi
    
    if [[ -z $(sshcheck "$hostname" 'grep "^.*hard.*core" /etc/security/limits.conf') ]]; then
        sshUpdate "$hostname" 'echo "* hard core 0" | sudo tee -a /etc/security/limits.conf'
    else
        sshUpdate "$hostname" 'sudo sed -i "/hard.*core/s/unlimited/0/" /etc/security/limits.conf'
    fi
    
    # Check configuration
    recheck "$hostname" "$be_pid"
}

# Add configuration to be.conf
function addConf2BEs() {
    local hostname=$1
    local config=$2

    echo_color yellow "Adding configuration to be.conf on node ${hostname}..."

    # Get BE path
    local be_path=$(sshcheck "$hostname" "ps -ef | grep starrocks_be | grep -v grep | grep -v gdb | awk '{print \$8}' | sed 's/\/lib.*//' | head -n 1")
    be_path=$(echo "$be_path" | awk '{print $NF}')

    if [ -z "$be_path" ]; then
        echo_color red "Unable to determine BE path"
        return 1
    fi

    local conf_path="${be_path}/conf/be.conf"
    local backup_path="${conf_path}_$(date +%Y%m%d)"

    # Create backup
    echo_color blue "Backing up original configuration file..."
    if ! sshUpdate "$hostname" "sudo cp -f ${conf_path} ${backup_path}"; then
        echo_color red "Backup failed, canceling operation"
        return 1
    fi
    echo_color green "Configuration file backed up to: ${backup_path}"

    # Add configuration
    echo_color blue "Adding new configuration..."
    if ! sshUpdate "$hostname" "echo '${config}' | sudo tee -a ${conf_path}"; then
        echo_color red "Failed to add configuration, attempting to restore original file"
        sshUpdate "$hostname" "sudo cp -f ${backup_path} ${conf_path}"
        return 1
    fi

    # Verify that configuration was added successfully
    echo_color blue "Verifying configuration..."
    if sshcheck "$hostname" "grep -q '${config}' ${conf_path}"; then
        echo_color green "Configuration successfully added to ${conf_path}"
    else
        echo_color red "Configuration verification failed, restoring original file"
        sshUpdate "$hostname" "sudo cp -f ${backup_path} ${conf_path}"
        return 1
    fi
}

# Search BE logs - supports passing search parameters
function grep_be_log() {
    local hostname=$1
    local search_pattern=$2

    echo_color yellow "checking ${hostname} be.out..."

    # If no search pattern provided, use default value
    if [ -z "$search_pattern" ]; then
        search_pattern="bc4df468-3fae-11f0-8d8f-58a2e1a95f4c"
    fi

    echo_color yellow "Searching BE logs on node ${hostname} (pattern: ${search_pattern})..."

    # Get BE path
    local be_path=$(sshcheck "$hostname" "ps -ef | grep starrocks_be | grep -v grep | grep -v gdb | sed 's/\/lib.*//' | head -n 1")
    be_path=$(echo "$be_path" | awk '{print $NF}')

    if [ -z "$be_path" ]; then
        echo_color red "Unable to determine BE path"
        return 1
    fi

    local log_path="${be_path}/log/be.out"

    # Search logs
    local result=$(sshcheck "$hostname" "grep -a '${search_pattern}' ${log_path}")

    if [ -n "$result" ]; then
        echo_color green "${hostname}: Match found"
        echo "$result"
    else
        echo_color red "${hostname}: No match found"
    fi
}

# Parse StarRocks BE node crash and startup times
function parse_starrocks_times() {
    local hostname="$1"
   # Get BE path
    local be_path=$(sshcheck "$hostname" "ps -ef | grep starrocks_be | grep -v grep | grep -v gdb | sed 's/\/lib.*//' | head -n 1")
    be_path=$(echo "$be_path" | awk '{print $NF}')
    if [ -z "$be_path" ]; then
        echo_color red "Unable to determine BE path"
        return 1
    fi
    local log_path="${be_path}/log/be.out"
    # Get most recent crash time
    local last_crash_timestamp=$(sshcheck "$hostname" "grep -a -o 'Aborted at [0-9]*' \"$log_path\" | tail -1 | awk '{print \$3}'")
    # Get most recent startup time
    local last_start_time=$(sshcheck "$hostname" "grep -a  'start time: ' \"$log_path\" | tail -1")
    # Check if crash time was found
    if [ -z "$last_crash_timestamp" ]; then
        echo "Crash time information not found"
    else
        # Convert timestamp to readable format
        local crash_time=$(sshcheck "$hostname" "date -d \"@$last_crash_timestamp\" +\"%Y-%m-%d %H:%M:%S\"")
    fi
    # Check if startup time was found
    if [ -z "$last_start_time" ]; then
        echo "Startup time information not found"
    else
            # Manually parse time string
            local ampm=$(echo $last_start_time | awk '{print $7}')
            local time=$(echo $last_start_time | awk '{print $6}')


            # Convert 12-hour format to 24-hour format
            local hour=$(echo $time | cut -d: -f1)
            local min=$(echo $time | cut -d: -f2)
            local sec=$(echo $time | cut -d: -f3)

            if [ "$ampm" = "PM" ] && [ "$hour" -lt 12 ]; then
                hour=$((10#$hour + 12))
            elif [ "$ampm" = "AM" ] && [ "$hour" -eq 12 ]; then
                hour="00"
            fi

            # Rebuild standard format
            start_time="${hour}:${min}:${sec}"
    fi
    echo ${hostname} ${crash_time} ${start_time}
    return 0
}

# Display help information
function show_help() {
    echo "Usage: $0 [options] <node_list_file>"
    echo "Options:"
    echo "  -c          Change core dump switch"
    echo "  -l <pattern>   Search BE logs with specified pattern (default: bc4df468-3fae-11f0-8d8f-58a2e1a95f4c)"
    echo "  -a          Add configuration to BE"
    echo "  -t          Parse BE crash and startup times"
    echo "  -h          Display this help message"
    echo
    echo "Examples:"
    echo "  $0 -c nodes.txt                  # Change core dump switch on all nodes"
    echo "  $0 -l 'ERROR' nodes.txt          # Search for 'ERROR' in BE logs on all nodes"
    echo "  $0 -l nodes.txt                  # Search BE logs using default pattern"
    echo "  $0 -a 'new_config' nodes.txt  # Add new configuration to all nodes"
    echo "  $0 -t nodes.txt                # Parse BE crash and startup times on all nodes"
}

# Main function: Execute specified operation on nodes based on parameters
function changeByPid() {
    local action=$1
    local param=$2
    local node_file=$3

    # Check if node list file exists
    if [ ! -f "$node_file" ]; then
        echo_color red "Error: File $node_file does not exist!"
        exit 1
    fi

    # Read node list
    local node_list=$(cat "$node_file")

    # If using comma separator, process it
    if [[ -n $(echo "$node_list" | grep ',') ]]; then
        node_list=${node_list//,/ }
    fi

    # Execute specified operation on each node
    for hostname in $node_list; do
        echo

        # Check node connection
        if ! check_node_connection "$hostname"; then
            continue
        fi

        # Execute corresponding function based on selected operation
        case "$action" in
            "change_core_set")
                change_core_set "$hostname"
                ;;
            "grep_be_log")
                grep_be_log "$hostname" "$param"
                ;;
            "addConf2BEs")
                if [ -z "$param" ]; then
                    echo_color red "ERROR: NO configuration"
                    exit 1
                fi
                addConf2BEs "$hostname" "$param"
                ;;
            "parse_starrocks_times")
                parse_starrocks_times "$hostname"
                ;;
            *)
                echo_color red "ERROR: UNknown ERROR"
                exit 1
                ;;
        esac
    done
}

# Parse command line arguments
action=""
param=""
file=""

while getopts "cl:a:p:th" opt; do
    case $opt in
        c)
            action="change_core_set"
            ;;
        l)
            action="grep_be_log"
            param="$OPTARG"
            ;;
        a)
            action="addConf2BEs"
            param="$OPTARG"
            ;;
        t)
            action="parse_starrocks_times"
            ;;
        h)
            show_help
            exit 0
            ;;
        \?)
            echo "Invalid option: -$OPTARG" >&2
            show_help
            exit 1
            ;;
        :)
            echo "Option -$OPTARG requires an argument" >&2
            show_help
            exit 1
            ;;
    esac
done

# Get node list file
shift $((OPTIND-1))
file="$1"

# Validate parameters
if [ -z "$action" ]; then
    echo_color red "Error: Must specify an operation option (-c, -l, -a, -t)"
    show_help
    exit 1
fi

if [ -z "$file" ]; then
    echo_color red "Error: Must specify a node list file"
    show_help
    exit 1
fi

# Execute main function, explicitly passing all parameters
changeByPid "$action" "$param" "$file"

exit 0