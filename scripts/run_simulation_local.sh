export MANUAL_LAUNCH=false
export TEST_DURATION=900
export TEST_ITERATIONS=5

# # If does not already exist, create bags foldr
export LOGGING_FOLDER=$(scripts/generate_logging_folder.py) # To be accessed by the docker compose
mkdir -p $HOME/.ros/log/$LOGGING_FOLDER
mkdir -p $HOME/.ros/log/$LOGGING_FOLDER/csv
mkdir -p $HOME/.ros/log/$LOGGING_FOLDER/maps
mkdir -p $HOME/.ros/log/$LOGGING_FOLDER/bags
mkdir -p $HOME/.ros/log/$LOGGING_FOLDER/trajectories
# cp docker-compose.ci.yml $HOME/.ros/log/$LOGGING_FOLDER/docker-compose.ci.yml
cp .env $HOME/.ros/log/$LOGGING_FOLDER/env_file

# Add here for more tests
# ALL_TESTS=("house" "tunnel" "ville") // NOTE: a test can be added only if the groundtruth has also been added.
ALL_TESTS=("house" "structure")
#ALL_TESTS=("structure" )

for TEST_WORLD in "${ALL_TESTS[@]}"; do
  export TEST_WORLD=$TEST_WORLD
  scripts/run_in_loop_simulation.sh
done
