// SPDX-FileCopyrightText: 2026 Morzilla
// SPDX-License-Identifier: GPL-2.0-or-later
#include "watchers.h"

#include <QDBusArgument>
#include <QDBusConnection>
#include <QDBusMessage>
#include <QDBusObjectPath>
#include <QDBusMetaType>
#include <QDBusPendingCallWatcher>
#include <QDir>
#include <QFile>
#include <QFileInfo>
#include <QStorageInfo>

#include <memory>

#include <dirent.h>
#include <sys/stat.h>
#include <unistd.h>

using namespace Qt::StringLiterals;

// Every watcher can be given its numbers in a test: NG_NOTIFY_TEST is a folder with inotify ("used limit"), disk ("folder free
// total" a line), battery ("path name percent charging kind" a line). Nothing of the system is asked or changed then.
static QString testFolder()
{
    return qEnvironmentVariable("NG_NOTIFY_TEST");
}

static QStringList testLines(const QString &name)
{
    QFile file(testFolder() + u'/' + name);
    return file.open(QIODevice::ReadOnly) ? QString::fromUtf8(file.readAll()).split(u'\n', Qt::SkipEmptyParts) : QStringList();
}

QString Watchers::watcherOf(const QString &rc, const QString &event)
{
    if (rc == "org.kde.kded.inotify"_L1 && event == "inotifyinstancelow"_L1) {
        return u"inotify"_s;
    }
    if (rc == "freespacenotifier"_L1) {
        return u"disk"_s;
    }
    if (rc == "powerdevil"_L1 && (event == "lowbattery"_L1 || event == "criticalbattery"_L1 || event == "lowperipheralbattery"_L1)) {
        return u"battery"_s;
    }
    if (rc == "discoverabstractnotifier"_L1) {
        return u"updates"_s;
    }
    return QString();
}

// The inotify instances the user's processes hold: links to "anon_inode:inotify" among their open files
static int instancesHeld()
{
    int held = 0;
    DIR *proc = opendir("/proc");
    if (!proc) {
        return -1;
    }
    const uid_t me = getuid();
    char target[32];
    while (const dirent *process = readdir(proc)) {
        if (process->d_name[0] < '0' || process->d_name[0] > '9') {
            continue;
        }
        const QByteArray folder = QByteArray("/proc/").append(process->d_name);
        struct stat info;
        if (stat(folder.constData(), &info) != 0 || info.st_uid != me) {
            continue;
        }
        const QByteArray open = folder + QByteArray("/fd");
        DIR *files = opendir(open.constData());
        if (!files) {
            continue; // (one that may not be looked into)
        }
        while (const dirent *file = readdir(files)) {
            const ssize_t length = readlinkat(dirfd(files), file->d_name, target, sizeof(target));
            // (the kernel says "anon_inode:inotify"; some versions put the name in brackets)
            const QByteArrayView link(target, qMax<ssize_t>(0, length));
            held += link == "anon_inode:inotify" || link == "anon_inode:[inotify]";
        }
        closedir(files);
    }
    closedir(proc);
    return held;
}

// Whether a limit is written where the system reads it at the start
static bool limitWritten(int limit)
{
    for (const QString &folder : {u"/etc/sysctl.d"_s, u"/run/sysctl.d"_s, u"/usr/lib/sysctl.d"_s, u"/etc"_s}) {
        const QStringList files = QDir(folder).entryList({folder == "/etc"_L1 ? u"sysctl.conf"_s : u"*.conf"_s}, QDir::Files);
        for (const QString &name : files) {
            QFile file(folder + u'/' + name);
            if (!file.open(QIODevice::ReadOnly)) {
                continue;
            }
            const QList<QByteArray> lines = file.read(256 * 1024).split('\n');
            for (const QByteArray &line : lines) {
                const QList<QByteArray> parts = line.split('=');
                if (parts.size() == 2 && parts.first().trimmed().endsWith("max_user_instances") && !parts.first().trimmed().startsWith('#')
                    && parts.last().trimmed().toInt() >= limit) {
                    return true;
                }
            }
        }
    }
    return false;
}

