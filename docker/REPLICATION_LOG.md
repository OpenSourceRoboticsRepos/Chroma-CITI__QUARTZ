---
venue: IROS
year: 2026
repo: Chroma-CITI__QUARTZ
url: https://github.com/Chroma-CITI/QUARTZ
commit: 5b49601
paper: Quality-Adaptive Multi-UAV 3D Reconstruction with Sparse Workload Redistribution
languages: "C++, Python (superproject: Python scripts + docker-compose; code in 3 submodules)"
ros: ROS 1 Noetic
upstream_docker: "docker-compose (4 services, PX4 SITL image, SSH clones, GUI) not run: drone-simulator submodule clone failed (early EOF on a 85 MB repo at ~20 KB/s), PX4 fork + px4io image infeasible on the network, SSH agent and X display required"
replication_files: CLAUDE.md, docker/Dockerfile.demo, docker/stubs/{ceres_catkin,nlopt}, docker/demo/{run_demo.sh,summarize.py,odom_logger.py}
base_image: osrf/ros:noetic-desktop-full
gpu_required: no (README recommends one; complementary pointcloud uses cupy only if USING_GPU=true)
data: synthetic (Gazebo 'structure' world from the simulator repo, no download)
demo: "single-container headless mission: Gazebo + 3 lidar UAVs + voxblox + 3 QUARTZ NBV_Selectors + 3 mav_local_planners, 300 s sim time, TSDF/mesh saved, per-drone distance/balance + coverage curve"
run_command: docker build --progress=plain -f docker/Dockerfile.demo -t osrr/chroma-citi__quartz:demo . && docker run --rm --name osrr_quartz -e ROS_MASTER_PORT=11449 -v /tmp/quartz_out:/root/.ros/log osrr/chroma-citi__quartz:demo
result: partial
result_detail: "3 UAVs, 300 s sim (823 s wall, CPU): 147 NBV goals, 10 imbalance-correction replannings, flown 537/238/134 m (CV 0.56), 2.3k high-quality surface voxels plateau at ~160 s, mesh 40k vertices; no ground truth -> no coverage%/accuracy vs paper; PX4 drones replaced"
fixes: drone-simulator cloned partially (blob filter + sparse, ~2 MB instead of 85 MB); ceres_catkin/nlopt replaced by stubs for Ubuntu libs; retry apt for transient snapshots.ros.org DNS failure; chmod +x simulator python nodes; PX4 iris spawn replaced by repo's PX4-free intelaero_bugwright model under iris_velodyne names; removed conflicting static odom->base_link TF; pilot -90 deg PX4 frame rotation -> identity and world bounding box rotated; empty placeholder ground-truth TSDF so ExplorationTracker does not abort; 3 drones required (assigned_views.at(2)); uninitialized float in isReconfigurationPossible set to 0; voxblox_rrt_planner (fails to compile, unused) dropped
image_size: 5.04 GB
build_minutes: 15
work_minutes: 140
date: "2026-12-05"
---

## Summary

QUARTZ is a decentralized multi-UAV next-best-view planner for 3D reconstruction (voxblox TSDF
confidence as quality target, local dispersion penalty, and a global imbalance correction via
regularized k-means + Hungarian assignment). The upstream setup is a 4-service docker compose
(PX4 SITL drones, GUI, SSH clones). With the GPU down, a ~20 KB/s GitHub link and other
replications running in parallel, I built a single CPU-only Noetic image containing the three
submodule code bases at their pinned commits, replaced the PX4 iris drone with the repository's own
PX4-free `intelaero_bugwright` model (same CPU ray-sensor lidar plugin, upstream-default kinematic
"simulation" pilot), and ran a headless 3-UAV, 300 s mission in the self-contained `structure`
world. The full method ran end to end with no node crash: the three NBV selectors produced 147 goals,
the imbalance correction was triggered 10 times, and the map was saved as TSDF and mesh. Several
upstream bugs had to be worked around in the image (not executable nodes, hard-coded 3-robot and
`iris_velodyne` assumptions, an uninitialized variable that disables the redistribution, a missing
ground truth that aborts the tracker). The result is `partial` because the paper's evaluation needs
ground-truth maps (not distributed) and the PX4 simulation path, and the numbers cannot be compared
with the paper's tables.

