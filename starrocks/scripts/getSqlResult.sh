#!/bin/bash

# Database configuration
DB_HOST="dwh-dbr16-lp2"
DB_USER="jing_d"
DB_PASSWORD="dwukiRP2MBMn"
DB_PORT="9030"

# Default configuration
DEFAULT_SQL_FILE="query.sql"
DEFAULT_OUTPUT_FILE="output.csv"

# Display help message
function show_help() {
    echo "Usage: $0 [options] [SQL_file_path]"
    echo "Execute SQL file and output results to CSV file"
    echo ""
    echo "Options:"
    echo "  -h, --help            Display this help message"
    echo "  -o, --output FILE     Specify output CSV file path (default: $DEFAULT_OUTPUT_FILE)"
    echo "  -d, --database NAME   Specify database to use"
    echo "  -H, --no-header       Do not output column names (default: output)"
    echo ""
    echo "If SQL file path is not specified, default is: $DEFAULT_SQL_FILE"
    exit 0
}

# Initialize variables
SQL_FILE=""
OUTPUT_FILE="$DEFAULT_OUTPUT_FILE"
DATABASE=""
SKIP_HEADER="false"

# Parse command line arguments
while [[ $# -gt 0 ]]; do
    case "$1" in
        -h|--help)
            show_help
            ;;
        -o|--output)
            OUTPUT_FILE="$2"
            shift 2
            ;;
        -d|--database)
            DATABASE="$2"
            shift 2
            ;;
        -H|--no-header)
            SKIP_HEADER="true"
            shift
            ;;
        *)
            # First non-option argument is treated as SQL file path
            if [[ -z "$SQL_FILE" ]]; then
                SQL_FILE="$1"
                shift
            else
                echo "Error: Unsupported parameter '$1'" >&2
                show_help
            fi
            ;;
    esac
done

if [[ -z "$SQL_FILE" ]]; then
    SQL_FILE="$DEFAULT_SQL_FILE"
    if [[ ! -f "$SQL_FILE" && -n "$0" ]]; then
        SCRIPT_DIR=$(dirname "$(realpath -s "$0")")
        SQL_FILE="$SCRIPT_DIR/$DEFAULT_SQL_FILE"
    fi
fi

SQL_FILE=$(realpath -s "$SQL_FILE")
OUTPUT_DIR=$(dirname "$OUTPUT_FILE")

if [[ ! -f "$SQL_FILE" ]]; then
    echo "Error: SQL file '$SQL_FILE' does not exist!" >&2
    exit 1
fi

if [[ ! -d "$OUTPUT_DIR" ]]; then
    echo "Error: Output directory '$OUTPUT_DIR' does not exist!" >&2
    exit 1
fi

if [[ ! -w "$OUTPUT_DIR" ]]; then
    echo "Error: No write permission to '$OUTPUT_DIR'!" >&2
    exit 1
fi

# Build MySQL command - pass password directly in command line
MYSQL_CMD="mysql -h $DB_HOST -u $DB_USER -p$DB_PASSWORD -P $DB_PORT"

if [[ -n "$DATABASE" ]]; then
    MYSQL_CMD="$MYSQL_CMD -D $DATABASE"
fi

# Decide whether to skip column names based on option
if [[ "$SKIP_HEADER" == "true" ]]; then
    MYSQL_CMD="$MYSQL_CMD --batch --raw  --skip-column-names --execute"
else
    # Ensure column names are output by default
    MYSQL_CMD="$MYSQL_CMD --batch --raw  --execute"
fi

SQL_COMMAND="source $SQL_FILE"

echo "Executing SQL file: $SQL_FILE"
echo "Output file: $OUTPUT_FILE"

# Execute SQL and capture errors, while ignoring password warnings
temp_output=$(mktemp)
temp_error=$(mktemp)

# Execute command and capture output and errors
if $MYSQL_CMD "$SQL_COMMAND" > "$temp_output" 2> "$temp_error"; then
    # Command executed successfully
    cp "$temp_output" "$OUTPUT_FILE"
    echo "SQL execution completed, results output to $OUTPUT_FILE"

    line_count=$(wc -l < "$OUTPUT_FILE")
    echo "Output line count: $line_count"
else
    # Command execution failed, check if error is only password warning
    has_real_error=$(grep -v "Using a password on the command line interface can be insecure" "$temp_error")

    if [[ -n "$has_real_error" ]]; then
        # Real error exists, display error message
        echo "SQL execution failed! Error message:" >&2
        grep -v "Using a password on the command line interface can be insecure" "$temp_error" >&2
        exit 1
    else
        # Only password warning, command actually executed successfully
        cp "$temp_output" "$OUTPUT_FILE"
        echo "SQL execution completed, results output to $OUTPUT_FILE"

        line_count=$(wc -l < "$OUTPUT_FILE")
        echo "Output line count: $line_count"
    fi
fi

# Clean up temporary files
rm -f "$temp_output" "$temp_error"