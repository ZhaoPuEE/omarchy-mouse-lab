QT += core gui qml quick quickcontrols2 concurrent network
CONFIG += c++17 release
TARGET = omarchy-mouse-lab
TEMPLATE = app
HEADERS += src/theme.h src/translator.h src/backend.h src/devices.h src/profiles.h
SOURCES += src/main.cpp src/theme.cpp src/translator.cpp src/backend.cpp src/devices.cpp src/profiles.cpp
RESOURCES += src/resources.qrc