Reading Watchers::inotify(const QJsonObject &before)
{
    Reading reading;
    reading.watch = u"inotify"_s;
    int used = -1, limit = 0;
    bool written = false;
    if (!testFolder().isEmpty()) {
        const QStringList numbers = testLines(u"inotify"_s).value(0).split(u' ');
        used = numbers.value(0, u"-1"_s).toInt();
        limit = numbers.value(1).toInt();
        written = numbers.value(2) == "written"_L1;
    } else {
        QFile file(u"/proc/sys/fs/inotify/max_user_instances"_s);
        limit = file.open(QIODevice::ReadOnly) ? file.readAll().trimmed().toInt() : 0;
        used = instancesHeld();
        written = limitWritten(limit);
    }
    reading.known = used >= 0 && limit > 0;
    if (!reading.known) {
        return reading;
    }
    const int percent = qRound(100.0 * used / limit);
    // (once told, it is over only a little further down, or it would come and go with every program that opens)
    const QString state = before.value("state"_L1).toString();
    reading.wrong = percent >= (state == "open"_L1 || state == "unknown"_L1 || state == "ignored"_L1 ? 85 : 90);
    reading.solved = !reading.wrong && !before.isEmpty() && limit > before.value("limitThen"_L1).toInt();
    reading.lasting = written;
    reading.facts = {{"value"_L1, percent}, {"used"_L1, used}, {"limit"_L1, limit}, {"mark"_L1, 90}};
    return reading;
}

Reading Watchers::updates(const QJsonObject &before)
{
    Reading reading;
    reading.watch = u"updates"_s;
    const QString folder = testFolder().isEmpty() ? u"/var/lib/PackageKit"_s : testFolder();
    QFile prepared(folder + "/prepared-update"_L1);
    reading.wrong = prepared.exists() || QFileInfo::exists(folder + "/prepared-upgrade"_L1);
    reading.solved = !reading.wrong && !before.isEmpty();
    int count = 0;
    if (prepared.open(QIODevice::ReadOnly)) {
        const QList<QByteArray> lines = prepared.read(4 * 1024 * 1024).split('\n');
        for (const QByteArray &line : lines) {
            if (line.startsWith("prepared_ids=")) {
                count = line.count(',') + (line.size() > 13 && !line.endsWith(',') ? 1 : 0);
            }
        }
    }
    if (reading.wrong) {
        reading.facts = {{"value"_L1, count}};
    }
    return reading;
}

QList<Reading> Watchers::disks()
{
    QList<Reading> list;
    const auto add = [&](const QString &place, qint64 free, qint64 total) {
        Reading reading;
        reading.watch = u"disk"_s;
        reading.thing = place;
        reading.known = total > 0;
        // (the same measure as Settings NG's checkup)
        reading.wrong = reading.known && (free < 5000000000LL || (free < 50000000000LL && free < total / 10));
        // (a little further than where it began, or it would come and go with every file)
        reading.solved = reading.known && !reading.wrong && (free > 6000000000LL && (free > 55000000000LL || free > total / 9));
        // (as it is shown, by tenths of a GB: the bytes are never the same twice)
        reading.facts = {{"free"_L1, qRound64(free / 1e8) * 100000000LL}, {"total"_L1, total}, {"value"_L1, total > 0 ? qRound(100.0 * (total - free) / total) : 0}, {"mark"_L1, 90}};
        list.append(reading);
    };
    if (!testFolder().isEmpty()) {
        const QStringList lines = testLines(u"disk"_s);
        for (const QString &line : lines) {
            const QStringList parts = line.split(u' ');
            add(parts.value(0), parts.value(1).toLongLong(), parts.value(2).toLongLong());
        }
        return list;
    }
    const QStorageInfo home(QDir::homePath()), root(u"/"_s);
    add(u"home"_s, home.bytesAvailable(), home.bytesTotal());
    // (one pool for both, as Fedora's btrfs: one disk to tell of)
    if (root.device() != home.device()) {
        add(u"system"_s, root.bytesAvailable(), root.bytesTotal());
    }
    return list;
}

