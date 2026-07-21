import Toybox.WatchUi;
import Toybox.Graphics;
import Toybox.System;
import Toybox.Lang;
import Toybox.Time;
import Toybox.Time.Gregorian;
import Toybox.ActivityMonitor;
import Toybox.Application.Properties;
import Toybox.Math;
import Toybox.SensorHistory;
import Toybox.Weather;

//! Epic Prestige — a luxury chronograph-inspired analog watch face for the
//! Garmin Epix (Gen 2) 47mm AMOLED (416x416). Design goals:
//!   * True-black AMOLED background with a brushed "sunburst" dial baked
//!     into an offscreen bitmap once (not redrawn every frame).
//!   * Dauphine-style faceted hands with a smoothly ticking, power-budget
//!     aware sweep second hand drawn via onPartialUpdate.
//!   * Applied hour indices + fine minute chapter ring.
//!   * Data rings: battery, step goal, live heart rate, temperature.
//!   * Recessed day/date window at 3 o'clock.
//!   * Decorative moon-phase indicator at 9 o'clock.
//!   * Burn-in-safe, legible always-on / low-power face.
class EpicPrestigeView extends WatchUi.WatchFace {

    // Set true by EpicPrestigeApp.onSettingsChanged() to force the cached
    // background bitmap to be rebuilt on the next full update.
    static var themeDirty as Boolean = true;

    private var _width as Number = 0;
    private var _height as Number = 0;
    private var _centerX as Float = 0.0;
    private var _centerY as Float = 0.0;
    private var _radius as Float = 0.0;

    private var _backgroundBitmap as Graphics.BufferedBitmap?;
    private var _cachedThemeId as Number = -1;

    private var _isAwake as Boolean = true;
    private var _partialUpdatesAllowed as Boolean = false;
    private var _prevSecondClip as Array<Number>?;

    private const DAY_NAMES = ["SUN", "MON", "TUE", "WED", "THU", "FRI", "SAT"];

    function initialize() {
        WatchFace.initialize();
        _partialUpdatesAllowed = (WatchUi.WatchFace has :onPartialUpdate);
    }

    function onLayout(dc as Graphics.Dc) as Void {
        _width = dc.getWidth();
        _height = dc.getHeight();
        _centerX = _width / 2.0;
        _centerY = _height / 2.0;
        _radius = (_width < _height ? _width : _height) / 2.0;
    }

    function onShow() as Void {
    }

    function onHide() as Void {
    }

    function onEnterSleep() as Void {
        _isAwake = false;
        WatchUi.requestUpdate();
    }

    function onExitSleep() as Void {
        _isAwake = true;
        WatchUi.requestUpdate();
    }

    function turnOffPartialUpdates() as Void {
        _partialUpdatesAllowed = false;
    }

    // ---------------------------------------------------------------
    // Main draw entry points
    // ---------------------------------------------------------------

    function onUpdate(dc as Graphics.Dc) as Void {
        var deviceSettings = System.getDeviceSettings();
        var burnInProtection = deviceSettings has :requireBurnInProtection
            ? deviceSettings.requireBurnInProtection
            : false;

        ensureBackground();
        dc.drawBitmap(0, 0, _backgroundBitmap);

        var clockTime = System.getClockTime();

        if (!_isAwake && burnInProtection) {
            drawLowPowerFace(dc, clockTime);
            _prevSecondClip = null;
            return;
        }

        drawComplications(dc);
        drawDateWindow(dc);
        drawMoonPhase(dc);
        drawHourMinuteHands(dc, clockTime);

        var showSeconds = Properties.getValue("ShowSweepSeconds") as Boolean;
        if (showSeconds && _isAwake) {
            drawSecondHand(dc, clockTime, false);
        } else {
            _prevSecondClip = null;
        }
    }

    function onPartialUpdate(dc as Graphics.Dc) as Void {
        if (!_partialUpdatesAllowed || !_isAwake) {
            return;
        }
        var showSeconds = Properties.getValue("ShowSweepSeconds") as Boolean;
        if (!showSeconds) {
            return;
        }
        drawSecondHand(dc, System.getClockTime(), true);
    }

    // ---------------------------------------------------------------
    // Background (sunburst dial) — built once per theme into a
    // BufferedBitmap so every regular frame is a cheap single blit.
    // ---------------------------------------------------------------

