#!/bin/bash
cd /home/user/vertice; timeout ${T:-55} godot --headless --fixed-fps 60 res://tests/ai_test.tscn -- "$@" 2>&1 | grep -v -E '^$|Godot|material|WARN|Create|still in use|core/|leaked'