## Repository

- Superproject (5b49601): `docker-compose.yml` (+ `.gpu`, `.manual`), `docker_compose_up.sh`,
  `params/` (number_of_drones 3, drone_name iris_velodyne, using_simulation true, voxel 0.25 m,
  NBV profile "ours", distance 4-5 m, coordination + replanning on), `profiles/`, `scripts/`
  (`load_all_parameters.py`, batch `run_simulation_local.sh` / `run_in_loop_simulation.sh` which
  reference a missing `docker-compose.ci.yml`, metric extractors).
- Submodules: `drone-simulator` = Chroma-CITI/QUARTZ-simulator @ e22c9b2 (Gazebo 11 worlds, models,
  plugins, pilots, pointcloud fusion), `map-frontiers` = QUARTZ-map-frontiers @ c5267b4
  (voxfield/voxblox fork + `map_frontiers`: NBV_Selector, ViewGenerator, MultiRobotCoordinator,
  ExplorationTracker/Comparator), `mav-voxblox-planning` = QUARTZ-mav-voxblox @ 2516548
  (`mav_local_planner`, loco smoother).
- Deps (cloned at HEAD): catkin_simple 0e62848, eigen_catkin 3323b38, eigen_checks 22a6247,
  gflags_catkin fc38fc5, glog_catkin 40a9eda, mav_comm 5612221, mav_trajectory_generation 7aeebd9,
  minkindr 564f126, minkindr_ros 5528b04, protobuf_catkin 721a6cc, regularized-k-means e45a26c.

## Steps

1. `git submodule update --init --recursive`: map-frontiers and mav-voxblox-planning populated;
   drone-simulator (85 MB incl. a 39 MB mp4) failed twice at ~20 KB/s
   (`fetch-pack: unexpected disconnect while reading sideband packet / fatal: early EOF`).
   Used a partial clone (`--filter=blob:none` + non-cone sparse checkout excluding media, FreeCAD
   files and unused world models): ~2 MB of blobs.
2. Upstream compose: needs `px4io/px4-dev-ros-noetic` (not local, ~0.5 GB compressed layers),
   a PX4-Autopilot fork with all submodules built for SITL (iris_velodyne model lives there),
   `git@github.com` clones through an ssh-agent, an X display (gzclient, RViz, manual "play" and
   "Launch voxblox nodes" buttons), fixed container names. Not attempted given the network (Ubuntu
   mirror 100-600 KB/s, GitHub 15-25 KB/s), the GPU being down and the parallel runs.
3. Wrote `docker/Dockerfile.demo` on the local `osrf/ros:noetic-desktop-full`: one workspace,
   catkin deps from both rosinstall files, ceres_catkin / nlopt replaced by small stub packages
   exporting `libceres-dev` / `libnlopt-dev` (the ethz versions download and build sources).
   First build: `Temporary failure resolving 'snapshots.ros.org'` left the ROS index empty
   (`Unable to locate package ros-noetic-mavlink`) -> retry loop on `apt-get update`.
   Second: `third_party/hungarian` is vendored in map-frontiers (not a real submodule at this commit)
   -> removed my clone. Build: voxblox_ros 2 min, the rest 4 min (-j4); `voxblox_rrt_planner`
   fails to compile (upstream Dockerfile also has a TODO about it) and is not used -> dropped.
4. First run: `GAZEBO_RESOURCE_PATH: unbound variable` (set -u with gazebo setup.sh) -> fixed.
   Then: drones and voxblox up but no `/all_pointclouds`: roslaunch `Cannot locate node of type
   [pointcloud_relay.py] ... permission is set to executable` (also simulation_pilot.py,
   collision_checker.py, complementary_pointcloud_computer.py); upstream Dockerfile does
   `chmod -R 777` -> chmod +x in the image. ExplorationTracker aborted:
   `Could not open protobuf file to load layer: .../structure_groundtruth.tsdf` /
   `Null Layer<TsdfVoxel>::Ptr in TsdfMap constructor`: ground-truth maps are not in any repo;
   its logged metric (`count_surface_voxels_no_GD`) does not use them, so the demo writes an empty
   but valid voxblox TSDF layer file as placeholder.
