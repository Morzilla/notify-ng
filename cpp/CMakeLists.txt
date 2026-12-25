add_definitions(-DTRANSLATION_DOMAIN=\"plasma_applet_org.kde.plasma.notifications\")

set(notificationapplet_SRCS
    notificationapplet.cpp
    ngjobbridge.cpp
    ngjobbridge.h
    nghistory.cpp
    nghistory.h
    notificationwindow.cpp
    draghelper.cpp
    fileinfo.cpp
    filemenu.cpp
    globalshortcuts.cpp
    jobaggregator.cpp
    thumbnailer.cpp
    notificationapplet.h
    notificationwindow.h
    draghelper.h
    fileinfo.h
    filemenu.h
    globalshortcuts.h
    jobaggregator.h
    thumbnailer.h
)

plasma_add_applet(org.kde.plasma.notifications QML_ARGS DEPENDENCIES QtCore QtQuick org.kde.plasma.core)

target_sources(org.kde.plasma.notifications PRIVATE ${notificationapplet_SRCS})

ecm_target_qml_sources(org.kde.plasma.notifications SOURCES
    components/ActionContainer.qml
    components/Body.qml
    components/DraggableFileArea.qml
    components/EditContextMenu.qml
    components/FooterLoader.qml
    components/HeadingButtons.qml
    components/Icon.qml
    components/JobDetails.qml
    components/JobIconItem.qml
    components/JobItem.qml
    components/ModelInterface.qml
    components/NotificationHeader.qml
    components/NotificationReplyField.qml
    components/SpeedChart.qml
    components/Summary.qml
    components/ThumbnailStrip.qml
    PATH components
)

ecm_target_qml_sources(org.kde.plasma.notifications SOURCES
    delegates/BaseDelegate.qml
    delegates/DelegateHistoryGrouped.qml
    delegates/DelegateHistory.qml
    delegates/DelegatePopup.qml
    PATH delegates
)

set_source_files_properties(global/Globals.qml PROPERTIES QT_QML_SINGLETON_TYPE ON)

ecm_target_qml_sources(org.kde.plasma.notifications SOURCES
    global/Globals.qml
    global/PulseAudio.qml
    PATH global
)

set_source_files_properties(ng/NgLook.qml PROPERTIES QT_QML_SINGLETON_TYPE ON)

ecm_target_qml_sources(org.kde.plasma.notifications SOURCES
    ng/NgAction.qml
    ng/NgButton.qml
    ng/NgCard.qml
    ng/NgColumn.qml
    ng/NgFace.qml
    ng/NgFigure.qml
    ng/NgGauge.qml
    ng/NgGroup.qml
    ng/NgKeep.qml
    ng/NgLabel.qml
    ng/NgLine.qml
    ng/NgLook.qml
    ng/NgPicture.qml
    ng/NgQuiet.qml
    ng/NgRows.qml
    ng/NgSwitch.qml
    PATH ng
)

ecm_target_qml_sources(org.kde.plasma.notifications SOURCES
    CompactRepresentation.qml
    DraggableDelegate.qml
    FullRepresentation.qml
    main.qml
    NotificationPopup.qml
)

qt_generate_wayland_protocol_client_sources(org.kde.plasma.notifications
    PRIVATE_CODE
    FILES
        "${PLASMA_WAYLAND_PROTOCOLS_DIR}/plasma-shell.xml"
        "${Wayland_DATADIR}/wayland.xml"
)

target_link_libraries(org.kde.plasma.notifications PRIVATE
                      Qt::Gui
                      Qt::DBus
                      Qt::Quick # for QQmlParserStatus
                      KF6::ConfigGui # for KStandardActions
                      KF6::I18n
                      Plasma::Plasma
                      Plasma::PlasmaQuick
                      KF6::CoreAddons
                      KF6::GlobalAccel
                      KF6::KIOGui
                      KF6::KIOWidgets # for PreviewJob
                      KF6::Notifications # for KNotificationJobUiDelegate
                      KF6::Service # KSycoca
                      PW::LibNotificationManager
                      Wayland::Client
                      )

ecm_qt_declare_logging_category(org.kde.plasma.notifications
    HEADER notifications_debug.h
    IDENTIFIER PLASMA_APPLET_NOTIFICATIONS_DEBUG
    CATEGORY_NAME org.kde.plasma.notifications
    DESCRIPTION "plasma applet notification"
    EXPORT PLASMAWORKSPACE
)
