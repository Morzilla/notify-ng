// SPDX-FileCopyrightText: 2026 Morzilla
// SPDX-License-Identifier: GPL-2.0-or-later
#include "../../cpp/ngsort.h"
#include "../../service/src/codes.h"

#include <QTest>

using namespace Qt::StringLiterals;
using namespace NgSort;

class SortTest : public QObject
{
    Q_OBJECT

private Q_SLOTS:
    void category_data()
    {
        QTest::addColumn<Facts>("facts");
        QTest::addColumn<QString>("category");
        const auto row = [](const char *name, const Facts &facts, const QString &category) {
            QTest::newRow(name) << facts << category;
        };
        const QStringList chat{u"Network"_s, u"InstantMessaging"_s}, mail{u"Office"_s, u"Email"_s, u"Chat"_s, u"Calendar"_s}, browser{u"Network"_s, u"WebBrowser"_s};
        row("nobody knows", {.appName = u"mio-script"_s, .group = u"system"_s}, u"system"_s);
        row("nothing at all", {}, u"system"_s);
        row("Telegram", {.app = u"org.telegram.desktop"_s, .group = u"chat"_s, .kinds = chat}, u"messages"_s);
        row("a chat that is no longer installed", {.app = u"org.example.chat"_s, .group = u"chat"_s}, u"messages"_s);
        row("a picture in a chat", {.app = u"slack"_s, .hint = u"im.received"_s, .group = u"chat"_s}, u"messages"_s);
        row("a call", {.app = u"x"_s, .hint = u"call.incoming"_s, .group = u"chat"_s}, u"messages"_s);
        row("Thunderbird does all three", {.app = u"org.mozilla.Thunderbird"_s, .group = u"chat"_s, .kinds = mail}, u"mail"_s);
        row("... and is no longer installed", {.app = u"org.mozilla.Thunderbird"_s, .group = u"chat"_s}, u"mail"_s);
        row("mail by its hint", {.app = u"org.kde.konsole"_s, .hint = u"email.arrived"_s, .group = u"chat"_s}, u"mail"_s);
        row("a hint that only begins so", {.app = u"x"_s, .hint = u"important"_s, .group = u"system"_s}, u"system"_s);
        row("KMail's agent", {.rc = u"akonadi_newmailnotifier_agent"_s, .event = u"new-email"_s, .group = u"system"_s, .isPrivate = true}, u"mail"_s);
        row("the event before the hint", {.rc = u"kalendarac"_s, .event = u"alarm"_s, .hint = u"email"_s, .group = u"chat"_s}, u"calendar"_s);
        row("a calendar", {.app = u"org.kde.korganizer"_s, .group = u"system"_s, .kinds = {u"Office"_s, u"Calendar"_s}}, u"calendar"_s);
        row("a capture without its file", {.app = u"org.kde.spectacle"_s, .rc = u"spectacle"_s, .event = u"newScreenshotSaved"_s, .group = u"system"_s}, u"files"_s);
        row("a job", {.app = u"org.kde.dolphin"_s, .group = u"file"_s, .isJob = true}, u"files"_s);
        row("a job of a mail program", {.app = u"org.mozilla.Thunderbird"_s, .group = u"file"_s, .isJob = true, .kinds = mail}, u"files"_s);
        row("... and as it is on the disk", {.app = u"org.mozilla.Thunderbird"_s, .group = u"file"_s, .kinds = mail}, u"files"_s);
        row("a download", {.app = u"org.mozilla.firefox"_s, .group = u"file"_s, .kinds = browser}, u"files"_s);
        row("a web site", {.app = u"org.mozilla.firefox"_s, .group = u"system"_s, .isPrivate = true, .kinds = browser}, u"web"_s);
        row("a web site that says so", {.app = u"x"_s, .group = u"system"_s, .isPrivate = true, .isSite = true}, u"web"_s);
        row("a torrent", {.app = u"org.qbittorrent.qBittorrent"_s, .group = u"system"_s, .kinds = {u"Network"_s, u"FileTransfer"_s, u"P2P"_s}}, u"files"_s);
        row("a build in Konsole", {.app = u"org.kde.konsole"_s, .rc = u"konsole"_s, .event = u"ProcessFinished"_s, .group = u"system"_s}, u"jobs"_s);
        row("Konsole's bell", {.app = u"org.kde.konsole"_s, .rc = u"konsole"_s, .event = u"BellVisible"_s, .group = u"system"_s}, u"system"_s);
        row("a timer", {.rc = u"plasma_applet_timer"_s, .event = u"timerFinished"_s, .group = u"system"_s}, u"jobs"_s);
        row("updates that are followed", {.watch = u"updates"_s}, u"jobs"_s);
        row("a disk that is followed", {.group = u"system"_s, .watch = u"disk"_s}, u"system"_s);
        row("a crash of a chat", {.app = u"org.telegram.desktop"_s, .rc = u"drkonqi-coredump-launcher"_s, .event = u"applicationCrash"_s, .group = u"chat"_s, .kinds = chat}, u"system"_s);
        row("a crash", {.app = u"org.freedesktop.problems.applet"_s, .group = u"system"_s}, u"system"_s);
        row("the network", {.rc = u"networkmanagement"_s, .event = u"ConnectionActivated"_s, .group = u"system"_s}, u"system"_s);
        row("a call on the phone", {.app = u"org.kde.kdeconnect"_s, .rc = u"kdeconnect"_s, .event = u"missedCall"_s, .group = u"system"_s, .isPrivate = true}, u"messages"_s);
        row("something on the phone", {.app = u"org.kde.kdeconnect"_s, .rc = u"kdeconnect"_s, .event = u"notification"_s, .group = u"system"_s, .isPrivate = true}, u"system"_s);
    }
    void category()
    {
        QFETCH(Facts, facts);
        QTEST(categoryOf(facts), "category");
        QVERIFY(categories().contains(categoryOf(facts)));
    }

