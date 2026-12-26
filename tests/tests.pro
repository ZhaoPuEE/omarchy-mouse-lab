QT += core gui testlib
CONFIG += c++17 testcase
TEMPLATE = app
TARGET = lab_tests
INCLUDEPATH += ../src
SOURCES += tests.cpp ../src/devices.cpp ../src/profiles.cpp
