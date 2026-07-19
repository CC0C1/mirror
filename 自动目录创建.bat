@echo off
mkdir scripts 2>nul
mkdir data 2>nul
mkdir scenes 2>nul
mkdir assets\placeholder 2>nul
move WordSystem.gd scripts\
move WordField.gd scripts\
move words.json data\
echo Done.
pause