    void corrections()
    {
        const Facts vorta{.app = u"com.borgbase.Vorta"_s, .group = u"system"_s}, done{.app = u"org.kde.konsole"_s, .rc = u"konsole"_s, .event = u"Finished"_s, .group = u"system"_s};
        Facts bell = done;
        bell.event = u"BellVisible"_s;
        QCOMPARE(categoryOf(vorta, {{u"com.borgbase.Vorta"_s, u"jobs"_s}}), u"jobs"_s);
        QCOMPARE(categoryOf(done, {{u"org.kde.konsole|Finished"_s, u"calendar"_s}}), u"calendar"_s);
        QCOMPARE(categoryOf(bell, {{u"org.kde.konsole|Finished"_s, u"calendar"_s}}), u"system"_s);
        // one kind of a program that was moved
        const QMap<QString, QString> both{{u"org.kde.konsole|Finished"_s, u"calendar"_s}, {u"org.kde.konsole"_s, u"files"_s}};
        QCOMPARE(categoryOf(done, both), u"calendar"_s);
        QCOMPARE(categoryOf(bell, both), u"files"_s);
        QCOMPARE(categoryOf(vorta, {{u"com.borgbase.Vorta"_s, u"nonsense"_s}}), u"system"_s);
        // a script is known by what it calls itself; without even that there is nothing to correct
        QCOMPARE(categoryOf({.appName = u"mio-script"_s}, {{u"mio-script"_s, u"jobs"_s}}), u"jobs"_s);
        QCOMPARE(categoryOf({}, {{QString(), u"jobs"_s}, {u"|"_s, u"jobs"_s}}), u"system"_s);
        QCOMPARE(programOf({}, u"kwin"_s, u"KWin"_s), u"kwin"_s);
    }

