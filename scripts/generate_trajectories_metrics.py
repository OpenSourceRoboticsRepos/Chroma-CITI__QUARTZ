#!/usr/bin/env python3
# coding: utf-8

import os
import re
import sys

def parse_distances_from_file(filepath):
    distances = []
    with open(filepath, "r") as f:
        for line in f:
            match = re.search(r"Total length =\s*([0-9]*\.?[0-9]+)\s*m", line)
            if match:
                distances.append(float(match.group(1)))
    return distances

filename_format = re.compile(rf'^{"trajectory"}_([a-zA-Z0-9]+)_([a-zA-Z0-9]+)(?:_.*)?\.txt$')

def generate_gitlab_metrics(folder_path, output_file="metrics.txt"):
    print("Generating gitlab metrics for trajectories folder")
    world_env = os.getenv("WORLD", "")
    id = os.getenv("RUN_ID", 0)
    with open(output_file, "a") as f:
        for filename in os.listdir(folder_path):
            match = filename_format.match(filename)
            if not match:
                continue
            run_world, run_id = match.groups()
            if world_env !=run_world or id != run_id:
                continue
            filepath = os.path.join(folder_path, filename)
            if os.path.isfile(filepath):
                distances = parse_distances_from_file(filepath)
                message_count = len(distances)
                total_distance = sum(distances)

                # GitLab metrics format: metric_name{label="value"} value
                f.write(f'traveled_messages{{file="{filename}", world="{run_world}" , run="{run_id}"}} {message_count}\n')
                f.write(f'traveled_distance_meters{{file="{filename}", world="{run_world}" , run="{run_id}"}} {total_distance}\n')

    print(f"Metrics file generated: {output_file}")

if __name__ == "__main__":
    if len(sys.argv) != 3:
        print("Usage: python generate_trajectories_metrics.py <folder_path> <output_file>")
        sys.exit(1)

    folder_path = sys.argv[1]
    if not os.path.isdir(folder_path):
        print(f"Error: '{folder_path}' is not a directory or does not exist.")
        sys.exit(1)

    output_file = sys.argv[2]
    generate_gitlab_metrics(folder_path, output_file)
