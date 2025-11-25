#!/usr/bin/env python3
"""
Script to output SQL queries from the queries directory to console
"""

import os
import glob

def read_sql_files():
    """Read all SQL files from the queries directory and return their contents"""
    queries_dir = "queries"
    sql_files = glob.glob(os.path.join(queries_dir, "*.sql"))
    
    queries = {}
    for sql_file in sorted(sql_files):
        filename = os.path.basename(sql_file)
        try:
            with open(sql_file, 'r', encoding='utf-8') as f:
                content = f.read()
                queries[filename] = content
        except Exception as e:
            print(f"Error reading {sql_file}: {e}")
    
    return queries

def output_queries_to_console(queries):
    """Output all SQL queries to console in a formatted way"""
    print("=" * 80)
    print("SQL QUERIES FROM queries/ DIRECTORY")
    print("=" * 80)
    print()
    
    for filename, content in queries.items():
        print(f"FILE: {filename}")
        print("-" * 60)
        print(content)
        print("\n" + "=" * 80 + "\n")

def main():
    """Main function to execute the script"""
    print("Reading SQL files from queries/ directory...")
    queries = read_sql_files()
    
    if not queries:
        print("No SQL files found in queries/ directory")
        return
    
    print(f"Found {len(queries)} SQL files:")
    for filename in queries.keys():
        print(f"  - {filename}")
    print()
    
    output_queries_to_console(queries)

if __name__ == "__main__":
    main()