    private function ensureBackground() as Void {
        var themeId = Properties.getValue("ColorTheme") as Number;
        if (_backgroundBitmap != null && themeId == _cachedThemeId && !themeDirty) {
            return;
        }
        themeDirty = false;
        _cachedThemeId = themeId;

        var ref = Graphics.createBufferedBitmap({
            :width => _width,
            :height => _height,
        });
        _backgroundBitmap = ref.get() as Graphics.BufferedBitmap;
        var bdc = _backgroundBitmap.getDc();
        drawDial(bdc, themeId);
    }

    private function drawDial(dc as Graphics.Dc, themeId as Number) as Void {
        var cx = _centerX;
        var cy = _centerY;
        var r = _radius;

        dc.setColor(Graphics.COLOR_BLACK, Graphics.COLOR_BLACK);
        dc.fillRectangle(0, 0, _width, _height);

        var accent = Theme.accentColor(themeId);
        var secondary = Theme.secondaryColor(themeId);
        var tint = Theme.dialTintColor(themeId);

        // Radial "sunburst" brushed texture: thin alternating spokes fading
        // from a faint theme tint near the rim to pure black at the hub.
        var spokes = 180;
        for (var i = 0; i < spokes; i += 1) {
            var angle = (2 * Math.PI * i) / spokes;
            var shade = (i % 2 == 0) ? tint : blendColor(tint, 0x000000, 0.45);
            dc.setColor(shade, Graphics.COLOR_TRANSPARENT);
            dc.setPenWidth(1);
            var p1 = polar(cx, cy, angle, r * 0.30);
            var p2 = polar(cx, cy, angle, r * 0.93);
            dc.drawLine(p1[0], p1[1], p2[0], p2[1]);
        }

        // Vignette: concentric rings darkening toward the bezel for depth.
        var ringSteps = 24;
        for (var i = 0; i < ringSteps; i += 1) {
            var t = i.toFloat() / ringSteps;
            var ringR = r * (0.95 - 0.15 * t);
            var col = blendColor(0x000000, tint, 0.35 * (1.0 - t));
            dc.setColor(col, Graphics.COLOR_TRANSPARENT);
            dc.setPenWidth(2);
            dc.drawCircle(cx, cy, ringR);
        }

        // Outer bezel ring.
        dc.setColor(secondary, Graphics.COLOR_TRANSPARENT);
        dc.setPenWidth(3);
        dc.drawCircle(cx, cy, r * 0.965);
        dc.setColor(accent, Graphics.COLOR_TRANSPARENT);
        dc.setPenWidth(1);
        dc.drawCircle(cx, cy, r * 0.945);

        // Minute chapter ring: fine ticks, longer/brighter every 5 minutes.
        for (var m = 0; m < 60; m += 1) {
            var angle = (2 * Math.PI * m) / 60.0;
            var isHour = (m % 5 == 0);
            var outer = r * 0.90;
            var inner = isHour ? r * 0.82 : r * 0.87;
            var p1 = polar(cx, cy, angle, inner);
            var p2 = polar(cx, cy, angle, outer);
            dc.setColor(isHour ? accent : secondary, Graphics.COLOR_TRANSPARENT);
            dc.setPenWidth(isHour ? 3 : 1);
            dc.drawLine(p1[0], p1[1], p2[0], p2[1]);
        }

        // Applied hour indices — cushion-shaped batons, longer at 12/3/6/9.
        for (var h = 0; h < 12; h += 1) {
            var angle = (2 * Math.PI * h) / 12.0;
            var cardinal = (h % 3 == 0);
            var outer = r * 0.80;
            var inner = cardinal ? r * 0.66 : r * 0.72;
            var p1 = polar(cx, cy, angle, inner);
            var p2 = polar(cx, cy, angle, outer);
            dc.setColor(accent, Graphics.COLOR_TRANSPARENT);
            dc.setPenWidth(cardinal ? 6 : 4);
            dc.drawLine(p1[0], p1[1], p2[0], p2[1]);
        }

        // Wordmark.
        dc.setColor(secondary, Graphics.COLOR_TRANSPARENT);
        dc.drawText(cx, r * 0.30, Graphics.FONT_XTINY, "EPIC PRESTIGE",
            Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
        dc.drawText(cx, r * 1.66, Graphics.FONT_XTINY, Theme.themeName(themeId) + " - 47MM",
            Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);

        // Static complication ring tracks (dynamic progress arcs draw live
        // on top of these in drawComplications()). Angles are degrees per
        // Dc.drawArc's convention; nudge these two pairs in the simulator
        // if you want the battery/step arcs rotated to a different quadrant.
        drawArcTrack(dc, cx, cy, r * 0.58, 200, 340); // battery track
        drawArcTrack(dc, cx, cy, r * 0.58, 20, 160);  // steps track
    }

    private function drawArcTrack(dc as Graphics.Dc, cx as Float, cy as Float, r as Float,
        startDeg as Number, endDeg as Number) as Void {
        dc.setColor(0x2A2A2A, Graphics.COLOR_TRANSPARENT);
        dc.setPenWidth(4);
        dc.drawArc(cx, cy, r, Graphics.ARC_CLOCKWISE, startDeg, endDeg);
    }

    // ---------------------------------------------------------------
    // Live complications (drawn fresh every frame, cheap primitives only)
    // ---------------------------------------------------------------

    private function drawComplications(dc as Graphics.Dc) as Void {
        var showRings = Properties.getValue("ShowDataRings") as Boolean;
        if (!showRings) {
            return;
        }

        var themeId = Properties.getValue("ColorTheme") as Number;
        var accent = Theme.accentColor(themeId);
        var cx = _centerX;
        var cy = _centerY;
        var r = _radius * 0.58;

        // Battery arc.
        var stats = System.getSystemStats();
        var battery = stats.battery; // 0.0 - 100.0
        var battColor = (battery > 50) ? 0x2ECC71 : ((battery > 20) ? 0xF1C40F : 0xE74C3C);
        var battEnd = 200 + ((340 - 200) * (battery / 100.0)).toNumber();
        dc.setColor(battColor, Graphics.COLOR_TRANSPARENT);
        dc.setPenWidth(4);
        dc.drawArc(cx, cy, r, Graphics.ARC_CLOCKWISE, 200, battEnd);

        // Steps arc.
        var actInfo = ActivityMonitor.getInfo();
        var steps = actInfo.steps != null ? actInfo.steps : 0;
        var goal = (actInfo.stepGoal != null && actInfo.stepGoal > 0) ? actInfo.stepGoal : 10000;
        var stepFrac = steps.toFloat() / goal.toFloat();
        if (stepFrac > 1.0) { stepFrac = 1.0; }
        var stepEnd = 20 + ((160 - 20) * stepFrac).toNumber();
        dc.setColor(accent, Graphics.COLOR_TRANSPARENT);
        dc.setPenWidth(4);
        dc.drawArc(cx, cy, r, Graphics.ARC_CLOCKWISE, 20, stepEnd);

        // Labels near each arc's midpoint (tune the angle constants above
        // and here together in the simulator if you rotate the arcs).
        dc.setColor(Graphics.COLOR_WHITE, Graphics.COLOR_TRANSPARENT);
        var battP = polar(cx, cy, Math.toRadians(220), r);
        dc.drawText(battP[0], battP[1], Graphics.FONT_XTINY, battery.format("%d") + "%",
            Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
        var stepP = polar(cx, cy, Math.toRadians(140), r);
        dc.drawText(stepP[0], stepP[1], Graphics.FONT_XTINY, formatSteps(steps),
            Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);

        drawHeartRateAndTemp(dc);
    }

    private function formatSteps(steps as Number) as String {
        if (steps >= 1000) {
            return (steps / 1000.0).format("%.1f") + "k";
        }
        return steps.toString();
    }

    private function drawHeartRateAndTemp(dc as Graphics.Dc) as Void {
        var hr = readHeartRate();
        var tempStr = readTemperature();

        var y = _centerY + _radius * 0.44;
        var text = "";
        if (hr != null) {
            text += hr.toString() + " bpm";
        }
        if (tempStr != null) {
            text += (text.length() > 0 ? "   " : "") + tempStr;
        }
        if (text.length() > 0) {
            dc.setColor(0xC9D2DB, Graphics.COLOR_TRANSPARENT);
            dc.drawText(_centerX, y, Graphics.FONT_XTINY, text,
                Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
        }

        if (hr != null) {
            drawHeartIcon(dc, _centerX - dc.getTextWidthInPixels(text, Graphics.FONT_XTINY) / 2.0 - 10, y);
        }
    }

    private function drawHeartIcon(dc as Graphics.Dc, x as Float, y as Float) as Void {
        dc.setColor(0xE74C3C, Graphics.COLOR_TRANSPARENT);
        dc.fillCircle(x - 2, y - 1, 3);
        dc.fillCircle(x + 2, y - 1, 3);
        dc.fillPolygon([[x - 5, y], [x + 5, y], [x, y + 6]]);
    }

    private function readHeartRate() as Number? {
        if (!(Toybox has :SensorHistory)) {
            return null;
        }
        if (!(SensorHistory has :getHeartRateHistory)) {
            return null;
        }
        var iterator = SensorHistory.getHeartRateHistory({
            :period => new Time.Duration(1200), // look back up to 20 min for a recent sample
            :order => SensorHistory.ORDER_NEWEST_FIRST,
        });
        if (iterator == null) {
            return null;
        }
        var sample = iterator.next();
        if (sample != null && sample.data != null) {
            return sample.data as Number;
        }
        return null;
    }

    private function readTemperature() as String? {
        if (!(Toybox has :Weather)) {
            return null;
        }
        var conditions = Weather.getCurrentConditions();
        if (conditions == null || conditions.temperature == null) {
            return null;
        }
        var celsius = conditions.temperature as Float;
        var useF = Properties.getValue("TempUnitF") as Boolean;
        if (useF) {
            var f = (celsius * 9.0 / 5.0) + 32.0;
            return f.format("%d") + "°F";
        }
        return celsius.format("%d") + "°C";
    }

    // ---------------------------------------------------------------
    // Date window (3 o'clock, recessed panel)
    // ---------------------------------------------------------------

    private function drawDateWindow(dc as Graphics.Dc) as Void {
        var themeId = Properties.getValue("ColorTheme") as Number;
        var accent = Theme.accentColor(themeId);

        var info = Gregorian.info(Time.now(), Time.FORMAT_SHORT);
        var dow = DAY_NAMES[(info.day_of_week - 1) % 7];
        var dateStr = dow + " " + info.day.toString();

        var w = 60;
        var h = 26;
        var x = _centerX + _radius * 0.60 - w / 2.0;
        var y = _centerY - h / 2.0;

        dc.setColor(0x141414, Graphics.COLOR_TRANSPARENT);
        dc.fillRoundedRectangle(x, y, w, h, 4);
        dc.setColor(accent, Graphics.COLOR_TRANSPARENT);
        dc.setPenWidth(1);
        dc.drawRoundedRectangle(x, y, w, h, 4);

        dc.setColor(Graphics.COLOR_WHITE, Graphics.COLOR_TRANSPARENT);
        dc.drawText(x + w / 2.0, y + h / 2.0, Graphics.FONT_XTINY, dateStr,
            Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
    }

    // ---------------------------------------------------------------
    // Moon phase (9 o'clock, decorative)
    // ---------------------------------------------------------------

    private function drawMoonPhase(dc as Graphics.Dc) as Void {
        var cx = _centerX - _radius * 0.60;
        var cy = _centerY;
        var r = 12.0;
        var phase = moonPhaseFraction();

        var illum = (1 - Math.cos(2 * Math.PI * phase)) / 2.0;
        var waxing = (phase < 0.5);
        var dark = 0x2A2A2A;
        var light = 0xE8E8E8;

        dc.setColor(dark, Graphics.COLOR_TRANSPARENT);
        dc.fillCircle(cx, cy, r);

        dc.setColor(light, Graphics.COLOR_TRANSPARENT);
        dc.setClip((waxing ? cx : cx - r).toNumber(), (cy - r).toNumber(), r.toNumber(), (2 * r).toNumber());
        dc.fillCircle(cx, cy, r);
        dc.clearClip();

        var extra = illum - 0.5;
        var capR = extra.abs() * 2 * r;
        if (extra > 0.02) {
            dc.setColor(light, Graphics.COLOR_TRANSPARENT);
            fillEllipseHalf(dc, cx, cy, capR, r, !waxing);
        } else if (extra < -0.02) {
            dc.setColor(dark, Graphics.COLOR_TRANSPARENT);
            fillEllipseHalf(dc, cx, cy, capR, r, waxing);
        }

        dc.setColor(0x555555, Graphics.COLOR_TRANSPARENT);
        dc.setPenWidth(1);
        dc.drawCircle(cx, cy, r);
    }

    private function fillEllipseHalf(dc as Graphics.Dc, cx as Float, cy as Float,
        rx as Float, ry as Float, rightSide as Boolean) as Void {
        if (rx < 0.5) {
            return;
        }
        var pts = [] as Array<Array<Float>>;
        var steps = 14;
        for (var i = 0; i <= steps; i += 1) {
            var t = -Math.PI / 2 + Math.PI * (i.toFloat() / steps);
            var y = cy + ry * Math.sin(t);
            var xOff = rx * Math.cos(t);
            var x = rightSide ? cx + xOff : cx - xOff;
            pts.add([x, y]);
        }
        dc.fillPolygon(pts);
    }

    //! Simplified synodic-month phase estimate (day resolution — plenty for
    //! a decorative dial indicator). 0 = new, 0.5 = full.
    private function moonPhaseFraction() as Float {
        var info = Gregorian.info(Time.now(), Time.FORMAT_SHORT);
        var jd = julianDay(info.year, info.month, info.day);
        var daysSinceNew = jd - 2451549.5; // reference new moon: 2000-01-06
        var synodic = 29.530588853;
        var phase = daysSinceNew / synodic;
        phase = phase - Math.floor(phase);
        return phase;
    }

    private function julianDay(y as Number, m as Number, d as Number) as Number {
        var a = ((14 - m) / 12).toNumber();
        var yy = y + 4800 - a;
        var mm = m + 12 * a - 3;
        return d + ((153 * mm + 2) / 5).toNumber() + 365 * yy + (yy / 4).toNumber()
            - (yy / 100).toNumber() + (yy / 400).toNumber() - 32045;
    }

    // ---------------------------------------------------------------
    // Hands
    // ---------------------------------------------------------------

    private function drawHourMinuteHands(dc as Graphics.Dc, clockTime as System.ClockTime) as Void {
        var themeId = Properties.getValue("ColorTheme") as Number;
        var accent = Theme.accentColor(themeId);

        var hourAngle = (2 * Math.PI) * (((clockTime.hour % 12) + clockTime.min / 60.0) / 12.0);
        var minAngle = (2 * Math.PI) * ((clockTime.min + clockTime.sec / 60.0) / 60.0);

        var hourPts = handPolygon(hourAngle, -_radius * 0.10, _radius * 0.50, 7.0, 2.5);
        var minPts = handPolygon(minAngle, -_radius * 0.12, _radius * 0.76, 5.5, 2.0);

        dc.setColor(Graphics.COLOR_WHITE, Graphics.COLOR_TRANSPARENT);
        dc.fillPolygon(minPts);
        dc.setColor(0x000000, Graphics.COLOR_TRANSPARENT);
        dc.setPenWidth(1);
        drawPolygonOutline(dc, minPts);

        dc.setColor(accent, Graphics.COLOR_TRANSPARENT);
        dc.fillPolygon(hourPts);
        dc.setColor(0x000000, Graphics.COLOR_TRANSPARENT);
        drawPolygonOutline(dc, hourPts);

        dc.setColor(accent, Graphics.COLOR_TRANSPARENT);
        dc.fillCircle(_centerX, _centerY, 8);
        dc.setColor(0x000000, Graphics.COLOR_TRANSPARENT);
        dc.drawCircle(_centerX, _centerY, 8);
    }

    private function drawSecondHand(dc as Graphics.Dc, clockTime as System.ClockTime, isPartial as Boolean) as Void {
        var themeId = Properties.getValue("ColorTheme") as Number;
        var accent = Theme.accentColor(themeId);
        var angle = (2 * Math.PI) * (clockTime.sec / 60.0);

        var pts = handPolygon(angle, -_radius * 0.16, _radius * 0.80, 1.6, 1.6);
        var bbox = boundsForPoints(pts, _centerX, _centerY, 10.0);

        if (isPartial) {
            var clip = (_prevSecondClip != null) ? unionRect(_prevSecondClip as Array<Number>, bbox) : bbox;
            dc.setClip(clip[0], clip[1], clip[2], clip[3]);
            dc.drawBitmap(0, 0, _backgroundBitmap);
            drawComplications(dc);
            drawDateWindow(dc);
            drawMoonPhase(dc);
            drawHourMinuteHands(dc, clockTime);
        }

        dc.setColor(accent, Graphics.COLOR_TRANSPARENT);
        dc.fillPolygon(pts);
        dc.fillCircle(_centerX, _centerY, 4);

        if (isPartial) {
            dc.clearClip();
        }
        _prevSecondClip = bbox;
    }

    //! Faceted dauphine-style hand: short counterweight tail through the
    //! center hub, tapering to a point near the tip.
    private function handPolygon(angle as Float, tailLen as Float, tipLen as Float,
        widthBase as Float, widthTip as Float) as Array<Array<Float>> {
        return [
            handPoint(angle, tailLen, 0.0),
            handPoint(angle, 0.0, widthBase),
            handPoint(angle, tipLen * 0.82, widthTip),
            handPoint(angle, tipLen, 0.0),
            handPoint(angle, tipLen * 0.82, -widthTip),
            handPoint(angle, 0.0, -widthBase),
        ] as Array<Array<Float>>;
    }

    private function handPoint(angle as Float, length as Float, width as Float) as Array<Float> {
        var s = Math.sin(angle);
        var c = Math.cos(angle);
        var x = _centerX + length * s + width * c;
        var y = _centerY - length * c + width * s;
        return [x, y] as Array<Float>;
    }

    private function drawPolygonOutline(dc as Graphics.Dc, pts as Array<Array<Float>>) as Void {
        var n = pts.size();
        for (var i = 0; i < n; i += 1) {
            var p1 = pts[i];
            var p2 = pts[(i + 1) % n];
            dc.drawLine(p1[0], p1[1], p2[0], p2[1]);
        }
    }

    // ---------------------------------------------------------------
    // Always-on / low-power (burn-in safe) face
    // ---------------------------------------------------------------

    private function drawLowPowerFace(dc as Graphics.Dc, clockTime as System.ClockTime) as Void {
        var use24 = Properties.getValue("Use24Hour") as Boolean;
        var hour = clockTime.hour;
        if (!use24) {
            hour = hour % 12;
            if (hour == 0) { hour = 12; }
        }
        var timeStr = hour.format("%02d") + ":" + clockTime.min.format("%02d");

        dc.setColor(Graphics.COLOR_DK_GRAY, Graphics.COLOR_TRANSPARENT);
        dc.drawText(_centerX, _centerY, Graphics.FONT_NUMBER_MEDIUM, timeStr,
            Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);

        var info = Gregorian.info(Time.now(), Time.FORMAT_SHORT);
        var dateStr = DAY_NAMES[(info.day_of_week - 1) % 7] + " " + info.day.toString();
        dc.drawText(_centerX, _centerY + _radius * 0.34, Graphics.FONT_XTINY, dateStr,
            Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
    }

    // ---------------------------------------------------------------
    // Small math helpers
    // ---------------------------------------------------------------

    private function polar(cx as Float, cy as Float, angle as Float, radius as Float) as Array<Float> {
        return [cx + radius * Math.sin(angle), cy - radius * Math.cos(angle)] as Array<Float>;
    }

    private function blendColor(from as Number, to as Number, t as Float) as Number {
        if (t < 0.0) { t = 0.0; }
        if (t > 1.0) { t = 1.0; }
        var fr = (from >> 16) & 0xFF;
        var fg = (from >> 8) & 0xFF;
        var fb = from & 0xFF;
        var tr = (to >> 16) & 0xFF;
        var tg = (to >> 8) & 0xFF;
        var tb = to & 0xFF;
        var r = (fr + (tr - fr) * t).toNumber();
        var g = (fg + (tg - fg) * t).toNumber();
        var b = (fb + (tb - fb) * t).toNumber();
        return (r << 16) | (g << 8) | b;
    }

    private function boundsForPoints(pts as Array<Array<Float>>, extraX as Float, extraY as Float, pad as Float) as Array<Number> {
        var minX = extraX;
        var maxX = extraX;
        var minY = extraY;
        var maxY = extraY;
        for (var i = 0; i < pts.size(); i += 1) {
            var p = pts[i];
            if (p[0] < minX) { minX = p[0]; }
            if (p[0] > maxX) { maxX = p[0]; }
            if (p[1] < minY) { minY = p[1]; }
            if (p[1] > maxY) { maxY = p[1]; }
        }
        var x = (minX - pad).toNumber();
        var y = (minY - pad).toNumber();
        var w = (maxX - minX + 2 * pad).toNumber();
        var h = (maxY - minY + 2 * pad).toNumber();
        if (x < 0) { x = 0; }
        if (y < 0) { y = 0; }
        if (x + w > _width) { w = _width - x; }
        if (y + h > _height) { h = _height - y; }
        return [x, y, w, h] as Array<Number>;
    }

    private function unionRect(a as Array<Number>, b as Array<Number>) as Array<Number> {
        var x1 = a[0] < b[0] ? a[0] : b[0];
        var y1 = a[1] < b[1] ? a[1] : b[1];
        var x2 = (a[0] + a[2]) > (b[0] + b[2]) ? (a[0] + a[2]) : (b[0] + b[2]);
        var y2 = (a[1] + a[3]) > (b[1] + b[3]) ? (a[1] + a[3]) : (b[1] + b[3]);
        return [x1, y1, x2 - x1, y2 - y1] as Array<Number>;
    }
}
