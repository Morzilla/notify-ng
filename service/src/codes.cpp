// SPDX-FileCopyrightText: 2026 Morzilla
// SPDX-License-Identifier: GPL-2.0-or-later
#include "codes.h"

#include <QRegularExpression>

using namespace Qt::StringLiterals;

static QRegularExpression words(const QString &pattern)
{
    return QRegularExpression(pattern, QRegularExpression::CaseInsensitiveOption | QRegularExpression::UseUnicodePropertiesOption);
}

// What a number belongs to when it is not a code to log in with
static const QString s_others = u"(?:ordin[ei]|orders?|client[ei]|customer|fattur[ae]|invoice|pratica|ticket|spedizione|shipment|tracking|pacco|package|parcel|buono|voucher"
                                "|sconto|coupon|promo\\w*|discount|gift|regalo|prenotazion[ei]|booking|reservation|articolo|prodotto|product|item|error[ei]?|exit|uscita|stato|status"
                                "|cap|postale|postal|zip|area|fiscale|tax|iva|vat|iban|conto|carta|card|contratto|contract|matricola|serial\\w*|modello|model|build|version[ei]?"
                                "|commit|source|sorgente|review|studio|vs|qr|barre|bar|http|pid|porta|port|paese|country|riferimento|reference|rif|ref|tessera|punti)"_s;

