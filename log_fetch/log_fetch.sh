#!/bin/bash
# -*- coding: utf-8 -*-

# Parameter settings
ip="127.0.0.1"
start_time=$(date -v -1H +"%Y-%m-%d %H:%M")
end_time=$(date +"%Y-%m-%d %H:%M")
user="root"
password=""
port="8242"

# Log start time patterns
be_log_patten="^[I|W|E][0-9]{4} [0-9]{2}:[0-9]{2}:[0-9]{2}"
fe_log_patten="^[0-9]{4}-[0-9]{2}-[0-9]{2}(T| )[0-9]{2}:[0-9]{2}:[0-9]{2}"

# Define help message function
show_help() {
    echo "Usage: $0 : Fetch logs of the current node. [options]"
    echo "Example:"
    echo "  If FE: sh log_fetch.sh -s '2023-12-07 14:30' -e '2023-12-08 11:54' -u root -p 123456 -P 8030"
    echo "  If BE: sh log_fetch.sh -s '2023-12-07 14:30' -e '2023-12-08 11:54' -P 8040"
    echo "\nOptions:"
    echo "  -s   start_time       Set the start time for the logs, eg: '2023-12-07 14:30'. Default: current_datetime - 1 hour"
    echo "  -e   end_time         Set the end time for the logs, eg: '2023-12-08 11:54'. Default: current_datetime"
    echo "  -u   user             Set the user for StarRocks, eg: root"
    echo "  -p   password         Set the password for StarRocks, eg: 'abc@123'. It is used to identify if the current node is FE."
    echo "  -P   http_port        Set the http port for FE or BE, default: 8030"
    echo "  -h                    Display this help message"
}

while getopts "s:e:u:p:P:h" opt; do
    case $opt in
        s) start_time=$OPTARG
        ;;
        e) end_time=$OPTARG
        ;;
        u) user=$OPTARG
        ;;
        p) password=$OPTARG
        ;;
        P) port=$OPTARG
        ;;
        h) show_help
           exit 0
        ;;
        \?) show_help
            echo "Invalid option: -$OPTARG" >&2
            exit 1
        ;;
    esac
done

# test
test() {
    echo $start_time $end_time
    echo $user $password $port
    exit 1
}
# test


# Convert time to Unix timestamp
start_timestamp=$(date -d "$start_time" +%s)
end_timestamp=$(date -d "$end_time" +%s)

# Define temporary storage directory for logs
des_log_dir="/tmp/log-$(date +'%Y-%m-%d_%H-%M')"
mkdir -p "$des_log_dir"