static Reading battery(const QString &path, const QString &name, int percent, bool charging, int kind)
{
    Reading reading;
    reading.watch = u"battery"_s;
    reading.thing = path;
    reading.wrong = percent <= 20 && !charging;
    reading.solved = charging || percent >= 30;
    reading.facts = {{"value"_L1, percent}, {"name"_L1, name}, {"charging"_L1, charging}, {"kind"_L1, kind}, {"own"_L1, kind == 2}};
    return reading;
}

void Watchers::batteries(QObject *context, const std::function<void(const std::optional<QList<Reading>> &)> &done)
{
    if (!testFolder().isEmpty()) {
        QList<Reading> list;
        const QStringList lines = testLines(u"battery"_s);
        for (const QString &line : lines) {
            const QStringList parts = line.split(u'|');
            list.append(battery(parts.value(0), parts.value(1), parts.value(2).toInt(), parts.value(3) == "charging"_L1, parts.value(4).toInt()));
        }
        done(list);
        return;
    }
    const auto ask = [context](const QString &path, const QString &interface, const QString &method, const QVariantList &arguments, const std::function<void(const QDBusMessage &)> &then) {
        QDBusMessage message = QDBusMessage::createMethodCall(u"org.freedesktop.UPower"_s, path, interface, method);
        message.setArguments(arguments);
        auto *watcher = new QDBusPendingCallWatcher(QDBusConnection::systemBus().asyncCall(message, 5000), context);
        QObject::connect(watcher, &QDBusPendingCallWatcher::finished, context, [watcher, then] {
            then(watcher->reply());
            watcher->deleteLater();
        });
    };
    ask(u"/org/freedesktop/UPower"_s, u"org.freedesktop.UPower"_s, u"EnumerateDevices"_s, {}, [ask, done](const QDBusMessage &devices) {
        if (devices.type() != QDBusMessage::ReplyMessage || devices.arguments().isEmpty()) {
            done(std::nullopt);
            return;
        }
        const auto paths = qdbus_cast<QList<QDBusObjectPath>>(devices.arguments().constFirst());
        if (paths.isEmpty()) {
            done(QList<Reading>());
            return;
        }
        const auto list = std::make_shared<QList<Reading>>();
        const auto left = std::make_shared<qsizetype>(paths.size());
        for (const QDBusObjectPath &path : paths) {
            ask(path.path(), u"org.freedesktop.DBus.Properties"_s, u"GetAll"_s, {u"org.freedesktop.UPower.Device"_s}, [done, list, left, path](const QDBusMessage &answer) {
                if (answer.type() != QDBusMessage::ReplyMessage || answer.arguments().isEmpty()) {
                    // (it is there, how it stands is not known)
                    Reading silent;
                    silent.watch = u"battery"_s;
                    silent.thing = path.path();
                    silent.known = false;
                    list->append(silent);
                } else {
                    const auto facts = qdbus_cast<QVariantMap>(answer.arguments().constFirst());
                    const int kind = facts.value(u"Type"_s).toInt(), state = facts.value(u"State"_s).toInt();
                    // (1 the plug, 3 a UPS; an accessory that knows no level says 0 with a level in words, which is left out)
                    if (kind >= 2 && kind != 3 && facts.value(u"IsPresent"_s).toBool() && facts.value(u"BatteryLevel"_s).toInt() <= 1) {
                        list->append(battery(path.path(), facts.value(u"Model"_s).toString().trimmed(), qRound(facts.value(u"Percentage"_s).toDouble()), state == 1 || state == 4 || state == 5, kind));
                    }
                }
                if (--*left == 0) {
                    done(*list);
                }
            });
        }
    });
}
