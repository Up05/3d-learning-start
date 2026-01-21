#!/bin/sh
odin build . -debug -o:none -linker:lld && ./3d_demo
