# StarRocks Environment Check Script
SSH passwordless authentication is required from the node executing this script to other nodes.

```shell
sh ./env_check.sh -h$fe_ip -uroot -P9030 -pxxx
```

# Check if BE Node BRPC is Stuck and Print Stack
Modify the corresponding parameters.

```shell
nohup sh ./check_brpc.sh 2>&1 >> brpc.log &
```

# Check FE for Deadlock and Auto-restart

```shell
nohup sh ./check_deadlock.sh 2>&1 >> deadlock.log &
```

# Table-Level Backup and Restore
Before execution, modify the corresponding cluster connection information and database/table information. Run backup first, then restore.

```shell
nohup sh ./backup.sh &
```

```shell
nohup sh ./restore.sh &
```

You can check the backup_${db}.log file in the script execution directory to analyze which tables failed to backup.

Failure keywords:

```text
Failed to execute the backup command in table：${tblName}
The table ${tblName} backup failed.
```

You can check the restore_${db_target}.log file in the script execution directory to analyze which tables failed to restore.

Failure keywords:

```text
Failed to execute the restore command in table：${tblName}
The snapshotname of the table ${tblName} does not exist!
The table ${tblName} restore is failed.
```

# Partition-Level Backup and Restore
Before execution, modify the corresponding cluster connection information and database/table information. Run backup first, then restore.

```shell
nohup sh ./backup_partitions.sh &
```
```shell
nohup sh ./restore_partitions.sh &
```

You can check the backup_${db}_pt.log file in the script execution directory to analyze which tables failed to backup.

Failure keywords:

```text
Failed to execute the backup command in table：${tblName}_${partitionName}
The table ${tblName}_${partitionName} backup failed.
```

You can check the restore_${db_target}_pt.log file in the script execution directory to analyze which tables failed to restore.

Failure keywords:

```text
The partition：${tblName}_${partitionName} snapshot ${snapshotname} not OK
Failed to execute the restore command in partition：${tblName}_${partitionName}
The snapshotname of the partition ${tblName}_${partitionName} does not exist!
The partition ${tblName}_${partitionName} restore is failed.
```

# Alibaba Cloud Machine Initialization Script

```shell
sh ./init_ali.sh
```

# AWS Machine Initialization Script

```shell
sh ./init_aws.sh
```
