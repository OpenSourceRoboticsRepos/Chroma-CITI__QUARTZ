#!/bin/bash

USE_GPU=${1:-false}
echo "You can choose the simulation environment as second argument of the script. It has to be one of the following: [house, tunnel, structure, ville]"
WORLD=${2:-house}

# Remind the user that xhost + should have been call
echo "If not already done, please run xhost +local:docker"

if [ -z "$(ls -A ~/.ssh/*.pub)" ]; then
  echo "No public key was detected, follow the instruction given in the repo README"
  exit 1  # Exit with an error if the Python script fails
else
  echo "At least one publish key present"
fi

# For git clone with ssh
eval $(ssh-agent -s)
ssh-add
export DOCKER_BUILDKIT=1

# Run the Python script locally (outside the container)
echo "Updating the submodules' commits..."
python3 scripts/get_submodules_commit.py

# Check if the Python script ran successfully
if [ $? -eq 0 ]; then
  echo "Python script executed successfully!"
else
  echo "Python script failed. Aborting Docker Compose."
  exit 1  # Exit with an error if the Python script fails
fi

# Now start Docker Compose (e.g., bringing up the services)
echo "Starting Docker Compose..."

if [ "$USE_GPU" = "true" ]; then
  docker compose -f docker-compose.yml -f docker-compose.gpu.yml -f docker-compose.manual.yml up
else
  docker compose -f docker-compose.yml -f docker-compose.manual.yml up
fi