    void code_data()
    {
        QTest::addColumn<QString>("title");
        QTest::addColumn<QString>("text");
        QTest::addColumn<QString>("code");
        const auto row = [](const QString &title, const QString &text, const QString &code) {
            QTest::newRow(qPrintable(QString(title + u" / "_s + text).left(70))) << title << text << code;
        };
        row(u"Libreria Centrale"_s, u"Il tuo codice di accesso è 482 913"_s, u"482913"_s);
        row(u"Google"_s, u"G-482913 is your Google verification code."_s, u"482913"_s);
        row(u"Codice di verifica"_s, u"482913"_s, u"482913"_s);
        row(u"Codice"_s, u"4829"_s, u"4829"_s);
        row(u"Banca"_s, u"OTP: 48291357. Non comunicarlo a nessuno."_s, u"48291357"_s);
        row(u"Banca"_s, u"Usa 482913 per accedere al tuo conto."_s, u"482913"_s);
        row(u"Shop"_s, u"Use 482913 to sign in"_s, u"482913"_s);
        row(u"482-913"_s, u"This is your one-time passcode"_s, u"482913"_s);
        row(u"Amazon"_s, u"Your code is 7731. Do not share it."_s, u"7731"_s);
        row(u"Sicurezza"_s, u"Il codice di sicurezza per entrare nel tuo conto è 482913"_s, u"482913"_s);
        row(u"Posta"_s, u"Il tuo PIN è: 2024"_s, QString());
        row(u"Posta"_s, u"Il tuo codice di accesso è 2024"_s, u"2024"_s);
        row(u"Inserisci il codice per entrare."_s, u"482913"_s, u"482913"_s);
        row(u"Banca"_s, u"Codice OTP: 48 29 13"_s, u"482913"_s);
        row(u"Steam"_s, u"Il tuo codice di accesso è F7K2Q"_s, u"F7K2Q"_s);
        row(u"Discord"_s, u"Your verification code is A4C-9KQ."_s, u"A4C-9KQ"_s);
        row(u"Codice"_s, u"X7K29Q"_s, u"X7K29Q"_s);
        // not a code to log in with
        row(u"Negozio"_s, u"Codice sconto: NATALE25"_s, QString());
        row(u"Treno"_s, u"Codice prenotazione: F7K2QX"_s, QString());
        row(u"Agenzia"_s, u"Codice fiscale: RSSMRA80A01H501U"_s, QString());
        row(u"Codice"_s, u"QT6 è pronto"_s, QString());
        row(u"Codice"_s, u"Il codice è pronto per MP4-2000"_s, QString());
        row(u"Lavoro"_s, u"Codice del progetto KDE6PLASMA rivisto"_s, QString());
        row(u"Telefono"_s, u"Codice inviato al 33 48 29 13 77"_s, QString());
        row(u"Negozio"_s, u"Il tuo ordine 482913 è partito"_s, QString());
        row(u"Negozio"_s, u"Codice ordine: 482913"_s, QString());
        row(u"Negozio"_s, u"Codice cliente 1234567"_s, QString());
        row(u"Negozio"_s, u"Usa il codice sconto 4829 entro domani"_s, QString());
        row(u"Negozio"_s, u"Order #482913: your code will follow"_s, QString());
        row(u"Agriturismo"_s, u"Codice di conferma prenotazione 482913"_s, QString());
        row(u"Banca"_s, u"Hai pagato 4829 € con il codice"_s, QString());
        row(u"Banca"_s, u"Hai speso 1.482,50 euro, codice inviato"_s, QString());
        row(u"Auguri"_s, u"Buon 2026! Il codice è pronto"_s, QString());
        row(u"Build"_s, u"Failed with exit code 1603"_s, QString());
        row(u"make"_s, u"error code 4004 in 1234 files"_s, QString());
        row(u"Visual Studio Code 2026"_s, u"Version 1929 is ready"_s, QString());
        row(u"Casa"_s, u"Codice postale 20121, Milano"_s, QString());
        row(u"Assistenza"_s, u"Non dare a nessuno il codice. Chiama il numero 8001234 per aiuto"_s, QString());
        row(u"Telefono"_s, u"Codice inviato al +39 333 482 9137"_s, QString());
        row(u"Copia finita"_s, u"14829 file in 9 minuti"_s, QString());
        row(u"Codice"_s, u"scaricati 4829 MB"_s, QString());
        row(u"Foto"_s, u"IMG_20261225.jpg con il codice"_s, QString());
        row(QString(), QString(), QString());
    }
    void code()
    {
        QFETCH(QString, title);
        QFETCH(QString, text);
        QTEST(Codes::first(title, text), "code");
    }
    void masked()
    {
        const QString text = u"Il codice di accesso è 482 913 (482913), ordine 77 del 2026"_s;
        QCOMPARE(Codes::masked(text, Codes::written({}, text)), u"Il codice di accesso è ••• ••• (••••••), ordine 77 del 2026"_s);
        const QString again = Codes::masked(text, Codes::written({}, text));
        QCOMPARE(Codes::masked(again, Codes::written({}, again)), again);
        QCOMPARE(Codes::masked(u"ordine 482913"_s, {}), u"ordine 482913"_s);
        const QString mixed = u"Il tuo codice è A4C-9KQ, stanza 49"_s;
        QCOMPARE(Codes::masked(mixed, Codes::written({}, mixed)), u"Il tuo codice è •••-•••, stanza 49"_s);
    }

    void moments_data()
    {
        QTest::addColumn<QTime>("now");
        QTest::addColumn<QString>("offered");
        QTest::newRow("afternoon") << QTime(15, 10) << u"hour 25 16:10, evening 25 20:00, morning 26 09:00"_s;
        QTest::newRow("evening") << QTime(20, 12) << u"hour 25 21:12, evening 25 22:30, morning 26 09:00"_s;
        QTest::newRow("late") << QTime(23, 30) << u"hour 26 00:30, morning 26 09:00"_s;
        QTest::newRow("after midnight") << QTime(1, 5) << u"hour 25 02:05, today 25 09:00, evening 25 20:00"_s;
    }
    void moments()
    {
        QFETCH(QTime, now);
        QStringList offered;
        const auto all = NgSort::moments(QDateTime(QDate(2026, 12, 25), now));
        for (const Moment &one : all) {
            offered.append(one.id + one.at.toString(u" dd hh:mm"_s));
        }
        QTEST(offered.join(u", "_s), "offered");
    }

    void search()
    {
        QVERIFY(matches(u"citta luca"_s, u"Luca: arrivo in Città alle otto"_s));
        QVERIFY(matches(u"PERCHÉ"_s, u"perche no"_s));
        QVERIFY(matches(u"  "_s, u"tutto"_s));
        QVERIFY(!matches(u"luca marta"_s, u"Luca da solo"_s));
    }
};

QTEST_GUILESS_MAIN(SortTest)
#include "sorttest.moc"
