#!/bin/bash

# Define IP list
ip_list=("cs01" "cs02" "cs03")
ssh_port=22
be_port=8242

# Define execution duration (minutes)
duration=60

current_date=$(date +"%Y-%m-%d_%H-%M")
end_time=$(date -d "$(date) + ${duration} minutes" +"%s")

# Output file path
des_log_dir="/tmp/log-${current_date}"
mkdir -p "$des_log_dir"

start_time=$(date +"%s")
start_time_log=$(date +"%Y-%m-%d %H:%M:%S")
while [ $end_time -gt $start_time ]; do

  for ip in "${ip_list[@]}"; do
    echo -e "\nCommand executed on $ip at $start_time_log" >> ${des_log_dir}/${ip}.txt

    # Check if iostat and iotop commands exist on the corresponding IP, install via yum if not
    ssh -p"$ssh_port" $ip "sudo command -v iostat >/dev/null 2>&1 || sudo yum install -y sysstat"
    ssh -p"$ssh_port" $ip "sudo command -v iotop >/dev/null 2>&1 || sudo yum install -y iotop"

    # Get the listening process PID for port 8040
    pid=$(ssh -p"$ssh_port" $ip "sudo netstat -tlnp | grep :$be_port | awk '{print \$7}' | cut -d'/' -f1")

    for ((i=1; i<=5; i++)); do

        # Execute commands and output results to file
        echo -e "\niotstat on $ip" >> ${des_log_dir}/${ip}.txt
        ssh -p"$ssh_port" $ip "sudo iostat -x -y -t 1 1" >> ${des_log_dir}/${ip}.txt

        echo -e "\niotop on $ip" >> ${des_log_dir}/${ip}.txt
        ssh -p"$ssh_port" $ip "sudo iotop -b -o -n 1 | head -n 30" >> ${des_log_dir}/${ip}.txt

        echo -e "\nlsof on $ip" >> ${des_log_dir}/${ip}.txt
        ssh -p"$ssh_port" $ip "sudo lsof -p $pid | awk '\$4 ~ /r|u|w/ {print \$7, \$4, \$9}' | sort -nr | head -n 50" >> ${des_log_dir}/${ip}.txt

    done

  done

  sleep 30
  start_time=$(date +"%s")
  start_time_log=$(date +"%Y-%m-%d %H:%M:%S")
done