# Function to fetch FE or BE logs
fetch_log(){
    if [ -z "$log_directory" ]; then
        echo $(date "+%Y-%m-%d %H:%M:%S") "Cann't find the log directory of $log_name_patten"
        log_files=()
    else
        log_files=$(find $log_directory -name "$log_name_patten*" -type f -print0 | xargs -0 ls -ltr | awk '{print $NF}')
    fi
    target_logs_tar=()
    # Loop through each log file
    for log_file in $log_files
    do
        # echo $log_file $(date "+%Y-%m-%d %H:%M:%S")
        # Safety check: exit subsequent logic if format is incorrect
        if [[ "$log_file" != *"$log_name_patten"* ]]; then
            # echo $(date "+%Y-%m-%d %H:%M:%S") "The name format of" $log_file "is not like" *"$log_name_patten"*
            break
        fi
        # Get file size in bytes, skip if file size is 0
        file_size=$(stat -c%s "$log_file")
        if [ "$file_size" -eq 0 ]; then
            continue
        fi
        # For fe.out or be.out, check file size: if less than 1G, copy and compress, otherwise take the latest 3000 lines
        if [ "$fetch_model" == "2" ]; then
            log_name="$des_log_dir/${ip}_${log_name_patten}"
            # Check if file size is less than 1G (1GB = 1024 * 1024 * 1024 bytes)
            if [ "$file_size" -lt $((1024*1024*1024)) ]; then
                # Compress file
                cp "$log_file" "$log_name"
            else
                # Take the last 3000 lines
                tail -n 3000 "$log_file" > "$log_name"
            fi
            tar -cvzPf "$log_name.tar.gz" "$log_name" >/dev/null
            target_logs_tar+=("$log_name.tar.gz")
            # rm "$log_name"
            break
        fi

        # Get timestamps corresponding to the first and last lines of the log file
        first_time=$(head -n 100 "$log_file" |grep -oE "$log_time_patten" |head -n 1)
        last_time=$(tail -n 100 "$log_file" |grep -oE "$log_time_patten" |tail -n 1)
        if [[ $log_file == *be* ]]; then
            year=$(echo "$log_file" | grep -oE '[0-9]{8}-[0-9]{6}' | cut -c 1-4)
            first_time=$(date -d "$year${first_time:1}" "+%Y-%m-%d %H:%M:%S")
            last_time=$(date -d "$year${last_time:1}" "+%Y-%m-%d %H:%M:%S")
        fi
        # echo $first_time $last_time

        first_timestamp=$(date -d "$first_time" +%s)
        last_timestamp=$(date -d "$last_time" +%s)

        # Time for log naming
        log_first_time=$(date -d "$first_time" "+%Y%m%d-%H%M")
        log_start_time=$(date -d "$start_time" "+%Y%m%d-%H%M")

        # Determine if log file is within required range
        if [[ $first_timestamp -gt $end_timestamp ]]; then
            # Timestamp of first log line is greater than given end time, end loop for this IP node
            break
        elif [[ $last_timestamp -lt $start_timestamp ]]; then
            # Timestamp of last log line is less than given start time, end search for this log
            continue
        elif [[ $first_timestamp -ge $start_timestamp ]]; then
            # Timestamp of first log line is greater than or equal to given start time
            log_name="$des_log_dir/${ip}_${log_name_patten}_${log_first_time}"
            if [ "$fetch_model" == "1" ]; then
                cp "$log_file" "$log_name"
            else
                if [[ $last_timestamp -le $end_timestamp ]]; then
                    # Timestamp of last log line is less than or equal to given end time, get entire file
                    cp "$log_file" "$log_name"
                else
                    # Timestamp of last log line is greater than given end time, get required logs
                    end_line=$(grep -n -m 1 -E "^$end_time_patten" "$log_file" | cut -d':' -f1)
                    sed -n "1,$end_line p" "$log_file" > "$log_name"
                fi
            fi
            tar -cvzPf "$log_name.tar.gz" "$log_name" >/dev/null
            target_logs_tar+=("$log_name.tar.gz")
            # rm "$log_name"
        elif [[ $first_timestamp -lt $start_timestamp ]]; then
            # Timestamp of first log line is less than given start time
            log_name="$des_log_dir/${ip}_${log_name_patten}_${log_start_time}"
            if [ "$fetch_model" == "1" ]; then
                cp "$log_file" "$log_name"
            else
                # First use grep to locate the first line greater than or equal to the given start time
                start_line=$(grep -n -m 1 -E "^$start_time_patten" "$log_file" | cut -d':' -f1)
                if [[ $last_timestamp -le $end_timestamp ]]; then
                    # Timestamp of last log line is less than or equal to given end time, get entire file
                    sed -n "$start_line,\$p" "$log_file" > "$log_name"
                else
                    # Timestamp of last log line is greater than given end time, get required logs
                    end_line=$(grep -n -m 1 -E "^$end_time_patten" "$log_file" | cut -d':' -f1)
                    sed -n "$start_line,$end_line p" "$log_file" > "$log_name"
                fi
            fi
            tar -cvzPf "$log_name.tar.gz" "$log_name" >/dev/null
            target_logs_tar+=("$log_name.tar.gz")
            # rm "$log_name"
        fi
    done
    echo "${target_logs_tar[@]}"
}


# If password parameter is set, fetch FE logs only, otherwise fetch BE logs only
if [ -z "$password" ]; then
    file_array=()
    log_directory=$(curl -s 127.0.0.1:"$port"/varz|grep sys_log_dir|awk -F "=" '{print $2}')
    log_time_patten=$be_log_patten
    start_time_patten=$(date -d "$start_time" "+[I|W|E]%m%d %H:%M")
    end_time_patten=$(date -d "$end_time" "+[I|W|E]%m%d %H:%M")
    # Fetch be.INFO logs
    log_name_patten="be.INFO"
    fetch_model=0
    file_array+=($(fetch_log))
    # Fetch be.out logs
    log_name_patten="be.out"
    fetch_model=2
    file_array+=($(fetch_log))
    # Fetch BE runtime configuration
    log_name="$des_log_dir/${ip}_be_run_$(date +'%Y%m%d').conf"
    curl -s 127.0.0.1:"$port"/varz |sed -E 's/.*>/''/g'|grep -v '^\s*$' > "$log_name"
    file_array+=("$log_name")
else
    log_directory=$(curl -s -u "$user":"$password" 127.0.0.1:"$port"/variable|grep sys_log_dir|awk -F "=" '{print $2}')
    log_time_patten=$fe_log_patten
    start_time_patten=$(date -d "$start_time" "+%Y-%m-%d(T| )%H:%M")
    end_time_patten=$(date -d "$end_time" "+%Y-%m-%d(T| )%H:%M")
    # Fetch fe.log logs
    log_name_patten="fe.log"
    fetch_model=0
    file_array+=($(fetch_log))
    # Fetch fe.gc.log logs
    log_name_patten="fe.gc.log"
    fetch_model=1
    file_array+=($(fetch_log))
    # Fetch fe.out logs
    log_name_patten="fe.out"
    fetch_model=2
    file_array+=($(fetch_log))
    # Fetch FE runtime configuration
    log_name="$des_log_dir/${ip}_fe_run_$(date +'%Y%m%d').conf"
    curl -s -u "$user":"$password" 127.0.0.1:"$port"/variable |sed -E 's/.*>/''/g'|grep -v '^\s*$' > "$log_name"
    file_array+=("$log_name")
fi

echo "${file_array[@]}"
