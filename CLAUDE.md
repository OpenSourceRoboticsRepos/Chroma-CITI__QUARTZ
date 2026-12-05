# CLAUDE.md

## What this is

QUARTZ (IROS 2026, "Quality-Adaptive Multi-UAV 3D Reconstruction with Sparse Workload
Redistribution", Sportich, Boubakri, Renzaglia, Simonin; Inria/INSA Lyon CITI). Decentralized
multi-UAV next-best-view (NBV) planning for 3D reconstruction with a TSDF-confidence quality target,
a local dispersion penalty between UAVs and a global imbalance correction (regularized k-means
clustering + Hungarian assignment) triggered only when the team is unbalanced. ROS 1 Noetic, C++/Python.

This superproject only holds orchestration: `docker-compose*.yml`, `docker_compose_up.sh`,
`params/` (global rosparams), `profiles/` (per-world overrides), `scripts/` (param loading, batch
evaluation, metrics extraction). The code lives in three git submodules:

- `drone-simulator` (Chroma-CITI/QUARTZ-simulator): Gazebo 11 worlds and drone models, custom Gazebo
  plugins (`chroma_gazebo_plugins`, CPU ray-sensor "velodyn" lidar, body/rotor/IMU...), drone spawner
  (`spawn_drones.sh`), pilots (`simulation` = kinematic set_model_state follower, `px4`, `gazebo`),
  `pointcloud_relay.py` (fuses all drones' clouds into `/all_pointclouds`), free-space cloud computer.
- `map-frontiers` (Chroma-CITI/QUARTZ-map-frontiers): voxfield/voxblox fork (`voxblox_ros` server),
  `map_frontiers` package = the method: `NBV_Selector` (one per drone; frontiers, view generation in
  `ViewGenerator.cpp`, quality-aware utility, coordination/replanning), `ExplorationTracker` (logs
  high-quality surface voxels over time to csv), `ExplorationComparator` (vs ground-truth TSDF),
  `voxblox_node_launcher.py` (activates all nodes).
- `mav-voxblox-planning` (Chroma-CITI/QUARTZ-mav-voxblox): ethz mav_voxblox_planning fork;
  `mav_local_planner` (one per drone, loco smoother on the ESDF, idle checker, logs every published
  trajectory length to `~/.ros/log/<folder>/trajectories/`).

## Upstream run (GUI, docker compose)

`./docker_compose_up.sh [use_gpu] [world]` -> 4 services: ros-master (loads params), drone-simulator
(`px4io/px4-dev-ros-noetic` + PX4-Autopilot fork `kbInria/PX4-Autopilot@dev/px4_multi_uav` SITL),
map-frontiers, mav-voxblox-planning (sources cloned over SSH, needs an ssh-agent key). Manual mode:
press play in Gazebo, then "Launch voxblox nodes" in RViz. `scripts/run_simulation_local.sh` is the
batch mode (MANUAL_LAUNCH=false, references a `docker-compose.ci.yml` that is not in the repo).

Key params: `params/project_avenue_params.yml` (number_of_drones=3, drone_name=iris_velodyne,
using_simulation=true, lidar ranges, voxel_size=0.25), `params/map_frontiers_params.yml`
(nbv_selector_profile "ours", distance_min/max 4-5 m, use_coordination/use_replanning), 
`params/mav_local_planner_params.yml` (v_max 4.5 ...). World bounding boxes are set in
`drone-simulator/packages/gazebo_interfaces/launch/avenue/vizualisation.launch`.

## Docker (replication)

`docker/Dockerfile.demo`: single CPU-only image on `osrf/ros:noetic-desktop-full` with all three
code bases in one catkin workspace `/opt/ws` (sources cloned at the submodule commits; the
simulator with a partial/sparse clone), `docker/stubs/` (ceres_catkin / nlopt catkin stubs exporting
Ubuntu libceres/libnlopt). In-image fixes: chmod +x of the simulator's python nodes; no PX4, so
`spawn_iris_velodyne.launch` is replaced by the PX4-free intelaero_bugwright spawn (names stay
`iris_velodyne_<i>` because NBV_Selector hard-codes them); simulation_pilot's -90 deg PX4 frame
rotation set to identity; uninitialized `float result` in
`MultiRobotCoordinator::isReconfigurationPossible` set to 0 (otherwise the imbalance correction never
fires). Gotchas: NBV_Selector needs >= 3 drones (`assigned_views.at(0..2)`), ExplorationTracker aborts
without `~/.ros/log/maps/groundtruth/<world>_groundtruth.tsdf` (demo writes an empty placeholder),
the `log_NBV_selector` service aborts on a voxblox CHECK. `docker/demo/run_demo.sh` runs roscore +
the three upstream launch files in automatic mode (structure world, 3 drones, 300 s sim time),
`odom_logger.py` integrates flown distance, `summarize.py` prints balance/coverage and
`[demo] RESULT: PASS|FAIL`.

```
docker build --progress=plain -f docker/Dockerfile.demo -t osrr/chroma-citi__quartz:demo .
docker run --rm --name osrr_quartz -e ROS_MASTER_PORT=11449 -e NUM_DRONES=3 -e SIM_SECONDS=300 \
  -v /tmp/quartz_out:/root/.ros/log osrr/chroma-citi__quartz:demo
```
Outputs under the mounted dir: `run/console/*.log`, `run/csv/explored_voxels_overtime_*.csv`,
`run/trajectories/*.txt`, `run/maps/*.tsdf|*.ply`, `run/bags/`.
