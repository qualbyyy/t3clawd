#!/usr/bin/env python3
"""Windows desktop companion build of t3clawd (PyQt6)."""

import math
import os
from pathlib import Path
import random
import sqlite3
import sys
import time

from PyQt6.QtCore import QPoint, QRect, QSettings, Qt, QTimer
from PyQt6.QtGui import QAction, QPainter, QPixmap, QTransform
from PyQt6.QtWidgets import QApplication, QMenu, QWidget


def asset_path(name: str) -> Path:
    base = Path(getattr(sys, "_MEIPASS", Path(__file__).resolve().parent.parent))
    return base / name


class CrabWindow(QWidget):
    def __init__(self):
        super().__init__()
        self.settings = QSettings("qualbyyy", "t3clawd")
        self.scale_factor = float(self.settings.value("crabScale", 1.0))
        self.roam_enabled = str(self.settings.value("roam", "true")).lower() != "false"
        self.w = int(round(72 * self.scale_factor))
        self.h = int(round(51 * self.scale_factor))

        self.setWindowFlags(
            Qt.WindowType.FramelessWindowHint
            | Qt.WindowType.WindowStaysOnTopHint
            | Qt.WindowType.Tool
        )
        self.setAttribute(Qt.WidgetAttribute.WA_TranslucentBackground, True)
        self.resize(self.w, self.h)

        self.still_px = QPixmap(str(asset_path("clawd-still.png")))
        self.walk_px = QPixmap(str(asset_path("clawd-walk.png")))
        self.wave_px = QPixmap(str(asset_path("clawd-wave.png")))
        self.work_px = QPixmap(str(asset_path("clawd-laptop.png")))

        self.activity = "idle"
        self.facing_right = True
        self.frame = 0
        self.dragging = False
        self.dragged = False
        self.press_offset = QPoint()
        self.recent_motion = []
        self.flying = False
        self.vx = 0.0
        self.vy = 0.0
        self.last_tick = time.monotonic()

        self.db_path = Path(os.environ.get("T3CODE_HOME", Path.home() / ".t3")) / "userdata" / "statev2.sqlite"
        self.agent_working = False

        # Restore saved position inside union of all connected screens
        geo = self.virtual_bounds()
        saved_x = self.settings.value("posX", None)
        saved_y = self.settings.value("posY", None)
        if saved_x is not None and saved_y is not None:
            px, py = int(saved_x), int(saved_y)
        else:
            primary = QApplication.primaryScreen().availableGeometry()
            px = primary.right() - self.w - 40
            py = primary.bottom() - self.h - 12
        self.move(
            max(geo.left(), min(geo.right() - self.w, px)),
            max(geo.top(), min(geo.bottom() - self.h, py)),
        )

        self.anim_timer = QTimer(self)
        self.anim_timer.timeout.connect(self._tick_anim)
        self.anim_timer.start(82)

        self.physics_timer = QTimer(self)
        self.physics_timer.timeout.connect(self._tick_physics)
        self.physics_timer.start(16)

        self.t3_timer = QTimer(self)
        self.t3_timer.timeout.connect(self._poll_t3)
        self.t3_timer.start(2000)
        self._poll_t3()

        self.wave_end_timer = QTimer(self)
        self.wave_end_timer.setSingleShot(True)
        self.wave_end_timer.timeout.connect(self._end_wave)

    def virtual_bounds(self) -> QRect:
        screens = QApplication.screens()
        if not screens:
            return QRect(0, 0, 1280, 720)
        rect = screens[0].geometry()
        for s in screens[1:]:
            rect = rect.united(s.geometry())
        return rect

    def _poll_t3(self):
        if not self.db_path.exists():
            return
        try:
            conn = sqlite3.connect(f"file:{self.db_path}?mode=ro", uri=True, timeout=0.2)
            cur = conn.execute(
                "SELECT 1 FROM orchestration_v2_projection_runs "
                "WHERE status IN ('queued','preparing','starting','running') LIMIT 1"
            )
            working = cur.fetchone() is not None
            conn.close()
            if working != self.agent_working:
                self.agent_working = working
                self.activity = "work" if working else "idle"
                self.frame = 0
                self.update()
        except Exception:
            pass

    def _end_wave(self):
        if self.activity == "wave":
            self.activity = "work" if self.agent_working else "idle"
            self.frame = 0
            self.update()

    def _tick_anim(self):
        if self.activity == "work":
            self.frame = (self.frame + 1) % 16
        elif self.activity == "walk":
            self.frame = (self.frame + 1) % 16
        elif self.activity == "wave":
            if self.frame < 16:
                self.frame += 1
        self.update()

    def _tick_physics(self):
        if not self.flying:
            return
        now = time.monotonic()
        dt = min(0.035, max(0.001, now - self.last_tick))
        self.last_tick = now
        damping = math.exp(-1.75 * dt)
        self.vx *= damping
        self.vy *= damping
        nx = self.x() + self.vx * dt
        ny = self.y() + self.vy * dt
        bounds = self.virtual_bounds()
        if nx <= bounds.left() and self.vx < 0:
            nx = bounds.left()
            self.vx *= -0.78
        elif nx >= bounds.right() - self.w and self.vx > 0:
            nx = bounds.right() - self.w
            self.vx *= -0.78
        if ny <= bounds.top() and self.vy < 0:
            ny = bounds.top()
            self.vy *= -0.82
        elif ny >= bounds.bottom() - self.h and self.vy > 0:
            ny = bounds.bottom() - self.h
            self.vy *= -0.82
        self.facing_right = self.vx >= 0 if abs(self.vx) > 4 else self.facing_right
        self.move(int(round(nx)), int(round(ny)))
        if math.hypot(self.vx, self.vy) < 28:
            self.flying = False
            self.activity = "work" if self.agent_working else "idle"
            self._save_pos()

    def _save_pos(self):
        self.settings.setValue("posX", self.x())
        self.settings.setValue("posY", self.y())

    def paintEvent(self, _event):
        painter = QPainter(self)
        painter.setRenderHint(QPainter.RenderHint.SmoothPixmapTransform, False)
        if self.activity == "work":
            sheet, cw, ch, offset = self.work_px, 34, 23, 17
        elif self.activity == "wave":
            sheet, cw, ch, offset = self.wave_px, 30, 22, 0
        elif self.activity == "walk":
            sheet, cw, ch, offset = self.walk_px, 24, 17, 4
        else:
            painter.drawPixmap(0, 0, self.w, self.h, self.still_px)
            return

        if sheet.isNull():
            painter.drawPixmap(0, 0, self.w, self.h, self.still_px)
            return
        src_y = (self.frame + offset) * ch
        frame_px = sheet.copy(0, src_y, cw, ch)
        if (self.activity == "wave" and self.facing_right) or (self.activity == "walk" and not self.facing_right):
            frame_px = frame_px.transformed(QTransform().scale(-1, 1))
        painter.drawPixmap(0, 0, self.w, self.h, frame_px)

    def mousePressEvent(self, event):
        if event.button() == Qt.MouseButton.LeftButton:
            self.dragging = True
            self.dragged = False
            self.flying = False
            gp = event.globalPosition().toPoint()
            self.press_offset = gp - self.pos()
            self.recent_motion = [(gp, time.monotonic())]
        elif event.button() == Qt.MouseButton.RightButton:
            self._show_menu(event.globalPosition().toPoint())

    def mouseMoveEvent(self, event):
        if not self.dragging:
            return
        gp = event.globalPosition().toPoint()
        self.dragged = True
        now = time.monotonic()
        self.recent_motion.append((gp, now))
        while len(self.recent_motion) > 1 and now - self.recent_motion[0][1] > 0.11:
            self.recent_motion.pop(0)
        dx = gp.x() - self.recent_motion[0][0].x()
        if abs(dx) > 4:
            self.facing_right = dx > 0
        self.activity = "walk"
        self.move(gp - self.press_offset)

    def mouseReleaseEvent(self, event):
        if event.button() != Qt.MouseButton.LeftButton or not self.dragging:
            return
        self.dragging = False
        if not self.dragged:
            if not self.agent_working:
                self.activity = "wave"
                self.frame = 0
                self.wave_end_timer.start(1400)
            self.update()
            return
        first_pt, first_t = self.recent_motion[0]
        last_pt, last_t = self.recent_motion[-1]
        dt = max(0.01, last_t - first_t)
        vx = max(-2400.0, min(2400.0, (last_pt.x() - first_pt.x()) / dt))
        vy = max(-2400.0, min(2400.0, (last_pt.y() - first_pt.y()) / dt))
        if math.hypot(vx, vy) >= 400:
            self.vx = vx
            self.vy = vy
            self.flying = True
            self.last_tick = time.monotonic()
            self.activity = "walk"
        else:
            self.activity = "work" if self.agent_working else "idle"
            self._save_pos()

    def _set_scale(self, factor: float):
        self.scale_factor = factor
        self.settings.setValue("crabScale", factor)
        self.w = int(round(72 * factor))
        self.h = int(round(51 * factor))
        self.resize(self.w, self.h)
        self.update()

    def _show_menu(self, pos: QPoint):
        menu = QMenu(self)
        for label, val in [("Small", 0.8), ("Normal", 1.0), ("Large", 1.25)]:
            act = QAction(f"Size: {label}", self)
            act.triggered.connect(lambda _=False, v=val: self._set_scale(v))
            menu.addAction(act)
        menu.addSeparator()
        quit_act = QAction("Quit", self)
        quit_act.triggered.connect(QApplication.quit)
        menu.addAction(quit_act)
        menu.exec(pos)


def main():
    app = QApplication(sys.argv)
    app.setQuitOnLastWindowClosed(True)
    win = CrabWindow()
    win.show()
    sys.exit(app.exec())


if __name__ == "__main__":
    main()
