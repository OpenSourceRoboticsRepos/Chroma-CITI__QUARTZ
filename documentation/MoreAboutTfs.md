# More about Tfs

## Note about tfs

Currently, we allow the user to switch between two modes (cf `docker-compose.yml`) depending on the choosen controller:
- **gazebo** that relies on an older version of the simulator developed in the CHROMA team.
- **px4** that uses a px4 controller, closer to an actual drone controller but more difficult to set up

Once a stable version will be reached with px4, the gazebo mode will be deprecated.

### For gazebo controller
```
world <-- drone_namespace/map <-- drone_namespace/odom <-- drone_namespace/base_link
```

where: 

- `world --> drone_namespace/map` is fixed
- `drone_namespace/map --> drone_namespace/odom` is fixed (should be computed by the localization stack)
- `drone_namespace/odom --> drone_namespace/base_link` is computed by a gazebo odometry plugin

All the computation should be done in world frame.


### For px4 controller
```
         |-- drone_namespace/map
world <--|
         |-- drone_namespace/base_link
```

where: 

- `world --> drone_namespace/map` is fixed and included the 90 deg rotation around the z axis between ros and px4's world frames
- `drone_namespace/map --> drone_namespace/odom` does not exist but should (how to?)
- `world --> drone_namespace/base_link` is computed by a gazebo odometry plugin

All the computation should be done in world frame. Finally, `offboard_node.py` which is in charge of sending the target pose to px4 should project the computed target pose into `drone_namespace/map`
