#!/usr/bin/env python3
# coding: utf-8

import rospy
import yaml
import os

def dump_all_params():
    rospy.init_node('parameters_saver', anonymous=True)

    # Get all parameter names
    param_names = rospy.get_param_names()

    # Get all parameter values
    params = {}
    for name in param_names:
        try:
            value = rospy.get_param(name)
            params[name] = value
        except (rospy.ROSException, KeyError) as e:
            rospy.logwarn(f"Failed to get parameter {name}: {e}")

    # Write to YAML file
    logging_folder = os.getenv('LOGGING_FOLDER')
    output_path = '~/.ros/log/' + logging_folder + '/used_parameters.yaml'
    output_file = os.path.expanduser(output_path)
    try:
        with open(output_file, 'w') as f:
            yaml.dump(params, f, default_flow_style=False)

        rospy.loginfo(f"All parameters dumped to {output_file}")
    except FileNotFoundError:
        rospy.logwarn(f"Could not dump parameters to {output_file} because file does not exist and could not be created")

if __name__ == '__main__':
    try:
        dump_all_params()
    except rospy.ROSInterruptException:
        pass
