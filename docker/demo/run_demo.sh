#!/bin/bash
# Headless QUARTZ multi-UAV reconstruction mission in a single container (CPU only).
# Mirrors scripts/run_in_loop_simulation.sh (MANUAL_LAUNCH=false automatic mode) without docker compose:
#   roscore + load_all_parameters.py -> drone_simulator.launch -> map_frontiers avenue.launch
#   -> mav_local_planner avenue.launch ; wait SIM_SECONDS of simulated time ; save TSDF + mesh ;
#   NBV LogResults ; stop (SIGINT, so the planners log their total distance) ; summarize.
# Env: NUM_DRONES (3; NBV_Selector logs assigned_views.at(0..2), so fewer than 3 drones abort it) WORLD (structure) SIM_SECONDS (300) WALL_TIMEOUT (1800) ROS_MASTER_PORT (11311)
#      DRONE_NAME (iris_velodyne: namespace expected by NBV_Selector; in this image it spawns the
#      PX4-free intelaero_bugwright model, see docker/Dockerfile.demo)
set -u
NUM_DRONES=${NUM_DRONES:-3}
export WORLD=${WORLD:-structure}
SIM_SECONDS=${SIM_SECONDS:-300}
WALL_TIMEOUT=${WALL_TIMEOUT:-1800}
DRONE_NAME=${DRONE_NAME:-iris_velodyne}
PORT=${ROS_MASTER_PORT:-11311}
export ROS_MASTER_URI=http://localhost:$PORT
export ROS_HOSTNAME=localhost
export MANUAL_LAUNCH=false USING_GPU=false LOGGING_FOLDER=${LOGGING_FOLDER:-run} RUN_ID=${RUN_ID:-1}
export DISABLE_ROS1_EOL_WARNINGS=true

set +u
source /opt/ros/noetic/setup.bash
source /opt/ws/devel/setup.bash
source /usr/share/gazebo/setup.sh
export GAZEBO_PLUGIN_PATH=/opt/ws/devel/lib:${GAZEBO_PLUGIN_PATH:-}
export GAZEBO_MODEL_PATH=$(rospack find chroma_gazebo_worlds)/models:$(rospack find chroma_gazebo_models)/models:${GAZEBO_MODEL_PATH:-}
set -u

LOG=/root/.ros/log/$LOGGING_FOLDER
mkdir -p $LOG/{csv,maps,bags,trajectories} /root/.ros/log/maps/groundtruth
OUT=$LOG/console
mkdir -p $OUT
echo "[demo] world=$WORLD drones=$NUM_DRONES ($DRONE_NAME) sim_seconds=$SIM_SECONDS master=$ROS_MASTER_URI"

PIDS=()
cleanup() {
  for p in "${PIDS[@]:1}"; do kill -INT -- -$p 2>/dev/null; done
  sleep 20
  for p in "${PIDS[@]}"; do kill -TERM -- -$p 2>/dev/null; done
  sleep 3
  pkill -9 gzserver 2>/dev/null
}

setsid roscore -p $PORT > $OUT/roscore.log 2>&1 & PIDS+=($!)
until rostopic list >/dev/null 2>&1; do sleep 1; done

# Upstream parameter loading (params/*.yml + profiles/<world>_profile.yml), then the demo overrides.
(cd /root && python3 /root/scripts/load_all_parameters.py > $OUT/params.log 2>&1)
rosparam set /number_of_drones $NUM_DRONES
rosparam set /drone_name $DRONE_NAME
echo "[demo] params: number_of_drones=$(rosparam get /number_of_drones) drone_name=$(rosparam get /drone_name) voxel_size=$(rosparam get /voxel_size) profile=$(rosparam get /NBV_selector/nbv_selector_profile) use_coordination=$(rosparam get /NBV_selector/use_coordination) use_replanning=$(rosparam get /NBV_selector/use_replanning)"

setsid roslaunch chroma_gazebo_interfaces drone_simulator.launch world:=$WORLD > $OUT/drone_simulator.log 2>&1 & PIDS+=($!)
if ! timeout 300 rosservice call --wait /gazebo/get_world_properties > /dev/null; then
  echo "[demo] gazebo did not start"; tail -40 $OUT/drone_simulator.log; cleanup; echo "[demo] RESULT: FAIL"; exit 1
fi
echo "[demo] gazebo up"
# World bounding boxes in vizualisation.launch are expressed in the PX4/iris ROS world frame, rotated
# +90 deg about z w.r.t. Gazebo. Without PX4 (ROS world == Gazebo world) rotate them back:
# [xmax,xmin,ymax,ymin,zmax,zmin]_gazebo = [ymax, ymin, -xmin, -xmax, zmax, zmin]_ros
  python3 - <<'PY'
