// TapTap H5 Platform Services Bridge for Godot 4 (Cloud Save + Leaderboard + Achievements)
// Safely degrades to no-op outside the TapTap container.
(function () {
  "use strict";

  var tap = globalThis.tap;
  var THROTTLE_MS = 62000;
  var ARCHIVE_NAME = "main_save";
  var SAVE_FILE_NAME = "neon_save.json";

  var _fs = null;
  var _cloud = null;
  var _lb = null;
  var _ach = null;

  var _archiveUUID = "";
  var _pullState = "IDLE"; // IDLE | LOADING | READY | EMPTY | ERROR
  var _pulledJson = "";
  var _pushInFlight = false;
  var _lastPushAt = 0;
  var _pendingPush = null;
  var _pushTimer = null;
  var _unlockedSession = {};

  function getTap() {
    if (!tap && globalThis.tap) tap = globalThis.tap;
    return tap || null;
  }

  function getCloud() {
    var t = getTap();
    if (!t || typeof t.getCloudSaveManager !== "function") return null;
    if (!_cloud) _cloud = t.getCloudSaveManager();
    return _cloud;
  }

  function getFs() {
    var t = getTap();
    if (!t || typeof t.getFileSystemManager !== "function") return null;
    if (!_fs) _fs = t.getFileSystemManager();
    return _fs;
  }

  function getLb() {
    var t = getTap();
    if (!t || typeof t.getLeaderboardManager !== "function") return null;
    if (!_lb) _lb = t.getLeaderboardManager();
    return _lb;
  }

  function getAch() {
    var t = getTap();
    if (!t || typeof t.createAchievementManager !== "function") return null;
    if (!_ach) _ach = t.createAchievementManager({ toastEnable: true });
    return _ach;
  }

  function getTempPath() {
    var t = getTap();
    var base = t && t.env && t.env.USER_DATA_PATH ? String(t.env.USER_DATA_PATH) : "";
    return base ? base.replace(/\/+$/, "") + "/" + SAVE_FILE_NAME : "";
  }

  function parseArchiveList(res) {
    if (!res) return [];
    if (Array.isArray(res)) return res;
    if (Array.isArray(res.saves)) return res.saves;
    if (Array.isArray(res.list)) return res.list;
    if (Array.isArray(res.archives)) return res.archives;
    return [];
  }

  function pullCloudSave() {
    var cloud = getCloud();
    var fs = getFs();
    var targetPath = getTempPath();
    if (!cloud || !fs || !targetPath || _pullState === "LOADING") return false;
    _pullState = "LOADING";
    _pulledJson = "";
    try {
      cloud.getArchiveList({
        success: function (res) {
          var list = parseArchiveList(res);
          if (!list.length) {
            _pullState = "EMPTY";
            return;
          }
          var latest = list[0];
          var uuid = latest.uuid || latest.archiveUUID || latest.archiveUuid || "";
          var fileId = latest.fileId || latest.archiveFileId || "";
          if (uuid) _archiveUUID = String(uuid);
          if (!uuid) {
            _pullState = "EMPTY";
            return;
          }
          cloud.getArchiveData({
            archiveUUID: String(uuid),
            archiveFileId: String(fileId || ""),
            targetFilePath: targetPath,
            success: function (dlRes) {
              var readPath = (dlRes && dlRes.filePath) || targetPath;
              try {
                fs.readFile({
                  filePath: readPath,
                  encoding: "utf8",
                  success: function (f) {
                    var txt = f && typeof f.data === "string" ? f.data : "";
                    if (txt.trim().startsWith("{")) {
                      _pulledJson = txt;
                      _pullState = "READY";
                    } else {
                      _pullState = "EMPTY";
                    }
                  },
                  fail: function () {
                    _pullState = "ERROR";
                  }
                });
              } catch (e) {
                _pullState = "ERROR";
              }
            },
            fail: function () {
              _pullState = "ERROR";
            }
          });
        },
        fail: function () {
          _pullState = "ERROR";
        }
      });
      return true;
    } catch (e) {
      _pullState = "ERROR";
      return false;
    }
  }

  function consumePulledSave() {
    if (_pullState === "READY") {
      var out = _pulledJson;
      _pulledJson = "";
      _pullState = "IDLE";
      return out;
    }
    if (_pullState === "EMPTY" || _pullState === "ERROR") {
      var st = _pullState;
      _pullState = "IDLE";
      return st;
    }
    return "";
  }

  function flushPush() {
    if (_pushInFlight || !_pendingPush) return;
    var cloud = getCloud();
    var fs = getFs();
    var targetPath = getTempPath();
    if (!cloud || !fs || !targetPath) {
      _pendingPush = null;
      return;
    }
    var now = Date.now();
    var wait = THROTTLE_MS - (now - _lastPushAt);
    if (_lastPushAt > 0 && wait > 0) {
      if (!_pushTimer) {
        _pushTimer = setTimeout(function () {
          _pushTimer = null;
          flushPush();
        }, wait);
      }
      return;
    }
    var payload = _pendingPush;
    _pendingPush = null;
    _pushInFlight = true;
    try {
      fs.writeFile({
        filePath: targetPath,
        data: payload.jsonStr,
        encoding: "utf8",
        success: function () {
          var meta = {
            name: ARCHIVE_NAME,
            summary: payload.summary || "霓虹双星：破界主进度存档",
            playtime: 0
          };
          var done = function (res) {
            if (res && (res.uuid || res.archiveUUID || res.archiveUuid)) {
              _archiveUUID = String(res.uuid || res.archiveUUID || res.archiveUuid);
            }
            _lastPushAt = Date.now();
            _pushInFlight = false;
            if (_pendingPush) flushPush();
          };
          var failed = function () {
            _lastPushAt = Date.now();
            _pushInFlight = false;
          };
          var opts = {
            archiveMetaData: meta,
            archiveFilePath: targetPath,
            success: done,
            fail: failed
          };
          if (_archiveUUID) {
            opts.archiveUUID = _archiveUUID;
            cloud.updateArchive(opts);
          } else {
            cloud.createArchive(opts);
          }
        },
        fail: function () {
          _lastPushAt = Date.now();
          _pushInFlight = false;
        }
      });
    } catch (e) {
      _pushInFlight = false;
    }
  }

  function pushCloudSave(jsonStr, summaryStr) {
    if (!getCloud()) return false;
    _pendingPush = { jsonStr: String(jsonStr || ""), summary: String(summaryStr || "") };
    flushPush();
    return true;
  }

  function submitScore(leaderboardId, scoreInt) {
    var lb = getLb();
    if (!lb || !leaderboardId) return false;
    var val = Math.max(0, Math.trunc(Number(scoreInt) || 0));
    try {
      lb.submitScores({
        scores: [{ leaderboardId: String(leaderboardId), score: val }],
        callback: {
          onSuccess: function () {},
          onFailure: function () {}
        }
      });
      return true;
    } catch (e) {
      return false;
    }
  }

  function openLeaderboard(leaderboardId) {
    var lb = getLb();
    if (!lb || !leaderboardId) return false;
    try {
      lb.openLeaderboard({
        leaderboardId: String(leaderboardId),
        collection: "public",
        callback: {
          onSuccess: function () {},
          onFailure: function () {}
        }
      });
      return true;
    } catch (e) {
      return false;
    }
  }

  function unlockAchievement(displayId) {
    var ach = getAch();
    var id = String(displayId || "");
    if (!ach || !id || _unlockedSession[id]) return false;
    _unlockedSession[id] = true;
    try {
      ach.unlockAchievement({
        achievementId: id
      });
      return true;
    } catch (e) {
      delete _unlockedSession[id];
      return false;
    }
  }

  function showAchievements() {
    var ach = getAch();
    if (!ach) return false;
    try {
      ach.showAchievements();
      return true;
    } catch (e) {
      return false;
    }
  }

  globalThis.NeonTapBridge = Object.freeze({
    isAvailable: function () { return !!getTap(); },
    hasCloudSave: function () { return !!getCloud(); },
    hasLeaderboard: function () { return !!getLb(); },
    hasAchievements: function () { return !!getAch(); },
    pullCloudSave: pullCloudSave,
    consumePulledSave: consumePulledSave,
    pushCloudSave: pushCloudSave,
    submitScore: submitScore,
    openLeaderboard: openLeaderboard,
    unlockAchievement: unlockAchievement,
    showAchievements: showAchievements
  });
})();
