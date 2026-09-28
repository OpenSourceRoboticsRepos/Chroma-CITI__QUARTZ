#!/usr/bin/env python3
# coding: utf-8

import os
import re
import sys

metric_mapping = {
    "Surface voxels in the map": "map_surface_voxels",
    "Max weight": "map_max_weight",
    "Min weight": "map_min_weight",
    "Nb voxels analyzed": "map_voxels_analyzed",
    "Weight average in map": "map_weight_average",
    "Map error": "map_error",
    "Weighted map error": "weighted_map_error",
    "Voxels too far": "voxels_too_far",
    "Surface voxels 2": "surface_voxels_2",
    "Map error 2": "map_error_2",
    "Groundtruth surface voxels 2": "groundtruth_surface_voxels_2", 
    
}

filename_format = re.compile(rf'^{"explored_voxels_overtime"}_([a-zA-Z0-9]+)_([a-zA-Z0-9]+)\.txt$')

def generate_gitlab_metrics(folder_path, output_file="metrics.txt"):
    print("Generating gitlab metrics for maps folder")
    world_env = os.getenv("WORLD", "")
    id = os.getenv("RUN_ID", 0)
    with open(output_file, "a") as f_out:
        for filename in os.listdir(folder_path):
            match = filename_format.match(filename)
            if not match:
                continue
            run_world, run_id = match.groups()
            if world_env !=run_world or id != run_id:
                continue
            filepath = os.path.join(folder_path, filename)
            if os.path.isfile(filepath) and os.access(filepath, os.R_OK):
                with open(filepath, "r") as f_in:
                    for line in f_in:
                        if ":" in line:
                            key, value = line.strip().split(":", 1)
                            metric_name = metric_mapping.get(key.strip())
                            if metric_name:
                                # Write in Prometheus format with no labels
                                f_out.write(f'{metric_name}{{file="{filename}", world="{run_world}" , run="{run_id}"}} {value.strip()}\n')
        f_out.write('\n') # Adding space at the end of the file


    print(f"Metrics file generated: {output_file}")

if __name__ == "__main__":
    if len(sys.argv) != 3:
        print("Usage: python generate_maps_metrics.py <folder_path> <output_file>")
        sys.exit(1)

    folder_path = sys.argv[1]
    if not os.path.isdir(folder_path):
        print(f"Error: '{folder_path}' is not a directory or does not exist.")
        sys.exit(1)

    output_file = sys.argv[2]
    generate_gitlab_metrics(folder_path, output_file)
