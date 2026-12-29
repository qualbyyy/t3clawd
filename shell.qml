pragma ComponentBehavior: Bound
import QtCore
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland

ShellRoot {
    id: root
    readonly property var selectedScreen: {
        if (saved.screenName) {
            for (let i = 0; i < Quickshell.screens.length; i++) {
                if (Quickshell.screens[i].name === saved.screenName)
                    return Quickshell.screens[i];
            }
        }
        return Quickshell.screens[0] ?? null;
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
    }

    PanelWindow {
        id: panel
        screen: root.selectedScreen
        onScreenChanged: {
            crab.roaming = false;
            crab.moving = false;
            crab.flying = false;
            crab.walking = false;
            crab.impact = 0;
            crab.tilt = 0;
        }
        color: "transparent"
        anchors { top: true; bottom: true; left: true; right: true }
        exclusionMode: ExclusionMode.Ignore
        WlrLayershell.namespace: "desktop-crab"
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.keyboardFocus: WlrKeyboardFocus.None

        mask: Region {
            Region {
                width: inbox.visible ? desk.width : 0
                height: inbox.visible ? desk.height : 0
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
        }

        Item {
            id: desk
            anchors.fill: parent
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
                    off: "Off"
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
                    off: "Выкл"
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
                    off: "No"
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
                    off: "Aus"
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
                    off: "オフ"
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
                }
            }

            Item {
                id: crab
                width: Math.round(80 * saved.crabScale)
                height: Math.round(62 * saved.crabScale)
                x: Math.round(moving || flying || roaming ? dragX : desk.dockX)
                y: Math.round(moving || flying || roaming ? dragY : desk.dockY)
                property bool moving: false
                property bool flying: false
                property bool roaming: false
                property bool dragged: false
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
                property real tilt: 0
                property real impact: 0
                property real hopY: 0
                property real shakeX: 0
                property real spinAngle: 0
                property int tapCount: 0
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
                    && !desk.waitingThreads.length && !inbox.visible
                readonly property bool canRoam: saved.roam && !moving && !flying && !sleeping
                    && !dizzy && !wave && !dancing && !loving && !desk.agentWorking && !pointer.pressed
                    && !pointer.containsMouse && !inbox.visible && !banner.visible
                    && !desk.waitingThreads.length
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

                function release(): void {
                    const first = recentMotion[0];
                    const duration = Math.max(8, Math.min(throwWindow, motionTime - first.time)) / 1000;
                    const momentum = Math.exp(-Math.max(0, Date.now() - motionTime - 65) / 70);
                    speedX = Math.max(-2400, Math.min(2400, (lastPointer.x - first.point.x) / duration)) * momentum;
                    speedY = Math.max(-2400, Math.min(2400, (lastPointer.y - first.point.y) / duration)) * momentum;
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
                        const damping = Math.exp(-1.75 * dt);
                        crab.speedX *= damping;
                        crab.speedY *= damping;
                        crab.dragX += crab.speedX * dt;
                        crab.dragY += crab.speedY * dt;

                        if ((crab.dragX <= desk.leftLimit && crab.speedX < 0)
                            || (crab.dragX >= desk.rightLimit && crab.speedX > 0)) {
                            crab.dragX = Math.max(desk.leftLimit, Math.min(desk.rightLimit, crab.dragX));
                            crab.hit(Math.abs(crab.speedX), false);
                            crab.speedX *= -0.76;
                        }
                        if ((crab.dragY <= desk.topLimit && crab.speedY < 0)
                            || (crab.dragY >= desk.bottomLimit && crab.speedY > 0)) {
                            crab.dragY = Math.max(desk.topLimit, Math.min(desk.bottomLimit, crab.dragY));
                            crab.hit(Math.abs(crab.speedY), true);
                            crab.speedY *= -0.83;
                        }
                        crab.face(crab.speedX);
                        const lean = Math.max(-24, Math.min(24, crab.speedX / 64));
                        crab.tilt += (lean - crab.tilt) * Math.min(1, 12 * dt);
                        crab.impact *= Math.exp(-9 * dt);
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
                            if (!crab.wave)
                                reach.restart();
                            return;
                        }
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
                        crab.dragX = Math.max(desk.leftLimit, Math.min(desk.rightLimit, crab.pressOrigin.x + dx));
                        crab.dragY = Math.max(desk.topLimit, Math.min(desk.bottomLimit, crab.pressOrigin.y + dy));
                        crab.moving = true;
                        crab.dragged = true;
                        crab.walking = true;
                        stopWalking.restart();
                    }

                    onReleased: mouse => {
                        if (mouse.button === Qt.LeftButton && crab.moving) {
                            crab.walking = false;
                            crab.release();
                        }
                    }

                    onCanceled: {
                        if (crab.moving)
                            crab.park();
                    }

                    onClicked: mouse => {
                        if (mouse.button === Qt.RightButton) {
                            banner.visible = false;
                            if (inbox.visible) {
                                inbox.visible = false;
                                inbox.settingsOpen = false;
                            } else {
                                inbox.visible = true;
                            }
                        } else if (!crab.dragged) {
                            banner.visible = false;
                            if (inbox.visible) {
                                inbox.visible = false;
                                inbox.settingsOpen = false;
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

                            Text {
                                anchors.right: parent.right
                                anchors.rightMargin: 4
                                anchors.verticalCenter: parent.verticalCenter
                                text: "↗"
                                color: desk.popupMuted
                                font.pixelSize: 12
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
                        Text {
                            anchors.right: parent.right
                            anchors.rightMargin: 6
                            anchors.verticalCenter: parent.verticalCenter
                            text: "↗"
                            color: openT3.containsMouse ? desk.popupText : desk.popupAccent
                            font.pixelSize: 12
                        }
                        MouseArea {
                            id: openT3
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                inbox.visible = false;
                                inbox.settingsOpen = false;
                                focusT3.running = true;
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
                        Text {
                            anchors.right: parent.right
                            anchors.rightMargin: 6
                            anchors.verticalCenter: parent.verticalCenter
                            text: inbox.settingsOpen ? "▾" : "▸"
                            color: desk.popupMuted
                            font.pixelSize: 12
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
}
