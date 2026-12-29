pragma ComponentBehavior: Bound
import QtCore
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland

ShellRoot {
    id: root
    property var outputLayout: []
    property var pendingTransfer: null
    property var dragGhost: null
    readonly property var selectedScreen: {
        if (saved.screenName) {
            for (let i = 0; i < Quickshell.screens.length; i++) {
                if (Quickshell.screens[i].name === saved.screenName)
                    return Quickshell.screens[i];
            }
        }
        return Quickshell.screens[0] ?? null;
    }

    function screenByName(name: string): var {
        for (let i = 0; i < Quickshell.screens.length; i++) {
            if (Quickshell.screens[i].name === name)
                return Quickshell.screens[i];
        }
        return null;
    }

    function findScreenAt(currentName: string, centerX: real, centerY: real, cw: real, ch: real): var {
        const rects = layoutRects();
        if (rects.length < 2)
            return null;
        let cur = null;
        for (let i = 0; i < rects.length; i++) {
            if (rects[i].name === currentName) {
                cur = rects[i];
                break;
            }
        }
        if (!cur)
            return null;
        const gx = cur.x + centerX;
        const gy = cur.y + centerY;
        for (let i = 0; i < rects.length; i++) {
            const r = rects[i];
            if (gx >= r.x && gx <= r.x + r.width && gy >= r.y && gy <= r.y + r.height) {
                if (r.name === cur.name)
                    return null;
                return {
                    name: r.name,
                    width: r.width,
                    height: r.height,
                    localX: Math.max(12, Math.min(r.width - cw - 12, gx - r.x - cw / 2)),
                    localY: Math.max(0, Math.min(r.height - ch - 12, gy - r.y - ch / 2))
                };
            }
        }
        return null;
    }

    function layoutRects(): var {
        if (outputLayout.length >= 2) {
            const names = {};
            for (let i = 0; i < Quickshell.screens.length; i++)
                names[Quickshell.screens[i].name] = true;
            const live = outputLayout.filter(o => !!names[o.name]);
            if (live.length >= 2)
                return live;
        }
        const fallback = [];
        let cursorX = 0;
        for (let i = 0; i < Quickshell.screens.length; i++) {
            const s = Quickshell.screens[i];
            fallback.push({ name: s.name, x: cursorX, y: 0, width: s.width, height: s.height });
            cursorX += s.width;
        }
        return fallback;
    }

    function findNeighbor(currentName: string, side: string, centerX: real, centerY: real, cw: real, ch: real): var {
        const rects = layoutRects();
        if (rects.length < 2)
            return null;
        let cur = null;
        for (let i = 0; i < rects.length; i++) {
            if (rects[i].name === currentName) {
                cur = rects[i];
                break;
            }
        }
        if (!cur)
            return null;
        const gx = cur.x + centerX;
        const gy = cur.y + centerY;
        const tol = 24;
        for (let i = 0; i < rects.length; i++) {
            const r = rects[i];
            if (r.name === cur.name)
                continue;
            const overlapsY = gy >= r.y - 32 && gy <= r.y + r.height + 32;
            const overlapsX = gx >= r.x - 32 && gx <= r.x + r.width + 32;
            if (side === "right" && Math.abs(r.x - (cur.x + cur.width)) <= tol && overlapsY) {
                return {
                    name: r.name,
                    width: r.width,
                    height: r.height,
                    localX: 28,
                    localY: Math.max(0, Math.min(r.height - ch - 12, gy - r.y - ch / 2))
                };
            }
            if (side === "left" && Math.abs((r.x + r.width) - cur.x) <= tol && overlapsY) {
                return {
                    name: r.name,
                    width: r.width,
                    height: r.height,
                    localX: Math.max(12, r.width - cw - 28),
                    localY: Math.max(0, Math.min(r.height - ch - 12, gy - r.y - ch / 2))
                };
            }
            if (side === "bottom" && Math.abs(r.y - (cur.y + cur.height)) <= tol && overlapsX) {
                return {
                    name: r.name,
                    width: r.width,
                    height: r.height,
                    localX: Math.max(12, Math.min(r.width - cw - 12, gx - r.x - cw / 2)),
                    localY: 28
                };
            }
            if (side === "top" && Math.abs((r.y + r.height) - cur.y) <= tol && overlapsX) {
                return {
                    name: r.name,
                    width: r.width,
                    height: r.height,
                    localX: Math.max(12, Math.min(r.width - cw - 12, gx - r.x - cw / 2)),
                    localY: Math.max(0, r.height - ch - 28)
                };
            }
        }
        return null;
    }

    Settings {
        id: saved
        location: "file://" + Quickshell.stateDir + "/position.ini"
        property string edge: "bottom"
        property real position: 0.86
        property real horizontalPosition: -1
        property real verticalPosition: -1
        property bool muted: false
        property bool roam: true
        property real crabScale: 1.0
        property string language: "en"
        property string screenName: ""
        property int bestCombo: 0
        property int bestStars: 0
        property int bestJuggle: 0
        property int bestDino: 0
        property int bestFlap: 0
        property int bestOsu: 0
        property int bestMania: 0
        property string selectedSongId: ""
        property int customBpm: 128
        property string difficulty: "easy"
        property string songLength: "short"
    }

    PanelWindow {
        id: panel
        screen: root.selectedScreen
        onScreenChanged: {
            const pending = root.pendingTransfer;
            if (pending && panel.screen && pending.targetName === panel.screen.name) {
                root.pendingTransfer = null;
                crab.roaming = false;
                crab.moving = false;
                crab.dragged = !pending.flying;
                crab.dragX = pending.localX;
                crab.dragY = pending.localY;
                const nextWidth = pending.width || desk.width;
                const nextHeight = pending.height || desk.height;
                const maxW = Math.max(1, (nextWidth - crab.width - 12) - desk.leftLimit);
                const maxH = Math.max(1, (nextHeight - crab.height - 12) - desk.topLimit);
                saved.horizontalPosition = Math.max(0, Math.min(1, (pending.localX - desk.leftLimit) / maxW));
                saved.verticalPosition = Math.max(0, Math.min(1, (pending.localY - desk.topLimit) / maxH));
                if (pending.flying) {
                    crab.speedX = pending.vx;
                    crab.speedY = pending.vy;
                    crab.facingRight = pending.vx >= 0;
                    crab.flightTime = Date.now();
                    crab.transferGuardUntil = Date.now() + 110;
                    crab.flying = true;
                    crab.walking = true;
                } else {
                    crab.flying = false;
                    crab.walking = false;
                    crab.impact = 0;
                    crab.tilt = 0;
                    crab.clearReactions();
                    crab.verticalImpact = true;
                    hopAnim.restart();
                }
                return;
            }
            root.pendingTransfer = null;
            crab.roaming = false;
            crab.moving = false;
            crab.flying = false;
            crab.walking = false;
            crab.transferDragLock = false;
            crab.impact = 0;
            crab.tilt = 0;
            if (desk.gameMode !== "")
                desk.stopGame();
        }
        color: "transparent"
        anchors { top: true; bottom: true; left: true; right: true }
        exclusionMode: ExclusionMode.Ignore
        WlrLayershell.namespace: "desktop-crab"
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.keyboardFocus: desk.gameMode !== "" ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

        mask: Region {
            Region {
                width: (inbox.visible || desk.gameMode === "dino" || desk.gameMode === "flap"
                    || desk.gameMode === "osu" || desk.gameMode === "mania") ? desk.width : 0
                height: (inbox.visible || desk.gameMode === "dino" || desk.gameMode === "flap"
                    || desk.gameMode === "osu" || desk.gameMode === "mania") ? desk.height : 0
            }
            Region {
                x: Math.round(crab.x + 5)
                y: Math.round(crab.y + 8)
                width: crab.width - 10
                height: crab.height - 11
                radius: 10
            }
            Region {
                x: Math.round(banner.x)
                y: Math.round(banner.y)
                width: banner.visible ? banner.width : 0
                height: banner.visible ? banner.height : 0
                radius: 12
            }
            Region {
                x: Math.round(gameHud.x)
                y: Math.round(gameHud.y)
                width: gameHud.visible ? gameHud.width : 0
                height: gameHud.visible ? gameHud.height : 0
                radius: 10
            }
        }

            Item {
                id: desk
                anchors.fill: parent
                focus: desk.gameMode !== ""
                Keys.onPressed: event => {
                    if (desk.gameMode === "")
                        return;
                    if (event.key === Qt.Key_Escape) {
                        desk.stopGame();
                        event.accepted = true;
                        return;
                    }
                    if (desk.gameMode === "dino" || desk.gameMode === "flap") {
                        if (event.isAutoRepeat)
                            return;
                        if (event.key === Qt.Key_Space || event.key === Qt.Key_Up
                            || event.key === Qt.Key_W || event.text.toLowerCase() === "ц"
                            || event.nativeScanCode === 25 || event.nativeScanCode === 65) {
                            desk.dinoJumpHeld = true;
                            desk.gameAction();
                            event.accepted = true;
                        }
                    } else if (desk.gameMode === "mania") {
                        if (event.isAutoRepeat)
                            return;
                        const ch = event.text.toLowerCase();
                        const sc = event.nativeScanCode;
                        if (event.key === Qt.Key_D || event.key === Qt.Key_Left || ch === "d" || ch === "в" || sc === 40) {
                            desk.hitManiaLane(0);
                            event.accepted = true;
                        } else if (event.key === Qt.Key_F || event.key === Qt.Key_Down || ch === "f" || ch === "а" || sc === 41) {
                            desk.hitManiaLane(1);
                            event.accepted = true;
                        } else if (event.key === Qt.Key_J || event.key === Qt.Key_Up || ch === "j" || ch === "о" || sc === 44) {
                            desk.hitManiaLane(2);
                            event.accepted = true;
                        } else if (event.key === Qt.Key_K || event.key === Qt.Key_Right || ch === "k" || ch === "л" || sc === 45) {
                            desk.hitManiaLane(3);
                            event.accepted = true;
                        }
                    }
                }
            Keys.onReleased: event => {
                if (desk.gameMode === "dino" && !event.isAutoRepeat) {
                    if (event.key === Qt.Key_Space || event.key === Qt.Key_Up || event.key === Qt.Key_W) {
                        desk.releaseDinoJump();
                        event.accepted = true;
                    }
                }
            }
            readonly property real leftLimit: 12
            readonly property real topLimit: 0
            readonly property real rightLimit: Math.max(leftLimit, width - crab.width - 12)
            readonly property real bottomLimit: Math.max(topLimit, height - crab.height - 12)
            readonly property real position: Math.max(0, Math.min(1, saved.position))
            readonly property real dockX: leftLimit + (rightLimit - leftLimit) * (
                saved.horizontalPosition >= 0 ? Math.min(1, saved.horizontalPosition)
                    : saved.edge === "left" ? 0 : saved.edge === "right" ? 1 : position)
            readonly property real dockY: topLimit + (bottomLimit - topLimit) * (
                saved.verticalPosition >= 0 ? Math.min(1, saved.verticalPosition)
                    : saved.edge === "top" ? 0 : saved.edge === "bottom" ? 1 : position)
            property bool agentWorking: false
            property string noticeTitle: ""
            property string noticeBody: ""
            property var waitingThreads: []
            property bool waitingInitialized: false
            property int prevWaitingCount: 0
            property var activeThreads: []
            readonly property var languages: ["en", "ru", "es", "de", "ja"]
            readonly property var strings: ({
                en: {
                    waitingGroup: "Needs attention",
                    activeGroup: "Running",
                    needsReply: "Reply needed",
                    needsApproval: "Approval needed",
                    noThreads: "No active threads right now",
                    untitled: "Untitled thread",
                    openT3: "Open T3 Code",
                    settings: "Settings",
                    notifications: "Notifications",
                    roaming: "Roaming",
                    size: "Size",
                    sizeSmall: "Small",
                    sizeMedium: "Normal",
                    sizeLarge: "Large",
                    display: "Display",
                    language: "Language",
                    on: "On",
                    off: "Off",
                    starsGame: "Stars",
                    juggleGame: "Juggle",
                    dinoGame: "Dino",
                    flapGame: "Flap",
                    osuGame: "osu!",
                    maniaGame: "Mania",
                    play: "Play",
                    best: "Best",
                    newBest: "New best!",
                    done: "Done",
                    songsFolder: "Add songs",
                    difficulty: "Difficulty",
                    diffEasy: "Easy",
                    diffNormal: "Normal",
                    diffHard: "Hard",
                    noSongs: "No tracks yet",
                    songPart: "Part (45s)",
                    songFull: "Full"
                },
                ru: {
                    waitingGroup: "Ждут внимания",
                    activeGroup: "В работе",
                    needsReply: "Нужен ответ",
                    needsApproval: "Нужно подтверждение",
                    noThreads: "Сейчас нет активных тредов",
                    untitled: "Тред без названия",
                    openT3: "Открыть T3 Code",
                    settings: "Настройки",
                    notifications: "Уведомления",
                    roaming: "Прогулки",
                    size: "Размер",
                    sizeSmall: "Мелкий",
                    sizeMedium: "Обычный",
                    sizeLarge: "Крупный",
                    display: "Дисплей",
                    language: "Язык",
                    on: "Вкл",
                    off: "Выкл",
                    starsGame: "Звёзды",
                    juggleGame: "Жонглир.",
                    dinoGame: "Дино",
                    flapGame: "Полёт",
                    osuGame: "osu!",
                    maniaGame: "Мания",
                    play: "Поиграть",
                    best: "Рекорд",
                    newBest: "Новый рекорд!",
                    done: "Конец",
                    songsFolder: "Свои треки",
                    difficulty: "Сложность",
                    diffEasy: "Лёгкий",
                    diffNormal: "Обычный",
                    diffHard: "Сложный",
                    noSongs: "Пока нет треков",
                    songPart: "Часть (45с)",
                    songFull: "Весь"
                },
                es: {
                    waitingGroup: "Requiere atención",
                    activeGroup: "En curso",
                    needsReply: "Requiere respuesta",
                    needsApproval: "Requiere aprobación",
                    noThreads: "No hay hilos activos ahora",
                    untitled: "Hilo sin título",
                    openT3: "Abrir T3 Code",
                    settings: "Ajustes",
                    notifications: "Notificaciones",
                    roaming: "Paseos",
                    size: "Tamaño",
                    sizeSmall: "Pequeño",
                    sizeMedium: "Normal",
                    sizeLarge: "Grande",
                    display: "Pantalla",
                    language: "Idioma",
                    on: "Sí",
                    off: "No",
                    starsGame: "Estrellas",
                    juggleGame: "Malabares",
                    dinoGame: "Dino",
                    flapGame: "Vuelo",
                    osuGame: "osu!",
                    maniaGame: "Mania",
                    play: "Jugar",
                    best: "Récord",
                    newBest: "¡Nuevo récord!",
                    done: "Fin",
                    songsFolder: "Tus temas",
                    difficulty: "Dificultad",
                    diffEasy: "Fácil",
                    diffNormal: "Normal",
                    diffHard: "Difícil",
                    noSongs: "Sin pistas aún",
                    songPart: "Parte (45s)",
                    songFull: "Todo"
                },
                de: {
                    waitingGroup: "Wartet auf dich",
                    activeGroup: "Läuft",
                    needsReply: "Antwort nötig",
                    needsApproval: "Freigabe nötig",
                    noThreads: "Gerade keine aktiven Threads",
                    untitled: "Unbenannter Thread",
                    openT3: "T3 Code öffnen",
                    settings: "Einstellungen",
                    notifications: "Mitteilungen",
                    roaming: "Herumlaufen",
                    size: "Größe",
                    sizeSmall: "Klein",
                    sizeMedium: "Normal",
                    sizeLarge: "Groß",
                    display: "Bildschirm",
                    language: "Sprache",
                    on: "An",
                    off: "Aus",
                    starsGame: "Sterne",
                    juggleGame: "Jonglieren",
                    dinoGame: "Dino",
                    flapGame: "Fliegen",
                    osuGame: "osu!",
                    maniaGame: "Mania",
                    play: "Spielen",
                    best: "Rekord",
                    newBest: "Neuer Rekord!",
                    done: "Ende",
                    songsFolder: "Eigene Songs",
                    difficulty: "Schwierigkeit",
                    diffEasy: "Leicht",
                    diffNormal: "Normal",
                    diffHard: "Schwer",
                    noSongs: "Keine Songs",
                    songPart: "Teil (45s)",
                    songFull: "Ganz"
                },
                ja: {
                    waitingGroup: "要確認",
                    activeGroup: "実行中",
                    needsReply: "返信が必要",
                    needsApproval: "承認が必要",
                    noThreads: "アクティブなスレッドはありません",
                    untitled: "無題のスレッド",
                    openT3: "T3 Codeを開く",
                    settings: "設定",
                    notifications: "通知",
                    roaming: "お散歩",
                    size: "サイズ",
                    sizeSmall: "小",
                    sizeMedium: "中",
                    sizeLarge: "大",
                    display: "ディスプレイ",
                    language: "言語",
                    on: "オン",
                    off: "オフ",
                    starsGame: "スター",
                    juggleGame: "ジャグル",
                    dinoGame: "ディノ",
                    flapGame: "フラップ",
                    osuGame: "osu!",
                    maniaGame: "マニア",
                    play: "あそぶ",
                    best: "ベスト",
                    newBest: "新記録!",
                    done: "終了",
                    songsFolder: "曲を追加",
                    difficulty: "難易度",
                    diffEasy: "かんたん",
                    diffNormal: "ふつう",
                    diffHard: "むずかしい",
                    noSongs: "曲がありません",
                    songPart: "一部 (45秒)",
                    songFull: "フル"
                }
            })
            readonly property var t: strings[saved.language] ?? strings.en
            readonly property var threadRows: waitingThreads.map(thread => ({
                threadId: thread.threadId,
                title: thread.title,
                group: t.waitingGroup,
                detail: thread.needsReply ? t.needsReply : t.needsApproval
            })).concat(activeThreads.map(thread => ({
                threadId: thread.threadId,
                title: thread.title,
                group: t.activeGroup,
                detail: ""
            })))
            property var themeColors: ({})
            readonly property color popupSurface: themeColors.surfaceOverlay ?? "#3a342d"
            readonly property color popupBorder: themeColors.border ?? "#51483b"
            readonly property color popupText: themeColors.text ?? "#dfd1b6"
            readonly property color popupMuted: themeColors.textMuted ?? "#aa9b83"
            readonly property color popupAccent: themeColors.accent ?? "#b5ad75"

            Process {
                id: bridge
                command: ["python3", Quickshell.shellPath("t3_activity.py")]
                running: true
                stdout: SplitParser {
                    onRead: line => {
                        if (!line.trim())
                            return;
                        let event;
                        try {
                            event = JSON.parse(line);
                        } catch (_err) {
                            return;
                        }
                        if (event.type === "activity") {
                            desk.activeThreads = event.threads;
                            if (event.working) {
                                finishWork.stop();
                                desk.agentWorking = true;
                            } else if (desk.agentWorking) {
                                finishWork.restart();
                            }
                        } else if (event.type === "waiting") {
                            const nextCount = event.threads.length;
                            desk.waitingThreads = event.threads;
                            if (desk.waitingInitialized && nextCount > desk.prevWaitingCount) {
                                crab.wave = true;
                                endWave.restart();
                            }
                            desk.prevWaitingCount = nextCount;
                            desk.waitingInitialized = true;
                        } else if (event.type === "theme") {
                            desk.themeColors = event.colors;
                        } else if (event.type === "outputs") {
                            root.outputLayout = event.outputs || [];
                        } else if (event.type === "notice") {
                            desk.noticeTitle = event.title || "T3 Code";
                            desk.noticeBody = event.body;
                            if (!saved.muted) {
                                banner.visible = !inbox.visible;
                                if (event.urgent)
                                    hideBanner.stop();
                                else
                                    hideBanner.restart();
                                crab.wave = true;
                                endWave.restart();
                            }
                        }
                    }
                }
                onExited: {
                    desk.agentWorking = false;
                    desk.activeThreads = [];
                    desk.waitingThreads = [];
                    desk.waitingInitialized = false;
                    desk.prevWaitingCount = 0;
                    restartBridge.restart();
                }
            }

            Timer {
                id: restartBridge
                interval: 5000
                onTriggered: bridge.running = true
            }

            Timer {
                id: finishWork
                interval: 2500
                onTriggered: {
                    desk.agentWorking = false;
                    crab.wave = true;
                    endWave.restart();
                }
            }

            Process {
                id: focusT3
                command: [...bridge.command, "focus"]
            }

            Process {
                id: openThread
                property string threadId: ""
                command: [...bridge.command, "open-thread", threadId]
            }

            Timer {
                id: hideBanner
                interval: 11000
                onTriggered: banner.visible = false
            }

            property var songList: []
            readonly property var activeSong: {
                for (let i = 0; i < songList.length; i++) {
                    if (songList[i].id === saved.selectedSongId)
                        return songList[i];
                }
                return songList.length > 0 ? songList[0] : null;
            }
            readonly property int activeBpm: activeSong ? (activeSong.builtin ? activeSong.bpm : saved.customBpm) : 120
            readonly property real dinoGroundY: Math.round(desk.height * 0.56)
            readonly property real dinoFloorY: Math.max(desk.topLimit, dinoGroundY - crab.height)

            Process {
                id: songLoader
                command: ["python3", Quickshell.shellPath("rhythm_songs.py"), "list"]
                running: true
                stdout: SplitParser {
                    onRead: line => {
                        if (!line.trim())
                            return;
                        try {
                            const parsed = JSON.parse(line);
                            if (Array.isArray(parsed))
                                desk.songList = parsed;
                        } catch (_err) {}
                    }
                }
            }

            Process {
                id: openSongsFolder
                command: ["python3", Quickshell.shellPath("rhythm_songs.py"), "open-folder"]
            }

            Process {
                id: songPlayer
                property string audioPath: ""
                command: ["ffplay", "-nodisp", "-autoexit", "-loglevel", "quiet", audioPath]
            }

            function cycleSong(delta: int): void {
                if (!songList.length)
                    return;
                let idx = 0;
                for (let i = 0; i < songList.length; i++) {
                    if (songList[i].id === saved.selectedSongId) {
                        idx = i;
                        break;
                    }
                }
                idx = (idx + delta + songList.length) % songList.length;
                saved.selectedSongId = songList[idx].id;
            }

            function refreshSongs(): void {
                if (!songLoader.running)
                    songLoader.running = true;
            }

            function stopAudio(): void {
                if (songPlayer.running)
                    songPlayer.running = false;
            }

            property var rhythmNotes: [] // [{ id, lane, timeMs, x, y, hit }]
            property int rhythmNextId: 1
            property int rhythmCombo: 0
            property real rhythmStartMs: 0
            property real rhythmElapsedMs: 0
            property real rhythmLastSpawnMs: 0
            property string rhythmJudge: ""
            property int rhythmHits: 0
            property int rhythmMisses: 0
            property int laneFlash0: 0
            property int laneFlash1: 0
            property int laneFlash2: 0
            property int laneFlash3: 0
            property var laneLastHitMs: [0, 0, 0, 0]
            readonly property real maniaArenaW: 312
            readonly property real maniaArenaH: Math.min(540, desk.height - 96)
            readonly property real maniaHitY: maniaArenaH - 68
            readonly property real maniaScrollMs: saved.difficulty === "easy" ? 1850 : saved.difficulty === "hard" ? 960 : 1350
            readonly property real maniaSpawnMs: saved.difficulty === "easy" ? 780 : saved.difficulty === "hard" ? 340 : 520
            readonly property real maniaHitWindow: saved.difficulty === "easy" ? 280 : saved.difficulty === "hard" ? 165 : 210
            readonly property real osuApproachMs: saved.difficulty === "easy" ? 1350 : saved.difficulty === "hard" ? 760 : 1020
            readonly property real osuSpawnMs: saved.difficulty === "easy" ? 1200 : saved.difficulty === "hard" ? 540 : 840
            readonly property real osuHitWindow: saved.difficulty === "easy" ? 450 : saved.difficulty === "hard" ? 260 : 350
            readonly property real osuCircleSize: saved.difficulty === "easy" ? 76 : saved.difficulty === "hard" ? 54 : 64
            readonly property real dinoStartSpeed: saved.difficulty === "easy" ? 270 : saved.difficulty === "hard" ? 440 : 345
            readonly property real dinoMaxSpeed: saved.difficulty === "easy" ? 460 : saved.difficulty === "hard" ? 780 : 620
            readonly property real flapGapSize: saved.difficulty === "easy" ? 235 : saved.difficulty === "hard" ? 150 : 190
            readonly property real flapGravity: saved.difficulty === "easy" ? 780 : saved.difficulty === "hard" ? 1160 : 960
            readonly property real flapBaseSpeed: saved.difficulty === "easy" ? 210 : saved.difficulty === "hard" ? 330 : 265
            readonly property real juggleGravity: saved.difficulty === "easy" ? 680 : saved.difficulty === "hard" ? 1120 : 880

            function laneFlash(lane: int): bool {
                if (lane === 0) return laneFlash0 > 0;
                if (lane === 1) return laneFlash1 > 0;
                if (lane === 2) return laneFlash2 > 0;
                return laneFlash3 > 0;
            }

            function triggerJudge(label: string): void {
                rhythmJudge = label;
                clearJudge.restart();
            }

            Timer {
                id: clearJudge
                interval: 520
                onTriggered: desk.rhythmJudge = ""
            }

            Timer {
                id: clearFlash
                interval: 110
                onTriggered: {
                    desk.laneFlash0 = 0;
                    desk.laneFlash1 = 0;
                    desk.laneFlash2 = 0;
                    desk.laneFlash3 = 0;
                }
            }

            function hitManiaLane(lane: int): void {
                if (gameMode !== "mania")
                    return;
                const wallNow = Date.now();
                const lastMs = laneLastHitMs[lane] || 0;
                if (wallNow - lastMs < 75)
                    return;
                const nextTimes = laneLastHitMs.slice();
                nextTimes[lane] = wallNow;
                laneLastHitMs = nextTimes;
                if (lane === 0) laneFlash0 = 1;
                else if (lane === 1) laneFlash1 = 1;
                else if (lane === 2) laneFlash2 = 1;
                else laneFlash3 = 1;
                clearFlash.restart();
                const nowMs = wallNow - rhythmStartMs;
                let bestIdx = -1;
                let bestDiff = 9999;
                for (let i = 0; i < rhythmNotes.length; i++) {
                    const n = rhythmNotes[i];
                    if (n.lane !== lane || n.hit)
                        continue;
                    const diff = Math.abs(n.timeMs - nowMs);
                    if (diff < bestDiff) {
                        bestDiff = diff;
                        bestIdx = i;
                    }
                }
                if (bestIdx >= 0 && bestDiff <= desk.maniaHitWindow) {
                    const next = rhythmNotes.slice();
                    next.splice(bestIdx, 1);
                    rhythmNotes = next;
                    rhythmHits += 1;
                    rhythmCombo += 1;
                    const pts = bestDiff <= desk.maniaHitWindow * 0.45 ? 300 : 100;
                    gameScore += pts;
                    if (gameScore > saved.bestMania) {
                        saved.bestMania = gameScore;
                        gameNewBest = true;
                    }
                    triggerJudge(pts === 300 ? "300" : "100");
                } else {
                    // Empty-lane press penalizes key spamming
                    rhythmMisses += 1;
                    rhythmCombo = 0;
                    gameScore = Math.max(0, gameScore - 50);
                    triggerJudge("MISS");
                }
            }

            function hitOsuCircle(noteId: int, targetMs: real): void {
                if (gameMode !== "osu")
                    return;
                const nowMs = Date.now() - rhythmStartMs;
                const diff = Math.abs(targetMs - nowMs);
                const next = rhythmNotes.filter(n => n.id !== noteId);
                rhythmNotes = next;
                if (diff <= desk.osuHitWindow) {
                    rhythmHits += 1;
                    rhythmCombo += 1;
                    const pts = diff <= desk.osuHitWindow * 0.48 ? 300 : 100;
                    gameScore += pts;
                    if (gameScore > saved.bestOsu) {
                        saved.bestOsu = gameScore;
                        gameNewBest = true;
                    }
                    triggerJudge(pts === 300 ? "300" : "100");
                } else {
                    rhythmMisses += 1;
                    rhythmCombo = 0;
                    triggerJudge("MISS");
                }
            }

            property string gameMode: "" // "", "stars", "juggle", "dino", "flap", "osu", "mania", "result"
            property string lastGame: ""
            property int gameScore: 0
            property int gameTimeLeft: 20
            property bool gameNewBest: false
            property real starX: 200
            property real starY: 200
            property int starPulse: 0
            property int comboShown: 0
            property bool comboIsBest: false
            property real gameTickTime: 0
            property real dinoX: 120
            property real dinoY: 0
            property real dinoVelY: 0
            property real dinoObsX: 0
            property real dinoObsW: 24
            property real dinoObsH: 40
            property int dinoObsType: 0 // 0=single, 1=double, 2=tall, 3=bird
            property real dinoObsOffsetY: 0
            property bool dinoJumpHeld: false
            property real dinoJumpStartMs: 0
            property real dinoSpeed: 345
            property bool dinoScored: false
            property real flapX: 140
            property real flapY: 240
            property real flapVelY: 0
            property real flapPipeX: 0
            property real flapGapY: 260
            property real flapGapH: 180
            property real flapSpeed: 290
            property bool flapScored: false

            function currentBest(): int {
                const mode = gameMode === "result" ? lastGame : gameMode;
                if (mode === "stars") return saved.bestStars;
                if (mode === "juggle") return saved.bestJuggle;
                if (mode === "dino") return saved.bestDino;
                if (mode === "flap") return saved.bestFlap;
                if (mode === "osu") return saved.bestOsu;
                if (mode === "mania") return saved.bestMania;
                return 0;
            }

            function spawnStar(): void {
                const marginX = 36;
                const minY = Math.max(66, desk.topLimit + 56);
                const maxX = Math.max(marginX + 10, desk.width - marginX);
                const maxY = Math.max(minY + 10, desk.bottomLimit + crab.height / 2 - 24);
                let nx = starX;
                let ny = starY;
                for (let tries = 0; tries < 6; tries++) {
                    nx = marginX + Math.random() * (maxX - marginX);
                    ny = minY + Math.random() * (maxY - minY);
                    if (Math.hypot(nx - (crab.x + crab.width / 2), ny - (crab.y + crab.height / 2)) > 110)
                        break;
                }
                starX = Math.round(nx);
                starY = Math.round(ny);
            }

            function spawnCactus(): void {
                const scale = saved.difficulty === "easy" ? 0.8 : saved.difficulty === "hard" ? 1.15 : 1.0;
                const pick = Math.floor(Math.random() * 4);
                dinoObsType = pick;
                dinoObsX = desk.width + 100 + Math.random() * 170;
                if (pick === 0) {
                    dinoObsW = Math.round(22 * scale);
                    dinoObsH = Math.round(34 * scale);
                    dinoObsOffsetY = 0;
                } else if (pick === 1) {
                    dinoObsW = Math.round(42 * scale);
                    dinoObsH = Math.round(32 * scale);
                    dinoObsOffsetY = 0;
                } else if (pick === 2) {
                    dinoObsW = Math.round(22 * scale);
                    dinoObsH = Math.round(52 * scale);
                    dinoObsOffsetY = 0;
                } else {
                    dinoObsW = Math.round(36 * scale);
                    dinoObsH = Math.round(22 * scale);
                    dinoObsOffsetY = Math.round(24 * scale);
                }
                dinoScored = false;
            }

            function releaseDinoJump(): void {
                dinoJumpHeld = false;
                if (dinoVelY < -280)
                    dinoVelY = -280;
            }

            function spawnPipe(): void {
                flapPipeX = desk.width + 60;
                flapGapH = desk.flapGapSize;
                const minGapY = 96 + flapGapH / 2;
                const maxGapY = Math.max(minGapY + 20, desk.height - 96 - flapGapH / 2);
                flapGapY = minGapY + Math.random() * (maxGapY - minGapY);
                flapScored = false;
            }

            function startGame(mode: string): void {
                inbox.visible = false;
                inbox.settingsOpen = false;
                inbox.gamesOpen = false;
                banner.visible = false;
                gameResultTimer.stop();
                crab.roaming = false;
                crab.moving = false;
                crab.flying = false;
                crab.walking = false;
                crab.transferDragLock = false;
                crab.sleeping = false;
                crab.dizzy = false;
                crab.clearReactions();
                crab.combo = 0;
                gameMode = mode;
                lastGame = mode;
                desk.forceActiveFocus();
                gameScore = 0;
                gameNewBest = false;
                gameTickTime = Date.now();
                if (mode === "stars") {
                    gameTimeLeft = 20;
                    spawnStar();
                    gameClock.restart();
                } else if (mode === "juggle") {
                    crab.dragX = Math.max(desk.leftLimit, Math.min(desk.rightLimit, desk.width / 2 - crab.width / 2));
                    crab.dragY = Math.max(desk.topLimit + 60, desk.height * 0.42);
                    crab.speedX = (Math.random() < 0.5 ? -1 : 1) * 140;
                    crab.speedY = -440;
                    crab.flightTime = Date.now();
                    crab.moving = false;
                    crab.flying = true;
                    crab.walking = true;
                    gameClock.stop();
                } else if (mode === "dino") {
                    dinoX = Math.max(80, Math.round(desk.width * 0.2));
                    dinoY = desk.dinoFloorY;
                    dinoVelY = 0;
                    dinoSpeed = desk.dinoStartSpeed;
                    crab.facingRight = true;
                    crab.moving = false;
                    crab.flying = false;
                    crab.walking = true;
                    spawnCactus();
                    gameClock.stop();
                } else if (mode === "flap") {
                    flapX = Math.max(80, Math.round(desk.width * 0.2));
                    flapY = Math.round(desk.height * 0.45);
                    flapVelY = -280;
                    flapSpeed = desk.flapBaseSpeed;
                    crab.facingRight = true;
                    crab.moving = false;
                    crab.flying = false;
                    crab.walking = true;
                    spawnPipe();
                    gameClock.stop();
                } else if (mode === "osu" || mode === "mania") {
                    stopAudio();
                    rhythmNotes = [];
                    rhythmCombo = 0;
                    rhythmHits = 0;
                    rhythmMisses = 0;
                    rhythmJudge = "";
                    rhythmStartMs = Date.now();
                    rhythmElapsedMs = 0;
                    rhythmLastSpawnMs = -1000;
                    const dur = (activeSong && activeSong.duration > 0) ? Math.round(activeSong.duration) : 0;
                    gameTimeLeft = saved.songLength === "full"
                        ? (dur > 0 ? dur : 180)
                        : (dur > 0 ? Math.min(45, dur) : 45);
                    if (activeSong && activeSong.path) {
                        songPlayer.audioPath = activeSong.path;
                        songPlayer.running = true;
                    }
                    gameClock.restart();
                }
            }

            function finishGame(): void {
                if (gameMode === "" || gameMode === "result")
                    return;
                gameClock.stop();
                stopAudio();
                const finishedMode = gameMode;
                if (finishedMode === "stars") {
                    gameNewBest = gameNewBest || (gameScore > saved.bestStars && gameScore > 0);
                    if (gameScore > saved.bestStars)
                        saved.bestStars = gameScore;
                } else if (finishedMode === "juggle") {
                    gameNewBest = gameNewBest || (gameScore > saved.bestJuggle && gameScore > 0);
                    if (gameScore > saved.bestJuggle)
                        saved.bestJuggle = gameScore;
                    crab.flying = false;
                    crab.walking = false;
                    crab.park();
                } else if (finishedMode === "dino") {
                    gameNewBest = gameNewBest || (gameScore > saved.bestDino && gameScore > 0);
                    if (gameScore > saved.bestDino)
                        saved.bestDino = gameScore;
                    crab.walking = false;
                } else if (finishedMode === "flap") {
                    gameNewBest = gameNewBest || (gameScore > saved.bestFlap && gameScore > 0);
                    if (gameScore > saved.bestFlap)
                        saved.bestFlap = gameScore;
                    crab.walking = false;
                } else if (finishedMode === "osu") {
                    gameNewBest = gameNewBest || (gameScore > saved.bestOsu && gameScore > 0);
                    if (gameScore > saved.bestOsu)
                        saved.bestOsu = gameScore;
                    rhythmNotes = [];
                } else if (finishedMode === "mania") {
                    gameNewBest = gameNewBest || (gameScore > saved.bestMania && gameScore > 0);
                    if (gameScore > saved.bestMania)
                        saved.bestMania = gameScore;
                    rhythmNotes = [];
                }
                gameMode = "result";
                gameResultTimer.restart();
            }

            function stopGame(): void {
                gameClock.stop();
                gameResultTimer.stop();
                stopAudio();
                rhythmNotes = [];
                rhythmJudge = "";
                if (gameMode === "juggle") {
                    crab.flying = false;
                    crab.walking = false;
                    crab.park();
                } else if (gameMode === "dino" || gameMode === "flap") {
                    crab.walking = false;
                }
                gameMode = "";
            }

            function gameAction(): void {
                if (gameMode === "dino") {
                    if (dinoY >= desk.dinoFloorY - 2) {
                        dinoVelY = -580;
                        dinoJumpStartMs = Date.now();
                    }
                } else if (gameMode === "flap") {
                    flapVelY = -360;
                }
            }

            Timer {
                id: arcadeTick
                interval: 16
                running: desk.gameMode === "dino" || desk.gameMode === "flap"
                    || desk.gameMode === "osu" || desk.gameMode === "mania"
                repeat: true
                onTriggered: {
                    const now = Date.now();
                    const dt = Math.min(0.04, Math.max(0.001, (now - desk.gameTickTime) / 1000));
                    desk.gameTickTime = now;
                    if (desk.gameMode === "dino") {
                        const holdingBoost = desk.dinoJumpHeld && desk.dinoVelY < 0 && (now - desk.dinoJumpStartMs) < 230;
                        desk.dinoVelY += (holdingBoost ? 920 : 2100) * dt;
                        desk.dinoY += desk.dinoVelY * dt;
                        if (desk.dinoY >= desk.dinoFloorY) {
                            desk.dinoY = desk.dinoFloorY;
                            desk.dinoVelY = 0;
                        }
                        desk.dinoObsX -= desk.dinoSpeed * dt;
                        desk.dinoSpeed = Math.min(desk.dinoMaxSpeed, desk.dinoSpeed + 10 * dt);
                        if (!desk.dinoScored && desk.dinoObsX + desk.dinoObsW < desk.dinoX) {
                            desk.dinoScored = true;
                            desk.gameScore += 1;
                            if (desk.gameScore > saved.bestDino) {
                                saved.bestDino = desk.gameScore;
                                desk.gameNewBest = true;
                            }
                        }
                        if (desk.dinoObsX < -70)
                            desk.spawnCactus();
                        const cLeft = desk.dinoX + 12;
                        const cRight = desk.dinoX + crab.width - 12;
                        const cTop = desk.dinoY + 10;
                        const cBottom = desk.dinoY + crab.height - 6;
                        const oLeft = desk.dinoObsX + 3;
                        const oRight = desk.dinoObsX + desk.dinoObsW - 3;
                        const oBottom = desk.dinoGroundY - desk.dinoObsOffsetY;
                        const oTop = oBottom - desk.dinoObsH + 4;
                        if (cRight > oLeft && cLeft < oRight && cBottom > oTop && cTop < oBottom) {
                            crab.dizzy = true;
                            endDizzy.restart();
                            desk.finishGame();
                        }
                    } else if (desk.gameMode === "osu" || desk.gameMode === "mania") {
                        const elapsed = now - desk.rhythmStartMs;
                        desk.rhythmElapsedMs = elapsed;
                        const intervalMs = desk.gameMode === "mania" ? desk.maniaSpawnMs : desk.osuSpawnMs;
                        let next = desk.rhythmNotes.slice();
                        if (elapsed - desk.rhythmLastSpawnMs >= intervalMs) {
                            desk.rhythmLastSpawnMs = elapsed;
                            const id = desk.rhythmNextId++;
                            if (desk.gameMode === "mania") {
                                const lane = Math.floor(Math.random() * 4);
                                next.push({ id: id, lane: lane, timeMs: elapsed + desk.maniaScrollMs, x: 0, y: 0, hit: false });
                            } else {
                                const padX = 110;
                                const padY = 120;
                                const cx = padX + Math.random() * Math.max(120, desk.width - padX * 2);
                                const cy = padY + Math.random() * Math.max(120, desk.height - padY * 2);
                                next.push({ id: id, lane: 0, timeMs: elapsed + desk.osuApproachMs, x: Math.round(cx), y: Math.round(cy), hit: false });
                            }
                        }
                        const missWindow = desk.gameMode === "mania" ? desk.maniaHitWindow : desk.osuHitWindow;
                        const kept = [];
                        for (let i = 0; i < next.length; i++) {
                            const n = next[i];
                            if (elapsed - n.timeMs > missWindow) {
                                desk.rhythmMisses += 1;
                                desk.rhythmCombo = 0;
                                desk.triggerJudge("MISS");
                            } else {
                                kept.push(n);
                            }
                        }
                        desk.rhythmNotes = kept;
                    } else if (desk.gameMode === "flap") {
                        desk.flapVelY += desk.flapGravity * dt;
                        desk.flapY += desk.flapVelY * dt;
                        desk.flapPipeX -= desk.flapSpeed * dt;
                        desk.flapSpeed = Math.min(desk.flapBaseSpeed + 120, desk.flapSpeed + 3 * dt);
                        if (!desk.flapScored && desk.flapPipeX + 52 < desk.flapX) {
                            desk.flapScored = true;
                            desk.gameScore += 1;
                            if (desk.gameScore > saved.bestFlap) {
                                saved.bestFlap = desk.gameScore;
                                desk.gameNewBest = true;
                            }
                        }
                        if (desk.flapPipeX < -70)
                            desk.spawnPipe();
                        const cLeft = desk.flapX + 10;
                        const cRight = desk.flapX + crab.width - 10;
                        const cTop = desk.flapY + 10;
                        const cBottom = desk.flapY + crab.height - 10;
                        const hitPipeX = cRight > desk.flapPipeX && cLeft < desk.flapPipeX + 52;
                        const gapTop = desk.flapGapY - desk.flapGapH / 2;
                        const gapBottom = desk.flapGapY + desk.flapGapH / 2;
                        if (cTop < 0 || cBottom > desk.height || (hitPipeX && (cTop < gapTop || cBottom > gapBottom))) {
                            crab.dizzy = true;
                            endDizzy.restart();
                            desk.finishGame();
                        }
                    }
                }
            }

            function checkStarCatch(): void {
                if (gameMode !== "stars")
                    return;
                const cx = crab.x + crab.width / 2;
                const cy = crab.y + crab.height / 2;
                if (Math.hypot(cx - starX, cy - starY) <= Math.max(46, crab.width * 0.68)) {
                    gameScore += 1;
                    if (gameScore > saved.bestStars) {
                        saved.bestStars = gameScore;
                        gameNewBest = true;
                    }
                    crab.loving = true;
                    endLove.restart();
                    crab.verticalImpact = true;
                    if (!crab.flying && !crab.moving)
                        hopAnim.restart();
                    spawnStar();
                }
            }

            function showCombo(val: int): void {
                if (val < 2)
                    return;
                comboShown = val;
                comboIsBest = val > saved.bestCombo;
                if (val > saved.bestCombo)
                    saved.bestCombo = val;
                hideCombo.restart();
            }

            Timer {
                id: gameClock
                interval: 1000
                repeat: true
                onTriggered: {
                    if (desk.gameMode !== "stars" && desk.gameMode !== "osu" && desk.gameMode !== "mania")
                        return;
                    desk.gameTimeLeft -= 1;
                    if (desk.gameTimeLeft <= 0)
                        desk.finishGame();
                }
            }

            Timer {
                id: gameResultTimer
                interval: 2600
                onTriggered: desk.gameMode = ""
            }

            Timer {
                id: hideCombo
                interval: 1400
                onTriggered: desk.comboShown = 0
            }

            function park(x: real, y: real): void {
                saved.horizontalPosition = (x - leftLimit) / Math.max(1, rightLimit - leftLimit);
                saved.verticalPosition = (y - topLimit) / Math.max(1, bottomLimit - topLimit);
            }

            MouseArea {
                anchors.fill: parent
                visible: inbox.visible
                acceptedButtons: Qt.LeftButton | Qt.RightButton
                onClicked: {
                    inbox.visible = false;
                    inbox.settingsOpen = false;
                    inbox.gamesOpen = false;
                }
            }

            Item {
                id: crab
                width: Math.round(80 * saved.crabScale)
                height: Math.round(62 * saved.crabScale)
                opacity: root.dragGhost !== null ? 0 : 1
                x: Math.round(desk.gameMode === "dino" ? desk.dinoX
                    : desk.gameMode === "flap" ? desk.flapX
                    : moving || flying || roaming ? dragX : desk.dockX)
                y: Math.round(desk.gameMode === "dino" ? desk.dinoY
                    : desk.gameMode === "flap" ? desk.flapY
                    : moving || flying || roaming ? dragY : desk.dockY)
                property bool moving: false
                property bool flying: false
                property bool roaming: false
                property bool dragged: false
                property bool transferDragLock: false
                property bool walking: false
                property bool sleeping: false
                property bool dizzy: false
                property bool wave: false
                property bool dancing: false
                property bool loving: false
                property bool facingRight: true
                property real dragX: 0
                property real dragY: 0
                property real roamTargetX: 0
                property real roamTime: 0
                property real speedX: 0
                property real speedY: 0
                property real motionTime: 0
                property real flightTime: 0
                property real transferGuardUntil: 0
                property real tilt: 0
                property real impact: 0
                property real hopY: 0
                property real shakeX: 0
                property real spinAngle: 0
                property int tapCount: 0
                property int combo: 0
                property real rubLastX: 0
                property real rubDir: 0
                property int rubFlips: 0
                property real rubDist: 0
                property real rubTime: 0
                property real lastPetTime: 0
                property int lastReaction: -1
                property real lastTapTime: 0
                property bool verticalImpact: false
                property point pressPoint
                property point pressOrigin
                property point lastPointer
                property var recentMotion: []
                readonly property int throwWindow: 110
                readonly property string activity: desk.agentWorking ? "work" : dizzy ? "dizzy"
                    : dancing ? "dance"
                    : loving ? "love"
                    : flying || walking ? "walk"
                    : moving || (pointer.pressedButtons & Qt.LeftButton) ? "idle"
                    : wave ? "wave"
                    : sleeping ? "sleep" : "idle"
                readonly property bool canSleep: !pointer.containsMouse && !pointer.pressed
                    && !flying && !roaming && !dancing && !loving && !desk.agentWorking && !banner.visible
                    && !desk.waitingThreads.length && !inbox.visible && desk.gameMode === ""
                readonly property bool canRoam: saved.roam && !moving && !flying && !sleeping
                    && !dizzy && !wave && !dancing && !loving && !desk.agentWorking && !pointer.pressed
                    && !pointer.containsMouse && !inbox.visible && !banner.visible
                    && !desk.waitingThreads.length && desk.gameMode === ""
                onCanSleepChanged: {
                    if (!canSleep)
                        sleeping = false;
                }
                onCanRoamChanged: {
                    if (!canRoam && roaming)
                        stopRoam();
                }

                function startRoam(): void {
                    const span = 96;
                    const dir = Math.random() < 0.5 ? -1 : 1;
                    let target = desk.dockX + dir * (36 + Math.random() * span);
                    if (target < desk.leftLimit || target > desk.rightLimit)
                        target = desk.dockX - dir * (36 + Math.random() * span);
                    target = Math.max(desk.leftLimit, Math.min(desk.rightLimit, target));
                    if (Math.abs(target - desk.dockX) < 16)
                        return;
                    dragX = desk.dockX;
                    dragY = desk.dockY;
                    roamTargetX = target;
                    roamTime = Date.now();
                    facingRight = target > dragX;
                    roaming = true;
                    walking = true;
                }

                function stopRoam(): void {
                    if (!roaming)
                        return;
                    roaming = false;
                    walking = false;
                    desk.park(dragX, dragY);
                }

                function clearReactions(): void {
                    hopAnim.stop();
                    flipAnim.stop();
                    danceAnim.stop();
                    shakeAnim.stop();
                    endDance.stop();
                    endLove.stop();
                    hopY = 0;
                    shakeX = 0;
                    spinAngle = 0;
                    dancing = false;
                    loving = false;
                    impact = 0;
                }

                function react(): void {
                    const now = Date.now();
                    if (now - lastTapTime < 900)
                        tapCount += 1;
                    else
                        tapCount = 1;
                    lastTapTime = now;
                    sleeping = false;
                    facingRight = pointer.mouseX >= width / 2;
                    clearReactions();
                    verticalImpact = true;
                    wave = false;
                    endWave.stop();

                    if (tapCount >= 4) {
                        dizzy = true;
                        endDizzy.restart();
                        shakeAnim.restart();
                        return;
                    }

                    const choices = [0, 1, 2, 3].filter(id => id !== lastReaction);
                    const pick = choices[Math.floor(Math.random() * choices.length)];
                    lastReaction = pick;

                    if (pick === 0) {
                        wave = true;
                        endWave.restart();
                        hopAnim.restart();
                    } else if (pick === 1) {
                        flipAnim.restart();
                    } else if (pick === 2) {
                        dancing = true;
                        endDance.restart();
                        danceAnim.restart();
                    } else {
                        loving = true;
                        endLove.restart();
                        hopAnim.restart();
                    }
                }

                Timer {
                    id: endDance
                    interval: 900
                    onTriggered: crab.dancing = false
                }

                Timer {
                    id: endLove
                    interval: 950
                    onTriggered: crab.loving = false
                }

                SequentialAnimation {
                    id: hopAnim
                    NumberAnimation {
                        target: crab
                        property: "hopY"
                        to: -16
                        duration: 110
                        easing.type: Easing.OutQuad
                    }
                    NumberAnimation {
                        target: crab
                        property: "hopY"
                        to: 0
                        duration: 145
                        easing.type: Easing.InQuad
                    }
                    NumberAnimation {
                        target: crab
                        property: "impact"
                        from: 0.55
                        to: 0
                        duration: 180
                        easing.type: Easing.OutQuad
                    }
                }

                ParallelAnimation {
                    id: flipAnim
                    SequentialAnimation {
                        NumberAnimation {
                            target: crab
                            property: "hopY"
                            to: -34
                            duration: 210
                            easing.type: Easing.OutQuad
                        }
                        NumberAnimation {
                            target: crab
                            property: "hopY"
                            to: 0
                            duration: 220
                            easing.type: Easing.InQuad
                        }
                        NumberAnimation {
                            target: crab
                            property: "impact"
                            from: 0.65
                            to: 0
                            duration: 180
                            easing.type: Easing.OutQuad
                        }
                    }
                    NumberAnimation {
                        target: crab
                        property: "spinAngle"
                        from: 0
                        to: crab.facingRight ? 360 : -360
                        duration: 430
                        easing.type: Easing.InOutQuad
                    }
                }

                ParallelAnimation {
                    id: danceAnim
                    SequentialAnimation {
                        NumberAnimation { target: crab; property: "hopY"; to: -8; duration: 120; easing.type: Easing.OutQuad }
                        NumberAnimation { target: crab; property: "hopY"; to: 0; duration: 120; easing.type: Easing.InQuad }
                        NumberAnimation { target: crab; property: "hopY"; to: -8; duration: 120; easing.type: Easing.OutQuad }
                        NumberAnimation { target: crab; property: "hopY"; to: 0; duration: 120; easing.type: Easing.InQuad }
                        NumberAnimation { target: crab; property: "hopY"; to: -10; duration: 130; easing.type: Easing.OutQuad }
                        NumberAnimation { target: crab; property: "hopY"; to: 0; duration: 130; easing.type: Easing.InQuad }
                    }
                    SequentialAnimation {
                        NumberAnimation { target: crab; property: "spinAngle"; to: -12; duration: 120 }
                        NumberAnimation { target: crab; property: "spinAngle"; to: 12; duration: 180 }
                        NumberAnimation { target: crab; property: "spinAngle"; to: -12; duration: 180 }
                        NumberAnimation { target: crab; property: "spinAngle"; to: 12; duration: 180 }
                        NumberAnimation { target: crab; property: "spinAngle"; to: 0; duration: 120 }
                    }
                }

                SequentialAnimation {
                    id: shakeAnim
                    NumberAnimation { target: crab; property: "shakeX"; to: -6; duration: 55 }
                    NumberAnimation { target: crab; property: "shakeX"; to: 6; duration: 80 }
                    NumberAnimation { target: crab; property: "shakeX"; to: -5; duration: 80 }
                    NumberAnimation { target: crab; property: "shakeX"; to: 5; duration: 80 }
                    NumberAnimation { target: crab; property: "shakeX"; to: -3; duration: 70 }
                    NumberAnimation { target: crab; property: "shakeX"; to: 0; duration: 70 }
                }

                function hit(magnitude: real, vertical: bool): void {
                    impact = Math.min(1, magnitude / 900);
                    verticalImpact = vertical;
                    if (magnitude > 680) {
                        dizzy = true;
                        endDizzy.restart();
                    }
                }

                function face(horizontal: real): void {
                    if (Math.abs(horizontal) > 4)
                        facingRight = horizontal > 0;
                }

                function releaseVelocity(): var {
                    const first = recentMotion[0];
                    const duration = Math.max(8, Math.min(throwWindow, motionTime - first.time)) / 1000;
                    const momentum = Math.exp(-Math.max(0, Date.now() - motionTime - 65) / 70);
                    return {
                        x: Math.max(-2400, Math.min(2400, (lastPointer.x - first.point.x) / duration)) * momentum,
                        y: Math.max(-2400, Math.min(2400, (lastPointer.y - first.point.y) / duration)) * momentum
                    };
                }

                function release(): void {
                    const vel = releaseVelocity();
                    speedX = vel.x;
                    speedY = vel.y;
                    if (Math.hypot(speedX, speedY) < 410) {
                        park();
                        return;
                    }
                    flying = true;
                    moving = false;
                    flightTime = Date.now();
                }

                function park(): void {
                    desk.park(dragX, dragY);
                    moving = false;
                    flying = false;
                    walking = false;
                    impact = 0;
                    if (desk.gameMode === "")
                        combo = 0;
                }

                Timer {
                    id: stopWalking
                    interval: 145
                    onTriggered: {
                        crab.walking = false;
                        crab.tilt = 0;
                    }
                }

                Timer {
                    id: endDizzy
                    interval: 950
                    onTriggered: crab.dizzy = false
                }

                Timer {
                    id: endWave
                    interval: 1400
                    onTriggered: crab.wave = false
                }

                Timer {
                    id: nap
                    interval: 45000
                    running: crab.canSleep
                    onTriggered: crab.sleeping = true
                }

                Timer {
                    id: roamPause
                    interval: 14000
                    running: crab.canRoam && !crab.roaming
                    repeat: true
                    onTriggered: {
                        if (Math.random() < 0.65)
                            crab.startRoam();
                    }
                }

                Timer {
                    id: roamStep
                    interval: 16
                    running: crab.roaming
                    repeat: true
                    onTriggered: {
                        const now = Date.now();
                        const dt = Math.min(0.05, Math.max(0.001, (now - crab.roamTime) / 1000));
                        crab.roamTime = now;
                        const delta = crab.roamTargetX - crab.dragX;
                        const step = 46 * dt;
                        if (Math.abs(delta) <= step) {
                            crab.dragX = crab.roamTargetX;
                            crab.stopRoam();
                        } else {
                            crab.dragX += Math.sign(delta) * step;
                        }
                    }
                }

                Timer {
                    id: reach
                    interval: 720
                    onTriggered: {
                        if (pointer.containsMouse && !pointer.pressed && !crab.flying
                            && !crab.dancing && !crab.loving && !crab.dizzy && !crab.roaming
                            && !inbox.visible) {
                            crab.facingRight = pointer.mouseX > crab.width / 2;
                            crab.wave = true;
                            endWave.restart();
                        }
                    }
                }

                Timer {
                    interval: 16
                    running: crab.flying
                    repeat: true
                    onTriggered: {
                        const now = Date.now();
                        const dt = Math.min(0.035, Math.max(0.001, (now - crab.flightTime) / 1000));
                        crab.flightTime = now;
                        if (desk.gameMode === "juggle") {
                            crab.speedY += desk.juggleGravity * dt;
                            crab.dragX += crab.speedX * dt;
                            crab.dragY += crab.speedY * dt;
                            const canEdge = now >= crab.transferGuardUntil;
                            if (canEdge && crab.dragX <= desk.leftLimit && crab.speedX < 0) {
                                const leftNb = root.findNeighbor(panel.screen ? panel.screen.name : "", "left",
                                    crab.dragX + crab.width / 2, crab.dragY + crab.height / 2, crab.width, crab.height);
                                if (leftNb) {
                                    crab.combo += 1;
                                    desk.showCombo(crab.combo);
                                    root.pendingTransfer = {
                                        targetName: leftNb.name, width: leftNb.width, height: leftNb.height,
                                        localX: leftNb.localX, localY: leftNb.localY,
                                        vx: crab.speedX, vy: crab.speedY, flying: true
                                    };
                                    saved.screenName = leftNb.name;
                                    return;
                                }
                                crab.dragX = desk.leftLimit;
                                crab.hit(Math.abs(crab.speedX), false);
                                crab.speedX *= -0.88;
                            } else if (canEdge && crab.dragX >= desk.rightLimit && crab.speedX > 0) {
                                const rightNb = root.findNeighbor(panel.screen ? panel.screen.name : "", "right",
                                    crab.dragX + crab.width / 2, crab.dragY + crab.height / 2, crab.width, crab.height);
                                if (rightNb) {
                                    crab.combo += 1;
                                    desk.showCombo(crab.combo);
                                    root.pendingTransfer = {
                                        targetName: rightNb.name, width: rightNb.width, height: rightNb.height,
                                        localX: rightNb.localX, localY: rightNb.localY,
                                        vx: crab.speedX, vy: crab.speedY, flying: true
                                    };
                                    saved.screenName = rightNb.name;
                                    return;
                                }
                                crab.dragX = desk.rightLimit;
                                crab.hit(Math.abs(crab.speedX), false);
                                crab.speedX *= -0.88;
                            }
                            if (crab.dragY <= desk.topLimit && crab.speedY < 0) {
                                crab.dragY = desk.topLimit;
                                crab.speedY *= -0.65;
                            }
                            if (crab.dragY >= desk.bottomLimit && crab.speedY > 0) {
                                crab.dragY = desk.bottomLimit;
                                crab.hit(Math.abs(crab.speedY), true);
                                desk.finishGame();
                                return;
                            }
                            crab.face(crab.speedX);
                            crab.tilt = Math.max(-24, Math.min(24, crab.speedX / 45));
                            crab.impact *= Math.exp(-9 * dt);
                            return;
                        }
                        const damping = Math.exp(-1.75 * dt);
                        crab.speedX *= damping;
                        crab.speedY *= damping;
                        crab.dragX += crab.speedX * dt;
                        crab.dragY += crab.speedY * dt;
                        const canEdge = now >= crab.transferGuardUntil;

                        if (canEdge && crab.dragX <= desk.leftLimit && crab.speedX < 0) {
                            const leftNb = root.findNeighbor(panel.screen ? panel.screen.name : "", "left",
                                crab.dragX + crab.width / 2, crab.dragY + crab.height / 2, crab.width, crab.height);
                            if (leftNb) {
                                crab.combo += 1;
                                desk.showCombo(crab.combo);
                                root.pendingTransfer = {
                                    targetName: leftNb.name, width: leftNb.width, height: leftNb.height,
                                    localX: leftNb.localX, localY: leftNb.localY,
                                    vx: crab.speedX, vy: crab.speedY, flying: true
                                };
                                saved.screenName = leftNb.name;
                                return;
                            }
                            crab.dragX = desk.leftLimit;
                            crab.hit(Math.abs(crab.speedX), false);
                            crab.speedX *= -0.76;
                            if (Math.abs(crab.speedX) > 220) {
                                crab.combo += 1;
                                desk.showCombo(crab.combo);
                            }
                        } else if (canEdge && crab.dragX >= desk.rightLimit && crab.speedX > 0) {
                            const rightNb = root.findNeighbor(panel.screen ? panel.screen.name : "", "right",
                                crab.dragX + crab.width / 2, crab.dragY + crab.height / 2, crab.width, crab.height);
                            if (rightNb) {
                                crab.combo += 1;
                                desk.showCombo(crab.combo);
                                root.pendingTransfer = {
                                    targetName: rightNb.name, width: rightNb.width, height: rightNb.height,
                                    localX: rightNb.localX, localY: rightNb.localY,
                                    vx: crab.speedX, vy: crab.speedY, flying: true
                                };
                                saved.screenName = rightNb.name;
                                return;
                            }
                            crab.dragX = desk.rightLimit;
                            crab.hit(Math.abs(crab.speedX), false);
                            crab.speedX *= -0.76;
                            if (Math.abs(crab.speedX) > 220) {
                                crab.combo += 1;
                                desk.showCombo(crab.combo);
                            }
                        }
                        if (crab.dragY <= desk.topLimit && crab.speedY < 0) {
                            const topNb = root.findNeighbor(panel.screen ? panel.screen.name : "", "top",
                                crab.dragX + crab.width / 2, crab.dragY + crab.height / 2, crab.width, crab.height);
                            if (topNb) {
                                crab.combo += 1;
                                desk.showCombo(crab.combo);
                                root.pendingTransfer = {
                                    targetName: topNb.name, width: topNb.width, height: topNb.height,
                                    localX: topNb.localX, localY: topNb.localY,
                                    vx: crab.speedX, vy: crab.speedY, flying: true
                                };
                                saved.screenName = topNb.name;
                                return;
                            }
                            crab.dragY = desk.topLimit;
                            crab.hit(Math.abs(crab.speedY), true);
                            crab.speedY *= -0.83;
                            if (Math.abs(crab.speedY) > 220) {
                                crab.combo += 1;
                                desk.showCombo(crab.combo);
                            }
                        } else if (crab.dragY >= desk.bottomLimit && crab.speedY > 0) {
                            const botNb = root.findNeighbor(panel.screen ? panel.screen.name : "", "bottom",
                                crab.dragX + crab.width / 2, crab.dragY + crab.height / 2, crab.width, crab.height);
                            if (botNb) {
                                crab.combo += 1;
                                desk.showCombo(crab.combo);
                                root.pendingTransfer = {
                                    targetName: botNb.name, width: botNb.width, height: botNb.height,
                                    localX: botNb.localX, localY: botNb.localY,
                                    vx: crab.speedX, vy: crab.speedY, flying: true
                                };
                                saved.screenName = botNb.name;
                                return;
                            }
                            crab.dragY = desk.bottomLimit;
                            crab.hit(Math.abs(crab.speedY), true);
                            crab.speedY *= -0.83;
                            if (Math.abs(crab.speedY) > 220) {
                                crab.combo += 1;
                                desk.showCombo(crab.combo);
                            }
                        }
                        crab.face(crab.speedX);
                        const lean = Math.max(-24, Math.min(24, crab.speedX / 64));
                        crab.tilt += (lean - crab.tilt) * Math.min(1, 12 * dt);
                        crab.impact *= Math.exp(-9 * dt);
                        if (desk.gameMode === "stars")
                            desk.checkStarCatch();
                        if (Math.hypot(crab.speedX, crab.speedY) < 26)
                            crab.park();
                    }
                }

                Item {
                    id: pose
                    anchors.horizontalCenter: parent.horizontalCenter
                    anchors.horizontalCenterOffset: crab.shakeX
                    anchors.verticalCenter: parent.verticalCenter
                    anchors.verticalCenterOffset: crab.hopY
                    width: 72
                    height: 51
                    scale: saved.crabScale
                    rotation: crab.moving || crab.flying ? crab.tilt : crab.spinAngle
                    Behavior on rotation {
                        enabled: crab.moving || crab.flying
                        NumberAnimation { duration: 90 }
                    }
                    transform: Scale {
                        origin.x: pose.width / 2
                        origin.y: pose.height
                        xScale: 1 + crab.impact * (crab.verticalImpact ? 0.15 : -0.30)
                        yScale: 1 + crab.impact * (crab.verticalImpact ? -0.30 : 0.15)
                    }

                    ClawdSprite {
                        anchors.fill: parent
                        activity: crab.activity
                        facingRight: crab.facingRight
                    }
                }

                Rectangle {
                    id: waitingBadge
                    visible: desk.waitingThreads.length > 0 && !inbox.visible
                    width: Math.max(20, waitingCount.implicitWidth + 10)
                    height: 20
                    radius: 10
                    x: crab.width - width - 1
                    y: 2
                    color: desk.popupAccent
                    border.color: desk.popupSurface
                    border.width: 2

                    Text {
                        id: waitingCount
                        anchors.centerIn: parent
                        text: desk.waitingThreads.length > 9 ? "9+" : String(desk.waitingThreads.length)
                        font.pixelSize: 11
                        font.weight: Font.Bold
                        color: (desk.popupAccent.r * 0.299 + desk.popupAccent.g * 0.587 + desk.popupAccent.b * 0.114) > 0.55
                            ? "#1c1917" : "#f8f4ee"
                    }
                }

                MouseArea {
                    id: pointer
                    anchors.fill: parent
                    acceptedButtons: Qt.LeftButton | Qt.RightButton
                    hoverEnabled: true
                    cursorShape: pressed && pressedButtons === Qt.LeftButton ? Qt.ClosedHandCursor : Qt.OpenHandCursor
                    onEntered: reach.restart()
                    onExited: reach.stop()

                    onPressed: mouse => {
                        if (mouse.button === Qt.LeftButton) {
                            crab.transferDragLock = false;
                            if (desk.gameMode === "dino" || desk.gameMode === "flap") {
                                if (desk.gameMode === "dino")
                                    desk.dinoJumpHeld = true;
                                desk.gameAction();
                                return;
                            }
                            if (desk.gameMode === "juggle") {
                                const rel = (mouse.x - crab.width / 2) / Math.max(1, crab.width / 2);
                                crab.speedY = -580;
                                crab.speedX = Math.max(-420, Math.min(420, crab.speedX * 0.45 - rel * 240));
                                crab.flying = true;
                                crab.moving = false;
                                crab.walking = true;
                                crab.flightTime = Date.now();
                                crab.verticalImpact = true;
                                crab.impact = 0.55;
                                desk.gameScore += 1;
                                if (desk.gameScore > saved.bestJuggle) {
                                    saved.bestJuggle = desk.gameScore;
                                    desk.gameNewBest = true;
                                }
                                return;
                            }
                            if (crab.roaming) {
                                crab.roaming = false;
                                crab.walking = false;
                            }
                            crab.clearReactions();
                            crab.dragged = crab.flying;
                            reach.stop();
                            crab.dizzy = false;
                            crab.pressPoint = mapToItem(desk, mouse.x, mouse.y);
                            crab.pressOrigin = Qt.point(crab.x, crab.y);
                            crab.lastPointer = crab.pressPoint;
                            crab.motionTime = Date.now();
                            crab.recentMotion = [{ point: crab.pressPoint, time: crab.motionTime }];
                            crab.speedX = 0;
                            crab.speedY = 0;
                            crab.impact = 0;
                            if (crab.flying) {
                                crab.moving = true;
                                crab.flying = false;
                            }
                        }
                    }

                    onPositionChanged: mouse => {
                        if (!(pressedButtons & Qt.LeftButton)) {
                            const now = Date.now();
                            if (desk.gameMode === "" && !inbox.visible && now - crab.lastPetTime > 2200) {
                                if (now - crab.rubTime > 650) {
                                    crab.rubDist = 0;
                                    crab.rubFlips = 0;
                                    crab.rubDir = 0;
                                }
                                const dxHover = mouse.x - crab.rubLastX;
                                if (Math.abs(dxHover) > 3) {
                                    const dir = dxHover > 0 ? 1 : -1;
                                    if (crab.rubDir !== 0 && dir !== crab.rubDir)
                                        crab.rubFlips += 1;
                                    crab.rubDir = dir;
                                    crab.rubDist += Math.abs(dxHover);
                                    crab.rubTime = now;
                                    if (crab.rubFlips >= 2 && crab.rubDist >= 72) {
                                        crab.lastPetTime = now;
                                        crab.rubDist = 0;
                                        crab.rubFlips = 0;
                                        crab.sleeping = false;
                                        crab.loving = true;
                                        endLove.restart();
                                        crab.verticalImpact = true;
                                        if (!crab.flying && !crab.moving)
                                            hopAnim.restart();
                                    }
                                }
                                crab.rubLastX = mouse.x;
                            }
                            if (!crab.wave)
                                reach.restart();
                            return;
                        }
                        if (crab.transferDragLock || desk.gameMode === "juggle"
                            || desk.gameMode === "dino" || desk.gameMode === "flap")
                            return;
                        const current = mapToItem(desk, mouse.x, mouse.y);
                        const dx = current.x - crab.pressPoint.x;
                        const dy = current.y - crab.pressPoint.y;
                        if (!crab.moving && Math.hypot(dx, dy) < 5)
                            return;
                        const now = Date.now();
                        const dt = Math.max(8, now - crab.motionTime) / 1000;
                        const changeX = current.x - crab.lastPointer.x;
                        const changeY = current.y - crab.lastPointer.y;
                        if (Math.hypot(changeX, changeY) < 1)
                            return;
                        const samples = crab.recentMotion;
                        while (samples.length > 1 && now - samples[1].time >= crab.throwWindow)
                            samples.shift();
                        samples.push({ point: current, time: now });
                        crab.speedX = Math.max(-2400, Math.min(2400, changeX / dt));
                        crab.speedY = Math.max(-2400, Math.min(2400, changeY / dt));
                        crab.face(changeX);
                        crab.tilt = Math.max(-14, Math.min(14, crab.speedX / 125));
                        crab.lastPointer = current;
                        crab.motionTime = now;
                        const rawX = crab.pressOrigin.x + dx;
                        const rawY = crab.pressOrigin.y + dy;
                        if (desk.gameMode === "") {
                            const target = root.findScreenAt(panel.screen ? panel.screen.name : "",
                                rawX + crab.width / 2, rawY + crab.height / 2, crab.width, crab.height);
                            if (target) {
                                root.dragGhost = {
                                    screenName: target.name,
                                    x: target.localX,
                                    y: target.localY,
                                    width: target.width,
                                    height: target.height,
                                    facingRight: crab.facingRight,
                                    tilt: crab.tilt
                                };
                                crab.moving = true;
                                crab.dragged = true;
                                crab.walking = true;
                                stopWalking.restart();
                                return;
                            }
                            if (root.dragGhost !== null)
                                root.dragGhost = null;
                        }
                        crab.dragX = Math.max(desk.leftLimit, Math.min(desk.rightLimit, rawX));
                        crab.dragY = Math.max(desk.topLimit, Math.min(desk.bottomLimit, rawY));
                        crab.moving = true;
                        crab.dragged = true;
                        crab.walking = true;
                        stopWalking.restart();
                        if (desk.gameMode === "stars")
                            desk.checkStarCatch();
                    }

                    onReleased: mouse => {
                        crab.transferDragLock = false;
                        if (desk.gameMode === "dino")
                            desk.releaseDinoJump();
                        if (desk.gameMode === "juggle" || desk.gameMode === "dino" || desk.gameMode === "flap")
                            return;
                        if (mouse.button === Qt.LeftButton && crab.moving) {
                            crab.walking = false;
                            if (root.dragGhost !== null) {
                                const g = root.dragGhost;
                                root.dragGhost = null;
                                const vel = crab.releaseVelocity();
                                const flying = Math.hypot(vel.x, vel.y) >= 410;
                                root.pendingTransfer = {
                                    targetName: g.screenName,
                                    width: g.width,
                                    height: g.height,
                                    localX: g.x,
                                    localY: g.y,
                                    vx: vel.x,
                                    vy: vel.y,
                                    flying: flying
                                };
                                saved.screenName = g.screenName;
                                return;
                            }
                            crab.release();
                        }
                    }

                    onCanceled: {
                        crab.transferDragLock = false;
                        root.dragGhost = null;
                        if (crab.moving)
                            crab.park();
                    }

                    onClicked: mouse => {
                        if (mouse.button === Qt.RightButton) {
                            if (desk.gameMode !== "")
                                desk.stopGame();
                            banner.visible = false;
                            if (inbox.visible) {
                                inbox.visible = false;
                                inbox.settingsOpen = false;
                                inbox.gamesOpen = false;
                            } else {
                                inbox.visible = true;
                            }
                        } else if (!crab.dragged && desk.gameMode === "") {
                            banner.visible = false;
                            if (inbox.visible) {
                                inbox.visible = false;
                                inbox.settingsOpen = false;
                                inbox.gamesOpen = false;
                            } else {
                                crab.react();
                            }
                        }
                    }
                }
            }

            Rectangle {
                id: inbox
                visible: false
                property bool settingsOpen: false
                property bool gamesOpen: false
                width: Math.min(266, desk.width - 24)
                height: content.implicitHeight + 24
                x: Math.max(12, Math.min(desk.width - width - 12, crab.x + crab.width / 2 - width / 2))
                y: Math.max(12, Math.min(desk.height - height - 12,
                    crab.y - height >= 12 ? crab.y - height : crab.y + crab.height))
                radius: 8
                color: desk.popupSurface
                border.color: desk.popupBorder

                MouseArea {
                    anchors.fill: parent
                    acceptedButtons: Qt.LeftButton | Qt.RightButton
                }

                Column {
                    id: content
                    anchors.centerIn: parent
                    width: parent.width - 24
                    spacing: 8

                    Text {
                        width: parent.width
                        visible: !desk.threadRows.length
                        text: desk.t.noThreads
                        color: desk.popupMuted
                        font.pixelSize: 12
                    }

                    ListView {
                        id: threadList
                        width: parent.width
                        height: Math.min(desk.waitingThreads.length * 40 + desk.activeThreads.length * 28
                            + (desk.waitingThreads.length > 0 ? 22 : 0)
                            + (desk.activeThreads.length > 0 ? 22 : 0), 230, desk.height / 2)
                        visible: count > 0
                        clip: true
                        model: desk.threadRows
                        section.property: "group"
                        section.delegate: Text {
                            required property string section
                            width: threadList.width
                            height: 22
                            text: section
                            color: desk.popupText
                            font.pixelSize: 13
                            font.weight: Font.DemiBold
                        }
                        delegate: Rectangle {
                            id: entry
                            required property var modelData
                            width: threadList.width
                            height: modelData.detail ? 40 : 28
                            radius: 4
                            color: openRow.containsMouse ? desk.popupBorder : "transparent"

                            Column {
                                id: row
                                anchors.left: parent.left
                                anchors.right: parent.right
                                anchors.rightMargin: 18
                                anchors.verticalCenter: parent.verticalCenter
                                spacing: 2
                                Text {
                                    width: parent.width
                                    text: entry.modelData.title || desk.t.untitled
                                    textFormat: Text.PlainText
                                    elide: Text.ElideRight
                                    color: desk.popupText
                                    font.pixelSize: 13
                                }
                                Text {
                                    visible: !!entry.modelData.detail
                                    text: entry.modelData.detail
                                    color: desk.popupMuted
                                    font.pixelSize: 11
                                }
                            }

                            VectorIcon {
                                anchors.right: parent.right
                                anchors.rightMargin: 4
                                anchors.verticalCenter: parent.verticalCenter
                                width: 14
                                height: 14
                                name: "external"
                                color: openRow.containsMouse ? desk.popupText : desk.popupMuted
                            }

                            MouseArea {
                                id: openRow
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    openThread.threadId = entry.modelData.threadId;
                                    openThread.running = true;
                                    inbox.visible = false;
                                    inbox.settingsOpen = false;
                                    inbox.gamesOpen = false;
                                }
                            }
                        }
                    }

                    Rectangle {
                        width: parent.width
                        height: 1
                        color: desk.popupBorder
                    }

                    Rectangle {
                        width: parent.width
                        height: 28
                        radius: 4
                        color: openT3.containsMouse ? desk.popupBorder : "transparent"

                        Text {
                            anchors.left: parent.left
                            anchors.leftMargin: 6
                            anchors.verticalCenter: parent.verticalCenter
                            text: desk.t.openT3
                            color: openT3.containsMouse ? desk.popupText : desk.popupAccent
                            font.pixelSize: 12
                        }
                        VectorIcon {
                            anchors.right: parent.right
                            anchors.rightMargin: 6
                            anchors.verticalCenter: parent.verticalCenter
                            width: 14
                            height: 14
                            name: "external"
                            color: openT3.containsMouse ? desk.popupText : desk.popupAccent
                        }
                        MouseArea {
                            id: openT3
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                inbox.visible = false;
                                inbox.settingsOpen = false;
                                inbox.gamesOpen = false;
                                focusT3.running = true;
                            }
                        }
                    }

                    Rectangle {
                        width: parent.width
                        height: 28
                        radius: 4
                        color: gamesToggle.containsMouse ? desk.popupBorder : "transparent"

                        Text {
                            anchors.left: parent.left
                            anchors.leftMargin: 6
                            anchors.verticalCenter: parent.verticalCenter
                            text: desk.t.play
                            color: desk.popupText
                            font.pixelSize: 12
                        }
                        VectorIcon {
                            anchors.right: parent.right
                            anchors.rightMargin: 6
                            anchors.verticalCenter: parent.verticalCenter
                            width: 14
                            height: 14
                            name: inbox.gamesOpen ? "chevronDown" : "chevronRight"
                            color: desk.popupText
                        }
                        MouseArea {
                            id: gamesToggle
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                inbox.gamesOpen = !inbox.gamesOpen;
                                if (inbox.gamesOpen)
                                    desk.refreshSongs();
                            }
                        }
                    }

                    Flow {
                        width: parent.width
                        visible: inbox.gamesOpen
                        spacing: 4

                        Repeater {
                            model: [
                                { mode: "stars", icon: "star", label: desk.t.starsGame },
                                { mode: "juggle", icon: "up", label: desk.t.juggleGame },
                                { mode: "dino", icon: "dino", label: desk.t.dinoGame },
                                { mode: "flap", icon: "flap", label: desk.t.flapGame },
                                { mode: "osu", icon: "osu", label: desk.t.osuGame },
                                { mode: "mania", icon: "mania", label: desk.t.maniaGame }
                            ]
                            delegate: Rectangle {
                                id: gameBtn
                                required property var modelData
                                width: Math.floor((content.width - 4) / 2)
                                height: 28
                                radius: 4
                                color: gameBtnArea.containsMouse ? desk.popupBorder : "transparent"
                                border.color: desk.popupBorder
                                border.width: 1

                                Row {
                                    anchors.centerIn: parent
                                    spacing: 6
                                    VectorIcon {
                                        width: 13
                                        height: 13
                                        anchors.verticalCenter: parent.verticalCenter
                                        name: gameBtn.modelData.icon
                                        color: gameBtnArea.containsMouse ? desk.popupAccent : desk.popupText
                                        strokeWidth: 1.8
                                    }
                                    Text {
                                        anchors.verticalCenter: parent.verticalCenter
                                        text: gameBtn.modelData.label
                                        color: gameBtnArea.containsMouse ? desk.popupAccent : desk.popupText
                                        font.pixelSize: 11
                                        font.weight: Font.Medium
                                    }
                                }
                                MouseArea {
                                    id: gameBtnArea
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: desk.startGame(gameBtn.modelData.mode)
                                }
                            }
                        }
                    }

                    Column {
                        width: parent.width
                        visible: inbox.gamesOpen
                        spacing: 4

                        Text {
                            x: 8
                            text: desk.t.difficulty
                            color: desk.popupMuted
                            font.pixelSize: 11
                        }

                        Row {
                            width: parent.width
                            spacing: 4

                            Repeater {
                                model: [
                                    { value: "easy", label: desk.t.diffEasy },
                                    { value: "normal", label: desk.t.diffNormal },
                                    { value: "hard", label: desk.t.diffHard }
                                ]
                                delegate: Rectangle {
                                    id: diffBtn
                                    required property var modelData
                                    readonly property bool active: saved.difficulty === modelData.value
                                    width: Math.floor((content.width - 8) / 3)
                                    height: 26
                                    radius: 4
                                    color: diffArea.containsMouse ? desk.popupBorder : "transparent"
                                    border.color: active ? desk.popupAccent : desk.popupBorder
                                    border.width: 1

                                    Text {
                                        anchors.centerIn: parent
                                        text: diffBtn.modelData.label
                                        color: diffBtn.active ? desk.popupAccent : desk.popupText
                                        font.pixelSize: 11
                                        font.weight: diffBtn.active ? Font.DemiBold : Font.Normal
                                    }
                                    MouseArea {
                                        id: diffArea
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: saved.difficulty = diffBtn.modelData.value
                                    }
                                }
                            }
                        }

                        Row {
                            width: parent.width
                            spacing: 4

                            Repeater {
                                model: [
                                    { value: "short", label: desk.t.songPart },
                                    { value: "full", label: desk.t.songFull }
                                ]
                                delegate: Rectangle {
                                    id: lenBtn
                                    required property var modelData
                                    readonly property bool active: saved.songLength === modelData.value
                                    width: Math.floor((content.width - 4) / 2)
                                    height: 24
                                    radius: 4
                                    color: lenArea.containsMouse ? desk.popupBorder : "transparent"
                                    border.color: active ? desk.popupAccent : desk.popupBorder
                                    border.width: 1

                                    Text {
                                        anchors.centerIn: parent
                                        text: lenBtn.modelData.label
                                        color: lenBtn.active ? desk.popupAccent : desk.popupText
                                        font.pixelSize: 11
                                        font.weight: lenBtn.active ? Font.DemiBold : Font.Normal
                                    }
                                    MouseArea {
                                        id: lenArea
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: saved.songLength = lenBtn.modelData.value
                                    }
                                }
                            }
                        }

                        Row {
                            width: parent.width
                            spacing: 4
                            visible: desk.songList.length > 0

                            Rectangle {
                                width: 26
                                height: 26
                                radius: 4
                                color: prevSongArea.containsMouse ? desk.popupBorder : "transparent"
                                border.color: desk.popupBorder
                                border.width: 1
                                VectorIcon {
                                    anchors.centerIn: parent
                                    width: 13
                                    height: 13
                                    name: "chevronLeft"
                                    color: desk.popupText
                                }
                                MouseArea {
                                    id: prevSongArea
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: desk.cycleSong(-1)
                                }
                            }

                            Rectangle {
                                width: content.width - 60
                                height: 26
                                radius: 4
                                color: "transparent"
                                border.color: desk.popupBorder
                                border.width: 1
                                Text {
                                    anchors.fill: parent
                                    anchors.leftMargin: 6
                                    anchors.rightMargin: 6
                                    verticalAlignment: Text.AlignVCenter
                                    horizontalAlignment: Text.AlignHCenter
                                    elide: Text.ElideRight
                                    text: desk.activeSong ? desk.activeSong.title : desk.t.noSongs
                                    color: desk.popupText
                                    font.pixelSize: 11
                                }
                            }

                            Rectangle {
                                width: 26
                                height: 26
                                radius: 4
                                color: nextSongArea.containsMouse ? desk.popupBorder : "transparent"
                                border.color: desk.popupBorder
                                border.width: 1
                                VectorIcon {
                                    anchors.centerIn: parent
                                    width: 13
                                    height: 13
                                    name: "chevronRight"
                                    color: desk.popupText
                                }
                                MouseArea {
                                    id: nextSongArea
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: desk.cycleSong(1)
                                }
                            }
                        }

                        Row {
                            width: parent.width
                            spacing: 4

                            Rectangle {
                                width: content.width
                                height: 24
                                radius: 4
                                color: folderArea.containsMouse ? desk.popupBorder : "transparent"
                                border.color: desk.popupBorder
                                border.width: 1
                                Row {
                                    anchors.centerIn: parent
                                    spacing: 5
                                    VectorIcon {
                                        anchors.verticalCenter: parent.verticalCenter
                                        width: 13
                                        height: 13
                                        name: "folder"
                                        color: folderArea.containsMouse ? desk.popupAccent : desk.popupText
                                        strokeWidth: 1.7
                                    }
                                    Text {
                                        anchors.verticalCenter: parent.verticalCenter
                                        text: desk.t.songsFolder
                                        color: folderArea.containsMouse ? desk.popupAccent : desk.popupText
                                        font.pixelSize: 11
                                    }
                                }
                                MouseArea {
                                    id: folderArea
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: openSongsFolder.running = true
                                }
                            }
                        }
                    }

                    Rectangle {
                        width: parent.width
                        height: 28
                        radius: 4
                        color: settingsToggle.containsMouse ? desk.popupBorder : "transparent"

                        Text {
                            anchors.left: parent.left
                            anchors.leftMargin: 6
                            anchors.verticalCenter: parent.verticalCenter
                            text: desk.t.settings
                            color: desk.popupText
                            font.pixelSize: 12
                        }
                        VectorIcon {
                            anchors.right: parent.right
                            anchors.rightMargin: 6
                            anchors.verticalCenter: parent.verticalCenter
                            width: 14
                            height: 14
                            name: inbox.settingsOpen ? "chevronDown" : "chevronRight"
                            color: desk.popupText
                        }
                        MouseArea {
                            id: settingsToggle
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: inbox.settingsOpen = !inbox.settingsOpen
                        }
                    }

                    Column {
                        width: parent.width
                        visible: inbox.settingsOpen
                        spacing: 6

                        Rectangle {
                            width: parent.width
                            height: 28
                            radius: 4
                            color: menuMute.containsMouse ? desk.popupBorder : "transparent"

                            Text {
                                anchors.left: parent.left
                                anchors.leftMargin: 8
                                anchors.verticalCenter: parent.verticalCenter
                                text: desk.t.notifications
                                color: desk.popupText
                                font.pixelSize: 12
                            }
                            Text {
                                anchors.right: parent.right
                                anchors.rightMargin: 8
                                anchors.verticalCenter: parent.verticalCenter
                                text: saved.muted ? desk.t.off : desk.t.on
                                color: saved.muted ? desk.popupMuted : desk.popupAccent
                                font.pixelSize: 11
                                font.weight: Font.DemiBold
                            }
                            MouseArea {
                                id: menuMute
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    saved.muted = !saved.muted;
                                    if (saved.muted)
                                        banner.visible = false;
                                }
                            }
                        }

                        Rectangle {
                            width: parent.width
                            height: 28
                            radius: 4
                            color: menuRoam.containsMouse ? desk.popupBorder : "transparent"

                            Text {
                                anchors.left: parent.left
                                anchors.leftMargin: 8
                                anchors.verticalCenter: parent.verticalCenter
                                text: desk.t.roaming
                                color: desk.popupText
                                font.pixelSize: 12
                            }
                            Text {
                                anchors.right: parent.right
                                anchors.rightMargin: 8
                                anchors.verticalCenter: parent.verticalCenter
                                text: saved.roam ? desk.t.on : desk.t.off
                                color: saved.roam ? desk.popupAccent : desk.popupMuted
                                font.pixelSize: 11
                                font.weight: Font.DemiBold
                            }
                            MouseArea {
                                id: menuRoam
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    saved.roam = !saved.roam;
                                    if (!saved.roam && crab.roaming)
                                        crab.stopRoam();
                                }
                            }
                        }

                        Text {
                            x: 8
                            text: desk.t.size
                            color: desk.popupMuted
                            font.pixelSize: 11
                        }

                        Row {
                            width: parent.width
                            spacing: 4

                            Repeater {
                                model: [
                                    { value: 0.8, label: desk.t.sizeSmall },
                                    { value: 1.0, label: desk.t.sizeMedium },
                                    { value: 1.25, label: desk.t.sizeLarge }
                                ]
                                delegate: Rectangle {
                                    id: sizeBtn
                                    required property var modelData
                                    readonly property bool active: Math.abs(saved.crabScale - modelData.value) < 0.05
                                    width: Math.floor((content.width - 8) / 3)
                                    height: 28
                                    radius: 4
                                    color: sizeArea.containsMouse ? desk.popupBorder : "transparent"
                                    border.color: active ? desk.popupAccent : desk.popupBorder
                                    border.width: 1

                                    Text {
                                        anchors.centerIn: parent
                                        text: sizeBtn.modelData.label
                                        color: sizeBtn.active ? desk.popupAccent : desk.popupText
                                        font.pixelSize: 11
                                        font.weight: sizeBtn.active ? Font.DemiBold : Font.Normal
                                    }
                                    MouseArea {
                                        id: sizeArea
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: saved.crabScale = sizeBtn.modelData.value
                                    }
                                }
                            }
                        }

                        Text {
                            x: 8
                            visible: Quickshell.screens.length > 1
                            text: desk.t.display
                            color: desk.popupMuted
                            font.pixelSize: 11
                        }

                        Flow {
                            width: parent.width
                            visible: Quickshell.screens.length > 1
                            spacing: 4

                            Repeater {
                                model: Quickshell.screens
                                delegate: Rectangle {
                                    id: screenBtn
                                    required property var modelData
                                    readonly property bool active: root.selectedScreen !== null
                                        && root.selectedScreen.name === modelData.name
                                    readonly property int cols: Math.min(3, Math.max(1, Quickshell.screens.length))
                                    width: Math.floor((content.width - 4 * (cols - 1)) / cols)
                                    height: 28
                                    radius: 4
                                    color: screenArea.containsMouse ? desk.popupBorder : "transparent"
                                    border.color: active ? desk.popupAccent : desk.popupBorder
                                    border.width: 1

                                    Text {
                                        anchors.left: parent.left
                                        anchors.right: parent.right
                                        anchors.leftMargin: 6
                                        anchors.rightMargin: 6
                                        anchors.verticalCenter: parent.verticalCenter
                                        horizontalAlignment: Text.AlignHCenter
                                        elide: Text.ElideMiddle
                                        text: screenBtn.modelData.name
                                        color: screenBtn.active ? desk.popupAccent : desk.popupText
                                        font.pixelSize: 11
                                        font.weight: screenBtn.active ? Font.DemiBold : Font.Normal
                                    }
                                    MouseArea {
                                        id: screenArea
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: saved.screenName = screenBtn.modelData.name
                                    }
                                }
                            }
                        }

                        Text {
                            x: 8
                            text: desk.t.language
                            color: desk.popupMuted
                            font.pixelSize: 11
                        }

                        Row {
                            width: parent.width
                            spacing: 4

                            Repeater {
                                model: desk.languages
                                delegate: Rectangle {
                                    id: langBtn
                                    required property string modelData
                                    readonly property bool active: saved.language === modelData
                                    width: Math.floor((content.width - 16) / 5)
                                    height: 28
                                    radius: 4
                                    color: langArea.containsMouse ? desk.popupBorder : "transparent"
                                    border.color: active ? desk.popupAccent : desk.popupBorder
                                    border.width: 1

                                    Text {
                                        anchors.centerIn: parent
                                        text: langBtn.modelData.toUpperCase()
                                        color: langBtn.active ? desk.popupAccent : desk.popupText
                                        font.pixelSize: 10
                                        font.weight: langBtn.active ? Font.DemiBold : Font.Normal
                                    }
                                    MouseArea {
                                        id: langArea
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: saved.language = langBtn.modelData
                                    }
                                }
                            }
                        }
                    }
                }
            }

            Rectangle {
                id: comboBadge
                visible: desk.comboShown >= 2 && desk.gameMode === ""
                width: comboText.implicitWidth + 14
                height: 22
                radius: 11
                x: Math.max(8, Math.min(desk.width - width - 8, crab.x + crab.width / 2 - width / 2))
                y: Math.max(8, crab.y - height - 4)
                color: desk.comboIsBest ? desk.popupAccent : desk.popupSurface
                border.color: desk.popupAccent
                border.width: 1

                Text {
                    id: comboText
                    anchors.centerIn: parent
                    text: desk.comboIsBest ? ("×" + desk.comboShown + " ★") : ("×" + desk.comboShown)
                    font.pixelSize: 11
                    font.weight: Font.Bold
                    color: desk.comboIsBest
                        ? ((desk.popupAccent.r * 0.299 + desk.popupAccent.g * 0.587 + desk.popupAccent.b * 0.114) > 0.55 ? "#1c1917" : "#f8f4ee")
                        : desk.popupAccent
                }
            }

            Rectangle {
                id: gameStar
                visible: desk.gameMode === "stars"
                width: 30
                height: 30
                radius: 15
                x: desk.starX - width / 2
                y: desk.starY - height / 2
                color: "#3b2f16"
                border.color: "#ffd36e"
                border.width: 2

                Text {
                    anchors.centerIn: parent
                    text: "★"
                    color: "#ffd36e"
                    font.pixelSize: 18
                    font.bold: true
                }
            }

            Rectangle {
                id: dinoGround
                visible: desk.gameMode === "dino"
                width: desk.width
                height: 2
                x: 0
                y: desk.dinoGroundY
                color: desk.popupAccent
                opacity: 0.7
            }

            Item {
                id: dinoCactus
                visible: desk.gameMode === "dino"
                width: desk.dinoObsW
                height: desk.dinoObsH
                x: Math.round(desk.dinoObsX)
                y: desk.dinoGroundY - desk.dinoObsOffsetY - height

                // Single / tall cactus
                Item {
                    anchors.fill: parent
                    visible: desk.dinoObsType === 0 || desk.dinoObsType === 2
                    Rectangle {
                        anchors.horizontalCenter: parent.horizontalCenter
                        width: Math.round(parent.width * 0.45)
                        height: parent.height
                        radius: 4
                        color: desk.popupAccent
                        border.color: desk.popupSurface
                        border.width: 2
                    }
                    Rectangle {
                        x: 0
                        y: Math.round(parent.height * 0.34)
                        width: Math.round(parent.width * 0.42)
                        height: Math.round(parent.height * 0.28)
                        radius: 3
                        color: desk.popupAccent
                    }
                    Rectangle {
                        x: parent.width - width
                        y: Math.round(parent.height * 0.24)
                        width: Math.round(parent.width * 0.42)
                        height: Math.round(parent.height * 0.28)
                        radius: 3
                        color: desk.popupAccent
                    }
                }

                // Double cactus pair
                Row {
                    anchors.bottom: parent.bottom
                    anchors.horizontalCenter: parent.horizontalCenter
                    spacing: 4
                    visible: desk.dinoObsType === 1
                    Rectangle {
                        width: Math.round((dinoCactus.width - 4) / 2)
                        height: dinoCactus.height
                        radius: 4
                        color: desk.popupAccent
                        border.color: desk.popupSurface
                        border.width: 2
                    }
                    Rectangle {
                        width: Math.round((dinoCactus.width - 4) / 2)
                        height: Math.round(dinoCactus.height * 0.78)
                        anchors.bottom: parent.bottom
                        radius: 4
                        color: desk.popupAccent
                        border.color: desk.popupSurface
                        border.width: 2
                    }
                }

                // Flying drone/bird obstacle
                Item {
                    anchors.fill: parent
                    visible: desk.dinoObsType === 3
                    Rectangle {
                        anchors.verticalCenter: parent.verticalCenter
                        width: parent.width
                        height: Math.round(parent.height * 0.56)
                        radius: 6
                        color: "#ff8da1"
                        border.color: desk.popupSurface
                        border.width: 2
                    }
                    Rectangle {
                        x: Math.round(parent.width * 0.28)
                        y: 0
                        width: Math.round(parent.width * 0.44)
                        height: Math.round(parent.height * 0.48)
                        radius: 3
                        color: "#ff8da1"
                    }
                }
            }

            Rectangle {
                id: osuOverlay
                visible: desk.gameMode === "osu"
                anchors.fill: parent
                color: "#66100d0b"

                Repeater {
                    model: desk.rhythmNotes
                    delegate: Item {
                        id: osuNote
                        required property var modelData
                        readonly property real rem: Math.max(0, (modelData.timeMs - desk.rhythmElapsedMs) / desk.osuApproachMs)
                        x: modelData.x - desk.osuCircleSize / 2
                        y: modelData.y - desk.osuCircleSize / 2
                        width: desk.osuCircleSize
                        height: desk.osuCircleSize

                        Rectangle {
                            anchors.centerIn: parent
                            width: desk.osuCircleSize + 4 + osuNote.rem * 64
                            height: width
                            radius: width / 2
                            color: "transparent"
                            border.color: desk.popupAccent
                            border.width: 3
                            opacity: 0.85
                        }

                        Rectangle {
                            anchors.centerIn: parent
                            width: desk.osuCircleSize
                            height: desk.osuCircleSize
                            radius: width / 2
                            color: desk.popupSurface
                            border.color: "#ffffff"
                            border.width: 3

                            Text {
                                anchors.centerIn: parent
                                text: String((osuNote.modelData.id % 4) + 1)
                                color: desk.popupText
                                font.pixelSize: 18
                                font.weight: Font.Bold
                            }

                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                onPressed: desk.hitOsuCircle(osuNote.modelData.id, osuNote.modelData.timeMs)
                            }
                        }
                    }
                }

                Text {
                    anchors.horizontalCenter: parent.horizontalCenter
                    anchors.verticalCenter: parent.verticalCenter
                    visible: desk.rhythmJudge.length > 0
                    text: desk.rhythmJudge
                    color: desk.rhythmJudge === "MISS" ? "#ff7c94" : desk.popupAccent
                    font.pixelSize: 28
                    font.weight: Font.Bold
                }
            }

            Rectangle {
                id: maniaOverlay
                visible: desk.gameMode === "mania"
                anchors.fill: parent
                color: "#770f0d0c"

                Rectangle {
                    id: maniaBoard
                    width: desk.maniaArenaW
                    height: desk.maniaArenaH
                    x: Math.round((desk.width - width) / 2)
                    y: Math.round((desk.height - height) / 2) + 14
                    radius: 12
                    color: "#e61b1815"
                    border.color: desk.popupBorder
                    border.width: 2
                    clip: true

                    Row {
                        anchors.fill: parent
                        Repeater {
                            model: [
                                { lane: 0, icon: "arrowLeft", key: "D" },
                                { lane: 1, icon: "arrowDown", key: "F" },
                                { lane: 2, icon: "arrowUp", key: "J" },
                                { lane: 3, icon: "arrowRight", key: "K" }
                            ]
                            delegate: Rectangle {
                                id: laneCol
                                required property var modelData
                                readonly property bool lit: desk.laneFlash(modelData.lane)
                                width: desk.maniaArenaW / 4
                                height: desk.maniaArenaH
                                color: lit ? "#33dfd1b6" : (modelData.lane % 2 === 0 ? "#11ffffff" : "transparent")
                                border.color: "#22ffffff"
                                border.width: 1

                                Rectangle {
                                    width: parent.width - 10
                                    height: 54
                                    radius: 10
                                    x: 5
                                    y: desk.maniaHitY - height / 2
                                    color: laneCol.lit ? desk.popupAccent : "#2a2520"
                                    border.color: laneCol.lit ? "#ffffff" : desk.popupText
                                    border.width: 2

                                    VectorIcon {
                                        anchors.centerIn: parent
                                        width: 30
                                        height: 30
                                        name: laneCol.modelData.icon
                                        color: laneCol.lit ? "#1a1714" : desk.popupText
                                    }
                                }

                                Text {
                                    anchors.horizontalCenter: parent.horizontalCenter
                                    y: desk.maniaHitY + 34
                                    text: laneCol.modelData.key
                                    color: desk.popupMuted
                                    font.pixelSize: 12
                                    font.weight: Font.Bold
                                }

                                MouseArea {
                                    anchors.fill: parent
                                    onPressed: desk.hitManiaLane(laneCol.modelData.lane)
                                }
                            }
                        }
                    }

                    Repeater {
                        model: desk.rhythmNotes
                        delegate: Item {
                            id: maniaNote
                            required property var modelData
                            readonly property real progress: 1 - (modelData.timeMs - desk.rhythmElapsedMs) / desk.maniaScrollMs
                            readonly property var arrowNames: ["arrowLeft", "arrowDown", "arrowUp", "arrowRight"]
                            readonly property var arrowColors: ["#ff8da1", "#8cc8ff", "#8ef0b2", "#ffd36e"]
                            width: desk.maniaArenaW / 4 - 12
                            height: 48
                            x: modelData.lane * (desk.maniaArenaW / 4) + 6
                            y: Math.round(progress * desk.maniaHitY - height / 2)

                            Rectangle {
                                anchors.fill: parent
                                radius: 10
                                color: maniaNote.arrowColors[maniaNote.modelData.lane]
                                border.color: "#ffffff"
                                border.width: 2

                                VectorIcon {
                                    anchors.centerIn: parent
                                    width: 30
                                    height: 30
                                    name: maniaNote.arrowNames[maniaNote.modelData.lane]
                                    color: "#1b1714"
                                }
                            }
                        }
                    }

                    Text {
                        anchors.horizontalCenter: parent.horizontalCenter
                        y: Math.round(desk.maniaArenaH * 0.36)
                        visible: desk.rhythmJudge.length > 0
                        text: desk.rhythmJudge
                        color: desk.rhythmJudge === "MISS" ? "#ff7c94" : desk.popupAccent
                        font.pixelSize: 28
                        font.weight: Font.Bold
                    }
                }
            }

            Rectangle {
                id: flapTopPipe
                visible: desk.gameMode === "flap"
                width: 52
                height: Math.max(0, desk.flapGapY - desk.flapGapH / 2)
                x: Math.round(desk.flapPipeX)
                y: 0
                color: desk.popupAccent
                border.color: desk.popupSurface
                border.width: 2
            }

            Rectangle {
                id: flapBottomPipe
                visible: desk.gameMode === "flap"
                width: 52
                height: Math.max(0, desk.height - (desk.flapGapY + desk.flapGapH / 2))
                x: Math.round(desk.flapPipeX)
                y: Math.round(desk.flapGapY + desk.flapGapH / 2)
                color: desk.popupAccent
                border.color: desk.popupSurface
                border.width: 2
            }

            MouseArea {
                anchors.fill: parent
                visible: desk.gameMode === "dino" || desk.gameMode === "flap"
                acceptedButtons: Qt.LeftButton
                z: -1
                onPressed: {
                    if (desk.gameMode === "dino")
                        desk.dinoJumpHeld = true;
                    desk.gameAction();
                }
                onReleased: {
                    if (desk.gameMode === "dino")
                        desk.releaseDinoJump();
                }
            }

            Rectangle {
                id: gameHud
                visible: desk.gameMode !== ""
                width: hudRow.implicitWidth + 24
                height: 36
                radius: 10
                x: Math.round((desk.width - width) / 2)
                y: 16
                color: desk.popupSurface
                border.color: desk.gameNewBest ? desk.popupAccent : desk.popupBorder
                border.width: 1

                Row {
                    id: hudRow
                    anchors.centerIn: parent
                    spacing: 12

                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        text: desk.gameMode === "result"
                            ? (desk.gameNewBest ? (desk.t.newBest + " " + desk.gameScore) : (desk.t.done + ": " + desk.gameScore))
                            : String(desk.gameScore)
                        color: desk.gameNewBest ? desk.popupAccent : desk.popupText
                        font.pixelSize: 13
                        font.weight: Font.Bold
                    }

                    Text {
                        visible: desk.gameMode === "stars" || desk.gameMode === "osu" || desk.gameMode === "mania"
                        anchors.verticalCenter: parent.verticalCenter
                        text: desk.gameTimeLeft + "s"
                        color: desk.popupMuted
                        font.pixelSize: 12
                    }

                    Text {
                        visible: (desk.gameMode === "osu" || desk.gameMode === "mania") && desk.rhythmCombo >= 2
                        anchors.verticalCenter: parent.verticalCenter
                        text: "×" + desk.rhythmCombo
                        color: desk.popupAccent
                        font.pixelSize: 12
                        font.weight: Font.Bold
                    }

                    Text {
                        visible: desk.currentBest() > 0 && desk.gameMode !== "result"
                        anchors.verticalCenter: parent.verticalCenter
                        text: desk.t.best + ": " + desk.currentBest()
                        color: desk.popupMuted
                        font.pixelSize: 12
                    }

                    Rectangle {
                        width: 22
                        height: 22
                        radius: 6
                        anchors.verticalCenter: parent.verticalCenter
                        color: closeGameArea.containsMouse ? desk.popupBorder : "transparent"

                        VectorIcon {
                            anchors.centerIn: parent
                            width: 14
                            height: 14
                            name: "close"
                            color: desk.popupText
                            strokeWidth: 2
                        }
                        MouseArea {
                            id: closeGameArea
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: desk.stopGame()
                        }
                    }
                }
            }

            Rectangle {
                id: banner
                visible: false
                width: Math.min(300, desk.width - 24)
                height: message.implicitHeight + 26
                x: Math.max(12, Math.min(desk.width - width - 12, crab.x + crab.width / 2 - width / 2))
                y: Math.max(12, Math.min(desk.height - height - 12,
                    crab.y - height >= 12 ? crab.y - height : crab.y + crab.height))
                radius: 12
                color: desk.popupSurface
                border.color: desk.popupBorder
                border.width: 1

                Column {
                    id: message
                    anchors.centerIn: parent
                    width: parent.width - 28
                    spacing: 4
                    Text {
                        width: parent.width
                        text: desk.noticeTitle
                        textFormat: Text.PlainText
                        color: desk.popupText
                        font.pixelSize: 15
                        font.bold: true
                        wrapMode: Text.Wrap
                        maximumLineCount: 2
                        elide: Text.ElideRight
                    }
                    Text {
                        width: parent.width
                        visible: text.length > 0
                        text: desk.noticeBody
                        textFormat: Text.PlainText
                        color: desk.popupMuted
                        font.pixelSize: 13
                        wrapMode: Text.Wrap
                        maximumLineCount: 3
                        elide: Text.ElideRight
                    }
                }

                MouseArea {
                    anchors.fill: parent
                    acceptedButtons: Qt.LeftButton | Qt.RightButton
                    cursorShape: Qt.PointingHandCursor
                    onClicked: mouse => {
                        banner.visible = false;
                        if (mouse.button === Qt.LeftButton)
                            focusT3.running = true;
                    }
                }
            }
        }
    }

    PanelWindow {
        id: ghostWindow
        visible: root.dragGhost !== null
        screen: root.dragGhost ? (root.screenByName(root.dragGhost.screenName) ?? root.selectedScreen) : null
        color: "transparent"
        anchors { top: true; bottom: true; left: true; right: true }
        exclusionMode: ExclusionMode.Ignore
        WlrLayershell.namespace: "desktop-crab-ghost"
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
        mask: Region {}

        Item {
            width: Math.round(80 * saved.crabScale)
            height: Math.round(62 * saved.crabScale)
            x: root.dragGhost ? Math.round(root.dragGhost.x) : 0
            y: root.dragGhost ? Math.round(root.dragGhost.y) : 0

            Item {
                anchors.centerIn: parent
                width: 72
                height: 51
                scale: saved.crabScale
                rotation: root.dragGhost ? root.dragGhost.tilt : 0

                ClawdSprite {
                    anchors.fill: parent
                    activity: "walk"
                    facingRight: root.dragGhost ? root.dragGhost.facingRight : true
                }
            }
        }
    }
}
