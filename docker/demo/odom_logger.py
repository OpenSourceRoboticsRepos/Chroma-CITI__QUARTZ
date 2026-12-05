#!/usr/bin/env python3
"""Accumulate the flown path length of each drone from /<name>_<i>/groundtruth/odom (Gazebo ground truth).
Writes <out> as 'name length_m samples' lines when stopped (SIGINT) or every 10 s."""
import math, sys, rospy
from nav_msgs.msg import Odometry

name, n, out = sys.argv[1], int(sys.argv[2]), sys.argv[3]
state = {i: [None, 0.0, 0] for i in range(n)}


def cb(msg, i):
    p = msg.pose.pose.position
    last = state[i][0]
    if last is not None:
        d = math.sqrt((p.x - last[0]) ** 2 + (p.y - last[1]) ** 2 + (p.z - last[2]) ** 2)
        if d < 5.0:  # ignore teleport jumps (spawn)
            state[i][1] += d
    state[i][0] = (p.x, p.y, p.z)
    state[i][2] += 1


def dump(_=None):
    with open(out, "w") as f:
        for i in range(n):
            f.write("%s_%d %.3f %d\n" % (name, i, state[i][1], state[i][2]))


rospy.init_node("demo_odom_logger", anonymous=True)
for i in range(n):
    rospy.Subscriber("/%s_%d/groundtruth/odom" % (name, i), Odometry, cb, callback_args=i, queue_size=50)
rospy.Timer(rospy.Duration(10.0), dump)
rospy.on_shutdown(dump)
rospy.spin()
