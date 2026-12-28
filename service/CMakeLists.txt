# SPDX-License-Identifier: CC0-1.0
cmake_minimum_required(VERSION 3.20)
project(ng-notify VERSION 0.1 LANGUAGES CXX)

find_package(ECM 6.0 REQUIRED NO_MODULE)
set(CMAKE_MODULE_PATH ${ECM_MODULE_PATH})
include(KDEInstallDirs)
include(KDECMakeSettings)
include(KDECompilerSettings NO_POLICY_SCOPE)
set(CMAKE_CXX_STANDARD 20)
find_package(Qt6 6.6 REQUIRED COMPONENTS Core DBus)
find_package(KF6 6.0 REQUIRED COMPONENTS Auth)

# ng-notifyd: what was notified and how it stands now, for the panel and any other program (session bus, org.ng.Notify1;
# started by the bus when called, gone when nothing is open and nobody asks)
add_executable(ng-notifyd src/main.cpp src/alarm.cpp src/codes.cpp src/service.cpp src/store.cpp src/watchers.cpp)
target_link_libraries(ng-notifyd PRIVATE Qt6::Core Qt6::DBus KF6::AuthCore)
install(TARGETS ng-notifyd DESTINATION ${KDE_INSTALL_BINDIR})
configure_file(data/org.ng.Notify1.service.in org.ng.Notify1.service @ONLY)
install(FILES ${CMAKE_CURRENT_BINARY_DIR}/org.ng.Notify1.service DESTINATION ${KDE_INSTALL_DBUSSERVICEDIR})
