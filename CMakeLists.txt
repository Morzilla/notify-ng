# SPDX-FileCopyrightText: 2026 Morzilla
# SPDX-License-Identifier: GPL-2.0-or-later

cmake_minimum_required(VERSION 3.22)
project(notify-ng VERSION 0.1.0 LANGUAGES C CXX)

set(CMAKE_CXX_STANDARD 23)
set(CMAKE_CXX_STANDARD_REQUIRED ON)

find_package(ECM 6.20 REQUIRED NO_MODULE)
set(CMAKE_MODULE_PATH ${ECM_MODULE_PATH})

include(KDEInstallDirs)
include(KDECMakeSettings)
include(KDECompilerSettings NO_POLICY_SCOPE)
include(ECMQtDeclareLoggingCategory)
include(FeatureSummary)

find_package(Qt6 6.10 REQUIRED COMPONENTS Core DBus Gui Qml Quick Sql WaylandClient Widgets)
find_package(KF6 6.30 REQUIRED COMPONENTS Auth Config CoreAddons GlobalAccel GuiAddons I18n JobWidgets KIO Notifications Service Svg WindowSystem)
find_package(Plasma REQUIRED)
find_package(PlasmaQuick REQUIRED)
find_package(LayerShellQt REQUIRED)
find_package(LibNotificationManager REQUIRED)
find_package(PlasmaWaylandProtocols REQUIRED)
find_package(Wayland REQUIRED COMPONENTS Client)

# org.morzilla.ngnotify: the bell and its column. It takes the place of org.kde.plasma.notifications while it is there
# (cpp/stocknotifications.h). It uses Plasma's library of the notifications, whose interface changes with Plasma's versions:
# to be built again for each of them.
add_definitions(-DTRANSLATION_DOMAIN="plasma_applet_org.kde.plasma.notifications")

plasma_add_applet(org.morzilla.ngnotify
    QML_ARGS DEPENDENCIES QtCore QtQuick org.kde.plasma.core
    QML_SOURCES
        main.qml
        config.qml
        ConfigGeneral.qml
        DraggableDelegate.qml
        NgBell.qml
        NotificationPopup.qml
    RESOURCES
        main.xml
    CPP_SOURCES
        cpp/auroralights.h
        cpp/columnwindow.cpp cpp/columnwindow.h
        cpp/draghelper.cpp cpp/draghelper.h
        cpp/fileinfo.cpp cpp/fileinfo.h
        cpp/filemenu.cpp cpp/filemenu.h
        cpp/glass.cpp cpp/glass.h
        cpp/globalshortcuts.cpp cpp/globalshortcuts.h
        cpp/jobaggregator.cpp cpp/jobaggregator.h
        cpp/ngclips.cpp cpp/ngclips.h
        cpp/nghistory.cpp cpp/nghistory.h
        cpp/ngjobbridge.cpp cpp/ngjobbridge.h
        cpp/ngnotifyapplet.cpp cpp/ngnotifyapplet.h
        cpp/ngsort.cpp cpp/ngsort.h
        service/src/codes.cpp service/src/codes.h
        cpp/notificationwindow.cpp cpp/notificationwindow.h
        cpp/pointersteps.cpp cpp/pointersteps.h
        cpp/roundwindow.cpp cpp/roundwindow.h
        cpp/stocknotifications.cpp cpp/stocknotifications.h
        cpp/themeaccent.cpp cpp/themeaccent.h
        cpp/thumbnailer.cpp cpp/thumbnailer.h
        cpp/windowshape.cpp cpp/windowshape.h
)
# (the registration of the QML types includes the headers by their name alone)
target_include_directories(org.morzilla.ngnotify PRIVATE ${CMAKE_CURRENT_SOURCE_DIR} ${CMAKE_CURRENT_SOURCE_DIR}/cpp)

set_source_files_properties(global/Globals.qml ng/NgLook.qml PROPERTIES QT_QML_SINGLETON_TYPE ON)
foreach(dir components delegates global ng)
    file(GLOB sources CONFIGURE_DEPENDS RELATIVE ${CMAKE_CURRENT_SOURCE_DIR} ${dir}/*.qml)
    # (the signs of the categories, and of the commands)
    file(GLOB pictures CONFIGURE_DEPENDS RELATIVE ${CMAKE_CURRENT_SOURCE_DIR} ${dir}/*.svg)
    ecm_target_qml_sources(org.morzilla.ngnotify SOURCES ${sources} PATH ${dir} RESOURCES ${pictures})
endforeach()

qt_generate_wayland_protocol_client_sources(org.morzilla.ngnotify
    PRIVATE_CODE
    FILES
        "${PLASMA_WAYLAND_PROTOCOLS_DIR}/plasma-shell.xml"
        "${Wayland_DATADIR}/wayland.xml"
        "${CMAKE_CURRENT_SOURCE_DIR}/protocols/relative-pointer-unstable-v1.xml"
)

ecm_qt_declare_logging_category(org.morzilla.ngnotify
    HEADER notifications_debug.h
    IDENTIFIER PLASMA_APPLET_NOTIFICATIONS_DEBUG
    CATEGORY_NAME org.morzilla.ngnotify
)

target_link_libraries(org.morzilla.ngnotify PRIVATE
    Qt6::DBus
    Qt6::Gui
    Qt6::Quick
    Qt6::Sql
    Qt6::Widgets
    KF6::ConfigGui
    KF6::CoreAddons
    KF6::GlobalAccel
    KF6::GuiAddons
    KF6::I18n
    KF6::JobWidgets
    KF6::KIOGui
    KF6::KIOWidgets
    KF6::Notifications
    KF6::Service
    KF6::Svg
    KF6::WindowSystem
    LayerShellQt::Interface
    Plasma::Plasma
    Plasma::PlasmaQuick
    PW::LibNotificationManager
    Wayland::Client
    Qt6::WaylandClient
)

# ng-notifyd: the history on the disk
add_subdirectory(service)

# what sorts the notifications and finds the codes in them, tried by itself (service/tests/run.py is for ng-notifyd)
option(NG_TESTS "Build the unit tests" OFF)
if(NG_TESTS)
    enable_testing()
    add_subdirectory(tests/unit)
endif()

feature_summary(WHAT ALL FATAL_ON_MISSING_REQUIRED_PACKAGES)
