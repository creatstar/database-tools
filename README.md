# Database Tools

A comprehensive toolkit for StarRocks database operations, maintenance, and diagnostics.

## Overview

This repository provides a collection of tools and scripts for managing StarRocks database clusters, including health monitoring, log collection, backup/restore operations, and system diagnostics.

## Features

- **Health Monitoring** - Comprehensive cluster health checks and reporting
- **Log Collection** - Automated log gathering from FE and BE nodes
- **Backup & Restore** - Table and partition-level backup/restore utilities
- **System Diagnostics** - Environment validation and configuration checks
- **Performance Analysis** - IO monitoring and performance diagnostics

## Project Structure

```
database-tools/
├── be_io_fetch/           # Backend IO monitoring tools
│   └── io_fetch.sh        # Collect IO statistics from BE nodes
├── log_fetch/             # Log collection utilities
│   ├── log_fetch.sh       # Single-node log collection
│   ├── all_log_fetch.sh   # Multi-node log collection
│   └── README.md          # Log collection documentation
└── starrocks/             # StarRocks operations toolkit
    ├── healthy_report.py  # Cluster health reporting tool
    ├── starrocks-doctor.py # Diagnostic and information collection
    ├── requirements.txt   # Python dependencies
    └── scripts/           # Operational scripts
        ├── env_check.sh   # Environment validation
        ├── backup.sh      # Table-level backup
        ├── restore.sh     # Table-level restore
        ├── backup_partitions.sh    # Partition-level backup
        ├── restore_partitions.sh   # Partition-level restore
        ├── sr_tools.sh    # StarRocks utility toolkit
        ├── Base_check.sh  # Basic configuration checks
        ├── check_brpc.sh  # BRPC health monitoring
        ├── check_deadlock.sh # FE deadlock detection
        ├── xcall.sh       # Remote command execution
        ├── getSqlResult.sh # SQL execution utility
        ├── init_ali.sh    # Alibaba Cloud initialization
        ├── init_aws.sh    # AWS initialization
        └── syntax-validation.md # SQL syntax validation guide
```

## Prerequisites

### Python Tools
- Python 3.6+
- Required packages:
  ```bash
  pip install -r starrocks/requirements.txt
  ```

### Bash Scripts
- Bash shell
- SSH access with passwordless authentication configured
- MySQL client
- Standard Unix utilities (awk, sed, grep, etc.)

## Quick Start

### 1. Health Check Report

Generate a comprehensive health report for your StarRocks cluster:

```bash
cd starrocks
python healthy_report.py \
  --host <FE_HOST> \
  --port 9030 \
  --user root \
  --password <PASSWORD>
```

### 2. Environment Check

Validate system configuration across all nodes:

```bash
cd starrocks/scripts
./env_check.sh -h<FE_IP> -uroot -P9030 -p<PASSWORD>
```

### 3. Log Collection

Collect logs from all FE and BE nodes:

```bash
cd log_fetch
./all_log_fetch.sh -h <FE_IP> -u root -p <PASSWORD> -s <START_TIME> -e <END_TIME>
```

### 4. Backup & Restore

Backup tables:
```bash
cd starrocks/scripts
# Edit backup.sh to configure cluster connection and table list
nohup sh ./backup.sh &
```

Restore tables:
```bash
cd starrocks/scripts
# Edit restore.sh to configure cluster connection and table list
nohup sh ./restore.sh &
```

## Tool Documentation

### StarRocks Health Report

Analyzes and reports cluster health status including replicas, buckets, partitions, and data distribution.

**Features:**
- Replica health checks
- Bucket distribution analysis
- Partition size monitoring
- Multiple output formats (table/json/yaml)

**Usage:**
```bash
python healthy_report.py --host <HOST> --port <PORT> --user <USER> --password <PASSWORD> [options]
```

See [starrocks/README.md](starrocks/README.md) for detailed documentation.

### StarRocks Doctor

Diagnostic tool for collecting cluster information and troubleshooting issues.

**Modules:**
- Schema collection
- Materialized view information
- Tablet metadata
- Replica status checks
- Configuration collection
- Performance diagnostics
- Query analysis

**Usage:**
```bash
python starrocks-doctor.py --host <HOST> --user <USER> --password <PASSWORD> --module <MODULE>
```

See [starrocks/README-doctor.md](starrocks/README-doctor.md) for detailed documentation.

### Environment Check Script

Validates system configuration and environment settings across cluster nodes.

**Checks:**
- File descriptor limits
- Memory settings (swappiness, overcommit)
- CPU capabilities
- Huge pages configuration
- Network settings
- Disk properties
- Clock synchronization
- And more...

**Usage:**
```bash
./env_check.sh -h<FE_IP> -uroot -P9030 -p<PASSWORD>
```

**Update configuration:**
```bash
./env_check.sh -h<FE_IP> -uroot -P9030 -p<PASSWORD> -oupdate
```

### Log Collection

Retrieve log files from FE and BE nodes for specified time periods.

**Features:**
- SSH-based log collection
- Time-range filtering
- Automatic compression
- Multi-node support

**Usage:**
```bash
./all_log_fetch.sh -h <FE_IP> -u root -p <PASSWORD> -s "2024-01-01 00:00:00" -e "2024-01-01 23:59:59"
```

See [log_fetch/README.md](log_fetch/README.md) for detailed documentation.

### Backup & Restore Scripts

Automated backup and restore operations at table or partition level.

**Table-level operations:**
- `backup.sh` - Backup specified tables
- `restore.sh` - Restore tables from backup

**Partition-level operations:**
- `backup_partitions.sh` - Backup specified partitions
- `restore_partitions.sh` - Restore partitions from backup

**Configuration:**
Edit the script files to set:
- Cluster connection information (host, port, credentials)
- Database names
- Table/partition lists
- Repository names

### BE IO Monitoring

Collect IO statistics from Backend nodes.

**Usage:**
```bash
cd be_io_fetch
./io_fetch.sh
```

## Best Practices

### SSH Configuration

For scripts requiring SSH access:

1. Configure passwordless SSH authentication:
   ```bash
   ssh-keygen -t rsa
   ssh-copy-id user@hostname
   ```

2. Test connectivity:
   ```bash
   ssh user@hostname "pwd"
   ```

### Backup Strategy

1. Always test restore procedures in a non-production environment first
2. Review backup logs (`backup_${db}.log`) for failures
3. Verify snapshot status before initiating restore
4. Use partition-level backup for large tables to improve granularity

### Environment Validation

1. Run `env_check.sh` in view-only mode first (without `-oupdate`)
2. Review all recommendations before applying changes
3. Backup `/etc` directory before running with `-oupdate`
4. Verify changes on a single node before rolling out cluster-wide

## Troubleshooting

### Common Issues

**SSH Connection Failures:**
- Ensure passwordless SSH is configured
- Verify SSH keys are properly installed
- Check firewall rules

**Backup/Restore Failures:**
- Check log files for error messages
- Verify repository configuration
- Ensure sufficient disk space
- Confirm table/partition names are correct

**Health Report Issues:**
- Verify database credentials
- Check network connectivity to FE nodes
- Ensure user has sufficient privileges

## Contributing

Contributions are welcome! Please feel free to submit pull requests or open issues.

## License

This project is provided as-is for StarRocks database operations and maintenance.

## Support

For issues and questions:
- Open an issue on GitHub
- Check existing documentation in module-specific README files
- Review script comments for detailed usage information

## Version History

- **Latest** - Complete English translation of all documentation and scripts
- Added comprehensive health reporting
- Enhanced environment validation
- Improved backup/restore automation
