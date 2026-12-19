using System;
using System.Windows;
using System.Windows.Media;
using System.Windows.Threading;

namespace RedShield.Desktop;

/// <summary>
/// Lightweight vector shield animation. The horizontal scale creates a subtle
/// perspective turn while the orbiting rings give the shield a dimensional look.
/// </summary>
public sealed class KsvShieldVisual : FrameworkElement
{
    private readonly DispatcherTimer _timer;
    private double _phase;

    public KsvShieldVisual()
    {
        SnapsToDevicePixels = true;
        IsHitTestVisible = false;
        _timer = new DispatcherTimer(DispatcherPriority.Render)
        {
            Interval = TimeSpan.FromMilliseconds(32)
        };
        _timer.Tick += (_, _) =>
        {
            _phase = (_phase + 0.035) % (Math.PI * 2);
            InvalidateVisual();
        };
        Loaded += (_, _) => UpdateTimer();
        Unloaded += (_, _) => _timer.Stop();
        IsVisibleChanged += (_, _) => UpdateTimer();
    }

    public bool IsActive { get; set; }

    private void UpdateTimer()
    {
        if (IsLoaded && IsVisible && IsActive)
            _timer.Start();
        else
            _timer.Stop();

        InvalidateVisual();
    }

    public void SetActive(bool active)
    {
        IsActive = active;
        UpdateTimer();
    }

