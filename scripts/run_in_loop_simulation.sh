RED='\033[0;31m'
GREEN='\033[0;32m'
NC='\033[0m'

# Start simulation in detached mode
export MANUAL_LAUNCH=false
export WORLD=$TEST_WORLD

echo "TEST_ITERATIONS = $TEST_ITERATIONS"
echo "TEST_DURATION = $TEST_DURATION"
echo "TEST_WORLD = $TEST_WORLD"

timing_simulation() {
    # Simulation time
    export SIMULATION_TIMEOUT=$TEST_DURATION
    # Real bash time, to avoid infinite loop
    MAX_SIMULATION_TIME=$(( 4*SIMULATION_TIMEOUT))

    start_sim_time=$(docker exec test_$TEST_WORLD-map-frontiers-1 bash -c \
        "source /opt/catkin_ws/devel/setup.bash && rostopic echo -n 1 /clock/clock/secs" | head -1)
    start_real_time=$(date +%s)

    while true; do
        # Get current real time
        current_real_time=$(date +%s)
        real_elapsed=$((current_real_time - start_real_time))

        # Check real timeout
        if [ "$real_elapsed" -ge "$MAX_SIMULATION_TIME" ]; then
            echo "Real time timeout reached ($MAX_SIMULATION_TIME seconds). Exiting."
            break
        fi

        # Get simulated time from container
        simulated_time=$(docker exec test_$TEST_WORLD-map-frontiers-1 bash -c \
            "source /opt/catkin_ws/devel/setup.bash && rostopic echo -n 1 /clock/clock/secs" | head -1)
        simulated_elapsed=$((simulated_time - start_sim_time))

        # Check if simulated_time is a number
        if ! [[ "$simulated_time" =~ ^[0-9]+$ ]]; then
            echo "Failed to get simulated time. Retrying..."
            sleep 1
            continue
        fi

        # Check simulated timeout
        if [ "$simulated_elapsed" -ge "$SIMULATION_TIMEOUT" ]; then
            echo "Simulated time timeout reached ($SIMULATION_TIMEOUT seconds). Exiting."
            break
        fi

        # Sleep to avoid busy waiting
        echo "real_elapsed=$real_elapsed, simulated_elapsed=$simulated_elapsed"
        sleep 10
    done
}
export -f timing_simulation

run_simulation() {
  TEST_WORLD=$1
  TEST_DURATION=$2
  TEST_ID=$3
  export RUN_ID=$TEST_ID
  docker compose -f docker-compose.yml -f docker-compose.gpu.yml -f docker-compose.ci.yml -p test_$TEST_WORLD up -d

    # Wait for a gazebo service to be advertised to ensure the simulation has been launched
    echo "Waiting for simulation to be launched...."
    timeout 2m docker exec test_$TEST_WORLD-map-frontiers-1 bash -c   "source /opt/catkin_ws/devel/setup.bash && rosservice call --wait /gazebo/get_world_properties"

    # Wait TEST_DURATION sec
    echo "Running simulation...."
    timing_simulation

    echo "Saving results.."
    if timeout 1m docker exec test_$TEST_WORLD-map-frontiers-1 bash -c "source /opt/catkin_ws/devel/setup.bash && rosservice call /voxblox_node/save_tsdf_map \"file_path: '/root/.ros/log/$LOGGING_FOLDER/maps/test_exploration_${TEST_WORLD}_${TEST_ID}.tsdf'\""; then
        echo -e "${GREEN}Saving tsdf succeeded.${NC}"
    else
        echo -e "${RED}Saving tsdf failed.${NC}"
    fi
    
    if timeout 1m docker exec test_$TEST_WORLD-map-frontiers-1 bash -c "source /opt/catkin_ws/devel/setup.bash && rosservice call /voxblox_node/generate_mesh \"file_path: '/root/.ros/log/$LOGGING_FOLDER/maps/test_exploration_${TEST_WORLD}_${TEST_ID}.ply'\""; then
        echo -e "${GREEN}Saving mesh succeeded.${NC}"
    else
        echo -e "${RED}Saving mesh failed.${NC}"
    fi
    
    
    
    
    
    if timeout 1m docker exec test_$TEST_WORLD-map-frontiers-1 bash -c "source /opt/catkin_ws/devel/setup.bash && roslaunch map_frontiers ExplorationComparator.launch voxblox_path:='/root/.ros/log/$LOGGING_FOLDER/maps/test_exploration_${TEST_WORLD}_${TEST_ID}.tsdf'"; then
        echo -e "${GREEN}ExplorationComparator succeeded.${NC}"
    else
        echo -e "${RED}ExplorationComparator failed.${NC}"
    fi

    echo "Stopping simulation..."
    docker compose -f docker-compose.yml -f docker-compose.gpu.yml -f docker-compose.ci.yml -p test_$TEST_WORLD down --timeout 20
}


for ((i=1; i<=TEST_ITERATIONS; i++)); do
    if [ -f ~/.ros/log/$LOGGING_FOLDER/csv/explored_voxels_overtime_${TEST_WORLD}_${i}.csv ]; then
        echo "file ~/.ros/log/$LOGGING_FOLDER/csv/explored_voxels_overtime_${TEST_WORLD}_${i}.csv already exists, skipping iteration $i"
    else
        echo "Running iteration $i..."
    fi

    TIMEOUT_ITERATION=820
    TIMEOUT_ITERATION=$((4*TEST_DURATION)) # In seconds
    if timeout $TIMEOUT_ITERATION bash -c "$(declare -f run_simulation); run_simulation $TEST_WORLD $TEST_DURATION $i"; then
        echo -e "${GREEN} iteration $i succeeded.${NC}"
    else
        echo -e "${RED} iteration $i failed.${NC}"
    fi

    # Generating metrics
    echo "Generating metrics..."
    RUN_ID=$i WORLD=$TEST_WORLD python3 scripts/generate_trajectories_metrics.py ~/.ros/log/$LOGGING_FOLDER/trajectories/ ~/.ros/log/$LOGGING_FOLDER/test_${TEST_WORLD}_metrics.txt
    RUN_ID=$i WORLD=$TEST_WORLD python3 scripts/generate_maps_metrics.py ~/.ros/log/$LOGGING_FOLDER/csv/ ~/.ros/log/$LOGGING_FOLDER/test_${TEST_WORLD}_metrics.txt

done

cat ~/.ros/log/$LOGGING_FOLDER/test_${TEST_WORLD}_metrics.txt
