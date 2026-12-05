import QtQuick

// Snakes & Ladders for reMarkable (AppLoad frontend-only app).
// 2-4 players, each Human or CPU, pass-and-play on one tablet. No animations (e-ink friendly).
Item {
    id: root

    // Required by AppLoad
    signal close
    function unloading() { cpuTimer.stop() }

    // ---------- constants ----------
    readonly property var names: ["Red", "Blue", "Green", "Purple"]
    readonly property var fills: ["#e53e3e", "#3182ce", "#38a169", "#805ad5"]
    readonly property var modeNames: ["Off", "Human", "CPU"]
    readonly property var squareColors: ["#fde2e4", "#fff1c1", "#d8f3dc", "#cde7f0", "#e5d4ff", "#ffd9b3"]
    readonly property var snakeColors: [["#e53e3e", "#fc8181"], ["#38a169", "#9ae6b4"], ["#805ad5", "#d6bcfa"],
                                        ["#dd6b20", "#fbd38d"], ["#3182ce", "#90cdf4"], ["#d53f8c", "#fbb6ce"],
                                        ["#319795", "#81e6e0"], ["#b7791f", "#f6e05e"], ["#2d3748", "#a0aec0"],
                                        ["#c53030", "#feb2b2"]]
    readonly property var ladderColors: ["#b7791f", "#2b6cb0", "#2f855a", "#b83280", "#6b46c1",
                                         "#c05621", "#2c7a7b", "#9c4221", "#4a5568"]
    readonly property var ladders: [[1, 38], [4, 14], [9, 31], [21, 42], [28, 84], [36, 44], [51, 67], [71, 91], [80, 100]]
    readonly property var snakes: [[16, 6], [47, 26], [49, 11], [56, 53], [62, 19], [64, 60], [87, 24], [93, 73], [95, 75], [98, 78]]
    readonly property var jumpTo: buildJumps()
    readonly property var snakeCircles: buildSnakeCircles()
    readonly property var snakeHeads: buildSnakeHeads()
    readonly property var ladderRects: buildLadderRects()

    // ---------- state ----------
    property int screenMode: 0            // 0 = setup, 1 = game
    property var seatMode: [1, 2, 0, 0]   // per colour: 0 off, 1 human, 2 CPU
    property string setupMsg: ""
    property var pos: [0, 0, 0, 0]        // 0 = not on the board yet, 1..100 = square
    property var pawnXY: []
    property int cur: 0
    property int dice: 0
    property int phase: 0                 // 0 = waiting for a roll, 1 = landed on a snake/ladder, waiting to slide/climb
    property int pendingFrom: 0
    property int pendingTo: 0
    property int winner: -1
    property bool gameOn: false
    property string msg: ""
    readonly property bool isHumanTurn: gameOn && winner < 0 && seatMode[cur] === 1

    // ---------- layout ----------
    readonly property real m: Math.round(width * 0.03)
    readonly property real headerH: Math.round(width * 0.14)
    readonly property real panelMin: Math.round(width * 0.38)
    readonly property real u: Math.max(10, Math.floor(Math.min((width - 2 * m) / 10, (height - headerH - panelMin - m) / 10.9)))
    readonly property real su: Math.min(width, height * 0.5625)

    // LOGIC-BEGIN
    // squares run 1..100 from the bottom-left, left to right, then right to left on the next row up
    function cellOf(s) {
        var r = Math.floor((s - 1) / 10), c = (s - 1) % 10;
        if (r % 2 === 1) c = 9 - c;
        return [c, 9 - r];
    }

    function centerOf(s) {
        var c = cellOf(s);
        return [c[0] + 0.5, c[1] + 0.5];
    }

    function buildJumps() {
        var j = [], i;
        for (i = 0; i <= 100; i++) j.push(0);
        for (i = 0; i < ladders.length; i++) j[ladders[i][0]] = ladders[i][1];
        for (i = 0; i < snakes.length; i++) j[snakes[i][0]] = snakes[i][1];
        return j;
    }

    // snake bodies: a wavy chain of circles from the head square down to the tail square
    function buildSnakeCircles() {
        var out = [];
        for (var si = 0; si < snakes.length; si++) {
            var A = centerOf(snakes[si][0]), B = centerOf(snakes[si][1]);
            var dx = B[0] - A[0], dy = B[1] - A[1], L = Math.sqrt(dx * dx + dy * dy);
            var nx = -dy / L, ny = dx / L;
            var N = Math.max(8, Math.round(L / 0.17));
            var waves = Math.max(1, Math.round(L / 2.4));
            var cols = snakeColors[si % snakeColors.length];
            for (var i = 0; i <= N; i++) {
                var t = i / N, off = 0.27 * Math.sin(2 * Math.PI * waves * t);
                out.push({ x: A[0] + dx * t + nx * off, y: A[1] + dy * t + ny * off,
                           r: 0.17 - 0.07 * t, c: cols[Math.floor(i / 2) % 2] });
            }
        }
        return out;
    }

    function buildSnakeHeads() {
        var out = [];
        for (var si = 0; si < snakes.length; si++) {
            var A = centerOf(snakes[si][0]);
            out.push({ x: A[0], y: A[1], c: snakeColors[si % snakeColors.length][0] });
        }
        return out;
    }

    // ladders: two rails and evenly spaced rungs, each a rotated rectangle (centre x/y, width, height, degrees)
    function buildLadderRects() {
        var out = [];
        for (var li = 0; li < ladders.length; li++) {
            var A = centerOf(ladders[li][0]), B = centerOf(ladders[li][1]);
            var dx = B[0] - A[0], dy = B[1] - A[1], L = Math.sqrt(dx * dx + dy * dy);
            var ang = Math.atan2(dy, dx) * 180 / Math.PI;
            var nx = -dy / L, ny = dx / L, half = 0.16;
            var col = ladderColors[li % ladderColors.length];
            var mx = (A[0] + B[0]) / 2, my = (A[1] + B[1]) / 2;
            for (var side = -1; side <= 1; side += 2)
                out.push({ cx: mx + nx * half * side, cy: my + ny * half * side, w: L, h: 0.08, rot: ang, c: col });
            var count = Math.max(2, Math.floor(L / 0.5));
            for (var k = 0; k < count; k++) {
                var t = (k + 0.5) / count;
                out.push({ cx: A[0] + dx * t, cy: A[1] + dy * t, w: half * 2 + 0.08, h: 0.07, rot: ang + 90, c: col });
            }
        }
        return out;
    }

    function updatePos() {
        var out = [], groups = {}, p;
        for (p = 0; p < 4; p++) {
            var s = pos[p], x, y, key = "";
            if (s === 0) {
                x = 1.6 + p * 1.0;
                y = 10.45;
            } else {
                var c = centerOf(s);
                x = c[0];
                y = c[1];
                key = String(s);
            }
            out.push({ x: x, y: y, s: 0.44, key: key });
            if (key !== "") {
                if (!groups[key]) groups[key] = [];
                groups[key].push(p);
            }
        }
        var offs = [[-0.2, -0.2], [0.2, -0.2], [-0.2, 0.2], [0.2, 0.2]];
        for (var g in groups) {
            var ids = groups[g];
            if (ids.length < 2) continue;
            for (var j = 0; j < ids.length; j++) {
                var t = out[ids[j]];
                t.x += offs[j][0];
                t.y += offs[j][1];
                t.s = 0.34;
            }
        }
        pawnXY = out;
    }

    function setPos(p, v) {
        var a = pos.slice();
        a[p] = v;
        pos = a;
        updatePos();
    }

    function activeCount() {
        var n = 0;
        for (var i = 0; i < 4; i++) if (seatMode[i] !== 0) n++;
        return n;
    }

    function cycleSeat(i) {
        var a = seatMode.slice();
        a[i] = (a[i] + 1) % 3;
        seatMode = a;
        setupMsg = "";
    }

    function nextActive(p) {
        var n = 0;
        do { p = (p + 1) % 4; n++; } while (seatMode[p] === 0 && n < 5);
        return p;
    }

    function maybeCpu() {
        if (gameOn && winner < 0 && screenMode === 1 && seatMode[cur] === 2) cpuTimer.restart();
        else cpuTimer.stop();
    }

    function startGame() {
        if (activeCount() < 2) { setupMsg = "Turn on at least two players."; return; }
        pos = [0, 0, 0, 0];
        winner = -1; dice = 0; phase = 0; pendingFrom = 0; pendingTo = 0;
        cur = 0;
        while (seatMode[cur] === 0) cur++;
        gameOn = true;
        screenMode = 1;
        updatePos();
        msg = names[cur] + " starts." + (seatMode[cur] === 1 ? " Roll the dice." : "");
        maybeCpu();
    }

    // a 6 gives another roll; otherwise play passes on
    function endTurn() {
        if (dice === 6) {
            phase = 0;
            msg += " A 6 - roll again!";
        } else {
            cur = nextActive(cur);
            dice = 0;
            phase = 0;
            msg += " " + names[cur] + "'s turn.";
        }
        maybeCpu();
    }

    function rollDice() {
        if (!gameOn || winner >= 0 || phase !== 0) return;
        dice = 1 + Math.floor(Math.random() * 6);
        var p = cur, from = pos[p], target = from + dice, who = names[p];
        if (target > 100) {
            msg = who + " rolled " + dice + ": needs " + (100 - from) + " or less to finish.";
            endTurn();
            return;
        }
        setPos(p, target);
        if (target === 100) {
            winner = p;
            msg = who + " reaches 100 and wins!";
            cpuTimer.stop();
            return;
        }
        var j = jumpTo[target];
        if (j > 0) {
            pendingFrom = target;
            pendingTo = j;
            phase = 1;
            msg = who + " rolled " + dice + " and landed on " + (j > target ? "a ladder! Climb to " : "a snake! Slide down to ") + j + ".";
            maybeCpu();
            return;
        }
        msg = who + " rolled " + dice + ": square " + target + ".";
        endTurn();
    }

    function doJump() {
        if (!gameOn || winner >= 0 || phase !== 1) return;
        var p = cur, to = pendingTo, who = names[p];
        setPos(p, to);
        phase = 0;
        if (to === 100) {
            winner = p;
            msg = who + " climbs to 100 and wins!";
            cpuTimer.stop();
            return;
        }
        msg = who + (to > pendingFrom ? " climbed to " : " slid down to ") + to + ".";
        endTurn();
    }

    function primaryAction() {
        if (winner >= 0) { startGame(); return; }
        if (!isHumanTurn) return;
        if (phase === 1) doJump();
        else rollDice();
    }

    function cpuStep() {
        if (!(gameOn && winner < 0 && screenMode === 1 && seatMode[cur] === 2)) return;
        if (phase === 1) doJump();
        else rollDice();
    }

    function pipOn(v, i) {
        var t = [[], [4], [0, 8], [0, 4, 8], [0, 2, 6, 8], [0, 2, 4, 6, 8], [0, 2, 3, 5, 6, 8]];
        return v >= 1 && v <= 6 && t[v].indexOf(i) >= 0;
    }
    // LOGIC-END

    Component.onCompleted: updatePos()

    Timer {
        id: cpuTimer
        interval: 1000
        repeat: false
        onTriggered: root.cpuStep()
    }

    // ---------- reusable button ----------
    component Btn: Rectangle {
        id: btn
        property alias label: lbl.text
        property color bg: "white"
        property color fg: "black"
        property bool dim: false
        signal tapped
        radius: 14
        color: dim ? "#e5e7eb" : bg
        border.color: dim ? "#8a8a8a" : "black"
        border.width: 3
        Text {
            id: lbl
            anchors.fill: parent
            anchors.margins: 10
            horizontalAlignment: Text.AlignHCenter
            verticalAlignment: Text.AlignVCenter
            color: btn.dim ? "#8a8a8a" : btn.fg
            font.pixelSize: Math.round(Math.min(btn.height * 0.38, btn.width * 0.22))
            fontSizeMode: Text.Fit
            minimumPixelSize: 10
            wrapMode: Text.NoWrap
            font.bold: true
        }
        MouseArea {
            anchors.fill: parent
            onClicked: if (!btn.dim) btn.tapped()
        }
    }

    Rectangle {
        anchors.fill: parent
        color: "white"
    }

    // ---------- header ----------
    Item {
        id: header
        anchors.top: parent.top
        anchors.left: parent.left
        anchors.right: parent.right
        height: root.headerH

        Text {
            anchors.left: parent.left
            anchors.leftMargin: root.m
            anchors.verticalCenter: parent.verticalCenter
            width: parent.width - 2 * Math.round(root.width * 0.17) - 4 * root.m
            text: "Snakes & Ladders"
            font.pixelSize: Math.round(root.headerH * 0.45)
            fontSizeMode: Text.Fit
            minimumPixelSize: 12
            font.bold: true
            color: "black"
        }
        Btn {
            id: closeBtn
            anchors.right: parent.right
            anchors.rightMargin: root.m
            anchors.verticalCenter: parent.verticalCenter
            width: Math.round(root.width * 0.17)
            height: Math.round(root.headerH * 0.78)
            label: "Close"
            onTapped: root.close()
        }
        Btn {
            anchors.right: closeBtn.left
            anchors.rightMargin: root.m
            anchors.verticalCenter: parent.verticalCenter
            width: Math.round(root.width * 0.17)
            height: Math.round(root.headerH * 0.78)
            label: "Menu"
            onTapped: { cpuTimer.stop(); root.screenMode = 0 }
        }
    }

    // ---------- board ----------
    Item {
        id: board
        width: 10 * root.u
        height: 10.9 * root.u
        x: Math.round((root.width - 10 * root.u) / 2)
        y: root.headerH

        // squares
        Repeater {
            model: 100
            delegate: Rectangle {
                property var cell: root.cellOf(index + 1)
                x: cell[0] * root.u
                y: cell[1] * root.u
                width: root.u
                height: root.u
                color: index === 99 ? "#ecc94b" : (index === 0 ? "#9ae6b4" : root.squareColors[(cell[0] + cell[1]) % 6])
                border.color: "#4a5568"
                border.width: 1
                Text {
                    x: 4
                    y: 2
                    text: index + 1
                    font.pixelSize: Math.round(root.u * 0.27)
                    font.bold: true
                    color: "#2d3748"
                }
            }
        }

        // ladders
        Repeater {
            model: root.ladderRects
            delegate: Rectangle {
                width: modelData.w * root.u
                height: modelData.h * root.u
                x: modelData.cx * root.u - width / 2
                y: modelData.cy * root.u - height / 2
                rotation: modelData.rot
                color: modelData.c
            }
        }

        // snake bodies
        Repeater {
            model: root.snakeCircles
            delegate: Rectangle {
                width: modelData.r * 2 * root.u
                height: width
                radius: width / 2
                x: modelData.x * root.u - width / 2
                y: modelData.y * root.u - height / 2
                color: modelData.c
            }
        }

        // snake heads
        Repeater {
            model: root.snakeHeads
            delegate: Rectangle {
                width: 0.5 * root.u
                height: 0.5 * root.u
                radius: width / 2
                x: modelData.x * root.u - width / 2
                y: modelData.y * root.u - height / 2
                color: modelData.c
                border.color: "black"
                border.width: 2
                Rectangle {
                    x: parent.width * 0.18
                    y: parent.height * 0.22
                    width: parent.width * 0.26
                    height: width
                    radius: width / 2
                    color: "white"
                    border.color: "black"
                    border.width: 1
                }
                Rectangle {
                    x: parent.width * 0.56
                    y: parent.height * 0.22
                    width: parent.width * 0.26
                    height: width
                    radius: width / 2
                    color: "white"
                    border.color: "black"
                    border.width: 1
                }
            }
        }

        // start tray
        Rectangle {
            x: 0
            y: 10 * root.u
            width: 10 * root.u
            height: 0.9 * root.u
            color: "#edf2f7"
            border.color: "#4a5568"
            border.width: 1
            Text {
                x: 8
                anchors.verticalCenter: parent.verticalCenter
                text: "START"
                font.pixelSize: Math.round(root.u * 0.34)
                font.bold: true
                color: "#2d3748"
            }
        }

        // pawns
        Repeater {
            model: 4
            delegate: Rectangle {
                id: pawn
                property var pp: root.pawnXY.length > index ? root.pawnXY[index] : ({ x: 0, y: 0, s: 0.44 })
                visible: root.seatMode[index] !== 0
                width: pp.s * root.u
                height: width
                radius: width / 2
                x: pp.x * root.u - width / 2
                y: pp.y * root.u - height / 2
                z: (root.gameOn && root.cur === index) ? 20 : 10
                color: root.fills[index]
                border.color: "black"
                border.width: 3
                Rectangle {
                    visible: root.gameOn && root.winner < 0 && root.cur === index
                    anchors.fill: parent
                    anchors.margins: -Math.round(root.u * 0.1)
                    radius: width / 2
                    color: "transparent"
                    border.color: "black"
                    border.width: 3
                }
                Text {
                    anchors.centerIn: parent
                    text: index + 1
                    color: "white"
                    font.pixelSize: Math.round(pawn.width * 0.55)
                    font.bold: true
                }
            }
        }

        // outer frame
        Rectangle {
            x: 0
            y: 0
            width: 10 * root.u
            height: 10 * root.u
            color: "transparent"
            border.color: "black"
            border.width: 4
        }
    }

    // ---------- bottom panel ----------
    Item {
        id: panel
        x: 0
        y: root.headerH + 10.9 * root.u + Math.round(root.m / 2)
        width: root.width
        height: root.height - y - root.m
        visible: root.screenMode === 1

        Item {
            id: inner
            width: parent.width
            height: Math.min(parent.height, root.width * 0.45)
            anchors.verticalCenter: parent.verticalCenter

            Rectangle {
                id: diceBox
                x: root.m
                anchors.verticalCenter: parent.verticalCenter
                width: Math.round(inner.height * 0.62)
                height: width
                radius: 22
                color: "white"
                border.width: 8
                border.color: root.fills[root.cur]

                Repeater {
                    model: 9
                    delegate: Rectangle {
                        width: diceBox.width * 0.2
                        height: width
                        radius: width / 2
                        color: "black"
                        x: diceBox.width * (0.1 + (index % 3) * 0.3)
                        y: diceBox.height * (0.1 + Math.floor(index / 3) * 0.3)
                        visible: root.pipOn(root.dice, index)
                    }
                }
                Text {
                    anchors.centerIn: parent
                    visible: root.dice === 0
                    text: "?"
                    font.pixelSize: Math.round(diceBox.width * 0.5)
                    font.bold: true
                    color: "#8a8a8a"
                }
                MouseArea {
                    anchors.fill: parent
                    onClicked: root.primaryAction()
                }
            }

            Item {
                id: info
                x: diceBox.x + diceBox.width + root.m
                width: parent.width - x - root.m
                height: parent.height

                Rectangle {
                    id: swatch
                    x: 0
                    y: Math.round(inner.height * 0.07)
                    width: Math.round(inner.height * 0.14)
                    height: width
                    radius: width / 2
                    color: root.winner >= 0 ? root.fills[root.winner] : root.fills[root.cur]
                    border.color: "black"
                    border.width: 3
                }
                Text {
                    anchors.left: swatch.right
                    anchors.leftMargin: root.m
                    anchors.verticalCenter: swatch.verticalCenter
                    text: root.winner >= 0 ? (root.names[root.winner] + " wins!")
                                           : (root.names[root.cur] + (root.seatMode[root.cur] === 2 ? " (CPU)" : ""))
                    font.pixelSize: Math.round(inner.height * 0.12)
                    font.bold: true
                    color: "black"
                }
                Text {
                    x: 0
                    y: swatch.y + swatch.height + 6
                    width: parent.width
                    height: Math.round(inner.height * 0.36)
                    text: root.msg
                    wrapMode: Text.WordWrap
                    maximumLineCount: 3
                    elide: Text.ElideRight
                    font.pixelSize: Math.round(inner.height * 0.085)
                    color: "black"
                }
                Btn {
                    x: 0
                    width: parent.width
                    height: Math.round(inner.height * 0.26)
                    y: inner.height - height - Math.round(inner.height * 0.07)
                    label: root.winner >= 0 ? "New game"
                           : (root.seatMode[root.cur] === 2 ? "CPU is playing..."
                              : (root.phase === 1 ? (root.pendingTo > root.pendingFrom ? "Climb the ladder" : "Slide down the snake")
                                                  : "Roll dice"))
                    bg: root.winner >= 0 ? "#ecc94b" : (root.phase === 1 ? (root.pendingTo > root.pendingFrom ? "#48bb78" : "#f56565") : "#4299e1")
                    fg: root.winner >= 0 ? "black" : "white"
                    dim: root.winner < 0 && root.seatMode[root.cur] === 2
                    onTapped: root.primaryAction()
                }
            }
        }
    }

    // ---------- setup screen ----------
    Rectangle {
        id: setup
        anchors.fill: parent
        visible: root.screenMode === 0
        color: "white"
        z: 100

        MouseArea { anchors.fill: parent }

        Item {
            id: sc
            width: root.su
            height: root.su / 0.5625
            anchors.horizontalCenter: parent.horizontalCenter
            readonly property real rh: Math.round(width * 0.115)
            readonly property real mg: Math.round(width * 0.04)

            Text {
                id: ttl
                y: sc.mg
                width: parent.width
                horizontalAlignment: Text.AlignHCenter
                text: "Snakes & Ladders"
                font.pixelSize: Math.round(sc.width * 0.095)
                fontSizeMode: Text.Fit
                minimumPixelSize: 12
                font.bold: true
                color: "black"
            }
            Text {
                id: sub
                y: ttl.y + ttl.height
                width: parent.width
                horizontalAlignment: Text.AlignHCenter
                text: "2 to 4 players. Tap a mode to change it."
                font.pixelSize: Math.round(sc.width * 0.04)
                color: "black"
            }

            Repeater {
                model: 4
                delegate: Item {
                    x: sc.mg
                    y: sub.y + sub.height + sc.mg + index * (sc.rh + Math.round(sc.mg * 0.4))
                    width: sc.width - 2 * sc.mg
                    height: sc.rh
                    Rectangle {
                        id: sw2
                        width: sc.rh * 0.7
                        height: width
                        radius: width / 2
                        anchors.verticalCenter: parent.verticalCenter
                        color: root.fills[index]
                        border.color: "black"
                        border.width: 3
                    }
                    Text {
                        anchors.left: sw2.right
                        anchors.leftMargin: sc.mg
                        anchors.verticalCenter: parent.verticalCenter
                        text: root.names[index]
                        font.pixelSize: Math.round(sc.rh * 0.42)
                        font.bold: true
                        color: "black"
                    }
                    Btn {
                        anchors.right: parent.right
                        anchors.verticalCenter: parent.verticalCenter
                        width: Math.round(sc.width * 0.36)
                        height: Math.round(sc.rh * 0.86)
                        label: root.modeNames[root.seatMode[index]]
                        bg: root.seatMode[index] === 0 ? "white" : (root.seatMode[index] === 1 ? "#48bb78" : "#4299e1")
                        fg: root.seatMode[index] === 0 ? "black" : "white"
                        onTapped: root.cycleSeat(index)
                    }
                }
            }

            Text {
                id: setupNote
                y: sub.y + sub.height + sc.mg + 4 * (sc.rh + Math.round(sc.mg * 0.4)) + 4
                width: parent.width
                horizontalAlignment: Text.AlignHCenter
                text: root.setupMsg
                font.pixelSize: Math.round(sc.width * 0.04)
                font.bold: true
                color: "black"
                height: Math.round(sc.width * 0.06)
            }

            Btn {
                id: startBtn
                x: sc.mg
                y: setupNote.y + setupNote.height + 4
                width: sc.width - 2 * sc.mg
                height: sc.rh
                label: "Start new game"
                bg: "#ecc94b"
                onTapped: root.startGame()
            }
            Btn {
                id: resumeBtn
                x: sc.mg
                y: startBtn.y + startBtn.height + Math.round(sc.mg * 0.4)
                width: sc.width - 2 * sc.mg
                height: sc.rh
                visible: root.gameOn && root.winner < 0
                label: "Resume game"
                onTapped: { root.screenMode = 1; root.maybeCpu() }
            }
            Btn {
                x: sc.mg
                y: startBtn.y + startBtn.height + Math.round(sc.mg * 0.4) + (resumeBtn.visible ? sc.rh + Math.round(sc.mg * 0.4) : 0)
                width: sc.width - 2 * sc.mg
                height: sc.rh
                label: "Close"
                onTapped: root.close()
            }

            Text {
                x: sc.mg
                anchors.bottom: parent.bottom
                anchors.bottomMargin: sc.mg
                width: parent.width - 2 * sc.mg
                wrapMode: Text.WordWrap
                font.pixelSize: Math.round(sc.width * 0.032)
                color: "black"
                text: "Roll the dice and move your pawn along the squares from 1 to 100. Land at the bottom of a ladder to climb up it; land on a snake's head to slide down to its tail. A 6 gives another roll. You must roll the exact number to land on 100. First to reach 100 wins."
            }
        }
    }
}
