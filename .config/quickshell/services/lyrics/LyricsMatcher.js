.pragma library

// Lightweight metadata matcher for the nshell lyrics lookup.
// Ported/trimmed from QuickShellUA's LyricsMatcher for LRCLIB candidates:
// cleans YouTube-ish titles, rejects remix/live/acoustic mismatches and
// uses title + artist (+ duration/album when available) to rank results.

var MATCH_THRESHOLD = 0.72
var TITLE_MIN = 0.55
var ARTIST_CONFLICT_MAX = 0.55
var ARTIST_ACCEPT_MIN = 0.55

function str(value) {
    if (value === undefined || value === null)
        return ""
    return String(value)
}

function stripLatinDiacritics(t) {
    var out = ""
    for (var i = 0; i < t.length; ++i) {
        var ch = t.charAt(i)
        var code = t.charCodeAt(i)
        if ((code >= 0x00c0 && code <= 0x024f) || (code >= 0x1e00 && code <= 0x1eff)) {
            try {
                out += ch.normalize("NFD").replace(/[\u0300-\u036f]/g, "")
            } catch (e) {
                out += ch
            }
        } else {
            out += ch
        }
    }
    return out
}

function normalize(value) {
    var t = str(value)
    try {
        if (t.normalize)
            t = t.normalize("NFC")
    } catch (e) {}
    t = stripLatinDiacritics(t)
    t = t.toLowerCase()
    t = t.replace(/\u0451/g, "\u0435").replace(/\u044d/g, "\u0435")
    t = t.replace(/[’‘`´ʼ]/g, "'")
    t = t.replace(/['"]/g, "")
    t = t.replace(/&/g, " and ")
    t = t.replace(/_/g, " ")
    t = t.replace(/[^\w\u00c0-\u02ff\u0370-\u1fff\u2c00-\ud7ff\uf900-\ufaff]+/g, " ")
    return t.replace(/\s+/g, " ").trim()
}

function bigrams(s) {
    var out = {}
    if (!s || s.length < 2)
        return out
    for (var i = 0; i < s.length - 1; ++i) {
        var g = s.substring(i, i + 2)
        out[g] = (out[g] || 0) + 1
    }
    return out
}

function similarity(a, b) {
    var na = normalize(a)
    var nb = normalize(b)
    if (!na || !nb)
        return 0
    if (na === nb)
        return 1
    var ta = na.split(" ")
    var tb = nb.split(" ")
    var counts = {}
    for (var i = 0; i < ta.length; ++i)
        counts[ta[i]] = (counts[ta[i]] || 0) + 1
    var inter = 0
    for (var j = 0; j < tb.length; ++j) {
        var tok = tb[j]
        if (counts[tok] && counts[tok] > 0) {
            inter++
            counts[tok]--
        }
    }
    var dice = (2 * inter) / (ta.length + tb.length)
    var overlap = inter / Math.min(ta.length, tb.length)
    var score = Math.max(dice, overlap * 0.9)

    var ba = bigrams(na.replace(/ /g, ""))
    var bb = bigrams(nb.replace(/ /g, ""))
    var ka = Object.keys(ba)
    var kb = Object.keys(bb)
    if (ka.length > 0 && kb.length > 0) {
        var common = 0
        for (var k = 0; k < ka.length; ++k) {
            var key = ka[k]
            if (bb[key])
                common += Math.min(ba[key], bb[key])
        }
        var bdice = (2 * common) / (ka.length + kb.length)
        score = Math.max(score, bdice * 0.85)
    }
    return Math.min(1, Math.max(0, score))
}

function isNoiseSegment(value) {
    var s = str(value)
    if (!s)
        return false
    if (/\.(com|net|org|ru|ua|info|biz)\b/i.test(s))
        return true
    return /\b(official|audio|video|lyrics?|lyric\s+video|visuali[sz]er|remaster(?:ed)?|hd|hq|4k|explicit|clean|mono|stereo|topic|mp3|320kbps|mv)\b/i.test(s)
}

function isFeatSegment(value) {
    return /^\s*(?:feat\.?|ft\.?|featuring)\b/i.test(str(value))
}

function isVersionSegment(value) {
    var s = str(value)
    if (!s)
        return false
    if (isNoiseSegment(s) || isFeatSegment(s))
        return true
    return /\b(remix|mix|edit|version|live|acoustic|instrumental|karaoke|cover|slowed|reverb|sped\s*up|speed\s*up|nightcore|hardstyle|bootleg|mashup|demo|orchestral|piano|with\s+\S+)\b/i.test(s)
}

function stripLeadingSiteTags(value) {
    var s = str(value).trim()
    var changed = true
    while (changed) {
        changed = false
        var m = s.match(/^\[([^\]]+)\]\s*/)
        if (!m)
            break
        var inner = m[1]
        if (isNoiseSegment(inner) || isVersionSegment(inner)) {
            s = s.substring(m[0].length)
            changed = true
        }
    }
    return s
}

function cleanText(value, removeVersions) {
    var s = stripLeadingSiteTags(value)
    if (!s)
        return ""
    var prev = ""
    while (prev !== s) {
        prev = s
        s = s.replace(/\(([^()]*)\)|\[([^\[\]]*)\]/g, function(all, a, b) {
            var inner = a !== undefined ? a : b
            if (isNoiseSegment(inner) || isFeatSegment(inner)
                    || (removeVersions && isVersionSegment(inner)))
                return " "
            return all
        })
    }
    s = s.replace(/\s+(?:feat(?:uring)?|ft)\.?\s+.*$/i, " ")
    var parts = s.split(/\s+[-–—]\s+/)
    while (parts.length > 1) {
        var last = parts[parts.length - 1]
        if (isNoiseSegment(last) || isFeatSegment(last)
                || (removeVersions && isVersionSegment(last)))
            parts.pop()
        else
            break
    }
    s = parts.join(" - ")
    s = s.replace(/\s+(?:official\s+(?:audio|video)|lyric\s+video|visuali[sz]er|remaster(?:ed)?(?:\s+\d{4})?)\s*$/i, " ")
    s = s.replace(/\s+/g, " ").trim()
    s = s.replace(/^[\s\-–—]+|[\s\-–—]+$/g, "")
    return s
}

function cleanTitle(value) {
    return cleanText(value, false)
}

function baseTitle(value) {
    return cleanText(value, true)
}

function cleanArtist(value) {
    return stripLeadingSiteTags(value).replace(/\s+/g, " ").trim()
}

function mainArtist(value) {
    var s = cleanArtist(value)
    if (!s)
        return ""
    var parts = s.split(/\s*(?:;|\bfeat\.?\b|\bft\.?\b|\bfeaturing\b)\s*/i)
    for (var i = 0; i < parts.length; ++i) {
        var p = parts[i].trim()
        if (p.length > 0)
            return p
    }
    return s
}

function albumClean(value) {
    return cleanText(value, false)
}

function isVersionKeyword(n) {
    return /\b(remix|mix|edit|live|acoustic|instrumental|karaoke|cover|slowed|reverb|sped up|speed up|nightcore|hardstyle|bootleg|mashup|demo|orchestral|piano|version|with)\b/.test(n)
}

function versionKeys(value) {
    var s = stripLeadingSiteTags(str(value))
    var keys = []
    var groupRe = /\(([^()]*)\)|\[([^\[\]]*)\]/g
    var m
    while ((m = groupRe.exec(s)) !== null) {
        var inner = str(m[1] !== undefined ? m[1] : m[2])
        if (isNoiseSegment(inner) || isFeatSegment(inner))
            continue
        var g = normalize(inner)
        if (g && isVersionKeyword(g))
            keys.push(g)
    }
    var parts = s.split(/\s+[-–—]\s+/)
    for (var i = 1; i < parts.length; ++i) {
        var seg = parts[i].trim()
        if (!seg || isNoiseSegment(seg) || isFeatSegment(seg))
            continue
        var d = normalize(seg)
        if (d && isVersionKeyword(d))
            keys.push(d)
    }
    keys.sort()
    var out = []
    for (var k = 0; k < keys.length; ++k) {
        if (out.indexOf(keys[k]) < 0)
            out.push(keys[k])
    }
    return out
}

function sameVersion(a, b) {
    if (a.length !== b.length)
        return false
    for (var i = 0; i < a.length; ++i) {
        if (a[i] !== b[i])
            return false
    }
    return true
}

function titleScore(trackTitle, candTitle) {
    var tClean = normalize(cleanTitle(trackTitle))
    var tBase = normalize(baseTitle(trackTitle))
    var cClean = normalize(cleanTitle(candTitle))
    var cBase = normalize(baseTitle(candTitle))
    if (!tClean || !cClean)
        return 0
    if (tClean === cClean)
        return 1
    if (tBase && cBase && tBase === cBase)
        return 0.93
    var s = similarity(tClean, cClean)
    if (tBase && cBase)
        s = Math.max(s, similarity(tBase, cBase) * 0.92)
    return Math.min(1, Math.max(0, s))
}

function artistAliases(raw) {
    var cleaned = cleanArtist(raw)
    var withoutGroups = cleaned.replace(/\([^()]*\)|\[[^\[\]]*\]/g, " ").replace(/\s+/g, " ").trim()
    var groups = []
    var groupRe = /\(([^()]*)\)|\[([^\[\]]*)\]/g
    var m
    while ((m = groupRe.exec(cleaned)) !== null) {
        var inner = str(m[1] !== undefined ? m[1] : m[2]).trim()
        if (inner.length > 0 && !isVersionSegment(inner) && !isFeatSegment(inner))
            groups.push(inner)
    }
    var candidates = []
    var raws = [cleaned, withoutGroups, mainArtist(cleaned), mainArtist(withoutGroups)]
    for (var g = 0; g < groups.length; ++g)
        raws.push(groups[g])
    for (var i = 0; i < raws.length; ++i) {
        var alias = normalize(raws[i])
        if (!alias)
            continue
        if (candidates.indexOf(alias) < 0)
            candidates.push(alias)
        var bare = alias.replace(/^the\s+/, "")
        if (bare !== alias && bare.length > 0 && candidates.indexOf(bare) < 0)
            candidates.push(bare)
    }
    return candidates
}

function artistSimilarity(a, b) {
    var na = normalize(a)
    var nb = normalize(b)
    if (!na || !nb)
        return 0
    if (na === nb)
        return 1
    var ta = na.split(" ")
    var tb = nb.split(" ")
    var counts = {}
    for (var i = 0; i < ta.length; ++i)
        counts[ta[i]] = (counts[ta[i]] || 0) + 1
    var inter = 0
    for (var j = 0; j < tb.length; ++j) {
        if (counts[tb[j]] && counts[tb[j]] > 0) {
            inter++
            counts[tb[j]]--
        }
    }
    var dice = (2 * inter) / (ta.length + tb.length)
    if (ta.length !== tb.length)
        return Math.min(1, dice * 0.8)
    var ba = bigrams(na.replace(/ /g, ""))
    var bb = bigrams(nb.replace(/ /g, ""))
    var ka = Object.keys(ba)
    var kb = Object.keys(bb)
    var bdice = 0
    if (ka.length > 0 && kb.length > 0) {
        var common = 0
        for (var k = 0; k < ka.length; ++k) {
            if (bb[ka[k]])
                common += Math.min(ba[ka[k]], bb[ka[k]])
        }
        bdice = (2 * common) / (ka.length + kb.length)
    }
    return Math.min(1, Math.max(dice, bdice * 0.9))
}

function artistScore(trackArtist, candArtist) {
    var ta = artistAliases(trackArtist)
    var ca = artistAliases(candArtist)
    if (ca.length === 0)
        return { known: false, score: 0 }
    if (ta.length === 0)
        return { known: true, score: 0 }
    var best = 0
    for (var i = 0; i < ta.length; ++i) {
        for (var j = 0; j < ca.length; ++j)
            best = Math.max(best, artistSimilarity(ta[i], ca[j]))
    }
    return { known: true, score: Math.min(1, best) }
}

function durationScore(trackDuration, candDuration) {
    var td = Number(trackDuration)
    var cd = Number(candDuration)
    if (!isFinite(td) || td <= 0 || !isFinite(cd) || cd <= 0)
        return { known: false, score: 0, diff: -1 }
    var diff = Math.abs(td - cd)
    var score = 0
    if (diff <= 1.5) score = 1
    else if (diff <= 3) score = 0.9
    else if (diff <= 6) score = 0.65
    else if (diff <= 12) score = 0.35
    else if (diff <= 25) score = 0.15
    return { known: true, score: score, diff: diff }
}

function albumScore(trackAlbum, candAlbum) {
    var ta = normalize(albumClean(trackAlbum))
    var ca = normalize(albumClean(candAlbum))
    if (!ta || !ca)
        return { known: false, score: 0 }
    return { known: true, score: similarity(ta, ca) }
}

function scoreCandidate(track, cand) {
    var versionCompatible = sameVersion(versionKeys(track.title), versionKeys(cand.title))
    var ts = titleScore(track.title, cand.title)
    var as = artistScore(track.artist, cand.artist)
    var ds = durationScore(track.duration, cand.duration)
    var als = albumScore(track.album, cand.album)
    var trackArtistKnown = artistAliases(track.artist).length > 0
    var candArtistKnown = artistAliases(cand.artist).length > 0

    var base
    if (!trackArtistKnown)
        base = ts * 0.82
    else
        base = ts * 0.62 + as.score * 0.38
    var score = base
    if (ds.known)
        score = base * 0.86 + ds.score * 0.14
    if (als.known && als.score > 0.8)
        score += 0.02

    if (!candArtistKnown) {
        if (ts >= 0.98 && ds.known && ds.diff <= 2.5)
            score = Math.max(score, 0.82)
        else
            score = Math.min(score, 0.55)
    }

    if (trackArtistKnown && candArtistKnown && as.score < ARTIST_CONFLICT_MAX)
        score = Math.min(score, 0.55)

    if (ts >= 0.98 && ds.known && ds.diff <= 2.5
            && (!trackArtistKnown || !candArtistKnown || as.score >= ARTIST_ACCEPT_MIN))
        score = Math.max(score, 0.82)

    if (!versionCompatible)
        score = Math.min(score, 0.5)

    score = Math.min(1, Math.max(0, score))
    var accepted = score >= MATCH_THRESHOLD
            && ts >= TITLE_MIN
            && versionCompatible
            && !(trackArtistKnown && candArtistKnown && as.score < ARTIST_CONFLICT_MAX)

    return {
        accepted: accepted,
        score: Math.round(score * 10000) / 10000,
        titleScore: Math.round(ts * 10000) / 10000,
        artistScore: Math.round(as.score * 10000) / 10000,
        durationScore: Math.round(ds.score * 10000) / 10000,
        durationDiff: ds.diff,
        artistKnown: as.known,
        versionCompatible: versionCompatible,
        candidateTitle: cand.title,
        candidateArtist: cand.artist,
        candidateAlbum: cand.album,
        quality: cand.quality || "plain"
    }
}

function rankCandidates(track, candidates) {
    var out = []
    if (!candidates || !candidates.length)
        return out
    for (var i = 0; i < candidates.length; ++i) {
        var cand = candidates[i]
        if (!cand)
            continue
        var hasSynced = str(cand.syncedLyrics).trim().length > 0
        var hasPlain = str(cand.plainLyrics).trim().length > 0
        if (!hasSynced && !hasPlain && cand.instrumental !== true)
            continue
        var s = scoreCandidate(track, cand)
        if (!s.accepted)
            continue
        cand.match = s
        cand.matchScore = s.score
        cand.rankScore = s.score + (hasSynced ? 0.025 : 0)
        out.push(cand)
    }
    out.sort(function(a, b) {
        if (b.rankScore !== a.rankScore)
            return b.rankScore - a.rankScore
        return b.matchScore - a.matchScore
    })
    return out
}

function selectBest(track, candidates) {
    var ranked = rankCandidates(track, candidates)
    return ranked.length > 0 ? ranked[0] : null
}

function queryPlan(track) {
    var title = str(track && track.title).trim()
    var artist = str(track && track.artist).trim()
    var cleanT = cleanTitle(title) || title
    var baseT = baseTitle(title) || cleanT
    var mainA = mainArtist(artist) || artist
    return {
        cleanTitle: cleanT,
        baseTitle: baseT,
        mainArtist: mainA,
        cleanArtist: cleanArtist(artist) || artist,
        titleOnly: title
    }
}
