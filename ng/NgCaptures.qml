/*
    SPDX-FileCopyrightText: 2026 Morzilla

    SPDX-License-Identifier: GPL-2.0-or-later
*/

// The captures of the screen that the notifications tell of, each with its picture: the file it was saved to, or the one that the
// clipboard's history still has. A notification of the clipboard does not say which picture it is about: it is the one that came
// in from Spectacle at that very moment. One that was only copied from somewhere else is not taken for a capture.

import QtQuick
import plasma.applet.org.morzilla.ngnotify

QtObject {
    id: captures

    // all of them, the latest first: { id, at, title, url, uuid (one of the clipboard), video, gone, key (of its entry), entry, moment, told, count }
    property var all: []
    property var byId: ({})
    // those there still is a picture of
    property var there: []
    // how many there is none of any more, also of those whose moment is not known
    property int lost: 0
    // the clipboard and the notification are told within this time of each other (ms); a large picture takes a while
    readonly property int near: 4000

    function isCapture(rc: string, event: string): bool {
        return rc === "spectacle" && (event === "newScreenshotSaved" || event === "recordingSaved");
    }

    // @p entries: { key, id, title, urls, count, created, updated, shots, event }. Returns the captures of each, by its key
    function gather(entries): var {
        const list = [], pictures = entries.length > 0 ? NgClips.pictures : [];
        for (const e of entries) {
            const one = (at, moment, told) => ({ id: String(at), at: at, title: e.title, url: "", uuid: "", video: e.event === "recordingSaved", gone: true, key: e.key, entry: e.id, moment: moment, told: told ?? "", count: e.count });
            if (e.urls.length > 0) {
                for (const url of e.urls) {
                    const shot = one(e.updated, e.updated);
                    shot.id += String(url);
                    shot.gone = !NgHistory.exists(url);
                    shot.url = String(url);
                    list.push(shot);
                }
                continue;
            }
            // (kept by an older version: the last is known, and the first)
            const known = e.shots.length > 0 ? e.shots : e.count > 1 && e.created < e.updated ? [{ t: e.created }, { t: e.updated }] : [{ t: e.updated }];
            list.push(...known.map(shot => one(shot.t, shot.t, shot.k)));
        }

        // each with the picture that is the nearest in time
        const taken = {}, pairs = [];
        for (const shot of list) {
            for (const picture of shot.video ? [] : pictures) {
                const far = Math.abs(picture.at - shot.at);
                if (far <= near) {
                    pairs.push({ far: far, shot: shot, picture: picture });
                }
            }
        }
        const give = (shot, picture) => {
            shot.of = picture.uuid;
            taken[picture.uuid] = true;
            if (shot.gone) {
                shot.gone = false;
                shot.uuid = picture.uuid;
                shot.url = String(picture.url);
            }
        };
        for (const pair of pairs.sort((a, b) => a.far - b.far)) {
            if (!pair.shot.of && !(pair.picture.uuid in taken)) {
                give(pair.shot, pair.picture);
            }
        }
        // (the very same picture once more: the history has it once, and says when it was there last)
        for (const shot of list) {
            const again = shot.of || shot.video ? undefined : pictures.find(picture => Math.abs(picture.used - shot.at) <= near);
            if (again) {
                give(shot, again);
            }
        }
        // Several were told as one by an older version, which did not keep when each was: what Spectacle put there in between
        for (const e of entries) {
            let missing = e.urls.length > 0 || e.event === "recordingSaved" ? 0 : e.count - Math.max(e.shots.length, list.filter(shot => shot.key === e.key).length);
            for (const picture of missing > 0 ? pictures : []) {
                if (missing > 0 && !(picture.uuid in taken) && picture.at > e.created && picture.at < e.updated) {
                    const shot = { id: picture.uuid, at: picture.at, title: e.title, url: "", uuid: "", video: false, gone: true, key: e.key, entry: e.id, moment: picture.at, told: "", count: e.count };
                    give(shot, picture);
                    list.push(shot);
                    --missing;
                }
            }
        }

        list.sort((a, b) => b.at - a.at);
        const ids = {}, of = {};
        for (const shot of list) {
            ids[shot.id] = shot;
            of[shot.key] = (of[shot.key] ?? []).concat(shot);
        }
        byId = ids;
        all = list;
        there = list.filter(shot => !shot.gone);
        lost = entries.reduce((sum, e) => sum + Math.max(e.urls.length > 0 ? e.urls.length : e.count, (of[e.key] ?? []).length), 0) - there.length;
        return of;
    }
}