import rospy
b = rospy.get_param("/default/bounding_box")
xmax, xmin, ymax, ymin, zmax, zmin = b
nb = [ymax, ymin, -xmin, -xmax, zmax, zmin]
rospy.set_param("/default/bounding_box", nb)
print("[demo] bounding box (ROS/iris frame) %s -> Gazebo frame %s" % (b, nb))
PY
# ExplorationTracker (automatic mode) loads /root/.ros/log/maps/groundtruth/<world>_groundtruth.tsdf and
# aborts if it is missing; the ground-truth maps are not distributed. Its logged metric
# (count_surface_voxels_no_GD) does not use the ground truth, so write an empty TSDF layer file
# (voxblox protobuf: varint count=1 + varint-delimited LayerProto{voxel_size, voxels_per_side, "tsdf"}).
GT=/root/.ros/log/maps/groundtruth/${WORLD}_groundtruth.tsdf
if [ ! -s "$GT" ]; then
  python3 - "$GT" <<'PY'
import struct, sys, rospy
vs = float(rospy.get_param("/voxel_size")); vps = int(rospy.get_param("/voxels_per_side"))
def varint(n):
    out = b""
    while True:
        b = n & 0x7F; n >>= 7
        out += bytes([b | (0x80 if n else 0)])
        if not n: return out
layer = b"\x09" + struct.pack("<d", vs) + b"\x10" + varint(vps) + b"\x1a" + varint(4) + b"tsdf"
open(sys.argv[1], "wb").write(varint(1) + varint(len(layer)) + layer)
print("[demo] wrote empty placeholder ground-truth TSDF %s (no ground truth available)" % sys.argv[1])
PY
fi
setsid roslaunch map_frontiers avenue.launch > $OUT/map_frontiers.log 2>&1 & PIDS+=($!)
setsid roslaunch mav_local_planner avenue.launch > $OUT/mav_local_planner.log 2>&1 & PIDS+=($!)
setsid python3 /opt/quartz_demo/odom_logger.py $DRONE_NAME $NUM_DRONES $LOG/flown_distance.txt > $OUT/odom_logger.log 2>&1 & PIDS+=($!)

simtime() { timeout 20 rostopic echo -n 1 /clock/clock/secs 2>/dev/null | head -1; }
t0=""; until [[ "$t0" =~ ^[0-9]+$ ]]; do t0=$(simtime); done
start=$(date +%s); last=0
echo "[demo] mission started at sim t=$t0"
while true; do
  el=$(( $(date +%s) - start ))
  st=$(simtime)
  if ! [[ "$st" =~ ^[0-9]+$ ]]; then sleep 2; continue; fi
  se=$((st-t0))
  if (( el - last >= 60 )); then
    last=$el
    goals=$(grep -h "Total length" $LOG/trajectories/*.txt 2>/dev/null | wc -l)
    echo "[demo] wall=${el}s sim=${se}s trajectories_published=$goals"
  fi
  if (( se >= SIM_SECONDS )); then echo "[demo] reached ${SIM_SECONDS}s of sim time (wall ${el}s)"; break; fi
  if (( el >= WALL_TIMEOUT )); then echo "[demo] wall timeout (${WALL_TIMEOUT}s) at sim ${se}s"; break; fi
  sleep 10
done

# Mark the end of the mission: nodes dying after this line (e.g. NBV_Selector's LogResults service,
# which aborts on a CHECK in voxblox) are not counted as mission failures by summarize.py.
for f in $OUT/*.log; do echo "$(wc -l < $f)" > $f.mission_end; done
kill -INT -- -${PIDS[-1]} 2>/dev/null; sleep 2
timeout 120 rosservice call /voxblox_node/save_tsdf_map "file_path: '$LOG/maps/quartz_${WORLD}_${RUN_ID}.tsdf'" >/dev/null && echo "[demo] TSDF saved"
timeout 120 rosservice call /voxblox_node/generate_mesh "file_path: '$LOG/maps/quartz_${WORLD}_${RUN_ID}.ply'" >/dev/null && echo "[demo] mesh saved"
timeout 60 rosservice call /${DRONE_NAME}_0/log_NBV_selector >/dev/null 2>&1
cleanup

python3 /opt/quartz_demo/summarize.py $LOG $NUM_DRONES $DRONE_NAME
