#!/usr/bin/env python3
# coding: utf-8

import os
import glob
import rospy
import subprocess
import yaml

def load_all_rosparams(folder_path, namespace=""):
    """
    Load all YAML files in the given folder into the ROS parameter server.

    :param folder_path: Path to the folder containing YAML files.
    :param namespace: Namespace under which the parameters will be loaded.
    """
    yaml_files = glob.glob(os.path.join(folder_path, "*.yml"))
    for yaml_file in yaml_files:
        try:
            with open(yaml_file, 'r') as file:
                params = yaml.safe_load(file)
                if params:
                    load_nested_params(params, namespace)
                else:
                    rospy.logwarn(f"No parameters found in the YAML file: {yaml_file}")
        except Exception as e:
            rospy.logerr(f"Failed to load parameters from {yaml_file}: {e}")

def load_profile(folder_path, file_name, namespace=""):
    """
    Load a specific YAML file from the given folder into the ROS parameter server.

    :param folder_path: Path to the folder containing YAML files.
    :param file_name: Name of the YAML file to load.
    :param namespace: Namespace under which the parameters will be loaded.
    """
    yaml_file = os.path.join(folder_path, file_name)
    if os.path.exists(yaml_file):
        try:
            with open(yaml_file, 'r') as file:
                params = yaml.safe_load(file)
                if params:
                    load_nested_params(params, namespace)
                else:
                    rospy.logwarn(f"No parameters found in the YAML file: {yaml_file}")
        except Exception as e:
            rospy.logerr(f"Failed to load parameters from {yaml_file}: {e}")
    else:
        rospy.logerr(f"File not found: {yaml_file}")

def load_nested_params(params, namespace):
    """
    Load nested parameters into the ROS parameter server.

    :param params: Dictionary of parameters.
    :param namespace: Namespace under which the parameters will be loaded.
    """
    for param_name, param_value in params.items():
        if isinstance(param_value, dict):
            # If the parameter value is a dictionary, recursively load nested parameters
            load_nested_params(param_value, f"{namespace}/{param_name}" if namespace else param_name)
        else:
            # Set the parameter in the ROS parameter server
            full_param_name = f"{namespace}/{param_name}" if namespace else param_name
            rospy.set_param(full_param_name, param_value)
            rospy.loginfo(f"Loaded parameter: {full_param_name}")

if __name__ == "__main__":
    # Initialize the ROS node
    rospy.init_node('rosparam_loader_node', anonymous=True)

    # Paths to the folders containing YAML files
    params_files_folder = "/root/params"
    profiles_files_folder = "/root/profiles"

    # Load all YAML files from the first folder
    load_all_rosparams(params_files_folder)

    current_world = os.getenv("WORLD")
    world_profile_file = f"{current_world}_profile.yml"
    if current_world is not None:
        # Load a specific YAML file from the second folder
        load_profile(profiles_files_folder, world_profile_file)
    else:
        rospy.logerr("Environment variable WORLD is not set.")

    rospy.loginfo("YAML files loaded as ROS parameters.")

    # Saving all loaded parameters
    subprocess.run(['python3', '/root/scripts/save_all_parameters.py'], check=True)