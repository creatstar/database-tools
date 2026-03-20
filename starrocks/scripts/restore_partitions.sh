      
#!/bin/bash


# Source cluster database name
db_source=xxx
# Target cluster database name
db_target=xxx
# FE IP, source cluster IP
fe_ip_source=xxx
# FE IP, target cluster IP
fe_ip_target=xxx
# Source cluster root user password
password_source=xxx
# Target cluster root user password
password_target=xxx
# Table to restore
tblName=xxx
# Get all partitions of the table to restore
partitions=`mysql -h ${fe_ip_source} -uroot -P9030 -p${password_source} -e "use ${db_source};show partitions from ${tblName}" | awk 'NR!=1{print $2}'`
partitionList=($partitions)
# Whether the snapshot is ready
snu_status=""
# Partition name
partitionName=xxx
# Snapshot name
snapshotname=""
# Whether snu_status is FINISHED
ifFinish=""
# Source cluster repository name
RepositoryName_source=xxx
# Target cluster repository name
RepositoryName_target=xxx
# Interval for collecting information, default 20s
interval=20

for i in ${partitionList[@]}
    do
        partitionName=$i
		snapshotname="snp_"${tblName}_${partitionName}
		count=`mysql -h ${fe_ip_source} -uroot -P9030 -p${password_source} -e "use ${db_source};SHOW SNAPSHOT ON ${RepositoryName_source} WHERE SNAPSHOT = '${snapshotname}';"|grep "OK"|wc -l`
		if [[ ${count} -ne 1 ]];then
			echo `date` "The partition：${tblName}_${partitionName} snapshot ${snapshotname} not OK" >> restore_${db_target}.log
			continue
		fi

		timestamp=`mysql -h ${fe_ip_source} -uroot -P9030 -p${password_source} -e "use ${db_source};SHOW SNAPSHOT ON ${RepositoryName_source} WHERE SNAPSHOT = '${snapshotname}';" | awk 'NR==2{print}' | awk '{print $2}'`
		snu_status=`mysql -h ${fe_ip_source} -uroot -P9030 -p${password_source} -e "use ${db_source};SHOW SNAPSHOT ON ${RepositoryName_source} WHERE SNAPSHOT = '${snapshotname}';" | awk 'NR==2{print}' | awk '{print $3}'`
        


        if [[ -n "${timestamp}" && "${snu_status}" = "OK" ]]
        then
			`mysql -h ${fe_ip_target} -uroot -P9030 -p${password_target} -e "RESTORE SNAPSHOT ${db_target}.${snapshotname} FROM ${RepositoryName_target} ON (${tblName} PARTITION (${partitionName})) PROPERTIES ('backup_timestamp'='${timestamp}','replication_num' = '3');"`
			if [[ $? -ne 0 ]]
			then
					echo `date` "Failed to execute the restore command in partition：${tblName}_${partitionName}" >> restore_${db_target}_pt.log
					exit 0
			else
					echo `date` "The restore command in partition ${tblName}_${partitionName} was successfully executed!" >> restore_${db_target}_pt.log
			fi
		else
			echo `date` "The snapshotname of the partition ${tblName}_${partitionName} does not exist!" >> restore_${db_target}_pt.log
			exit 0
        fi
		
        ifFinish=`mysql -h ${fe_ip_target} -uroot -P9030 -p${password_target} -e "use ${db_target};SHOW restore from ${db_target};" | grep -w ${snapshotname} | awk '{print $5}'`

        while [[ "${ifFinish}" != "FINISHED" ]]
			do
				if [[ "${ifFinish}" == "CANCELLED" ]];then
					echo `date` "The partition ${tblName}_${partitionName} restore is failed." >> restore_${db_target}_pt.log
					break
				fi

				sleep ${interval}
				ifFinish=`mysql -h ${fe_ip_target} -uroot -P9030 -p${password_target} -e "use ${db_target};SHOW restore from ${db_target};" | grep -w ${snapshotname} | awk '{print $5}'`
				echo `date` "The partition ${tblName}_${partitionName} restore is running." >> restore_${db_target}_pt.log
			done
		if [[ "${ifFinish}" == "FINISHED" ]];then
			echo `date` "The partition ${tblName}_${partitionName} restore successfully" >> restore_${db_target}_pt.log
		fi
    done

echo "All partitions restore completed!"
exit 0

    
