# QUARTZ

<div align="center">

<h2>Quality-Adaptive Multi-UAV 3D Reconstruction with Sparse Workload Redistribution</h2>

<strong>IROS 2026</strong>
<br>
<a href="" target="_blank">Benjamin Sportich</a><sup>1</sup>,
<a href="" target="_blank">Kenza Boubakri</a><sup>1*</sup>,
<a href="" target="_blank">Alessandro Renzaglia</a><sup>1</sup>,
<a href="" target="_blank">Olivier Simonin</a><sup>1</sup>
<br>
<sup>1</sup> Inria, INSA Lyon, CITI, 69621 Villeurbanne, France

<br>

<a href=""><img alt="Paper" src="https://img.shields.io/badge/Paper-IEEE-blue"/></a>
<a href="https://arxiv.org/abs/2607.24233"><img alt="arXiv" src="https://img.shields.io/badge/Paper-arXiv-red"/></a>

</div>

---

## 📢 News

<!-- **[09/10/2026]**: The code of QUARTZ is released. -->

- **[16/06/2026]**: QUARTZ was accepted to IROS 2026 (acceptance rate: 36%).
- **[28/09/2026]**: QUARTZ was presented at IROS 2026.
- **[28/09/2026]**: The code of QUARTZ is released !
More comments and updates to come. 

## 📜 Introduction

**[IROS'26]** This repository contains the official implementation of **Quality-Adaptive Multi-UAV 3D Reconstruction with Sparse Workload Redistribution**.

## Description

Welcome to the Multi-Drone Simulation System based on QUARTZ ! This project provides a comprehensive framework for simulating multiple drones in a customizable environment around the QUARTZ planning system. With full control over the drones and their behavior, you can also experiment with various planning and control algorithms, test different scenarios, and optimize drone operations.

## Features

- **Multi-Drone Simulation**

Simulate multiple drones in a shared environment, allowing for complex interactions and coordinated missions.

- **Customizable Environment**

 Define your own environment using the gazebo world format

- **Full Control**

 Take complete control over each drone's behavior, including planning, control, and decision-making processes.

- **Algorithm Integration**

 Easily integrate and test your own planning and control algorithms within the simulation framework.

- **Visualization Tools**

 Utilize built-in rviz visualization tools to monitor drone movements, sensor data, and overall system performance in real-time.

- **Data Logging**

 Record and analyze simulation data for post-processing and performance evaluation.


- **Extensible Architecture** 

The modular design allows for easy extension and customization, enabling you to add new features and functionalities as needed.

## Getting started

### Prerequisites

1) Make sure that you have docker and specifically docker compose installed. You'll find the installation guide [here](https://docs.docker.com/compose/install/).

2) Check if you can use GPU for the simulation as explained in [this section](### GPU configuration).

3) To be able to docker build, ensure that you have a public key available. For that follow these two steps:

- [Generate a ssh key on your machine]

- [Link your ssh key to your github account]

### Installation

Git clone this repository and its submodule
```
git clone https://github.com/Chroma-CITI/QUARTZ.git
cd QUARTZ/
git submodule update --init --recursive
```

### GPU configuration

:warning: Some computations require a lot of cpu. For this reason, the usage of gpu is higly recommended.

First, the nvidia drivers need to be installed (check by running `nvidia-smi`) as well as cuda ([instalation link](https://developer.nvidia.com/cuda-downloads?target_os=Linux&target_arch=x86_64&Distribution=Ubuntu))

There is one extra care you need to have, the cuda driver version in the host must be greater or equal to the one used by the container, so the host
should have at least ubuntu 20.04 installed.

Once everyting installed, the following changes you will need to run the simulation as follow to use the gpu:

```
./docker_compose_up.sh true
```

### Configuration

To tune the system, please check the following files:

- `params/project_avenue_params.yml`

- `params/map_frontiers_params.yml`

- `params/mav_local_planner_params.yml`

- `docker-compose.yml`

and go to [Advanced Configuration](#advanced-configuration) for more information.

### Running the Simulation

Inside the repository where the `docker-compose.yml` is, run:
```
xhost +local:docker
./docker_compose_up.sh
```

or if you want to use the GPU:

```
xhost +local:docker
./docker_compose_up.sh true
```

or if you want to change the default environment:

```
xhost +local:docker
./docker_compose_up.sh true ville
```

Please see [this page](Wiki to be added later) for more information about the environments.

**Note:** if no GUI appears, change `xhost +local:docker` to `xhost +`. Be aware that it is a little less safe.

### Commands

If the docker compose worked as expected, you should see a gazebo windows as well as one or several rviz windows.

First, launch the simulation by clicking on the `play` button of the gazebo window. After some time, you should see the drone(s) take off and hover about 1 m above the ground. 

Once the drone has moved and is hovering, press the `Launch voxblox nodes` button on the bottom left corner of the rviz window.

### Quick docker cheatsheet

Once `./docker_compose_up.sh` is running, you can access any docker container by first checking which one are running:

`docker ps`

And then access it:

`docker exec -it name_of_the_container bash`

Once in the container, don't forget to source ros:

`source /opt/ros/noetic/setup.bash`

## Overview of the project

The project is divided in three submodules:

- **drone-simulator**

Drone simulator is the submodule in charge of:

    - creating the gazebo world
    - spawning the given number of drones
    - creating a coherent tf tree for each drone
    - connecting each drone to its controller (either gazebo or px4)

- **map-frontiers**

Map frontiers is the submodule in charge of:

    - Mapping the explored environment using all the drones sensors' output
    - Computing the Next Best View (NBV) for each drone

- **mav-voxblox-planning**

Mav voxblox is the submodule in charge of:

    - Computing trajectories with/without obstacle avoidance using the map computed by map frontiers
    - Checking whether or not the drones have been idle (to send the next goal)
    - Logging the total distance traveled by the drones

Each of the submodules is associated to an independent docker container.

## Advanced Configuration

To check which parameters you can change, have a look at the following parameters files:

- `drone-simulator/packages/gazebo_interfaces/launch/avenue/drone_simulator.launch`

- `map-frontiers/voxblox_ros/launch/voxfield_launch/avenue.launch`

- `mav-voxblox-planning/mav_local_planner/launch/avenue.launch`

- `map-frontiers/planning/launch/NBV_selector.launch`

## Troubleshooting
