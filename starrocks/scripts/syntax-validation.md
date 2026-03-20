# SQL Syntax and Result Validation

## Audit Plugin Method
Refer to https://docs.starrocks.io/zh/docs/administration/audit_loader/ to install the audit plugin.
Export the audit logs from the last week and execute before and after the upgrade.

## Export SQL

```sql
mysql -h$sr_host -uroot -P9030 -pxxx -Dstarrocks_audit_db__ -e 'select stmt \
from starrocks_audit_tbl__ where \
timestamp >=DATE_SUB(CURDATE(), INTERVAL 1 WEEK) \
and state in ("OK","EOF") \
and stmt rlike "^SELECT(.*)|^select(.*)"
and stmt not like "%insert%" \
and stmt not like "%create%" \
and stmt not like "%information%" \
and stmt not like "ADMIN%" \
and stmt not like "set%" \
group by stmt'|awk 'NR!=1{print $0";"}' > 1week_audit.sql
```

The 1week_audit.sql file contains many \t and \n characters that break the SQL statements. Process them uniformly with the following method:

```shell
sed -i -z 's/\n//g' 1week_audit.sql
sed -i 's/\\t\\t//g' 1week_audit.sql
```

## SQL Regression
Execute the following script before and after the upgrade. Note: name the log files result_before.txt/error_before.txt before the upgrade, and result_after.txt/error_after.txt after the upgrade.

```shell
# FE IP
fe_ip=xxx
# Root user password
password=xxx
# SQL file name to execute
sql_file=1week_audit.sql


cat ${sql_file} | while read line;
do
    echo "SQL is: ${line}" >> result.txt
    mysql -h ${fe_ip} -uroot -P9030 -p${password} -e "${line}" 2>tmp_error.txt 1>>result.txt
    status=`cat tmp_error.txt|grep -i 'ERROR 1064'|wc -l`
    echo ${status}
    if [[ ${status} -ne 0 ]];then
        echo "Error sql is: ${line}"
        echo "Error sql: ${line}" >> error.txt
    fi
done
```

## Compare Results
result_before.txt represents the execution results before the upgrade, result_after.txt represents the execution results after the upgrade.
error_before.txt represents query errors before the upgrade, error_after.txt represents query errors after the upgrade.

```shell
vimdiff error_before.txt error_after.txt
vimdiff result_before.txt result_after.txt
```
