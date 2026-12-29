pragma ComponentBehavior: Bound
import QtQuick

Canvas {
    id: icon
    property string name: ""
    property color color: "#dfd1b6"
    property real strokeWidth: 2
    width: 16
    height: 16
    onNameChanged: requestPaint()
    onColorChanged: requestPaint()
    onStrokeWidthChanged: requestPaint()
    onWidthChanged: requestPaint()
    onHeightChanged: requestPaint()

    onPaint: {
        const ctx = getContext("2d");
        const w = width;
        const h = height;
        ctx.clearRect(0, 0, w, h);
        ctx.save();
        ctx.strokeStyle = icon.color.toString();
        ctx.fillStyle = icon.color.toString();
        ctx.lineWidth = icon.strokeWidth;
        ctx.lineCap = "round";
        ctx.lineJoin = "round";

        if (name === "chevronRight") {
            ctx.beginPath();
            ctx.moveTo(w * 0.36, h * 0.24);
            ctx.lineTo(w * 0.68, h * 0.50);
            ctx.lineTo(w * 0.36, h * 0.76);
            ctx.stroke();
        } else if (name === "chevronLeft") {
            ctx.beginPath();
            ctx.moveTo(w * 0.64, h * 0.24);
            ctx.lineTo(w * 0.32, h * 0.50);
            ctx.lineTo(w * 0.64, h * 0.76);
            ctx.stroke();
        } else if (name === "chevronDown") {
            ctx.beginPath();
            ctx.moveTo(w * 0.24, h * 0.36);
            ctx.lineTo(w * 0.50, h * 0.68);
            ctx.lineTo(w * 0.76, h * 0.36);
            ctx.stroke();
        } else if (name === "external") {
            ctx.beginPath();
            ctx.moveTo(w * 0.32, h * 0.68);
            ctx.lineTo(w * 0.70, h * 0.30);
            ctx.moveTo(w * 0.44, h * 0.30);
            ctx.lineTo(w * 0.70, h * 0.30);
            ctx.lineTo(w * 0.70, h * 0.56);
            ctx.stroke();
        } else if (name === "close") {
            ctx.beginPath();
            ctx.moveTo(w * 0.28, h * 0.28);
            ctx.lineTo(w * 0.72, h * 0.72);
            ctx.moveTo(w * 0.72, h * 0.28);
            ctx.lineTo(w * 0.28, h * 0.72);
            ctx.stroke();
        } else if (name === "minus") {
            ctx.beginPath();
            ctx.moveTo(w * 0.28, h * 0.50);
            ctx.lineTo(w * 0.72, h * 0.50);
            ctx.stroke();
        } else if (name === "plus") {
            ctx.beginPath();
            ctx.moveTo(w * 0.28, h * 0.50);
            ctx.lineTo(w * 0.72, h * 0.50);
            ctx.moveTo(w * 0.50, h * 0.28);
            ctx.lineTo(w * 0.50, h * 0.72);
            ctx.stroke();
        } else if (name === "folder") {
            ctx.beginPath();
            ctx.moveTo(w * 0.16, h * 0.30);
            ctx.lineTo(w * 0.42, h * 0.30);
            ctx.lineTo(w * 0.52, h * 0.40);
            ctx.lineTo(w * 0.84, h * 0.40);
            ctx.lineTo(w * 0.84, h * 0.76);
            ctx.lineTo(w * 0.16, h * 0.76);
            ctx.closePath();
            ctx.stroke();
        } else if (name === "star") {
            ctx.beginPath();
            const cx = w * 0.5;
            const cy = h * 0.5;
            const outer = Math.min(w, h) * 0.38;
            const inner = outer * 0.45;
            for (let i = 0; i < 10; i++) {
                const r = i % 2 === 0 ? outer : inner;
                const a = -Math.PI / 2 + i * Math.PI / 5;
                if (i === 0)
                    ctx.moveTo(cx + Math.cos(a) * r, cy + Math.sin(a) * r);
                else
                    ctx.lineTo(cx + Math.cos(a) * r, cy + Math.sin(a) * r);
            }
            ctx.closePath();
            ctx.fill();
        } else if (name === "up") {
            ctx.beginPath();
            ctx.moveTo(w * 0.50, h * 0.78);
            ctx.lineTo(w * 0.50, h * 0.24);
            ctx.moveTo(w * 0.28, h * 0.44);
            ctx.lineTo(w * 0.50, h * 0.22);
            ctx.lineTo(w * 0.72, h * 0.44);
            ctx.stroke();
        } else if (name === "dino") {
            ctx.beginPath();
            ctx.moveTo(w * 0.50, h * 0.80);
            ctx.lineTo(w * 0.50, h * 0.24);
            ctx.moveTo(w * 0.50, h * 0.56);
            ctx.lineTo(w * 0.28, h * 0.56);
            ctx.lineTo(w * 0.28, h * 0.40);
            ctx.moveTo(w * 0.50, h * 0.48);
            ctx.lineTo(w * 0.72, h * 0.48);
            ctx.lineTo(w * 0.72, h * 0.34);
            ctx.stroke();
        } else if (name === "flap") {
            ctx.beginPath();
            ctx.moveTo(w * 0.22, h * 0.52);
            ctx.quadraticCurveTo(w * 0.48, h * 0.20, w * 0.78, h * 0.44);
            ctx.quadraticCurveTo(w * 0.54, h * 0.74, w * 0.22, h * 0.52);
            ctx.closePath();
            ctx.stroke();
        } else if (name === "osu") {
            ctx.beginPath();
            ctx.arc(w * 0.5, h * 0.5, Math.min(w, h) * 0.34, 0, Math.PI * 2);
            ctx.stroke();
            ctx.beginPath();
            ctx.arc(w * 0.5, h * 0.5, Math.min(w, h) * 0.14, 0, Math.PI * 2);
            ctx.fill();
        } else if (name === "mania") {
            for (let i = 0; i < 4; i++) {
                const bx = w * (0.20 + i * 0.18);
                const top = h * (i % 2 === 0 ? 0.28 : 0.44);
                ctx.beginPath();
                ctx.moveTo(bx, h * 0.78);
                ctx.lineTo(bx, top);
                ctx.stroke();
            }
        } else if (name === "arrowLeft" || name === "arrowDown" || name === "arrowUp" || name === "arrowRight") {
            ctx.translate(w / 2, h / 2);
            if (name === "arrowLeft") ctx.rotate(Math.PI);
            else if (name === "arrowDown") ctx.rotate(Math.PI / 2);
            else if (name === "arrowUp") ctx.rotate(-Math.PI / 2);
            const r = Math.min(w, h) * 0.38;
            ctx.beginPath();
            ctx.moveTo(-r * 0.9, -r * 0.32);
            ctx.lineTo(r * 0.05, -r * 0.32);
            ctx.lineTo(r * 0.05, -r * 0.82);
            ctx.lineTo(r * 0.95, 0);
            ctx.lineTo(r * 0.05, r * 0.82);
            ctx.lineTo(r * 0.05, r * 0.32);
            ctx.lineTo(-r * 0.9, r * 0.32);
            ctx.closePath();
            ctx.fill();
        }
        ctx.restore();
    }
}
