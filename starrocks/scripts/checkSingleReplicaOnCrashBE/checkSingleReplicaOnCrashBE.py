#!/usr/bin/env python3
# -*- coding: utf-8 -*-

import csv
import argparse
import logging
import sys
import configparser
from typing import List, Dict, Any, Tuple
import pymysql
from pymysql import MySQLError as Error
from pymysql.connections import Connection

sys.stdout.reconfigure(encoding='utf-8')
sys.stderr.reconfigure(encoding='utf-8')

logging.basicConfig(
    level=logging.INFO,
    format='%(asctime)s - %(levelname)s - %(message)s',
    handlers=[
        logging.FileHandler("starrocks_tablet_checker.log", encoding='utf-8'),
        logging.StreamHandler()
    ]
)

# Parse command line arguments (added --config parameter)
parser = argparse.ArgumentParser()
parser.add_argument('--config', type=str, default='db.ini', help='Configuration file path (default: db.ini)')
parser.add_argument('--backend-id', type=str,  help='Backend ID with issues')
parser.add_argument('--output-file', type=str, default='backend_tablets.csv', help='Output file path')
args = parser.parse_args()

# Read configuration file
config = configparser.ConfigParser()
config.read(args.config)  # Use configuration file path specified via command line

def get_db_config() -> Dict[str, Any]:  # Dict is imported via typing
    """Get complete database configuration from db.ini, supports command line parameter override"""
    db_config = {
        'host': config.get('database', 'host'),
        'port': config.getint('database', 'port'),
        'user': config.get('database', 'user'),
        'password': config.get('database', 'password'),
    }
    return db_config

def connect_to_starrocks(config: Dict[str, Any]) -> Connection:
    try:
        connection = pymysql.connect(
            host=config['host'],
            port=config['port'],
            user=config['user'],
            password=config['password'],
            charset='utf8mb4',
            cursorclass=pymysql.cursors.DictCursor,
            autocommit=False
        )
        logging.info("Successfully connected to StarRocks")
        return connection
    except Error as e:
        logging.error(f"Failed to connect to database: {e}")
        sys.exit(1)

def execute_query(connection: Connection, query: str) -> List[Dict[str, Any]]:
    results = []
    with connection.cursor() as cursor:
        try:
            cursor.execute(query)
            results = cursor.fetchall()
            logging.debug(f"Query successful, returned {len(results)} records")
        except Error as e:
            logging.error(f"Failed to execute query: {e}")
            raise e
    return results

def check_table_exists(connection: Connection, db_name: str, table_name: str) -> bool:
    query = f"SELECT COUNT(1) AS row_count FROM `{db_name}`.`{table_name}`"
    with connection.cursor() as cursor:
        try:
            cursor.execute(query)
            result = cursor.fetchone()
            if result and 'row_count' in result:
                row_count = result['row_count']
                logging.info(f"Table `{db_name}`.`{table_name}` exists, has {row_count} rows")
                return True
            else:
                logging.warning(f"Failed to query row count of table `{db_name}`.`{table_name}`, incorrect return result format")
                return False
        except Error as e:
            error_msg = str(e)
            if isinstance(e, pymysql.err.ProgrammingError) and e.args[0] == 1146:
                logging.warning(f"Table `{db_name}`.`{table_name}` does not exist: {error_msg}")
            else:
                logging.warning(f"Failed to query row count of table `{db_name}`.`{table_name}`: {error_msg}")
            return False

def get_tablets(connection: Connection, db_name: str, table_name: str) -> List[Dict[str, Any]]:
    query = f"SHOW TABLET FROM `{db_name}`.`{table_name}`"
    return execute_query(connection, query)

def filter_and_save_tablets(tablets: List[Dict[str, Any]], output_file: str, target_backend_id: str) -> None:
    logging.info(f"Retrieved {len(tablets)} tablet information")
    for idx, tablet in enumerate(tablets, 1):
        logging.info(f"Tablet {idx}/{len(tablets)}: {tablet}")

    filtered_tablets = [t for t in tablets if str(t.get('BackendId')) == target_backend_id]

    if filtered_tablets:
        with open(output_file, 'a', newline='', encoding='utf-8') as csvfile:
            fieldnames = ['TABLET_ID', 'BACKEND_ID']
            writer = csv.DictWriter(csvfile, fieldnames=fieldnames)

            if csvfile.tell() == 0:
                writer.writeheader()

            for tablet in filtered_tablets:
                writer.writerow({
                    'TABLET_ID': tablet.get('TabletId'),
                    'BACKEND_ID': str(tablet.get('BackendId'))
                })

        logging.info(f"Saved {len(filtered_tablets)} tablet information to {output_file}")
    else:
        logging.info(f"No tablets found with BACKEND_ID {target_backend_id}")

def main():
    parser = argparse.ArgumentParser(
        description='StarRocks Tablet Checker Tool',
        formatter_class=argparse.RawTextHelpFormatter
    )
    parser.add_argument('--config', type=str, default='db.ini', help='Configuration file path')
    parser.add_argument('--backend-id', type=str, required=True, help='Target Backend ID')
    parser.add_argument('--output-file', type=str, default='backend_tablets.csv', help='Output file path')
    args = parser.parse_args()  # Must add this line to parse parameters

    db_config = get_db_config()
    logging.info(f"Connection configuration: {db_config['user']}@{db_config['host']}:{db_config['port']}")
    connection = connect_to_starrocks(db_config)
    
    try:
        first_query = """
        SELECT DISTINCT
            pm.DB_NAME,
            pm.TABLE_NAME,
            pm.REPLICATION_NUM,
            t.TABLE_ID
        FROM
            information_schema.partitions_meta pm
            LEFT JOIN information_schema.tables_config t
                ON pm.DB_NAME = t.TABLE_SCHEMA AND pm.TABLE_NAME = t.TABLE_NAME
        WHERE
            pm.REPLICATION_NUM = 1
            AND pm.REPLICATION_NUM IS NOT NULL
        """
        tables = execute_query(connection,  first_query)
        logging.info(f"Found {len(tables)} tables with REPLICATION_NUM of 1")

        for table in tables:
            db_name = table['DB_NAME']
            table_name = table['TABLE_NAME']
            logging.info(f"Processing table: `{db_name}`.`{table_name}`")

            if check_table_exists(connection, db_name, table_name):
                logging.info(f"Table `{db_name}`.`{table_name}` can be queried normally, skipping")
                continue

            tablets = get_tablets(connection, db_name, table_name)
            filter_and_save_tablets(tablets, args.output_file, args.backend_id)

    except Exception as e:
        logging.error(f"Error occurred during execution: {e}")
    finally:
        if connection.open:
            connection.close()
            logging.info("Database connection closed")

if __name__ == "__main__":
    main()