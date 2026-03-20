#!/bin/bash

# Set default host file path
DEFAULT_HOST_FILE="/home/starrocks/tools/nodes/all_hosts"

# Display help message function
show_help() {
    echo "Usage: remote_exec [host_file_path] <command>"
    echo ""
    echo "Tool for executing commands on multiple remote hosts"
    echo ""
    echo "Arguments:"
    echo "  host_file            File containing target host IPs, separated by commas"
    echo "  command              Command to execute on remote hosts"
    echo ""
    echo "Opts:"
    echo "  -h, --help           Display this help message"
    echo ""
    echo "Default:"
    echo "  If the host_file is not specified, $DEFAULT_HOST_FILE will be used."
    echo ""
    echo "Examples:"
    echo "  remote_exec \"ls -l\"                      # Execute command using default host file"
    echo "  remote_exec hosts.txt \"df -h\"          # Execute command with specified host file"
    echo ""
    echo "!!!!!!!!!!!!!!Please use with care!!!!!!!!!!!!!!!!"
    echo ""
}

# Parse command line arguments
if [ "$#" -eq 0 ]; then
    show_help
    exit 1
fi

# Check if help is requested
for arg in "$@"; do
    if [ "$arg" = "-h" ] || [ "$arg" = "--help" ]; then
        show_help
        exit 0
    fi
done

# Process command line arguments
if [ "$#" -eq 1 ]; then
    # If only one parameter is provided, use it as command and use default host file
    COMMAND="$1"
    HOST_FILE="$DEFAULT_HOST_FILE"
elif [ "$#" -eq 2 ]; then
    # If two parameters are provided, first is host file, second is command
    HOST_FILE="$1"
    COMMAND="$2"
else
    # Incorrect number of parameters, display usage information
    echo "Error: Incorrect number of parameters" >&2
    show_help
    exit 1
fi

# Check if host file exists
if [ ! -f "$HOST_FILE" ]; then
    echo "Error: Host file '$HOST_FILE' does not exist" >&2
    exit 1
fi

# Read host file content
host_content=$(cat "$HOST_FILE")

# Split IP addresses using comma
IFS=',' read -ra hosts <<< "$host_content"

# Iterate through all IPs and execute command
for host in "${hosts[@]}"; do
    # Remove leading and trailing spaces
    host=$(echo "$host" | sed 's/^[[:space:]]*//;s/[[:space:]]*$//')

    # Skip empty IPs
    if [ -z "$host" ]; then
        continue
    fi

    echo "===== Executing command on $host: $COMMAND ====="

    # Execute command via SSH and display output
    ssh -o StrictHostKeyChecking=no "$host" "$COMMAND" 2>&1

    # Display command execution result status
    if [ $? -eq 0 ]; then
        echo "[$host] Command executed successfully"
    else
        echo "[$host] Command execution failed"
    fi

    echo
done

exit 0 