5. Frame conventions: PX4 iris uses a static world->map +90 deg transform and `simulation_pilot.py`
   rotates every trajectory by -90 deg; the intelaero body plugin publishes odometry/TF directly in
   Gazebo world, so the rotation was set to identity and the world bounding box (given in the iris
   ROS frame; it fits the structure mesh only when rotated) is rotated in the demo. The intelaero
   spawn launch also published a static odom->base_link identity that conflicts with the plugin's
   world->base_link TF -> removed.
6. Run with intelaero names: NBV_Selector hard-codes `/iris_velodyne_<i>/...` topics and an
   `iris_velodyne_(\d+)` id regex, so `spawn_iris_velodyne.launch` was replaced in the image by the
   intelaero spawn (original kept as `spawn_iris_velodyne_px4.launch`). With 2 drones NBV_Selector
   aborted (`std::out_of_range ... _Map_base::at`): it logs `assigned_views.at(0..2)` -> 3 drones.
7. 3-drone run (run3): mission worked, but `Entering replanning` never appeared in 852 allocation
   evaluations although allocations were very unbalanced (e.g. `Allocation are 7 3 49`). Cause:
   `MultiRobotCoordinator::isReconfigurationPossible` sums into an uninitialized `float result;`
   and returns true only if it is 0. Initialized to 0 in the image (rebuild map_frontiers only).
   The `log_NBV_selector` service (LogResults) aborts with `Check failed: voxel_size_ > 0.0f`;
   it is called only after the mission, and crashes after that point are reported separately.
   Added `odom_logger.py` (flown distance from ground-truth odometry), since the planner's
   "Total length" log counts every re-published trajectory.
8. Final run (run4) with all fixes: PASS. The host load average was ~43 (other replications), so
   the simulation ran at ~0.36x real time (300 s sim in 823 s wall).

## Result

Final run (`docker run --rm --name osrr_quartz -e ROS_MASTER_PORT=11449 -v .../out1:/root/.ros/log osrr/chroma-citi__quartz:demo`):

```
[demo] world=structure drones=3 (iris_velodyne) sim_seconds=300 master=http://localhost:11449
[demo] params: number_of_drones=3 drone_name=iris_velodyne voxel_size=0.25 profile=ours use_coordination=true use_replanning=true
[demo] bounding box (ROS/iris frame) [16.0, -10.0, 13.0, -13.0, 15.0, 0.0] -> Gazebo frame [13.0, -13.0, 10.0, -16.0, 15.0, 0.0]
[demo] wrote empty placeholder ground-truth TSDF /root/.ros/log/maps/groundtruth/structure_groundtruth.tsdf (no ground truth available)
[demo] wall=391s sim=126s trajectories_published=261
[demo] reached 300s of sim time (wall 823s)
[demo] TSDF saved
[demo] mesh saved
[demo] iris_velodyne_0: flown distance (ground truth odom) = 537.2 m
[demo] iris_velodyne_1: flown distance (ground truth odom) = 237.9 m
[demo] iris_velodyne_2: flown distance (ground truth odom) = 133.6 m
[demo] flown-distance balance: total=908.7 m mean=302.9 m min/max=0.25 CV=0.56
[demo] iris_velodyne_0: published trajectories (incl. replans)=77 planned_length=882.5 m
[demo] iris_velodyne_1: published trajectories (incl. replans)=85 planned_length=1168.4 m
[demo] iris_velodyne_2: published trajectories (incl. replans)=99 planned_length=1315.0 m
[demo] NBV: goals published=147, imbalance-correction replanning triggered=10, planning status changes=27
[demo] NBV: view repartition value (allocation balance) n=494 mean=31.707 last=0.000
[demo] nodes crashed during the mission: none
[demo] nodes crashed after the mission (shutdown / LogResults service): iris_velodyne_0/drone_NBV_selector-1
[demo] NBV_Selector LogResults: surface voxels in map (|sdf|<0.5 m) = 2331.000000
[demo] coverage (time_s, high-quality surface voxels): (10, 667), (41, 1181), (72, 1446), (103, 1842), (133, 2272), (164, 2386), (195, 2386), (226, 2355), (257, 2346), (288, 2362), (298, 2331)
[demo] tsdf: /root/.ros/log/run/maps/quartz_structure_1.tsdf (20594.2 kB)
[demo] ply: /root/.ros/log/run/maps/quartz_structure_1.ply (3861.3 kB) vertices=40223
[demo] RESULT: PASS
```

