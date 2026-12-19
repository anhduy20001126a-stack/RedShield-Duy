using System;
using System.Windows;
using System.Windows.Media;
using System.Windows.Threading;

namespace RedShield.Desktop;

/// <summary>
/// Animated KSV shield mark. Idle motion is deliberately subtle; active scans
/// increase the orbital speed, perspective turn and glow intensity.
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
            _phase = (_phase + (IsActive ? 0.055 : 0.0045)) % (Math.PI * 2);
            InvalidateVisual();
        };
        Loaded += (_, _) => UpdateTimer();
        Unloaded += (_, _) => _timer.Stop();
        IsVisibleChanged += (_, _) => UpdateTimer();
    }

    public bool IsActive { get; private set; }

    private void UpdateTimer()
    {
        // Keep a restrained idle movement so the shield never looks like a static placeholder.
        if (IsLoaded && IsVisible)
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
        var radius = size * 0.36;
        var phase = _phase;
        var pulse = IsActive
            ? 0.88 + (0.12 * Math.Sin(phase * 2.1))
            : 0.965 + (0.035 * Math.Sin(phase * 0.45));

        var halo = new RadialGradientBrush
        {
            GradientOrigin = new Point(0.42, 0.34),
            Center = new Point(0.5, 0.5),
            RadiusX = 0.5,
            RadiusY = 0.5
        };
        halo.GradientStops.Add(new GradientStop(Color.FromArgb((byte)(IsActive ? 104 : 58), 163, 107, 255), 0));
        halo.GradientStops.Add(new GradientStop(Color.FromArgb(24, 124, 73, 199), 0.58));
        halo.GradientStops.Add(new GradientStop(Color.FromArgb(0, 10, 7, 18), 1));
        dc.DrawEllipse(halo, null, new Point(cx, cy), radius * 1.48, radius * 1.48);

        // Two orbit paths move at different angles to create parallax.
        dc.PushTransform(new TranslateTransform(cx, cy));
        dc.PushTransform(new RotateTransform(phase * 57.2958));
        var orbitPen = new Pen(new LinearGradientBrush(
            Color.FromArgb(35, 190, 145, 255),
            Color.FromArgb((byte)(IsActive ? 235 : 165), 218, 190, 255), 0),
            Math.Max(1.2, size * 0.014));
        orbitPen.Freeze();
        dc.DrawEllipse(null, orbitPen, new Point(0, 0), radius * 1.28, radius * 0.43);
        dc.Pop();

        dc.PushTransform(new RotateTransform(-phase * 38.0));
        var orbitPen2 = new Pen(new SolidColorBrush(Color.FromArgb(115, 146, 86, 242)), Math.Max(0.8, size * 0.008));
        orbitPen2.DashStyle = DashStyles.Dash;
        dc.DrawEllipse(null, orbitPen2, new Point(0, 0), radius * 1.08, radius * 0.31);
        dc.Pop();

        for (var i = 0; i < 9; i++)
        {
            var angle = (Math.PI * 2 * i / 9) + phase * (i % 2 == 0 ? 1.0 : -0.68);
            var px = Math.Cos(angle) * radius * (1.20 + 0.06 * Math.Sin(phase + i));
            var py = Math.Sin(angle) * radius * 0.68;
            var alpha = (byte)(70 + (i * 15));
            var particle = new SolidColorBrush(Color.FromArgb(alpha, 211, 181, 255));
            dc.DrawEllipse(particle, null, new Point(px, py), size * 0.010, size * 0.010);
        }

        // A brighter moving point makes the orbital movement easy to perceive.
        var glintAngle = phase * 1.75;
        var glint = new Point(
            Math.Cos(glintAngle) * radius * 1.28,
            Math.Sin(glintAngle) * radius * 0.43);
        dc.DrawEllipse(new SolidColorBrush(Color.FromArgb(225, 239, 224, 255)),
            null, glint, size * 0.022, size * 0.022);
        dc.Pop();

        // The shield face turns around its vertical axis and pulses slightly.
        var perspective = IsActive
            ? 0.58 + 0.42 * Math.Abs(Math.Cos(phase))
            : 0.91 + 0.09 * Math.Abs(Math.Cos(phase * 0.45));
        dc.PushTransform(new TranslateTransform(cx, cy));
        dc.PushTransform(new ScaleTransform(perspective, pulse));
        dc.PushTransform(new TranslateTransform(-cx, -cy));

        var shieldGeometry = new StreamGeometry();
        using (var ctx = shieldGeometry.Open())
        {
            ctx.BeginFigure(new Point(cx, cy - radius * 0.82), true, true);
            ctx.LineTo(new Point(cx + radius * 0.72, cy - radius * 0.58), true, false);
            ctx.LineTo(new Point(cx + radius * 0.62, cy + radius * 0.22), true, false);
            ctx.QuadraticBezierTo(new Point(cx + radius * 0.42, cy + radius * 0.70),
                                  new Point(cx, cy + radius * 0.92), true, false);
            ctx.QuadraticBezierTo(new Point(cx - radius * 0.42, cy + radius * 0.70),
                                  new Point(cx - radius * 0.62, cy + radius * 0.22), true, false);
            ctx.LineTo(new Point(cx - radius * 0.72, cy - radius * 0.58), true, false);
        }
        shieldGeometry.Freeze();

        // Layered extrusion gives the emblem a visible 3D side rather than a flat outline.
        for (var depth = 5; depth >= 1; depth--)
        {
            var extrusion = shieldGeometry.Clone();
            var offset = size * 0.008 * depth;
            extrusion.Transform = new TranslateTransform(offset, offset * 1.35);
            var shade = (byte)(115 + (depth * 18));
            dc.DrawGeometry(new SolidColorBrush(Color.FromArgb(shade, 32, 16, 53)), null, extrusion);
        }

        var shadowGeometry = shieldGeometry.Clone();
        shadowGeometry.Transform = new TranslateTransform(size * 0.045, size * 0.055);
        var shadowBrush = new LinearGradientBrush(
            Color.FromArgb(238, 19, 9, 31),
            Color.FromArgb(245, 75, 38, 120), 90);
        dc.DrawGeometry(shadowBrush, null, shadowGeometry);

        var face = new LinearGradientBrush
        {
            StartPoint = new Point(0.15, 0),
            EndPoint = new Point(0.85, 1)
        };
        face.GradientStops.Add(new GradientStop(Color.FromRgb(76, 47, 115), 0));
        face.GradientStops.Add(new GradientStop(Color.FromRgb(27, 17, 43), 0.48));
        face.GradientStops.Add(new GradientStop(Color.FromRgb(8, 5, 15), 1));

        var outerEdge = new Pen(
            new SolidColorBrush(Color.FromArgb(245, 177, 127, 255)),
            Math.Max(2.1, size * 0.034));
        var innerEdge = new Pen(
            new SolidColorBrush(Color.FromArgb(250, 235, 218, 255)),
            Math.Max(1.0, size * 0.012));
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

        // Raised D mark with a second offset stroke to suggest a beveled edge.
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
        var dBrush = new LinearGradientBrush(Color.FromRgb(249, 239, 255), Color.FromRgb(169, 112, 255), 90);
        dc.DrawGeometry(new SolidColorBrush(Color.FromArgb(150, 93, 48, 147)), null,
            new RectangleGeometry(new Rect(dRect.Left + size * 0.012, dRect.Top + size * 0.015,
                dRect.Width, dRect.Height), size * 0.01, size * 0.01));
        dc.DrawGeometry(dBrush, new Pen(new SolidColorBrush(Color.FromArgb(185, 232, 207, 255)),
            Math.Max(0.7, size * 0.009)), dGeometry);

        dc.Pop();
        dc.Pop();
        dc.Pop();
    }
}
