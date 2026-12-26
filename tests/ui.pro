QT += core gui testlib qml quick quickcontrols2 concurrent network
CONFIG += c++17 testcase
TEMPLATE = app
TARGET = ui_tests
INCLUDEPATH += ../src
HEADERS += ../src/backend.h ../src/theme.h ../src/translator.h
SOURCES += ui.cpp ../src/backend.cpp ../src/theme.cpp ../src/translator.cpp ../src/devices.cpp ../src/profiles.cpp
RESOURCES += ../src/resources.qrc