    protected override void OnRender(DrawingContext dc)
    {
        base.OnRender(dc);

        var width = Math.Max(1, ActualWidth);
        var height = Math.Max(1, ActualHeight);
        var size = Math.Min(width, height);
        var cx = width / 2;
        var cy = height / 2;
        var radius = size * 0.39;
        var phase = IsActive ? _phase : 0.30;
        var pulse = IsActive ? 0.90 + (0.10 * Math.Sin(phase * 2)) : 0.94;

        var halo = new RadialGradientBrush
        {
            GradientOrigin = new Point(0.42, 0.38),
            Center = new Point(0.5, 0.5),
            RadiusX = 0.5,
            RadiusY = 0.5
        };
        halo.GradientStops.Add(new GradientStop(Color.FromArgb(74, 163, 107, 255), 0));
        halo.GradientStops.Add(new GradientStop(Color.FromArgb(20, 124, 73, 199), 0.55));
        halo.GradientStops.Add(new GradientStop(Color.FromArgb(0, 10, 7, 18), 1));
        dc.DrawEllipse(halo, null, new Point(cx, cy), radius * 1.25, radius * 1.25);

        // Two elliptical orbit paths rotate in opposite directions.
        dc.PushTransform(new TranslateTransform(cx, cy));
        dc.PushTransform(new RotateTransform(phase * 57.2958));
        var orbitPen = new Pen(new LinearGradientBrush(
            Color.FromArgb(35, 190, 145, 255),
            Color.FromArgb(220, 203, 163, 255), 0), Math.Max(1.2, size * 0.014));
        orbitPen.Freeze();
        dc.DrawEllipse(null, orbitPen, new Point(0, 0), radius * 1.12, radius * 0.40);
        dc.Pop();

        dc.PushTransform(new RotateTransform(-phase * 41.0));
        var orbitPen2 = new Pen(new SolidColorBrush(Color.FromArgb(125, 146, 86, 242)), Math.Max(0.8, size * 0.008));
        orbitPen2.DashStyle = DashStyles.Dash;
        dc.DrawEllipse(null, orbitPen2, new Point(0, 0), radius * 0.96, radius * 0.30);
        dc.Pop();

        // Small moving particles around the shield.
        for (var i = 0; i < 8; i++)
        {
            var angle = (Math.PI * 2 * i / 8) + phase * (i % 2 == 0 ? 1 : -0.7);
            var px = Math.Cos(angle) * radius * (1.08 + 0.10 * Math.Sin(phase + i));
            var py = Math.Sin(angle) * radius * 0.66;
            var particle = new SolidColorBrush(Color.FromArgb((byte)(95 + (i * 14)), 202, 167, 255));
            dc.DrawEllipse(particle, null, new Point(px, py), size * 0.012, size * 0.012);
        }
        dc.Pop();

        // Perspective squeeze around the vertical axis, like a rotating 3D emblem.
        var perspective = IsActive ? 0.68 + 0.32 * Math.Abs(Math.Cos(phase)) : 0.92;
        dc.PushTransform(new TranslateTransform(cx, cy));
        dc.PushTransform(new ScaleTransform(perspective, pulse));
        dc.PushTransform(new TranslateTransform(-cx, -cy));

        var shieldGeometry = new StreamGeometry();
        using (var ctx = shieldGeometry.Open())
        {
            var top = new Point(cx, cy - radius * 0.82);
            ctx.BeginFigure(top, true, true);
            ctx.LineTo(new Point(cx + radius * 0.72, cy - radius * 0.58), true, false);
            ctx.LineTo(new Point(cx + radius * 0.62, cy + radius * 0.22), true, false);
            ctx.QuadraticBezierTo(new Point(cx + radius * 0.42, cy + radius * 0.70),
                                  new Point(cx, cy + radius * 0.92), true, false);
            ctx.QuadraticBezierTo(new Point(cx - radius * 0.42, cy + radius * 0.70),
                                  new Point(cx - radius * 0.62, cy + radius * 0.22), true, false);
            ctx.LineTo(new Point(cx - radius * 0.72, cy - radius * 0.58), true, false);
        }
        shieldGeometry.Freeze();

        var shadowGeometry = shieldGeometry.Clone();
        shadowGeometry.Transform = new TranslateTransform(size * 0.035, size * 0.045);
        var shadowBrush = new LinearGradientBrush(Color.FromArgb(235, 19, 9, 31), Color.FromArgb(245, 65, 33, 102), 90);
        dc.DrawGeometry(shadowBrush, null, shadowGeometry);

        var face = new LinearGradientBrush
        {
            StartPoint = new Point(0.15, 0),
            EndPoint = new Point(0.85, 1)
        };
        face.GradientStops.Add(new GradientStop(Color.FromRgb(50, 32, 76), 0));
        face.GradientStops.Add(new GradientStop(Color.FromRgb(17, 11, 28), 0.50));
        face.GradientStops.Add(new GradientStop(Color.FromRgb(7, 5, 13), 1));

        var outerEdge = new Pen(new SolidColorBrush(Color.FromArgb(235, 163, 107, 255)), Math.Max(2.0, size * 0.035));
        var innerEdge = new Pen(new SolidColorBrush(Color.FromArgb(245, 226, 207, 255)), Math.Max(0.8, size * 0.010));
        dc.DrawGeometry(face, outerEdge, shieldGeometry);

        var insetGeometry = new StreamGeometry();
        using (var ctx = insetGeometry.Open())
        {
            ctx.BeginFigure(new Point(cx, cy - radius * 0.65), false, false);
            ctx.LineTo(new Point(cx + radius * 0.55, cy - radius * 0.47), true, false);
            ctx.LineTo(new Point(cx + radius * 0.47, cy + radius * 0.18), true, false);
            ctx.QuadraticBezierTo(new Point(cx + radius * 0.30, cy + radius * 0.56),
                                  new Point(cx, cy + radius * 0.73), true, false);
            ctx.QuadraticBezierTo(new Point(cx - radius * 0.30, cy + radius * 0.56),
                                  new Point(cx - radius * 0.47, cy + radius * 0.18), true, false);
            ctx.LineTo(new Point(cx - radius * 0.55, cy - radius * 0.47), true, false);
        }
        insetGeometry.Freeze();
        dc.DrawGeometry(null, innerEdge, insetGeometry);

        // A crisp illuminated "D" in the shield face.
        var dBrush = new LinearGradientBrush(Color.FromRgb(244, 231, 255), Color.FromRgb(169, 112, 255), 90);
        var dPen = new Pen(new SolidColorBrush(Color.FromArgb(180, 221, 194, 255)), Math.Max(0.7, size * 0.008));
        var dWidth = radius * 0.62;
        var dHeight = radius * 0.94;
        var dRect = new Rect(cx - dWidth * 0.34, cy - dHeight * 0.48, dWidth, dHeight);
        var dGeometry = new StreamGeometry();
        using (var ctx = dGeometry.Open())
        {
            ctx.BeginFigure(new Point(dRect.Left, dRect.Top), false, false);
            ctx.LineTo(new Point(dRect.Left + dRect.Width * 0.40, dRect.Top), true, false);
            ctx.ArcTo(new Point(dRect.Left + dRect.Width * 0.40, dRect.Bottom),
                      new Size(dRect.Width * 0.48, dRect.Height * 0.50), 0,
                      false, SweepDirection.Clockwise, true, false);
            ctx.LineTo(new Point(dRect.Left, dRect.Bottom), true, false);
            ctx.LineTo(new Point(dRect.Left, dRect.Top), true, false);
        }
        dGeometry.Freeze();
        dc.DrawGeometry(dBrush, dPen, dGeometry);
        dc.Pop();
        dc.Pop();
        dc.Pop();
    }
}
