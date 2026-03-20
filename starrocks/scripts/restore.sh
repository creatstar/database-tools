      
#!/bin/bash


# Source cluster database name
db_source=xxx
# Target cluster database name
db_target=xxx
# FE IP, source cluster IP
fe_ip_=xxx
# FE IP, target cluster IP
fe_ip_target=xxx
# Source cluster root user password
password_source=xxx
# Target cluster root user password
password_target=xxx
# Tables to backup, separated by space
tableList=(tb1 tb2 tb3)
tblName=""
# Whether the snapshot is ready
snu_status=""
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

for i in ${tableList[@]}
    do
        tblName=$i
		snapshotname="snp_"${tblName}
		timestamp=`mysql -h ${fe_ip_source} -uroot -P9030 -p${password_source} -e "use ${db_source};SHOW SNAPSHOT ON ${RepositoryName_source} WHERE SNAPSHOT = '${snapshotname}';" | awk 'NR==2{print}' | awk '{print $2}'`
		snu_status=`mysql -h ${fe_ip_source} -uroot -P9030 -p${password_source} -e "use ${db_source};SHOW SNAPSHOT ON ${RepositoryName_source} WHERE SNAPSHOT = '${snapshotname}';" | awk 'NR==2{print}' | awk '{print $3}'`
        
        if [[ -n "${timestamp}" && "${snu_status}" = "OK" ]]
        then
			`mysql -h ${fe_ip_target} -uroot -P9030 -p${password_target} -e "RESTORE SNAPSHOT ${db_target}.${snapshotname} FROM ${RepositoryName_target} ON (${tblName}) PROPERTIES ('backup_timestamp'='${timestamp}','replication_num' = '3');"`
			if [[ $? -ne 0 ]]
			then
					echo `date` "Failed to execute the restore command in table：${tblName}" >> restore_${db_target}.log
					exit 0
			else
					echo `date` "The restore command in table ${tblName} was successfully executed!" >> restore_${db_target}.log
			fi
		else
			echo `date` "The snapshotname of the table ${tblName} does not exist!" >> restore_${db_target}.log
			exit 0
        fi
		
        ifFinish=`mysql -h ${fe_ip_target} -uroot -P9030 -p${password_target} -e "use ${db_target};SHOW restore from ${db_target};" | grep -w ${snapshotname} | awk '{print $5}'`

        while [[ "${ifFinish}" != "FINISHED" ]]
			do
				if [[ "${ifFinish}" == "CANCELLED" ]];then
					echo `date` "The table ${tblName} restore is failed." >> restore_${db_target}.log
					continue
				fi

				sleep ${interval}
				ifFinish=`mysql -h ${fe_ip_target} -uroot -P9030 -p${password_target} -e "use ${db_target};SHOW restore from ${db_target};" | grep -w ${snapshotname} | awk '{print $5}'`
				echo `date` "The table ${tblName} restore is running." >> restore_${db_target}.log
			done
		if [[ "${ifFinish}" == "FINISHED" ]];then
			echo `date` "The table ${tblName} restore successfully" >> restore_${db_target}.log
		fi
    done

echo "All tables restore completed!"
exit 0

    
