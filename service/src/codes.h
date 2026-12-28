// SPDX-FileCopyrightText: 2026 Morzilla
// SPDX-License-Identifier: GPL-2.0-or-later
#pragma once

#include <QString>
#include <QStringList>

// The codes to log in with that come in a message or a mail ("482 913 is your code"): 4 to 8 digits beside words that say so. Not the
// number of an order, a price, a year. One with letters in it ("F7K2Q") only right after those words. It is a guess: good enough to
// offer "copy the code" and to keep it off the disk, not to do anything by itself. (Used by ng-notifyd, which never writes one, and by
// the column.)
namespace Codes
{
// as they are written there, the first first
QStringList written(const QString &title, const QString &text);
// the first, only its digits (one with letters as it is): what is to be copied. "" for none
QString first(const QString &title, const QString &text);
// @p text with a dot for each digit of them (and for each letter of one with letters)
QString masked(const QString &text, const QStringList &written);
}