QStringList Codes::written(const QString &title, const QString &text)
{
    // (a long text is not a code's)
    const QString all = title.left(300) + u'\n' + text.left(2000);
    static const QRegularExpression s_number(
        u"(?<![\\p{L}\\d.,/:#€$£+_])(?<!\\d[ -])(?:[A-Z]{1,3}-)?(?:\\d{2}[ \\x{a0}]\\d{2}[ \\x{a0}]\\d{2}|\\d{3}[ \\x{a0}-]\\d{3}|\\d{4}[ \\x{a0}-]\\d{4}|\\d{4,8})(?![\\p{L}\\d_]|[ -]?\\d|[.,:/]\\d|\\s?(?i:[€$£%°]|euro?\\b|usd\\b|[kmgt]i?b\\b|km\\b|kwh?\\b))"_s,
        QRegularExpression::UseUnicodePropertiesOption);
    static const QRegularExpression s_weak = words(u"\\b(?:codic[ei]|codes?|pin|password|token|código|codigo)\\b"_s);
    static const QRegularExpression s_strong = words(
        u"\\b(?:otp|passcode|2fa|one[- ]time|usa e getta|monouso|(?:verification|security|log[- ]?in|sign[- ]?in|access|confirmation|authentication|activation) (?:code|pin)"
        "|codice (?:temporaneo|(?:di |d[’'])?(?:verifica|accesso|sicurezza|conferma|autenticazione|autorizzazione|attivazione|login)))\\b"_s);
    static const QRegularExpression s_ofOther = words(u"\\b"_s + s_others + u"\\W{0,3}(?:n|nr|no|num|numero|number|id)?\\W{0,4}$"_s);
    static const QRegularExpression s_endsOther = words(u"\\b"_s + s_others + u"\\W+$"_s);
    static const QRegularExpression s_goesOther = words(u"^\\W+(?:\\w+\\W+){0,2}?"_s + s_others + u"\\b"_s);
    static const QRegularExpression s_booked = words(u"^\\W+(?:d\\w*\\W+)?(?:prenotazione|ordine|booking|order|reservation)\\b"_s);
    static const QRegularExpression s_direct = words(u"^\\W*(?:è|is|e['’])?\\W*$"_s);
    static const QRegularExpression s_date(u"^(?:19|20)\\d\\d(?:(?:0[1-9]|1[0-2])(?:[0-2]\\d|3[01]))?$"_s);
    static const QRegularExpression s_ends(u"[.!?;]\\s"_s);
    static const QRegularExpression s_use = words(u"\\b(?:usa|inserisci|digita|use|enter|type)\\W+$"_s), s_to = words(u"^\\W+(?:per|come|to|as)\\b"_s), s_alone(u"^[\\s.!]*(?:\\n|$)"_s);

    struct Word {
        qsizetype from, to;
        bool strong;
    };
    QList<Word> found;
    for (const bool strong : {true, false}) {
        auto matches = (strong ? s_strong : s_weak).globalMatch(all);
        while (matches.hasNext()) {
            const auto match = matches.next();
            const Word word{match.capturedStart(), match.capturedEnd(), strong};
            // "exit code", "order code"; "codice cliente"
            const QString after = all.mid(word.to, 25);
            if (strong ? s_booked.match(after).hasMatch() : s_endsOther.match(all.mid(qMax(0, word.from - 20), qMin<qsizetype>(20, word.from))).hasMatch() || s_goesOther.match(after).hasMatch()) {
                continue;
            }
            found.append(word);
        }
    }
    QStringList codes;
    auto numbers = s_number.globalMatch(all);
    while (numbers.hasNext()) {
        const auto match = numbers.next();
        const qsizetype from = match.capturedStart(), to = match.capturedEnd();
        const QString before = all.mid(qMax(0, from - 30), qMin<qsizetype>(30, from)), after = all.mid(to, 30);
        if (s_ofOther.match(before).hasMatch()) {
            continue;
        }
        const bool date = s_date.match(match.captured()).hasMatch();
        bool is = !date && s_use.match(before).hasMatch() && s_to.match(after).hasMatch();
        for (const Word &word : std::as_const(found)) {
            if (is) {
                break;
            }
            const QString between = word.to <= from ? all.mid(word.to, from - word.to) : word.from >= to ? all.mid(to, word.from - to) : QString();
            if (between.size() > (word.strong ? 80 : 40) || (date && !(word.strong && s_direct.match(between).hasMatch()))) {
                continue;
            }
            // (another sentence speaks of something else, unless the number is all there is in it)
            const qsizetype end = between.lastIndexOf(s_ends);
            is = word.strong || end < 0 || (word.to <= from && between.mid(end + 1).trimmed().isEmpty() && s_alone.match(after).hasMatch());
        }
        if (is && !codes.contains(match.captured())) {
            codes.append(match.captured());
        }
    }
    // With letters in it ("F7K2Q", "A4C-9KQ") it is one only right after the word that says so
    static const QRegularExpression s_mixed(
        u"^\\W{0,3}(?:(?:è|is|e['’])\\W{1,3})?(?-i:((?=[A-Z-]*\\d)(?=[\\d-]*[A-Z])[A-Z\\d]{3,8}(?:-[A-Z\\d]{3,5})?))(?![\\p{L}\\d_-]|[.,:/]\\w)"_s, QRegularExpression::CaseInsensitiveOption | QRegularExpression::UseUnicodePropertiesOption);
    for (const Word &word : std::as_const(found)) {
        const QString code = s_mixed.match(all.mid(word.to, 30)).captured(1);
        if (code.size() >= 5 && !codes.contains(code)) {
            codes.append(code);
        }
    }
    return codes;
}

// (a "G-" before the digits is not a part of it)
static bool isMixed(const QString &code)
{
    static const QRegularExpression s_plain(u"^(?:[A-Z]{1,3}-)?[\\d \\x{a0}-]+$"_s);
    return !s_plain.match(code).hasMatch();
}

static QString digits(const QString &code)
{
    QString only;
    for (const QChar c : code) {
        if (c.isDigit()) {
            only.append(c);
        }
    }
    return only;
}

QString Codes::first(const QString &title, const QString &text)
{
    const QString code = written(title, text).value(0);
    return isMixed(code) ? code : digits(code);
}

QString Codes::masked(const QString &text, const QStringList &written)
{
    QString masked = text;
    for (const QString &code : written) {
        const bool mixed = isMixed(code);
        QString dots = code;
        for (QChar &c : dots) {
            c = c.isDigit() || (mixed && c.isLetter()) ? u'•' : c;
        }
        masked.replace(code, dots);
        if (mixed) {
            continue;
        }
        // (also where it is written without the space)
        const QString only = digits(code);
        masked.replace(only, QString(only.size(), u'•'));
    }
    return masked;
}