From about 160 s of sim time all three selectors reported `Not publishing goal because no views
found` (all candidate views rejected), so coverage plateaued at ~2.35k high-quality surface voxels
(weight >= 1/d_max^2). For comparison, the earlier run3 (same setup but with the uninitialized
variable, so no redistribution; lower host load, 300 s sim in 367 s wall) kept finding views until
the end and reached 4.7k high-quality voxels, 10.3k surface voxels and a 36k-vertex mesh, with 856
goals. Two single runs under different host load are not enough to say which is better, but with
the fix the redistribution path does run and ends the mission early in this small world.

Compared with the paper: the paper reports path efficiency and the coverage/accuracy of the
reconstruction against ground truth for its worlds (house, structure, ...), with PX4 iris drones.
None of those numbers can be reproduced here: the ground-truth TSDFs needed by
ExplorationComparator are not distributed, the drones are the PX4-free intelaero model, and these
are single 300 s runs on a loaded CPU. What the replication shows is that the released planner
(view generation, quality-aware utility, dispersion, k-means/Hungarian redistribution) builds and
runs end to end headless on CPU and produces a map and per-drone workload logs.

## How to reproduce

```
git clone --recurse-submodules -b osrr-replication https://github.com/OpenSourceRoboticsRepos/Chroma-CITI__QUARTZ.git
cd Chroma-CITI__QUARTZ
docker build --progress=plain -f docker/Dockerfile.demo -t osrr/chroma-citi__quartz:demo .
docker run --rm --name osrr_quartz -e ROS_MASTER_PORT=11449 -e ROS_DOMAIN_ID=149 \
  -v /tmp/quartz_out:/root/.ros/log osrr/chroma-citi__quartz:demo
# options: -e NUM_DRONES=3 (>=3 required) -e SIM_SECONDS=300 -e WALL_TIMEOUT=1800 -e WORLD=structure
```
Outputs in the mounted dir: `run/console/*.log` (all node output), `run/csv/explored_voxels_overtime_structure_1.csv`,
`run/trajectories/*.txt`, `run/flown_distance.txt`, `run/maps/quartz_structure_1.{tsdf,ply}`,
`run/bags/` (rosbag of tf, mesh, odometry, local paths, NBVs; ~0.4 GB for 300 s).
Build logs: `/data/ecervera/replication_scratch/Chroma-CITI__QUARTZ/build*.log`, run logs `run3.log`, `run4.log`.

## Limitations / notes

- No GPU was used and none is needed for this path (the CPU ray sensor is used; cupy only with
  USING_GPU=true). Simulation speed on CPU depends on host load (0.36x to 0.8x real time here).
- PX4 SITL and the `iris_velodyne` model (in the `kbInria/PX4-Autopilot` fork) were not built; the
  upstream default pilot is the kinematic `simulation` pilot anyway (`using_simulation: true`), so
  PX4 only provides the model, but frame conventions differ and were adapted (see Steps 5-6).
- `house`, `ville` and the other worlds need models from the Gazebo online database or the
  excluded large meshes; only `structure` is in the sparse checkout.
- In-image source modifications (sed in the Dockerfile; the repo checkout is untouched): chmod +x,
  spawn launch replacement, odom->base_link TF removal, pilot rotation identity, and the
  `float result = 0.0f` initialization in `MultiRobotCoordinator.h`. The last one changes the
  method's behavior compared with what a compiler happens to produce from the released code.
- Upstream issues worth reporting: python nodes not executable in git, hard-coded `iris_velodyne`
  names and 3-robot `assigned_views.at(2)` in NBV_Selector, uninitialized `result` in
  `isReconfigurationPossible`, `log_NBV_selector` aborting on a voxblox CHECK, ExplorationTracker
  aborting without ground truth, `docker-compose.ci.yml` missing, `voxblox_rrt_planner` not compiling.
- The submodules map-frontiers and mav-voxblox-planning are now initialized in the repo checkout;
  drone-simulator stays uninitialized (clone failed). No tracked files were changed.
