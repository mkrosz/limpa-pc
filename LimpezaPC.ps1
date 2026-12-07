# LimpezaPC.ps1 - aplicativo Limpa PC (sem IA, só regras fixas).
# Abra pelo atalho "Limpa PC" (Área de Trabalho ou Menu Iniciar).
param([switch]$SelfTest, [string]$SnapshotDir, [string]$Shots)   # -Shots <pasta>: tira os prints do README com dados de exemplo

$Here      = Split-Path -Parent $MyInvocation.MyCommand.Path
$CorePath  = Join-Path $Here 'LimpezaPC-Core.ps1'
$AdminPath = Join-Path $Here 'LimpezaPC-Admin.ps1'
$IconPath  = Join-Path $Here 'assets\icone.png'
$DataDir   = Join-Path $env:LOCALAPPDATA 'LimpezaPC'
. $CorePath

Add-Type -AssemblyName PresentationFramework, PresentationCore, WindowsBase

# ---------- Modelo de dados (C#) ----------
$cs = @'
using System;
using System.ComponentModel;
using System.Collections.ObjectModel;
using System.Globalization;
using System.Runtime.InteropServices;

public static class SizeFmt {
    static readonly CultureInfo Br = new CultureInfo("pt-BR");
    public static string Format(long b) {
        if (b < 0) return "?";
        string[] u = { "B", "KB", "MB", "GB", "TB" };
        double v = b; int i = 0;
        while (v >= 1024 && i < 4) { v /= 1024; i++; }
        if (i == 0) return ((int)v).ToString() + " B";
        string f = v < 10 ? "0.00" : (v < 100 ? "0.0" : "0");
        return v.ToString(f, Br) + " " + u[i];
    }
}

public static class WinFx {
    [DllImport("dwmapi.dll")] static extern int DwmSetWindowAttribute(IntPtr h, int a, ref int v, int s);
    [DllImport("shell32.dll", CharSet = CharSet.Unicode)] static extern int SetCurrentProcessExplicitAppUserModelID(string id);
    public static void Round(IntPtr h) { int v = 2; try { DwmSetWindowAttribute(h, 33, ref v, 4); } catch { } }
    public static void AppId(string id) { try { SetCurrentProcessExplicitAppUserModelID(id); } catch { } }
    [DllImport("kernel32.dll", CharSet = CharSet.Unicode, SetLastError = true)]
    static extern bool GetDiskFreeSpaceEx(string dir, out ulong freeForUser, out ulong total, out ulong totalFree);
    public static long[] Space(string path) {
        ulong a, b, c;
        if (!GetDiskFreeSpaceEx(path, out a, out b, out c)) return null;
        return new long[] { (long)a, (long)b };
    }
    [DllImport("user32.dll")] static extern int GetSystemMetrics(int i);
    public static int FrameThickness() { return GetSystemMetrics(32) + GetSystemMetrics(92); }
}

public abstract class Notifier : INotifyPropertyChanged {
    public event PropertyChangedEventHandler PropertyChanged;
    protected void Raise(string n) { PropertyChangedEventHandler h = PropertyChanged; if (h != null) h(this, new PropertyChangedEventArgs(n)); }
}

public class CleanItem : Notifier {
    private bool _sel;
    public bool IsSelected { get { return _sel; } set { if (_sel != value) { _sel = value; Raise("IsSelected"); } } }
    public string Category { get; set; }
    public string CategoryTitle { get; set; }
    public string Name { get; set; }
    public string Path { get; set; }
    public string Detail { get; set; }
    public string Kind { get; set; }
    public long Size { get; set; }
    public bool NeedsAdmin { get; set; }
    public string Icon { get; set; }
    public string SizeText { get { return SizeFmt.Format(Size); } }
    public string Tip { get { return string.IsNullOrEmpty(Path) ? Name : Path; } }
    // última alteração (do arquivo, ou de qualquer coisa dentro da pasta)
    public DateTime Modified { get; set; }
    public bool HasModified { get { return Modified > DateTime.MinValue; } }
    public bool IsOld { get { return HasModified && (DateTime.Now - Modified).TotalDays >= 365; } }
    public string ModifiedText { get {
        if (!HasModified) return "";
        double d = (DateTime.Now - Modified).TotalDays;
        string ago;
        if (d < 1) ago = "hoje";
        else if (d < 2) ago = "ontem";
        else if (d < 31) ago = "há " + (int)d + " dias";
        else if (d < 365) { int m = (int)(d / 30.4); ago = m <= 1 ? "há 1 mês" : "há " + m + " meses"; }
        else { int y = (int)(d / 365.25); ago = y <= 1 ? "há mais de 1 ano" : "há " + y + " anos"; }
        bool app = Kind == "adb-uninstall";
        return (app ? "Último uso: " : "Última alteração: ") + Modified.ToString("dd'/'MM'/'yyyy") + " (" + ago + ")" + (IsOld ? (app ? " · não usa há muito tempo" : " · não mexe há muito tempo") : "");
    } }
}

public class CleanCategory : Notifier {
    public string Key { get; set; }
    public string Title { get; set; }
    public string Description { get; set; }
    public string Action { get; set; }
    public bool NeedsAdmin { get; set; }
    public string Icon { get; set; }
    private bool _exp;
    public bool Expanded { get { return _exp; } set { if (_exp != value) { _exp = value; Raise("Expanded"); } } }
    private bool _vis = true;
    public bool Visible { get { return _vis; } set { if (_vis != value) { _vis = value; Raise("Visible"); } } }
    public ObservableCollection<CleanItem> Items { get; private set; }
    private bool _bulk;
    public CleanCategory() { Items = new ObservableCollection<CleanItem>(); }
    public void Add(CleanItem it) { Items.Add(it); it.PropertyChanged += OnItem; }
    void OnItem(object s, PropertyChangedEventArgs e) { if (!_bulk) Refresh(); }
    public void Refresh() { Raise("AllSelected"); Raise("SelectedSize"); Raise("SummaryText"); Raise("TotalText"); }
    public long TotalSize { get { long t = 0; foreach (CleanItem i in Items) if (i.Size > 0) t += i.Size; return t; } }
    public long SelectedSize { get { long t = 0; foreach (CleanItem i in Items) if (i.IsSelected && i.Size > 0) t += i.Size; return t; } }
    public int SelectedCount { get { int n = 0; foreach (CleanItem i in Items) if (i.IsSelected) n++; return n; } }
    public string TotalText { get { return SizeFmt.Format(TotalSize); } }
    public string SummaryText { get { return string.Format("{0} de {1} selecionados · {2}", SelectedCount, Items.Count, SizeFmt.Format(SelectedSize)); } }
    public bool? AllSelected {
        get { int c = SelectedCount; if (c == 0) return false; if (c == Items.Count) return true; return null; }
        set { bool target = value == true || (value == false && AllSelected == null); SetAll(target); }
    }
    public void SetAll(bool v) { _bulk = true; foreach (CleanItem i in Items) i.IsSelected = v; _bulk = false; Refresh(); }
}

public class CleanSession : Notifier {
    public ObservableCollection<CleanCategory> Categories { get; private set; }
    public CleanSession() { Categories = new ObservableCollection<CleanCategory>(); }
    public void Add(CleanCategory c) { Categories.Add(c); c.PropertyChanged += OnCat; Refresh(); }
    void OnCat(object s, PropertyChangedEventArgs e) { if (e.PropertyName == "SelectedSize") Refresh(); }
    public void Refresh() { Raise("SelectedSize"); Raise("SelectedCount"); Raise("HasSelection"); Raise("SelectedText"); Raise("SelectedSizeText"); Raise("TotalText"); }
    public long TotalSize { get { long t = 0; foreach (CleanCategory c in Categories) t += c.TotalSize; return t; } }
    public long SelectedSize { get { long t = 0; foreach (CleanCategory c in Categories) t += c.SelectedSize; return t; } }
    public int SelectedCount { get { int n = 0; foreach (CleanCategory c in Categories) n += c.SelectedCount; return n; } }
    public bool HasSelection { get { return SelectedCount > 0; } }
    public string TotalText { get { return SizeFmt.Format(TotalSize); } }
    public string SelectedSizeText { get { return SizeFmt.Format(SelectedSize); } }
    public string SelectedText {
        get {
            int n = SelectedCount;
            if (n == 0) return "Nada selecionado";
            return string.Format("{0} {1} · {2}", n, n == 1 ? "item selecionado" : "itens selecionados", SelectedSizeText);
        }
    }
    public void SetAll(bool v) { foreach (CleanCategory c in Categories) c.SetAll(v); }
}
'@
$scrollCs = @"
using System;
using System.Collections.Generic;
using System.Windows;
using System.Windows.Controls;
using System.Windows.Input;
using System.Windows.Media;

public static class SmoothScroll {
    class State { public double Target; }
    static readonly Dictionary<ScrollViewer, State> Active = new Dictionary<ScrollViewer, State>();
    static bool hooked;
    public static double Step = 0.35;   // 1 'clique' da roda (120) = 42 px

    public static void Attach(Window w) {
        w.AddHandler(UIElement.PreviewMouseWheelEvent, new MouseWheelEventHandler(OnWheel), true);
    }
    static DependencyObject Up(DependencyObject d) {
        if (d is Visual || d is System.Windows.Media.Media3D.Visual3D) return VisualTreeHelper.GetParent(d);
        FrameworkContentElement fce = d as FrameworkContentElement;
        if (fce != null) return fce.Parent;
        return LogicalTreeHelper.GetParent(d);
    }
    static double TargetOf(ScrollViewer sv) { State s; return Active.TryGetValue(sv, out s) ? s.Target : sv.VerticalOffset; }
    static void OnWheel(object sender, MouseWheelEventArgs e) {
        DependencyObject d = e.OriginalSource as DependencyObject;
        ScrollViewer sv = null;
        while (d != null) {
            ScrollViewer c = d as ScrollViewer;
            if (c != null && c.ScrollableHeight > 0) {
                double t = TargetOf(c);
                if ((e.Delta > 0 && t > 0.5) || (e.Delta < 0 && t < c.ScrollableHeight - 0.5)) { sv = c; break; }
            }
            d = Up(d);
        }
        e.Handled = true;
        if (sv == null) return;
        State st;
        if (!Active.TryGetValue(sv, out st)) { st = new State(); st.Target = sv.VerticalOffset; Active[sv] = st; }
        st.Target = Math.Max(0, Math.Min(sv.ScrollableHeight, st.Target - e.Delta * Step));
        if (!hooked) { CompositionTarget.Rendering += OnFrame; hooked = true; }
    }
    static void OnFrame(object sender, EventArgs e) {
        List<ScrollViewer> done = new List<ScrollViewer>();
        foreach (KeyValuePair<ScrollViewer, State> kv in Active) {
            ScrollViewer sv = kv.Key;
            double cur = sv.VerticalOffset, diff = kv.Value.Target - cur;
            if (Math.Abs(diff) < 0.6) { sv.ScrollToVerticalOffset(kv.Value.Target); done.Add(sv); }
            else sv.ScrollToVerticalOffset(cur + diff * 0.22);
        }
        foreach (ScrollViewer sv in done) Active.Remove(sv);
        if (Active.Count == 0) { CompositionTarget.Rendering -= OnFrame; hooked = false; }
    }
}
"@
if (-not ('CleanSession' -as [type])) { Add-Type -TypeDefinition $cs -Language CSharp }
if (-not ('SmoothScroll' -as [type])) {
    $refs = @([Windows.Window].Assembly.Location, [Windows.UIElement].Assembly.Location,
              [Windows.DependencyObject].Assembly.Location, [System.Xaml.XamlReader].Assembly.Location)
    Add-Type -TypeDefinition $scrollCs -Language CSharp -ReferencedAssemblies $refs
}

# ---------- Visual (XAML) ----------
$xaml = @'
<Window xmlns="http://schemas.microsoft.com/winfx/2006/xaml/presentation"
        xmlns:x="http://schemas.microsoft.com/winfx/2006/xaml"
        Title="Limpa PC" Width="1280" Height="800" MinWidth="1000" MinHeight="640"
        WindowStartupLocation="CenterScreen" WindowState="Maximized" WindowStyle="SingleBorderWindow" ResizeMode="CanResize"
        Background="{DynamicResource Content}" Foreground="{DynamicResource Text}"
        FontFamily="Segoe UI Variable Text, Segoe UI" FontSize="13">
  <WindowChrome.WindowChrome>
    <WindowChrome CaptionHeight="76" ResizeBorderThickness="6" GlassFrameThickness="0,0,0,1" CornerRadius="0" UseAeroCaptionButtons="False"/>
  </WindowChrome.WindowChrome>
  <Window.Resources>
    <!-- cores (trocadas pelo modo claro/escuro) -->
    <SolidColorBrush x:Key="Content" Color="#FFFFFF"/>
    <SolidColorBrush x:Key="Sidebar" Color="#FAFAFA"/>
    <SolidColorBrush x:Key="Line" Color="#EDEDEF"/>
    <SolidColorBrush x:Key="Text" Color="#111114"/>
    <SolidColorBrush x:Key="Muted" Color="#8E8E96"/>
    <SolidColorBrush x:Key="Faint" Color="#E4E4E8"/>
    <SolidColorBrush x:Key="Hover" Color="#F3F3F5"/>
    <SolidColorBrush x:Key="Ink" Color="#16161D"/>
    <SolidColorBrush x:Key="InkText" Color="#FFFFFF"/>
    <SolidColorBrush x:Key="InkMuted" Color="#A9A9B3"/>
    <SolidColorBrush x:Key="InkLine" Color="#2B2B35"/>
    <SolidColorBrush x:Key="Panel" Color="#F6F6F8"/>
    <SolidColorBrush x:Key="PanelText" Color="#111114"/>
    <SolidColorBrush x:Key="PanelMuted" Color="#7C7C85"/>
    <SolidColorBrush x:Key="PanelLine" Color="#E6E6EA"/>

    <BooleanToVisibilityConverter x:Key="B2V"/>
    <FontFamily x:Key="Icons">Segoe MDL2 Assets</FontFamily>
    <FontFamily x:Key="Display">Segoe UI Variable Display, Segoe UI</FontFamily>

    <Style TargetType="ScrollBar">
      <Setter Property="Width" Value="8"/>
      <Setter Property="MinWidth" Value="8"/>
      <Setter Property="Template">
        <Setter.Value>
          <ControlTemplate TargetType="ScrollBar">
            <Track x:Name="PART_Track" IsDirectionReversed="True">
              <Track.Thumb>
                <Thumb>
                  <Thumb.Template>
                    <ControlTemplate TargetType="Thumb"><Border Background="{DynamicResource Faint}" CornerRadius="4"/></ControlTemplate>
                  </Thumb.Template>
                </Thumb>
              </Track.Thumb>
            </Track>
          </ControlTemplate>
        </Setter.Value>
      </Setter>
    </Style>

    <Style x:Key="BtnBase" TargetType="Button">
      <Setter Property="Cursor" Value="Hand"/>
      <Setter Property="FontWeight" Value="SemiBold"/>
      <Setter Property="FontSize" Value="14"/>
      <Setter Property="BorderThickness" Value="0"/>
      <Setter Property="WindowChrome.IsHitTestVisibleInChrome" Value="True"/>
      <Setter Property="Template">
        <Setter.Value>
          <ControlTemplate TargetType="Button">
            <Border x:Name="Bd" Background="{TemplateBinding Background}" BorderBrush="{TemplateBinding BorderBrush}"
                    BorderThickness="{TemplateBinding BorderThickness}" CornerRadius="8" Padding="{TemplateBinding Padding}">
              <ContentPresenter HorizontalAlignment="Center" VerticalAlignment="Center"/>
            </Border>
            <ControlTemplate.Triggers>
              <Trigger Property="IsMouseOver" Value="True"><Setter TargetName="Bd" Property="Opacity" Value="0.85"/></Trigger>
              <Trigger Property="IsPressed" Value="True"><Setter TargetName="Bd" Property="Opacity" Value="0.7"/></Trigger>
              <Trigger Property="IsEnabled" Value="False"><Setter TargetName="Bd" Property="Opacity" Value="0.35"/></Trigger>
            </ControlTemplate.Triggers>
          </ControlTemplate>
        </Setter.Value>
      </Setter>
    </Style>
    <Style x:Key="BtnDark" TargetType="Button" BasedOn="{StaticResource BtnBase}">
      <Setter Property="Background" Value="{DynamicResource Ink}"/>
      <Setter Property="Foreground" Value="{DynamicResource InkText}"/>
      <Setter Property="Padding" Value="28,13"/>
    </Style>
    <Style x:Key="BtnOutline" TargetType="Button" BasedOn="{StaticResource BtnBase}">
      <Setter Property="Background" Value="{DynamicResource Content}"/>
      <Setter Property="Foreground" Value="{DynamicResource Text}"/>
      <Setter Property="BorderBrush" Value="{DynamicResource Text}"/>
      <Setter Property="BorderThickness" Value="1.5"/>
      <Setter Property="Padding" Value="28,12"/>
    </Style>
    <Style x:Key="BtnSoft" TargetType="Button" BasedOn="{StaticResource BtnBase}">
      <Setter Property="Background" Value="{DynamicResource Content}"/>
      <Setter Property="Foreground" Value="{DynamicResource Text}"/>
      <Setter Property="BorderBrush" Value="{DynamicResource Line}"/>
      <Setter Property="BorderThickness" Value="1"/>
      <Setter Property="Padding" Value="16,10"/>
      <Setter Property="FontWeight" Value="Normal"/>
      <Setter Property="FontSize" Value="13"/>
    </Style>
    <Style x:Key="BtnSquare" TargetType="Button" BasedOn="{StaticResource BtnBase}">
      <Setter Property="Background" Value="{DynamicResource Sidebar}"/>
      <Setter Property="Foreground" Value="{DynamicResource Text}"/>
      <Setter Property="BorderBrush" Value="{DynamicResource Line}"/>
      <Setter Property="BorderThickness" Value="1"/>
      <Setter Property="Width" Value="46"/>
      <Setter Property="Height" Value="46"/>
      <Setter Property="FontFamily" Value="{StaticResource Icons}"/>
      <Setter Property="FontWeight" Value="Normal"/>
      <Setter Property="FontSize" Value="15"/>
    </Style>
    <Style x:Key="BtnWin" TargetType="Button">
      <Setter Property="Width" Value="46"/>
      <Setter Property="Height" Value="34"/>
      <Setter Property="FontFamily" Value="{StaticResource Icons}"/>
      <Setter Property="FontSize" Value="10"/>
      <Setter Property="Foreground" Value="{DynamicResource Text}"/>
      <Setter Property="WindowChrome.IsHitTestVisibleInChrome" Value="True"/>
      <Setter Property="Template">
        <Setter.Value>
          <ControlTemplate TargetType="Button">
            <Border x:Name="Bd" Background="Transparent" CornerRadius="6">
              <ContentPresenter HorizontalAlignment="Center" VerticalAlignment="Center"/>
            </Border>
            <ControlTemplate.Triggers>
              <Trigger Property="IsMouseOver" Value="True"><Setter TargetName="Bd" Property="Background" Value="{DynamicResource Hover}"/></Trigger>
            </ControlTemplate.Triggers>
          </ControlTemplate>
        </Setter.Value>
      </Setter>
    </Style>
    <Style x:Key="BtnWinClose" TargetType="Button" BasedOn="{StaticResource BtnWin}">
      <Setter Property="Template">
        <Setter.Value>
          <ControlTemplate TargetType="Button">
            <Border x:Name="Bd" Background="Transparent" CornerRadius="6">
              <ContentPresenter HorizontalAlignment="Center" VerticalAlignment="Center"/>
            </Border>
            <ControlTemplate.Triggers>
              <Trigger Property="IsMouseOver" Value="True">
                <Setter TargetName="Bd" Property="Background" Value="#E81123"/>
                <Setter Property="Foreground" Value="White"/>
              </Trigger>
            </ControlTemplate.Triggers>
          </ControlTemplate>
        </Setter.Value>
      </Setter>
    </Style>

    <Style x:Key="Nav" TargetType="RadioButton">
      <Setter Property="Foreground" Value="{DynamicResource Muted}"/>
      <Setter Property="Cursor" Value="Hand"/>
      <Setter Property="FontSize" Value="15"/>
      <Setter Property="Margin" Value="0,0,0,6"/>
      <Setter Property="GroupName" Value="nav"/>
      <Setter Property="Template">
        <Setter.Value>
          <ControlTemplate TargetType="RadioButton">
            <Border x:Name="Bd" CornerRadius="10" Padding="14,12" Background="Transparent">
              <StackPanel Orientation="Horizontal">
                <TextBlock Text="{Binding Tag, RelativeSource={RelativeSource TemplatedParent}}" FontFamily="{StaticResource Icons}"
                           FontSize="17" VerticalAlignment="Center"/>
                <ContentPresenter Margin="14,0,0,0" VerticalAlignment="Center"/>
              </StackPanel>
            </Border>
            <ControlTemplate.Triggers>
              <Trigger Property="IsMouseOver" Value="True"><Setter Property="Foreground" Value="{DynamicResource Text}"/></Trigger>
              <Trigger Property="IsChecked" Value="True">
                <Setter TargetName="Bd" Property="Background" Value="{DynamicResource Hover}"/>
                <Setter Property="Foreground" Value="{DynamicResource Text}"/>
                <Setter Property="FontWeight" Value="SemiBold"/>
              </Trigger>
              <Trigger Property="IsEnabled" Value="False"><Setter Property="Opacity" Value="0.4"/></Trigger>
            </ControlTemplate.Triggers>
          </ControlTemplate>
        </Setter.Value>
      </Setter>
    </Style>

    <Style x:Key="Check" TargetType="CheckBox">
      <Setter Property="Cursor" Value="Hand"/>
      <Setter Property="Template">
        <Setter.Value>
          <ControlTemplate TargetType="CheckBox">
            <Border x:Name="Bx" Width="22" Height="22" CornerRadius="6" BorderThickness="1.5" BorderBrush="{DynamicResource Muted}" Background="Transparent">
              <TextBlock x:Name="Gl" Text="" FontFamily="{StaticResource Icons}" FontSize="11" Foreground="{DynamicResource InkText}"
                         HorizontalAlignment="Center" VerticalAlignment="Center"/>
            </Border>
            <ControlTemplate.Triggers>
              <Trigger Property="IsChecked" Value="True">
                <Setter TargetName="Bx" Property="Background" Value="{DynamicResource Ink}"/>
                <Setter TargetName="Bx" Property="BorderBrush" Value="{DynamicResource Ink}"/>
                <Setter TargetName="Gl" Property="Text" Value="&#xE73E;"/>
              </Trigger>
              <Trigger Property="IsChecked" Value="{x:Null}">
                <Setter TargetName="Bx" Property="Background" Value="{DynamicResource Ink}"/>
                <Setter TargetName="Bx" Property="BorderBrush" Value="{DynamicResource Ink}"/>
                <Setter TargetName="Gl" Property="Text" Value="&#xE738;"/>
              </Trigger>
              <Trigger Property="IsMouseOver" Value="True"><Setter TargetName="Bx" Property="BorderBrush" Value="{DynamicResource Text}"/></Trigger>
            </ControlTemplate.Triggers>
          </ControlTemplate>
        </Setter.Value>
      </Setter>
    </Style>

    <Style x:Key="Chip" TargetType="RadioButton">
      <Setter Property="Cursor" Value="Hand"/>
      <Setter Property="Foreground" Value="{DynamicResource Text}"/>
      <Setter Property="Margin" Value="0,0,8,8"/>
      <Setter Property="Template">
        <Setter.Value>
          <ControlTemplate TargetType="RadioButton">
            <Border x:Name="Bd" CornerRadius="8" BorderThickness="1" BorderBrush="{DynamicResource Line}" Background="{DynamicResource Content}" Padding="13,6">
              <ContentPresenter/>
            </Border>
            <ControlTemplate.Triggers>
              <Trigger Property="IsMouseOver" Value="True"><Setter TargetName="Bd" Property="BorderBrush" Value="{DynamicResource Muted}"/></Trigger>
              <Trigger Property="IsChecked" Value="True">
                <Setter TargetName="Bd" Property="Background" Value="{DynamicResource Ink}"/>
                <Setter TargetName="Bd" Property="BorderBrush" Value="{DynamicResource Ink}"/>
                <Setter Property="Foreground" Value="{DynamicResource InkText}"/>
              </Trigger>
            </ControlTemplate.Triggers>
          </ControlTemplate>
        </Setter.Value>
      </Setter>
    </Style>

    <Style x:Key="Chevron" TargetType="ToggleButton">
      <Setter Property="Cursor" Value="Hand"/>
      <Setter Property="Template">
        <Setter.Value>
          <ControlTemplate TargetType="ToggleButton">
            <Border x:Name="Bd" Width="34" Height="34" CornerRadius="17" BorderThickness="1" BorderBrush="{DynamicResource Line}" Background="{DynamicResource Content}">
              <TextBlock x:Name="Gl" Text="&#xE70D;" FontFamily="{StaticResource Icons}" FontSize="11" Foreground="{DynamicResource Text}"
                         HorizontalAlignment="Center" VerticalAlignment="Center"/>
            </Border>
            <ControlTemplate.Triggers>
              <Trigger Property="IsChecked" Value="True"><Setter TargetName="Gl" Property="Text" Value="&#xE70E;"/></Trigger>
              <Trigger Property="IsMouseOver" Value="True"><Setter TargetName="Bd" Property="Background" Value="{DynamicResource Hover}"/></Trigger>
            </ControlTemplate.Triggers>
          </ControlTemplate>
        </Setter.Value>
      </Setter>
    </Style>

    <Style x:Key="Card" TargetType="Border">
      <Setter Property="Background" Value="{DynamicResource Content}"/>
      <Setter Property="BorderBrush" Value="{DynamicResource Line}"/>
      <Setter Property="BorderThickness" Value="1"/>
      <Setter Property="CornerRadius" Value="12"/>
    </Style>
    <Style x:Key="InkCard" TargetType="Border">
      <Setter Property="Background" Value="{DynamicResource Panel}"/>
      <Setter Property="BorderBrush" Value="{DynamicResource PanelLine}"/>
      <Setter Property="BorderThickness" Value="1"/>
      <Setter Property="CornerRadius" Value="12"/>
    </Style>
    <Style x:Key="H1" TargetType="TextBlock">
      <Setter Property="FontFamily" Value="{StaticResource Display}"/>
      <Setter Property="FontWeight" Value="SemiBold"/>
      <Setter Property="FontSize" Value="30"/>
    </Style>
    <Style x:Key="Sub" TargetType="TextBlock">
      <Setter Property="Foreground" Value="{DynamicResource Muted}"/>
      <Setter Property="FontSize" Value="14"/>
    </Style>
    <Style x:Key="Stroke" TargetType="Shape">
      <Setter Property="Stroke" Value="{DynamicResource Text}"/>
      <Setter Property="StrokeThickness" Value="3.5"/>
      <Setter Property="StrokeLineJoin" Value="Round"/>
      <Setter Property="StrokeStartLineCap" Value="Round"/>
      <Setter Property="StrokeEndLineCap" Value="Round"/>
    </Style>
    <Style x:Key="Sparkle" TargetType="Path">
      <Setter Property="Fill" Value="{DynamicResource Faint}"/>
      <Setter Property="Data" Value="M0,-12 Q1.5,-1.5 12,0 Q1.5,1.5 0,12 Q-1.5,1.5 -12,0 Q-1.5,-1.5 0,-12 Z"/>
    </Style>
    <Style x:Key="StatIcon" TargetType="Border">
      <Setter Property="Width" Value="38"/>
      <Setter Property="Height" Value="38"/>
      <Setter Property="CornerRadius" Value="19"/>
      <Setter Property="BorderThickness" Value="1"/>
      <Setter Property="BorderBrush" Value="{DynamicResource PanelLine}"/>
      <Setter Property="VerticalAlignment" Value="Top"/>
    </Style>
    <Style x:Key="DevPick" TargetType="Button">
      <Setter Property="Cursor" Value="Hand"/>
      <Setter Property="Foreground" Value="{DynamicResource Text}"/>
      <Setter Property="WindowChrome.IsHitTestVisibleInChrome" Value="True"/>
      <Setter Property="Template">
        <Setter.Value>
          <ControlTemplate TargetType="Button">
            <Border x:Name="Bd" Background="Transparent" BorderBrush="Transparent" BorderThickness="1" CornerRadius="10" Padding="12,8">
              <ContentPresenter/>
            </Border>
            <ControlTemplate.Triggers>
              <Trigger Property="IsMouseOver" Value="True"><Setter TargetName="Bd" Property="Background" Value="{DynamicResource Hover}"/><Setter TargetName="Bd" Property="BorderBrush" Value="{DynamicResource Line}"/></Trigger>
              <Trigger Property="IsEnabled" Value="False"><Setter TargetName="Bd" Property="Opacity" Value="0.5"/></Trigger>
            </ControlTemplate.Triggers>
          </ControlTemplate>
        </Setter.Value>
      </Setter>
    </Style>
    <Style x:Key="DevItem" TargetType="Button">
      <Setter Property="Cursor" Value="Hand"/>
      <Setter Property="Background" Value="Transparent"/>
      <Setter Property="Foreground" Value="{DynamicResource Text}"/>
      <Setter Property="HorizontalContentAlignment" Value="Stretch"/>
      <Setter Property="Template">
        <Setter.Value>
          <ControlTemplate TargetType="Button">
            <Border x:Name="Bd" Background="{TemplateBinding Background}" CornerRadius="8" Padding="12,9">
              <ContentPresenter/>
            </Border>
            <ControlTemplate.Triggers>
              <Trigger Property="IsMouseOver" Value="True"><Setter TargetName="Bd" Property="Background" Value="{DynamicResource Hover}"/></Trigger>
            </ControlTemplate.Triggers>
          </ControlTemplate>
        </Setter.Value>
      </Setter>
    </Style>
  </Window.Resources>

  <Grid>
    <Border x:Name="Root" Background="{DynamicResource Content}" BorderBrush="{DynamicResource Line}" BorderThickness="0">
      <Grid>
        <Grid.ColumnDefinitions>
          <ColumnDefinition Width="250"/>
          <ColumnDefinition Width="*"/>
        </Grid.ColumnDefinitions>

        <!-- ===== Barra lateral ===== -->
        <Border Background="{DynamicResource Sidebar}" BorderBrush="{DynamicResource Line}" BorderThickness="0,0,1,0">
          <Grid>
            <Grid.RowDefinitions>
              <RowDefinition Height="76"/>
              <RowDefinition Height="*"/>
              <RowDefinition Height="64"/>
            </Grid.RowDefinitions>
            <StackPanel Orientation="Horizontal" Margin="26,0,0,0" VerticalAlignment="Center">
              <Image x:Name="LogoImg" Width="40" Height="40" RenderOptions.BitmapScalingMode="HighQuality"/>
<TextBlock Text="Limpa PC" FontFamily="{StaticResource Display}" FontWeight="SemiBold" FontSize="18" Margin="12,0,0,0" VerticalAlignment="Center"/>
            </StackPanel>
            <StackPanel x:Name="NavPanel" Grid.Row="1" Margin="14,40,14,0">
              <RadioButton x:Name="NavHome" Style="{StaticResource Nav}" Tag="&#xE80F;" Content="Painel" IsChecked="True"/>
              <RadioButton x:Name="NavItems" Style="{StaticResource Nav}" Tag="&#xE8FD;" Content="Itens encontrados" IsEnabled="False"/>
              <RadioButton x:Name="NavHistory" Style="{StaticResource Nav}" Tag="&#xE81C;" Content="Histórico"/>
              <RadioButton x:Name="NavAbout" Style="{StaticResource Nav}" Tag="&#xE946;" Content="Como funciona"/>
            </StackPanel>
            <Border Grid.Row="2" BorderBrush="{DynamicResource Line}" BorderThickness="0,1,0,0">
              <StackPanel Orientation="Horizontal" Margin="28,0,0,0" VerticalAlignment="Center">
                <TextBlock Text="&#xE73E;" FontFamily="{StaticResource Icons}" FontSize="11" Foreground="{DynamicResource Muted}" VerticalAlignment="Center"/>
                <TextBlock Text="Versão 2 · feito sem IA" Foreground="{DynamicResource Muted}" FontSize="12" Margin="8,0,0,0"/>
              </StackPanel>
            </Border>
          </Grid>
        </Border>

        <!-- ===== Conteúdo ===== -->
        <Grid Grid.Column="1">
          <Grid.RowDefinitions>
            <RowDefinition Height="76"/>
            <RowDefinition Height="*"/>
            <RowDefinition Height="64"/>
          </Grid.RowDefinitions>

          <!-- barra do topo -->
          <Border BorderBrush="{DynamicResource Line}" BorderThickness="0,0,0,1">
            <Grid Margin="40,0,14,0">
              <Grid.ColumnDefinitions>
                <ColumnDefinition Width="*"/><ColumnDefinition Width="Auto"/><ColumnDefinition Width="Auto"/>
              </Grid.ColumnDefinitions>
              <StackPanel Orientation="Horizontal" VerticalAlignment="Center" HorizontalAlignment="Left">
                <Button x:Name="BtnDevice" Style="{StaticResource DevPick}" ToolTip="Escolher o dispositivo para limpar">
                  <StackPanel Orientation="Horizontal">
                    <TextBlock x:Name="DevIcon" Text="&#xEDA2;" FontFamily="{StaticResource Icons}" FontSize="16" VerticalAlignment="Center"/>
                    <TextBlock x:Name="DiskInfo" FontSize="14" Margin="10,0,0,0" VerticalAlignment="Center"/>
                    <TextBlock Text="&#xE70D;" FontFamily="{StaticResource Icons}" FontSize="10" Margin="12,1,0,0" VerticalAlignment="Center" Foreground="{DynamicResource Muted}"/>
                  </StackPanel>
                </Button>
                <Popup x:Name="DevPopup" PlacementTarget="{Binding ElementName=BtnDevice}" Placement="Bottom" VerticalOffset="6"
                       StaysOpen="False" AllowsTransparency="True" PopupAnimation="Fade">
                  <Border Background="{DynamicResource Content}" BorderBrush="{DynamicResource Line}" BorderThickness="1" CornerRadius="12" Padding="8" MinWidth="380" Margin="0,0,14,14">
                    <Border.Effect><DropShadowEffect BlurRadius="18" ShadowDepth="4" Opacity="0.18"/></Border.Effect>
                    <StackPanel>
                      <TextBlock Text="Onde você quer limpar?" Foreground="{DynamicResource Muted}" FontSize="12" Margin="12,6,12,8"/>
                      <StackPanel x:Name="DevList"/>
                      <Border Height="1" Background="{DynamicResource Line}" Margin="6,6"/>
                      <Button x:Name="BtnPickFolder" Style="{StaticResource DevItem}">
                        <StackPanel Orientation="Horizontal">
                          <TextBlock Text="&#xF12B;" FontFamily="{StaticResource Icons}" FontSize="18" VerticalAlignment="Center" Width="30"/>
                          <StackPanel Margin="8,0,0,0">
                            <TextBlock Text="Outra pasta ou pasta de rede..." FontWeight="SemiBold"/>
                            <TextBlock Text="Ex.: uma pasta compartilhada de outro notebook" Foreground="{DynamicResource Muted}" FontSize="12"/>
                          </StackPanel>
                        </StackPanel>
                      </Button>
                    </StackPanel>
                  </Border>
                </Popup>
              </StackPanel>
              <StackPanel Grid.Column="1" Orientation="Horizontal" VerticalAlignment="Center">
                <Button x:Name="BtnScanTop" Style="{StaticResource BtnDark}" Content="Avaliar agora" Margin="0,0,14,0"/>
                <Button x:Name="BtnTheme" Style="{StaticResource BtnSquare}" Content="&#xE708;" ToolTip="Modo claro / escuro"/>
              </StackPanel>
              <StackPanel Grid.Column="2" Orientation="Horizontal" VerticalAlignment="Top" Margin="22,8,0,0">
                <Button x:Name="BtnMin" Style="{StaticResource BtnWin}" Content="&#xE921;" ToolTip="Minimizar"/>
                <Button x:Name="BtnMax" Style="{StaticResource BtnWin}" Content="&#xE923;" ToolTip="Restaurar"/>
                <Button x:Name="BtnClose" Style="{StaticResource BtnWinClose}" Content="&#xE8BB;" ToolTip="Fechar"/>
              </StackPanel>
            </Grid>
          </Border>

          <!-- páginas -->
          <Grid Grid.Row="1">

            <!-- PAINEL -->
            <ScrollViewer x:Name="PageHome" VerticalScrollBarVisibility="Auto">
              <Grid Margin="40,34,40,30" MaxWidth="1240" HorizontalAlignment="Stretch">
                <Grid.ColumnDefinitions>
                  <ColumnDefinition Width="*"/><ColumnDefinition Width="34"/><ColumnDefinition Width="*"/>
                </Grid.ColumnDefinitions>
                <Grid.RowDefinitions>
                  <RowDefinition Height="Auto"/><RowDefinition Height="*"/>
                </Grid.RowDefinitions>

                <StackPanel VerticalAlignment="Center">
                  <TextBlock x:Name="HomeTitle" Style="{StaticResource H1}" Text="Limpeza do PC"/>
                  <StackPanel Orientation="Horizontal" Margin="0,8,0,0">
                    <TextBlock Text="&#xE823;" FontFamily="{StaticResource Icons}" FontSize="13" Foreground="{DynamicResource Muted}" VerticalAlignment="Center"/>
                    <TextBlock x:Name="LastScanText" Style="{StaticResource Sub}" Margin="8,0,0,0" Text="Nenhuma avaliação ainda"/>
                  </StackPanel>
                </StackPanel>

                <Border Grid.Column="2" Style="{StaticResource InkCard}" Padding="34,0" Height="92">
                  <Grid>
                    <Grid.ColumnDefinitions><ColumnDefinition Width="Auto"/><ColumnDefinition Width="*"/><ColumnDefinition Width="Auto"/></Grid.ColumnDefinitions>
                    <TextBlock Text="&#xE74D;" FontFamily="{StaticResource Icons}" FontSize="30" Foreground="{DynamicResource PanelText}" VerticalAlignment="Center"/>
                    <TextBlock x:Name="StatLast" Grid.Column="1" Text="0 B" FontFamily="{StaticResource Display}" FontWeight="SemiBold" FontSize="30"
                               Foreground="{DynamicResource PanelText}" Margin="20,0,0,0" VerticalAlignment="Center"/>
                    <TextBlock Grid.Column="2" Text="Liberados na última limpeza" Foreground="{DynamicResource PanelMuted}" FontSize="14" VerticalAlignment="Center"/>
                  </Grid>
                </Border>

                <!-- cartão da esquerda -->
                <Border Grid.Row="1" Style="{StaticResource Card}" Margin="0,30,0,0" MinHeight="470">
                  <Grid>
                    <!-- estado: antes de avaliar -->
                    <StackPanel x:Name="HomeIdle" VerticalAlignment="Center" HorizontalAlignment="Center" Margin="30">
                      <Canvas Width="200" Height="170" HorizontalAlignment="Center">
                        <Path Style="{StaticResource Sparkle}" Canvas.Left="24" Canvas.Top="54"/>
                        <Path Style="{StaticResource Sparkle}" Canvas.Left="172" Canvas.Top="28" RenderTransformOrigin="0,0"><Path.RenderTransform><ScaleTransform ScaleX="1.4" ScaleY="1.4"/></Path.RenderTransform></Path>
                        <Path Style="{StaticResource Sparkle}" Canvas.Left="184" Canvas.Top="118"/>
                        <Path Style="{StaticResource Sparkle}" Canvas.Left="40" Canvas.Top="146" RenderTransformOrigin="0,0"><Path.RenderTransform><ScaleTransform ScaleX="0.7" ScaleY="0.7"/></Path.RenderTransform></Path>
                        <Path Style="{StaticResource Stroke}" Data="M86,30 L86,22 Q86,16 92,16 L108,16 Q114,16 114,22 L114,30"/>
                        <Path Style="{StaticResource Stroke}" Data="M56,32 L144,32"/>
                        <Path Style="{StaticResource Stroke}" Fill="{DynamicResource Content}" Data="M64,44 L72,140 Q73,148 81,148 L119,148 Q127,148 128,140 L136,44 Z"/>
                        <Path Style="{StaticResource Stroke}" Data="M88,66 L90,124 M112,66 L110,124"/>
                      </Canvas>
                      <Button x:Name="BtnScanHome" Style="{StaticResource BtnOutline}" Content="Avaliar agora" HorizontalAlignment="Center" Margin="0,30,0,14" MinWidth="250"/>
                      <TextBlock x:Name="HomeHint" Style="{StaticResource Sub}" FontSize="13" HorizontalAlignment="Center" TextAlignment="Center"
                                 Text="Avalie o PC para ver o que pode ser removido"/>
                    </StackPanel>

                    <!-- estado: avaliado -->
                    <Grid x:Name="HomeScanned" Visibility="Collapsed" Margin="30,28">
                      <Grid.RowDefinitions><RowDefinition Height="Auto"/><RowDefinition Height="*"/><RowDefinition Height="Auto"/></Grid.RowDefinitions>
                      <StackPanel>
                        <TextBlock Text="Pronto para escolher" Style="{StaticResource Sub}"/>
                        <TextBlock x:Name="ScannedTitle" TextWrapping="Wrap" FontFamily="{StaticResource Display}" FontWeight="SemiBold" FontSize="26" Margin="0,4,0,16"/>
                      </StackPanel>
                      <ItemsControl Grid.Row="1" x:Name="HomeCatList" ItemsSource="{Binding Categories}">
                        <ItemsControl.ItemTemplate>
                          <DataTemplate>
                            <Border BorderBrush="{DynamicResource Line}" BorderThickness="0,0,0,1" Padding="0,10">
                              <Grid>
                                <Grid.ColumnDefinitions><ColumnDefinition Width="Auto"/><ColumnDefinition Width="*"/><ColumnDefinition Width="Auto"/></Grid.ColumnDefinitions>
                                <TextBlock Text="{Binding Icon}" FontFamily="{StaticResource Icons}" FontSize="15" VerticalAlignment="Center"/>
                                <TextBlock Grid.Column="1" Text="{Binding Title}" Margin="14,0" VerticalAlignment="Center" FontSize="14"/>
                                <TextBlock Grid.Column="2" Text="{Binding TotalText}" FontWeight="SemiBold" VerticalAlignment="Center" FontSize="14"/>
                              </Grid>
                            </Border>
                          </DataTemplate>
                        </ItemsControl.ItemTemplate>
                      </ItemsControl>
                      <Button x:Name="BtnGoItems" Grid.Row="2" Style="{StaticResource BtnDark}" Content="Ver itens e escolher" HorizontalAlignment="Left" Margin="0,20,0,0"/>
                    </Grid>

                    <!-- estado: limpeza concluída -->
                    <StackPanel x:Name="HomeDone" Visibility="Collapsed" Margin="34,30" VerticalAlignment="Center">
                      <Border Width="64" Height="64" CornerRadius="32" Background="{DynamicResource Ink}" HorizontalAlignment="Left">
                        <TextBlock Text="&#xE73E;" FontFamily="{StaticResource Icons}" FontSize="26" Foreground="{DynamicResource InkText}"
                                   HorizontalAlignment="Center" VerticalAlignment="Center"/>
                      </Border>
                      <TextBlock Text="Limpeza concluída" Style="{StaticResource Sub}" Margin="0,22,0,0"/>
                      <TextBlock x:Name="DoneTitle" FontFamily="{StaticResource Display}" FontWeight="SemiBold" FontSize="34" Margin="0,4,0,12"/>
                      <TextBlock x:Name="DoneDetail" Foreground="{DynamicResource Muted}" FontSize="14" TextWrapping="Wrap" LineHeight="23"/>
                      <Button x:Name="BtnAgain" Style="{StaticResource BtnOutline}" Content="Avaliar de novo" HorizontalAlignment="Left" Margin="0,24,0,0"/>
                    </StackPanel>
                  </Grid>
                </Border>

                <!-- cartão preto com números -->
                <Border Grid.Row="1" Grid.Column="2" Style="{StaticResource InkCard}" Margin="0,30,0,0" MinHeight="470">
                  <Grid>
                    <Grid.RowDefinitions><RowDefinition/><RowDefinition/><RowDefinition/></Grid.RowDefinitions>
                    <Border BorderBrush="{DynamicResource PanelLine}" BorderThickness="0,0,0,1" Padding="34,0">
                      <Grid VerticalAlignment="Center">
                        <StackPanel Margin="0,0,60,0">
                          <TextBlock Text="Espaço livre" Foreground="{DynamicResource PanelMuted}" FontSize="14"/>
                          <TextBlock x:Name="StatFree" FontFamily="{StaticResource Display}" FontWeight="SemiBold" FontSize="32" Foreground="{DynamicResource PanelText}" Margin="0,8,0,10"/>
                          <ProgressBar x:Name="StatBar" Height="5" Maximum="100" Background="{DynamicResource PanelLine}" Foreground="{DynamicResource PanelText}" BorderThickness="0"/>
                          <TextBlock x:Name="StatFreeSub" Foreground="{DynamicResource PanelMuted}" FontSize="12" Margin="0,8,0,0"/>
                        </StackPanel>
                        <Border Style="{StaticResource StatIcon}" HorizontalAlignment="Right">
                          <TextBlock Text="%" FontWeight="Bold" FontSize="14" Foreground="{DynamicResource PanelText}" HorizontalAlignment="Center" VerticalAlignment="Center"/>
                        </Border>
                      </Grid>
                    </Border>
                    <Border Grid.Row="1" BorderBrush="{DynamicResource PanelLine}" BorderThickness="0,0,0,1" Padding="34,0">
                      <Grid VerticalAlignment="Center">
                        <StackPanel>
                          <TextBlock Text="Encontrado para remover" Foreground="{DynamicResource PanelMuted}" FontSize="14"/>
                          <TextBlock x:Name="StatFound" Text="—" FontFamily="{StaticResource Display}" FontWeight="SemiBold" FontSize="32" Foreground="{DynamicResource PanelText}" Margin="0,8,0,0"/>
                          <TextBlock x:Name="StatFoundSub" Foreground="{DynamicResource PanelMuted}" FontSize="12" Margin="0,6,60,0" TextWrapping="Wrap"/>
                        </StackPanel>
                        <Border Style="{StaticResource StatIcon}" HorizontalAlignment="Right" Background="{DynamicResource Ink}" BorderThickness="0">
                          <TextBlock Text="↗" FontSize="18" Foreground="{DynamicResource InkText}" HorizontalAlignment="Center" VerticalAlignment="Center"/>
                        </Border>
                      </Grid>
                    </Border>
                    <Border Grid.Row="2" Padding="34,0">
                      <Grid VerticalAlignment="Center">
                        <StackPanel>
                          <TextBlock Text="Selecionado para limpar" Foreground="{DynamicResource PanelMuted}" FontSize="14"/>
                          <TextBlock x:Name="StatSelected" Text="{Binding SelectedSizeText, FallbackValue='—'}" FontFamily="{StaticResource Display}"
                                     FontWeight="SemiBold" FontSize="32" Foreground="{DynamicResource PanelText}" Margin="0,8,0,0"/>
                          <TextBlock x:Name="StatSelectedSub" Foreground="{DynamicResource PanelMuted}" FontSize="12" Margin="0,6,60,0" TextWrapping="Wrap"/>
                        </StackPanel>
                        <Border Style="{StaticResource StatIcon}" HorizontalAlignment="Right">
                          <TextBlock Text="&#xE73E;" FontFamily="{StaticResource Icons}" FontSize="13" Foreground="{DynamicResource PanelText}" HorizontalAlignment="Center" VerticalAlignment="Center"/>
                        </Border>
                      </Grid>
                    </Border>
                  </Grid>
                </Border>
              </Grid>
            </ScrollViewer>

            <!-- ITENS ENCONTRADOS -->
            <Grid x:Name="PageItems" Visibility="Collapsed" Margin="40,34,40,24">
              <Grid.RowDefinitions>
                <RowDefinition Height="Auto"/><RowDefinition Height="Auto"/><RowDefinition Height="*"/><RowDefinition Height="Auto"/>
              </Grid.RowDefinitions>
              <DockPanel>
                <TextBlock DockPanel.Dock="Right" x:Name="ItemsTotal" Style="{StaticResource Sub}" VerticalAlignment="Bottom"/>
                <StackPanel>
                  <TextBlock Style="{StaticResource H1}" Text="Itens encontrados"/>
                  <TextBlock Style="{StaticResource Sub}" Margin="0,8,0,0" Text="Abra uma categoria para ver os itens um a um e escolha o que apagar"/>
                </StackPanel>
              </DockPanel>
              <WrapPanel x:Name="ChipPanel" Grid.Row="1" Margin="0,22,0,8"/>
              <ScrollViewer Grid.Row="2" VerticalScrollBarVisibility="Auto" HorizontalScrollBarVisibility="Disabled">
                <ItemsControl x:Name="CatList" ItemsSource="{Binding Categories}">
                  <ItemsControl.ItemTemplate>
                    <DataTemplate>
                      <Border Style="{StaticResource Card}" Padding="20,16" Margin="0,0,10,12" Visibility="{Binding Visible, Converter={StaticResource B2V}}">
                        <StackPanel>
                          <Grid>
                            <Grid.ColumnDefinitions>
                              <ColumnDefinition Width="Auto"/><ColumnDefinition Width="*"/>
                              <ColumnDefinition Width="Auto"/><ColumnDefinition Width="Auto"/><ColumnDefinition Width="Auto"/>
                            </Grid.ColumnDefinitions>
                            <Border Width="44" Height="44" CornerRadius="22" BorderThickness="1.5" BorderBrush="{DynamicResource Text}" VerticalAlignment="Top">
                              <TextBlock Text="{Binding Icon}" FontFamily="{StaticResource Icons}" FontSize="17" HorizontalAlignment="Center" VerticalAlignment="Center"/>
                            </Border>
                            <StackPanel Grid.Column="1" Margin="16,0,14,0">
                              <StackPanel Orientation="Horizontal">
                                <TextBlock Text="{Binding Title}" FontFamily="{StaticResource Display}" FontWeight="SemiBold" FontSize="17"/>
                                <Border Background="{DynamicResource Ink}" CornerRadius="6" Padding="8,2" Margin="10,0,0,0" VerticalAlignment="Center"
                                        Visibility="{Binding NeedsAdmin, Converter={StaticResource B2V}}">
                                  <StackPanel Orientation="Horizontal">
                                    <TextBlock Text="&#xEA18;" FontFamily="{StaticResource Icons}" FontSize="10" Foreground="{DynamicResource InkText}" VerticalAlignment="Center"/>
                                    <TextBlock Text="precisa de administrador" Foreground="{DynamicResource InkText}" FontSize="11" Margin="5,0,0,0"/>
                                  </StackPanel>
                                </Border>
                              </StackPanel>
                              <TextBlock Text="{Binding Description}" Foreground="{DynamicResource Muted}" FontSize="12.5" TextWrapping="Wrap" Margin="0,4,0,0"/>
                              <Border BorderBrush="{DynamicResource Line}" BorderThickness="1" CornerRadius="6" Padding="8,3" HorizontalAlignment="Left" Margin="0,7,0,0"><TextBlock FontSize="11.5"><Run Text="O que acontece:" Foreground="{DynamicResource Muted}"/> <Run Text="{Binding Action, Mode=OneWay}" FontWeight="SemiBold"/></TextBlock></Border>
                            </StackPanel>
                            <StackPanel Grid.Column="2" VerticalAlignment="Center" Margin="0,0,16,0">
                              <TextBlock Text="{Binding TotalText}" FontFamily="{StaticResource Display}" FontWeight="SemiBold" FontSize="18" HorizontalAlignment="Right"/>
                              <TextBlock Text="{Binding SummaryText}" Foreground="{DynamicResource Muted}" FontSize="11.5" HorizontalAlignment="Right"/>
                            </StackPanel>
                            <ToggleButton Grid.Column="3" Style="{StaticResource Chevron}" IsChecked="{Binding Expanded, Mode=TwoWay}" VerticalAlignment="Center"
                                          Margin="0,0,14,0" ToolTip="Ver os itens"/>
                            <CheckBox Grid.Column="4" Style="{StaticResource Check}" IsChecked="{Binding AllSelected, Mode=TwoWay}" VerticalAlignment="Center"
                                      ToolTip="Marcar ou desmarcar a categoria inteira"/>
                          </Grid>
                          <Border BorderBrush="{DynamicResource Line}" BorderThickness="0,1,0,0" Margin="0,14,0,0" Padding="0,6,0,0"
                                  Visibility="{Binding Expanded, Converter={StaticResource B2V}}">
                            <ListBox ItemsSource="{Binding Items}" MaxHeight="340" Background="Transparent" BorderThickness="0"
                                     Foreground="{DynamicResource Text}" ScrollViewer.HorizontalScrollBarVisibility="Disabled"
                                     VirtualizingPanel.IsVirtualizing="True" VirtualizingPanel.VirtualizationMode="Recycling" VirtualizingPanel.ScrollUnit="Pixel">
                              <ListBox.ItemContainerStyle>
                                <Style TargetType="ListBoxItem">
                                  <Setter Property="HorizontalContentAlignment" Value="Stretch"/>
                                  <Setter Property="Template">
                                    <Setter.Value>
                                      <ControlTemplate TargetType="ListBoxItem">
                                        <Border x:Name="B" Background="Transparent" CornerRadius="8" Padding="10,8">
                                          <ContentPresenter/>
                                        </Border>
                                        <ControlTemplate.Triggers>
                                          <Trigger Property="IsMouseOver" Value="True"><Setter TargetName="B" Property="Background" Value="{DynamicResource Hover}"/></Trigger>
                                        </ControlTemplate.Triggers>
                                      </ControlTemplate>
                                    </Setter.Value>
                                  </Setter>
                                </Style>
                              </ListBox.ItemContainerStyle>
                              <ListBox.ItemTemplate>
                                <DataTemplate>
                                  <Grid ToolTip="{Binding Tip}">
                                    <Grid.ColumnDefinitions>
                                      <ColumnDefinition Width="Auto"/><ColumnDefinition Width="*"/><ColumnDefinition Width="Auto"/><ColumnDefinition Width="Auto"/>
                                    </Grid.ColumnDefinitions>
                                    <TextBlock Text="{Binding Icon}" FontFamily="{StaticResource Icons}" FontSize="14" Foreground="{DynamicResource Muted}" VerticalAlignment="Center" Width="20"/>
                                    <StackPanel Grid.Column="1" Margin="12,0" VerticalAlignment="Center">
                                      <TextBlock Text="{Binding Name}" FontWeight="SemiBold" TextTrimming="CharacterEllipsis"/>
                                      <TextBlock Text="{Binding Detail}" Foreground="{DynamicResource Muted}" FontSize="11.5" TextTrimming="CharacterEllipsis"/>
                                      <TextBlock Text="{Binding ModifiedText}" FontSize="11.5" TextTrimming="CharacterEllipsis" Margin="0,1,0,0">
                                        <TextBlock.Style>
                                          <Style TargetType="TextBlock">
                                            <Setter Property="Foreground" Value="{DynamicResource Muted}"/>
                                            <Style.Triggers>
                                              <DataTrigger Binding="{Binding HasModified}" Value="False"><Setter Property="Visibility" Value="Collapsed"/></DataTrigger>
                                              <DataTrigger Binding="{Binding IsOld}" Value="True"><Setter Property="Foreground" Value="{DynamicResource Text}"/><Setter Property="FontWeight" Value="SemiBold"/></DataTrigger>
                                            </Style.Triggers>
                                          </Style>
                                        </TextBlock.Style>
                                      </TextBlock>
                                    </StackPanel>
                                    <TextBlock Grid.Column="2" Text="{Binding SizeText}" FontWeight="SemiBold" VerticalAlignment="Center" Margin="0,0,22,0"/>
                                    <CheckBox Grid.Column="3" Style="{StaticResource Check}" IsChecked="{Binding IsSelected, Mode=TwoWay}" VerticalAlignment="Center"/>
                                  </Grid>
                                </DataTemplate>
                              </ListBox.ItemTemplate>
                            </ListBox>
                          </Border>
                        </StackPanel>
                      </Border>
                    </DataTemplate>
                  </ItemsControl.ItemTemplate>
                </ItemsControl>
              </ScrollViewer>
              <Border Grid.Row="3" Style="{StaticResource InkCard}" Padding="26,16" Margin="0,8,10,0">
                <Grid>
                  <Grid.ColumnDefinitions>
                    <ColumnDefinition Width="*"/><ColumnDefinition Width="Auto"/><ColumnDefinition Width="Auto"/><ColumnDefinition Width="Auto"/>
                  </Grid.ColumnDefinitions>
                  <StackPanel VerticalAlignment="Center">
                    <TextBlock Text="{Binding SelectedText}" FontFamily="{StaticResource Display}" FontWeight="SemiBold" FontSize="18" Foreground="{DynamicResource PanelText}"/>
                    <TextBlock Foreground="{DynamicResource PanelMuted}" FontSize="12" Margin="0,2,0,0">
                      <Run Text="Total encontrado:"/> <Run Text="{Binding TotalText, Mode=OneWay}"/>
                    </TextBlock>
                  </StackPanel>
                  <Button x:Name="BtnAll" Grid.Column="1" Style="{StaticResource BtnSoft}" Content="Selecionar tudo" Margin="0,0,10,0"/>
                  <Button x:Name="BtnNone" Grid.Column="2" Style="{StaticResource BtnSoft}" Content="Desmarcar tudo" Margin="0,0,18,0"/>
                  <Button x:Name="BtnClean" Grid.Column="3" Style="{StaticResource BtnDark}" Padding="24,12" IsEnabled="{Binding HasSelection}">
                    <StackPanel Orientation="Horizontal">
                      <TextBlock Text="&#xE74D;" FontFamily="{StaticResource Icons}" FontSize="14" VerticalAlignment="Center"/>
                      <TextBlock Text="Realizar limpeza" Margin="10,0,0,0"/>
                    </StackPanel>
                  </Button>
                </Grid>
              </Border>
            </Grid>

<!-- HISTÓRICO -->
            <ScrollViewer x:Name="PageHistory" Visibility="Collapsed" VerticalScrollBarVisibility="Auto">
              <StackPanel Margin="40,34,40,30" MaxWidth="1000" HorizontalAlignment="Left">
                <TextBlock Style="{StaticResource H1}" Text="Histórico"/>
                <TextBlock x:Name="HistorySub" Style="{StaticResource Sub}" Margin="0,8,0,24"/>
                <Border Style="{StaticResource Card}" Padding="24,8">
                  <StackPanel>
                    <TextBlock x:Name="HistoryEmpty" Text="Nenhuma limpeza feita ainda." Style="{StaticResource Sub}" Margin="0,16"/>
                    <ItemsControl x:Name="HistoryList">
                      <ItemsControl.ItemTemplate>
                        <DataTemplate>
                          <Border BorderBrush="{DynamicResource Line}" BorderThickness="0,0,0,1" Padding="0,14">
                            <Grid>
                              <Grid.ColumnDefinitions><ColumnDefinition Width="Auto"/><ColumnDefinition Width="*"/><ColumnDefinition Width="Auto"/></Grid.ColumnDefinitions>
                              <Border Width="38" Height="38" CornerRadius="19" BorderThickness="1.5" BorderBrush="{DynamicResource Text}">
                                <TextBlock Text="&#xE74D;" FontFamily="{StaticResource Icons}" FontSize="14" HorizontalAlignment="Center" VerticalAlignment="Center"/>
                              </Border>
                              <StackPanel Grid.Column="1" Margin="16,0" VerticalAlignment="Center">
                                <TextBlock Text="{Binding When}" FontWeight="SemiBold" FontSize="14"/>
                                <TextBlock Text="{Binding What}" Foreground="{DynamicResource Muted}" FontSize="12" TextTrimming="CharacterEllipsis"/>
                              </StackPanel>
                              <TextBlock Grid.Column="2" Text="{Binding Size}" FontFamily="{StaticResource Display}" FontWeight="SemiBold" FontSize="18" VerticalAlignment="Center"/>
                            </Grid>
                          </Border>
                        </DataTemplate>
                      </ItemsControl.ItemTemplate>
                    </ItemsControl>
                  </StackPanel>
                </Border>
              </StackPanel>
            </ScrollViewer>

            <!-- COMO FUNCIONA -->
            <ScrollViewer x:Name="PageAbout" Visibility="Collapsed" VerticalScrollBarVisibility="Auto">
              <StackPanel Margin="40,34,40,30" MaxWidth="1000" HorizontalAlignment="Left">
                <TextBlock Style="{StaticResource H1}" Text="Como funciona"/>
                <TextBlock Style="{StaticResource Sub}" Margin="0,8,0,24" TextWrapping="Wrap"
                           Text="O Limpa PC usa só regras fixas, sem IA. Ele procura nestes lugares e nunca apaga nada sem você escolher."/>
                <Border Style="{StaticResource Card}" Padding="24,8">
                  <ItemsControl x:Name="AboutList">
                    <ItemsControl.ItemTemplate>
                      <DataTemplate>
                        <Border BorderBrush="{DynamicResource Line}" BorderThickness="0,0,0,1" Padding="0,14">
                          <Grid>
                            <Grid.ColumnDefinitions><ColumnDefinition Width="Auto"/><ColumnDefinition Width="*"/></Grid.ColumnDefinitions>
                            <Border Width="38" Height="38" CornerRadius="19" BorderThickness="1.5" BorderBrush="{DynamicResource Text}" VerticalAlignment="Top">
                              <TextBlock Text="{Binding Icon}" FontFamily="{StaticResource Icons}" FontSize="14" HorizontalAlignment="Center" VerticalAlignment="Center"/>
                            </Border>
                            <StackPanel Grid.Column="1" Margin="16,0,0,0">
                              <StackPanel Orientation="Horizontal">
                                <TextBlock Text="{Binding Title}" FontWeight="SemiBold" FontSize="15"/>
                                <Border Background="{DynamicResource Ink}" CornerRadius="6" Padding="8,2" Margin="10,0,0,0" VerticalAlignment="Center"
                                        Visibility="{Binding NeedsAdmin, Converter={StaticResource B2V}}">
                                  <TextBlock Text="precisa de administrador" Foreground="{DynamicResource InkText}" FontSize="11"/>
                                </Border>
                              </StackPanel>
                              <TextBlock Text="{Binding Description}" Foreground="{DynamicResource Muted}" TextWrapping="Wrap" Margin="0,4,0,0"/>
                              <Border BorderBrush="{DynamicResource Line}" BorderThickness="1" CornerRadius="6" Padding="8,3" HorizontalAlignment="Left" Margin="0,7,0,0"><TextBlock FontSize="11.5"><Run Text="O que acontece:" Foreground="{DynamicResource Muted}"/> <Run Text="{Binding Action, Mode=OneWay}" FontWeight="SemiBold"/></TextBlock></Border>
                            </StackPanel>
                          </Grid>
                        </Border>
                      </DataTemplate>
                    </ItemsControl.ItemTemplate>
                  </ItemsControl>
                </Border>
                <Border Style="{StaticResource InkCard}" Padding="24,20" Margin="0,18,0,0">
                  <StackPanel>
                    <TextBlock Text="Regras que ele sempre segue" FontWeight="SemiBold" FontSize="15" Foreground="{DynamicResource PanelText}"/>
                    <TextBlock Foreground="{DynamicResource PanelMuted}" TextWrapping="Wrap" Margin="0,8,0,0" LineHeight="22"><Run Text="•  Itens usados nas últimas 24 horas vêm desmarcados (você pode marcar se quiser)."/><LineBreak/><Run Text="•  Arquivos em uso por algum programa são pulados."/><LineBreak/><Run Text="•  Atalhos de pasta não são seguidos, então nada fora do item escolhido é apagado."/><LineBreak/><Run Text="•  Jogos, programas e pastas pessoais vêm desmarcados: só saem se você marcar."/><LineBreak/><Run Text="•  A pasta do próprio Limpa PC nunca é apagada."/></TextBlock>
                  </StackPanel>
                </Border>
              </StackPanel>
            </ScrollViewer>

<!-- ANIMAÇÃO DE ESPERA -->
            <Grid x:Name="BusyView" Visibility="Collapsed" Background="{DynamicResource Content}">
              <StackPanel VerticalAlignment="Center" HorizontalAlignment="Center">
                <Grid Width="200" Height="170" HorizontalAlignment="Center">
                  <Canvas>
                    <Path Style="{StaticResource Sparkle}" Canvas.Left="18" Canvas.Top="40"/>
                    <Path Style="{StaticResource Sparkle}" Canvas.Left="180" Canvas.Top="30"/>
                    <Path Style="{StaticResource Sparkle}" Canvas.Left="176" Canvas.Top="140"/>
                    <Path Style="{StaticResource Sparkle}" Canvas.Left="30" Canvas.Top="138"/>
                  </Canvas>
                  <Ellipse Width="124" Height="124" Stroke="{DynamicResource Line}" StrokeThickness="5"/>
                  <Ellipse Width="124" Height="124" Stroke="{DynamicResource Text}" StrokeThickness="5" StrokeDashArray="9 100"
                           StrokeDashCap="Round" RenderTransformOrigin="0.5,0.5">
                    <Ellipse.RenderTransform><RotateTransform/></Ellipse.RenderTransform>
                    <Ellipse.Triggers>
                      <EventTrigger RoutedEvent="Loaded">
                        <BeginStoryboard><Storyboard RepeatBehavior="Forever">
                          <DoubleAnimation Storyboard.TargetProperty="(UIElement.RenderTransform).(RotateTransform.Angle)" From="0" To="360" Duration="0:0:1.2"/>
                        </Storyboard></BeginStoryboard>
                      </EventTrigger>
                    </Ellipse.Triggers>
                  </Ellipse>
                  <TextBlock x:Name="BusyIcon" Text="&#xE721;" FontFamily="{StaticResource Icons}" FontSize="34"
                             HorizontalAlignment="Center" VerticalAlignment="Center" RenderTransformOrigin="0.5,0.5">
                    <TextBlock.RenderTransform><ScaleTransform/></TextBlock.RenderTransform>
                    <TextBlock.Triggers>
                      <EventTrigger RoutedEvent="Loaded">
                        <BeginStoryboard><Storyboard RepeatBehavior="Forever" AutoReverse="True">
                          <DoubleAnimation Storyboard.TargetProperty="(UIElement.RenderTransform).(ScaleTransform.ScaleX)" From="0.9" To="1.12" Duration="0:0:0.7"/>
                          <DoubleAnimation Storyboard.TargetProperty="(UIElement.RenderTransform).(ScaleTransform.ScaleY)" From="0.9" To="1.12" Duration="0:0:0.7"/>
                        </Storyboard></BeginStoryboard>
                      </EventTrigger>
                    </TextBlock.Triggers>
                  </TextBlock>
                </Grid>
                <TextBlock x:Name="BusyTitle" Text="Avaliando..." FontFamily="{StaticResource Display}" FontWeight="SemiBold" FontSize="24"
                           HorizontalAlignment="Center" Margin="0,22,0,8"/>
                <TextBlock x:Name="BusyDetail" Style="{StaticResource Sub}" HorizontalAlignment="Center" TextTrimming="CharacterEllipsis"
                           MaxWidth="620" TextAlignment="Center"/>
                <ProgressBar IsIndeterminate="True" Width="260" Height="4" Margin="0,22,0,0" Background="{DynamicResource Line}"
                             Foreground="{DynamicResource Text}" BorderThickness="0"/>
                <Border BorderBrush="{DynamicResource Line}" BorderThickness="1" CornerRadius="8" Padding="12,7" Margin="0,22,0,0" HorizontalAlignment="Center">
                  <StackPanel Orientation="Horizontal">
                    <TextBlock Text="&#xE708;" FontFamily="{StaticResource Icons}" FontSize="12" VerticalAlignment="Center"/>
                    <TextBlock x:Name="BusyAwake" Text="O computador vai ficar ligado até terminar" FontSize="12" Margin="8,0,0,0" VerticalAlignment="Center"/>
                  </StackPanel>
                </Border>
                <TextBlock x:Name="BusyHint" Style="{StaticResource Sub}" HorizontalAlignment="Center" TextAlignment="Center" TextWrapping="Wrap"
                           MaxWidth="560" Margin="0,12,0,0" Visibility="Collapsed"
                           Text="Deixe a tela do celular desbloqueada. Se ele bloquear, o Windows perde o acesso aos arquivos; o app espera você desbloquear e continua sozinho."/>
              </StackPanel>
            </Grid>
          </Grid>

          <!-- rodapé -->
          <Border Grid.Row="2" BorderBrush="{DynamicResource Line}" BorderThickness="0,1,0,0">
            <Grid Margin="40,0">
              <TextBlock Text="© 2026 Limpa PC  |  Feito só com código" Foreground="{DynamicResource Muted}" VerticalAlignment="Center"/>
              <StackPanel Orientation="Horizontal" HorizontalAlignment="Right" VerticalAlignment="Center">
                <TextBlock Text="&#xE73E;" FontFamily="{StaticResource Icons}" FontSize="12" VerticalAlignment="Center"/>
                <TextBlock Text="Sem IA" FontWeight="SemiBold" Margin="8,0,28,0"/>
                <TextBlock Text="&#xE73E;" FontFamily="{StaticResource Icons}" FontSize="12" VerticalAlignment="Center"/>
                <TextBlock Text="Nada é apagado sem você escolher" FontWeight="SemiBold" Margin="8,0,0,0"/>
              </StackPanel>
            </Grid>
          </Border>
        </Grid>
      </Grid>
    </Border>

    <!-- aviso / confirmação -->
    <Grid x:Name="Overlay" Background="#73000000" Visibility="Collapsed">
      <Border Style="{StaticResource Card}" Padding="30,28" MaxWidth="560" HorizontalAlignment="Center" VerticalAlignment="Center" CornerRadius="16">
        <StackPanel>
          <Border x:Name="AskBadge" Background="{DynamicResource Ink}" CornerRadius="8" Padding="10,5" HorizontalAlignment="Left" Margin="0,0,0,16">
            <StackPanel Orientation="Horizontal">
              <TextBlock Text="&#xEA18;" FontFamily="{StaticResource Icons}" FontSize="12" Foreground="{DynamicResource InkText}" VerticalAlignment="Center"/>
              <TextBlock Text="Permissão de administrador" Foreground="{DynamicResource InkText}" FontSize="12" FontWeight="SemiBold" Margin="7,0,0,0"/>
            </StackPanel>
          </Border>
          <TextBlock x:Name="AskTitle" FontFamily="{StaticResource Display}" FontWeight="SemiBold" FontSize="23" TextWrapping="Wrap"/>
          <TextBlock x:Name="AskText" Foreground="{DynamicResource Muted}" FontSize="14" TextWrapping="Wrap" Margin="0,10,0,0" LineHeight="22"/>
          <StackPanel x:Name="AskButtons" Orientation="Horizontal" HorizontalAlignment="Right" Margin="0,26,0,0"/>
        </StackPanel>
      </Border>
    </Grid>
  </Grid>
</Window>
'@

try { $window = [Windows.Markup.XamlReader]::Parse($xaml) } catch { [void][Windows.MessageBox]::Show($_.Exception.Message, 'Limpa PC - erro ao abrir'); throw }
[SmoothScroll]::Attach($window)
$ui = @{}
foreach ($n in 'Root','HomeHint','LogoImg','DiskInfo','BtnDevice','DevIcon','DevPopup','DevList','BtnPickFolder','HomeTitle','BtnScanTop','BtnTheme','BtnMin','BtnMax','BtnClose','NavPanel','NavHome','NavItems','NavHistory','NavAbout',
               'PageHome','PageItems','PageHistory','PageAbout','BusyView','BusyIcon','BusyTitle','BusyDetail','BusyAwake','BusyHint',
               'LastScanText','StatLast','StatFree','StatBar','StatFreeSub','StatFound','StatSelected','StatFoundSub','StatSelectedSub',
               'HomeIdle','HomeScanned','HomeDone','ScannedTitle','HomeCatList','BtnScanHome','BtnGoItems','DoneTitle','DoneDetail','BtnAgain',
               'ItemsTotal','ChipPanel','CatList','BtnAll','BtnNone','BtnClean',
               'HistorySub','HistoryEmpty','HistoryList','AboutList','Overlay','AskBadge','AskTitle','AskText','AskButtons') {
    $ui[$n] = $window.FindName($n)
}
if (Test-Path -LiteralPath $IconPath) {
    try { $window.Icon = [Windows.Media.Imaging.BitmapFrame]::Create([Uri]$IconPath); $ui.LogoImg.Source = $window.Icon } catch {}
}

# Ícone de cada categoria (Segoe MDL2 Assets)
$CatIcon = @{
    'temp-user' = 0xE823; 'downloads' = 0xE896; 'dev' = 0xE943; 'browser' = 0xE774
    'crash' = 0xE7BA; 'recycle' = 0xE74D; 'temp-win' = 0xE770; 'winupdate' = 0xE895
    'games' = 0xE7FC; 'programs' = 0xE71D; 'docs' = 0xE8A5; 'desktop' = 0xE7F4; 'pictures' = 0xEB9F; 'videos' = 0xE714
    'ext-recycle' = 0xE74D; 'ext-junk' = 0xE7C3; 'ext-files' = 0xF12B; 'ext-apps' = 0xE71D
}

$sync = [hashtable]::Synchronized(@{})
$script:busy = $false
$script:session = $null
$script:bg = $null
$script:onDone = $null
$script:lastScan = $null
$script:cleanCount = 0

# ---------- Configurações e histórico ----------
$SettingsFile = Join-Path $DataDir 'settings.json'
$HistoryFile  = Join-Path $DataDir 'historico.json'
function Read-Json($Path, $Default) {
    try { if (Test-Path -LiteralPath $Path) { return (Get-Content -LiteralPath $Path -Raw -Encoding UTF8 | ConvertFrom-Json) } } catch {}
    return $Default
}
function Save-Json($Path, $Obj) {
    try {
        [void][IO.Directory]::CreateDirectory($DataDir)
        ConvertTo-Json -InputObject $Obj -Depth 4 | Set-Content -LiteralPath $Path -Encoding UTF8
    } catch {}
}
$script:settings = Read-Json $SettingsFile ([pscustomobject]@{ Theme = 'light' })
$script:history = @(Read-Json $HistoryFile @())

# ---------- Tema claro / escuro ----------
# 'dark' ou 'light', conforme o modo de cor dos aplicativos no Windows
function Get-WindowsTheme {
    try {
        $v = Get-ItemPropertyValue -Path 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Themes\Personalize' -Name AppsUseLightTheme -ErrorAction Stop
        if ($v -eq 0) { return 'dark' }
    } catch {}
    return 'light'
}

$Themes = @{
    light = @{ Content = '#FFFFFF'; Sidebar = '#FAFAFA'; Line = '#EDEDEF'; Text = '#111114'; Muted = '#8E8E96'; Faint = '#E4E4E8'
               Hover = '#F3F3F5'; Ink = '#16161D'; InkText = '#FFFFFF'; InkMuted = '#A9A9B3'; InkLine = '#2B2B35'
               Panel = '#F6F6F8'; PanelText = '#111114'; PanelMuted = '#7C7C85'; PanelLine = '#E6E6EA' }
    dark  = @{ Content = '#141417'; Sidebar = '#101013'; Line = '#26262C'; Text = '#F3F3F5'; Muted = '#8A8A93'; Faint = '#2E2E35'
               Hover = '#1E1E23'; Ink = '#F3F3F5'; InkText = '#111114'; InkMuted = '#5F5F68'; InkLine = '#D9D9DE'
               Panel = '#1B1B20'; PanelText = '#F3F3F5'; PanelMuted = '#8A8A93'; PanelLine = '#2C2C33' }
}
function Set-Theme([string]$Name) {
    $t = $Themes[$Name]
    foreach ($k in $t.Keys) {
        $window.Resources[$k] = [Windows.Media.SolidColorBrush]::new([Windows.Media.Color][Windows.Media.ColorConverter]::ConvertFromString($t[$k]))
    }
    $ui.BtnTheme.Content = if ($Name -eq 'dark') { [string][char]0xE706 } else { [string][char]0xE708 }
    $script:settings.Theme = $Name
}

# ---------- Janela ----------
function Update-MaxButton {
    if ($window.WindowState -eq 'Maximized') {
        $ui.BtnMax.Content = [string][char]0xE923; $ui.BtnMax.ToolTip = 'Restaurar'
        # compensa a borda que o Windows deixa para fora da tela quando maximiza
        $m = 7.0
        try {
            $src = [Windows.PresentationSource]::FromVisual($window)
            if ($src) { $m = [WinFx]::FrameThickness() / $src.CompositionTarget.TransformToDevice.M11 }
        } catch {}
        $ui.Root.Margin = New-Object Windows.Thickness $m
    } else {
        $ui.BtnMax.Content = [string][char]0xE922; $ui.BtnMax.ToolTip = 'Maximizar'
        $ui.Root.Margin = '0'
    }
}

# ---------- Navegação ----------
function Show-Page([string]$Name) {
    foreach ($p in 'PageHome', 'PageItems', 'PageHistory', 'PageAbout') {
        $ui[$p].Visibility = if ($p -eq $Name) { 'Visible' } else { 'Collapsed' }
    }
    $nav = @{ PageHome = 'NavHome'; PageItems = 'NavItems'; PageHistory = 'NavHistory'; PageAbout = 'NavAbout' }[$Name]
    if (-not $ui[$nav].IsChecked) { $ui[$nav].IsChecked = $true }
}
function Show-HomeState([string]$State) {
    foreach ($s in 'HomeIdle', 'HomeScanned', 'HomeDone') { $ui[$s].Visibility = if ($s -eq $State) { 'Visible' } else { 'Collapsed' } }
}

function Update-DiskInfo {
    # celular: o espaço vem do próprio aparelho (o caminho dele não é um disco do Windows)
    if ($script:target.Kind -eq 'phone') { $sp = if ([long]$script:target.Size -gt 0) { @([long]$script:target.Free, [long]$script:target.Size) } else { $null } }
    else { $sp = [WinFx]::Space($script:target.Root) }
    if (-not $sp -or $sp[1] -le 0) {
        $ui.DiskInfo.Text = $script:target.Name
        $ui.StatFree.Text = '—'; $ui.StatBar.Value = 0; $ui.StatFreeSub.Text = 'Não deu para ler o espaço deste dispositivo'
        return
    }
    $total = $sp[1]; $free = $sp[0]; $used = $total - $free
    $pct = [math]::Round($used * 100.0 / $total, 1); $pctTxt = $pct.ToString('0.0', [Globalization.CultureInfo]::GetCultureInfo('pt-BR'))
    $ui.DiskInfo.Text = "$($script:target.Name)  ·  $(Format-Size $free) livres de $(Format-Size $total)"
    $ui.StatFree.Text = Format-Size $free
    $ui.StatBar.Value = $pct
    $ui.StatFreeSub.Text = "$pctTxt% $(if ($script:target.Kind -eq 'phone') { 'do celular' } else { 'do disco' }) usado ($(Format-Size $used) de $(Format-Size $total))"
}

function Update-LastScanText {
    if (-not $script:lastScan) { $ui.LastScanText.Text = 'Nenhuma avaliação ainda'; return }
    $min = [int]((Get-Date) - $script:lastScan).TotalMinutes
    $ui.LastScanText.Text = if ($min -lt 1) { 'Avaliado agora mesmo' } elseif ($min -lt 60) { "Avaliado há $min min" } else { 'Avaliado às ' + $script:lastScan.ToString('HH:mm') }
}

function Update-History {
    $sorted = @($script:history | Where-Object { $_ } | Sort-Object { [datetime]$_.Date } -Descending)
    $rows = @(foreach ($h in $sorted) {
        [pscustomobject]@{
            When = ([datetime]$h.Date).ToString("dd'/'MM'/'yyyy 'às' HH:mm")
            What = "$($h.Items) itens · $($h.Categories)"
            Size = Format-Size ([long]$h.Freed)
        }
    })
    $ui.HistoryList.ItemsSource = $rows
    $ui.HistoryEmpty.Visibility = if ($rows.Count) { 'Collapsed' } else { 'Visible' }
    $sum = 0L; foreach ($h in $sorted) { $sum += [long]$h.Freed }
    $ui.HistorySub.Text = if ($rows.Count) { "$($rows.Count) limpezas · $(Format-Size $sum) liberados no total" } else { 'As limpezas que você fizer aparecem aqui.' }
    $ui.StatLast.Text = if ($sorted.Count) { Format-Size ([long]$sorted[0].Freed) } else { '0 B' }
}

function Set-Busy([bool]$On, [string]$Title, [int]$Icon) {
    $script:busy = $On
    Update-Awake   # não deixa o PC entrar em suspensão no meio (nem durante a pré-leitura)
    $ui.BusyHint.Visibility = if ($On -and $script:target.Kind -eq 'phone') { 'Visible' } else { 'Collapsed' }
    $ui.BtnScanTop.IsEnabled = -not $On
    $ui.BtnDevice.IsEnabled = -not $On
    $ui.NavPanel.IsEnabled = -not $On
    $ui.BusyView.Visibility = if ($On) { 'Visible' } else { 'Collapsed' }
    if ($On) { $ui.BusyTitle.Text = $Title; $ui.BusyDetail.Text = ''; $ui.BusyIcon.Text = [string][char]$Icon }
}

# Aviso dentro do app. $Buttons = lista de @{ Text; Style; Action }
function Show-Ask([string]$Title, [string]$Text, [bool]$Admin, $Buttons) {
    $ui.AskTitle.Text = $Title
    $ui.AskText.Text = $Text
    $ui.AskBadge.Visibility = if ($Admin) { 'Visible' } else { 'Collapsed' }
    $ui.AskButtons.Children.Clear()
    foreach ($b in $Buttons) {
        $btn = New-Object Windows.Controls.Button
        $btn.Content = $b.Text
        $btn.Style = $window.FindResource($b.Style)
        $btn.Padding = '20,11'
        $btn.Margin = '10,0,0,0'
        $btn.Tag = $b.Action
        $btn.add_Click({ param($s, $e) $ui.Overlay.Visibility = 'Collapsed'; if ($s.Tag) { & $s.Tag } })
        [void]$ui.AskButtons.Children.Add($btn)
    }
    $ui.Overlay.Visibility = 'Visible'
}

# ---------- Trabalho em segundo plano ----------
function Start-Background([string]$Work, $Arg) {
    $sync.Status = ''; $sync.Detail = ''; $sync.Done = $false; $sync.Result = $null; $sync.Error = $null
    $rs = [runspacefactory]::CreateRunspace()
    $rs.ApartmentState = 'STA'; $rs.ThreadOptions = 'ReuseThread'; $rs.Open()
    $ps = [powershell]::Create(); $ps.Runspace = $rs
    [void]$ps.AddScript($Work).AddArgument($sync).AddArgument($CorePath).AddArgument($Arg)
    $script:bg = @{ PS = $ps; RS = $rs; Handle = $ps.BeginInvoke() }
    $timer.Start()
}

$timer = New-Object Windows.Threading.DispatcherTimer
$timer.Interval = [TimeSpan]::FromMilliseconds(120)
$timer.add_Tick({
    if ($sync.Status) { $ui.BusyTitle.Text = $sync.Status }
    $ui.BusyDetail.Text = [string]$sync.Detail
    if ($sync.Done) {
        $timer.Stop()
        try { [void]$script:bg.PS.EndInvoke($script:bg.Handle) } catch {}
        $script:bg.PS.Dispose(); $script:bg.RS.Close()
        Set-Busy $false
        & $script:onDone
    }
})

$clock = New-Object Windows.Threading.DispatcherTimer
$clock.Interval = [TimeSpan]::FromSeconds(5)
$clock.add_Tick({
    Update-LastScanText
    if (-not $script:busy) {
        if ($script:target.Kind -eq 'phone') {
            if (-not @(Get-PhoneTargets | Where-Object { $_.Id -eq $script:target.Id }).Count) { Select-Target ($script:targets | Where-Object { $_.Kind -eq 'system' } | Select-Object -First 1) }
        } elseif ($script:target.Kind -ne 'system' -and -not [IO.Directory]::Exists($script:target.Root)) {
            Update-Devices
            Select-Target ($script:targets | Where-Object { $_.Kind -eq 'system' } | Select-Object -First 1)
        }
        Update-DiskInfo
        Update-Prefetch
    }
    # se o modo do Windows mudar com o app aberto, acompanha
    $w = Get-WindowsTheme
    if ($w -ne $script:winTheme) { $script:winTheme = $w; Set-Theme $w }
})

$ScanWork = {
    param($sync, $core, $arg)
    . $core
    try {
        $rep = { param($t, $d) $sync.Status = $t; $sync.Detail = $d }
        if ($arg -and $arg.Kind -eq 'phone') {
            # se o celular bloquear no meio, espera ele voltar (até 15 min) e começa de novo
            $tries = 0
            while ($true) {
                try { $sync.Result = @(Invoke-ScanPhone -Name $arg.Name -Report $rep); break }
                catch {
                    $tries++
                    if ($_.Exception.Message -notlike '*parou de liberar*' -or $tries -ge 4) { throw }
                    $sync.Status = 'O celular bloqueou: desbloqueie para continuar'
                    $sync.Detail = 'Desbloqueie a tela e, se pedir, escolha "Transferir arquivos". O app continua sozinho.'
                    $until = (Get-Date).AddMinutes(15)
                    while (-not (Get-PhoneTargets | Where-Object { $_.Name -eq $arg.Name })) {
                        if ((Get-Date) -gt $until) { throw }
                        Start-Sleep -Seconds 2
                    }
                }
            }
        } elseif ($arg -and $arg.Kind -ne 'system') {
            $sync.Result = @(Invoke-ScanDevice -Root $arg.Root -Kind $arg.Kind -Name $arg.Name -Report $rep)
        } else {
            $sync.Result = @(Invoke-Scan -Report $rep)
        }
    } catch { $sync.Error = $_.Exception.Message }
    finally { $sync.Done = $true }
}.ToString()

$CleanWork = {
    param($sync, $core, $job)
    . $core
    try {
        $res = @{ Freed = 0L; Trashed = 0L; Notes = (New-Object System.Collections.Generic.List[string]); Failed = 0; PerCat = @{}; AdminSkipped = $false; AdminError = $null
                  Errors = New-Object System.Collections.Generic.List[string] }
        $add = {
            param($cat, $r)
            if (-not $res.PerCat.ContainsKey($cat)) { $res.PerCat[$cat] = 0L }
            $res.PerCat[$cat] += [long]$r.Freed + [long]$r.Trashed
            $res.Trashed += [long]$r.Trashed
            if ($r.Note) { $res.Notes.Add([string]$r.Note) }
            $res.Freed += [long]$r.Freed
            $res.Failed += [int]$r.Failed
            if ($r.Error) { $res.Errors.Add("${cat}: $($r.Error)") }
        }
        $total = $job.Normal.Count + $job.Admin.Count; $n = 0
        foreach ($it in $job.Normal) {
            $n++
            $sync.Status = "Limpando ($n de $total)"
            $sync.Detail = "$($it.CategoryTitle) · $($it.Name)"
            & $add $it.CategoryTitle (Invoke-CleanItem -Kind $it.Kind -Path $it.Path -Name $it.Name -Size ([long]$it.Size))
        }
        if ($job.Admin.Count -gt 0) {
            $sync.Status = 'Aguardando permissão de administrador'
            $sync.Detail = 'Clique em "Sim" na janela do Windows que vai aparecer.'
            [void][IO.Directory]::CreateDirectory($job.WorkDir)
            $jf = Join-Path $job.WorkDir 'job.json'
            $sf = Join-Path $job.WorkDir 'status.txt'
            $rf = Join-Path $job.WorkDir 'result.json'
            foreach ($f in $sf, $rf) { if (Test-Path -LiteralPath $f) { Remove-Item -LiteralPath $f -Force } }
            ConvertTo-Json -InputObject @($job.Admin) -Depth 3 | Set-Content -LiteralPath $jf -Encoding UTF8
            $p = $null
            try {
                $p = Start-Process powershell.exe -Verb RunAs -WindowStyle Hidden -PassThru -ArgumentList @(
                    '-NoProfile', '-ExecutionPolicy', 'Bypass', '-File', "`"$($job.AdminScript)`"",
                    '-JobFile', "`"$jf`"", '-StatusFile', "`"$sf`"", '-ResultFile', "`"$rf`"")
            } catch { $res.AdminSkipped = $true }
            if ($p) {
                $sync.Status = 'Limpando como administrador'
                while (-not $p.HasExited) {
                    if (Test-Path -LiteralPath $sf) { try { $sync.Detail = (Get-Content -LiteralPath $sf -Raw -Encoding UTF8).Trim() } catch {} }
                    Start-Sleep -Milliseconds 300
                }
                if (Test-Path -LiteralPath $rf) {
                    foreach ($r in @(Get-Content -LiteralPath $rf -Raw -Encoding UTF8 | ConvertFrom-Json)) { & $add $r.CategoryTitle $r }
                } else { $res.AdminError = 'A parte de administrador não terminou.' }
            }
        }
        $sync.Result = $res
    } catch { $sync.Error = $_.Exception.Message }
    finally { $sync.Done = $true }
}.ToString()

# ---------- Prévia rápida (roda sozinha ao abrir; só calcula, não apaga nada) ----------
$PreviewWork = {
    param($ps, $core)
    . $core
    try {
        $items = @(Invoke-Scan -Quick)
        $all = 0L; $sel = 0L
        foreach ($i in $items) { if ([long]$i.Size -gt 0) { $all += [long]$i.Size; if (-not $i.Recent) { $sel += [long]$i.Size } } }
        $ps.Found = $all; $ps.Selected = $sel
    } catch { $ps.Error = $_.Exception.Message }
    finally { $ps.Done = $true }
}.ToString()

$previewSync = [hashtable]::Synchronized(@{})
$previewTimer = New-Object Windows.Threading.DispatcherTimer
$previewTimer.Interval = [TimeSpan]::FromMilliseconds(300)
$previewTimer.add_Tick({
    if (-not $previewSync.Done) { return }
    $previewTimer.Stop()
    try { [void]$script:pv.PS.EndInvoke($script:pv.Handle) } catch {}
    $script:pv.PS.Dispose(); $script:pv.RS.Close(); $script:pv = $null
    if ($script:session -or $script:target.Kind -ne 'system') { return }   # avaliação completa ou outro dispositivo: não mostra a prévia
    if ($previewSync.Error) { Show-PreviewStats $null; return }
    $script:preview = @{ Found = [long]$previewSync.Found; Selected = [long]$previewSync.Selected }
    Show-PreviewStats $script:preview
})

function Show-PreviewStats($p) {
    if ($script:session) { return }
    if ($null -eq $p) {
        $ui.StatFound.Text = '—'; $ui.StatFoundSub.Text = ''
        $ui.PageHome.DataContext = [pscustomobject]@{ SelectedSizeText = '—' }
        $ui.StatSelectedSub.Text = ''
        return
    }
    if ($p -eq 'device') {
        $ui.StatFound.Text = '—'; $ui.StatFoundSub.Text = 'Clique em Avaliar agora para ver o que dá para limpar neste dispositivo.'
        $ui.PageHome.DataContext = [pscustomobject]@{ SelectedSizeText = '—' }
        $ui.StatSelectedSub.Text = ''
        return
    }
    if ($p -eq 'loading') {
        $ui.StatFound.Text = '…'; $ui.StatFoundSub.Text = 'Calculando uma prévia...'
        $ui.PageHome.DataContext = [pscustomobject]@{ SelectedSizeText = '…' }
        $ui.StatSelectedSub.Text = ''
        return
    }
    $ui.StatFound.Text = '≈ ' + (Format-Size $p.Found)
    $ui.StatFoundSub.Text = 'Prévia: temporários, caches, relatórios e Lixeira. Clique em Avaliar para ver tudo, item por item.'
    $ui.PageHome.DataContext = [pscustomobject]@{ SelectedSizeText = '≈ ' + (Format-Size $p.Selected) }
    $ui.StatSelectedSub.Text = 'O que viria marcado (sem os itens usados nas últimas 24 horas)'
}

function Start-Preview {
    if ($script:pv -or $script:session) { return }
    Show-PreviewStats 'loading'
    $previewSync.Done = $false; $previewSync.Error = $null
    $rs = [runspacefactory]::CreateRunspace(); $rs.ApartmentState = 'STA'; $rs.Open()
    $ps = [powershell]::Create(); $ps.Runspace = $rs
    [void]$ps.AddScript($PreviewWork).AddArgument($previewSync).AddArgument($CorePath)
    $script:pv = @{ PS = $ps; RS = $rs; Handle = $ps.BeginInvoke() }
    $previewTimer.Start()
}

# ---------- Pré-leitura: lê em segundo plano tudo que está conectado (só lê, não apaga nada) ----------
# Assim, ao clicar em Avaliar, a parte demorada (principalmente a do celular) já passou.
$PfMaxAge = [TimeSpan]::FromMinutes(5)     # resultado mais velho que isso é lido de novo
$script:pf = @{}                           # Id do dispositivo -> @{ State = queued|running|ready|error; Items; Time; Target; Sync }
$script:pfQueue = New-Object System.Collections.Generic.List[string]
$script:pfJob = $null                      # leitura rodando agora
$script:pfWait = $null                     # Avaliar esperando a pré-leitura deste Id

function Write-PfLog([string]$m) { if ($env:LIMPAPC_LOG) { try { [IO.File]::AppendAllText($env:LIMPAPC_LOG, "$((Get-Date).ToString('HH:mm:ss'))  $m`n") } catch {} } }
function Update-Awake { Set-KeepAwake ([bool]($script:busy -or $script:pfJob)) }

function Add-Prefetch($t) {
    if ($SelfTest -or -not $t) { return }
    $e = $script:pf[$t.Id]
    if ($e -and ($e.State -in 'queued', 'running')) { return }
    $script:pf[$t.Id] = @{ State = 'queued'; Target = $t; Items = $null; Time = $null }
    if ($t.Id -eq $script:target.Id) { $script:pfQueue.Insert(0, $t.Id) } else { $script:pfQueue.Add($t.Id) }   # o escolhido vai primeiro
    Start-NextPrefetch
}

function Start-NextPrefetch {
    if ($script:pfJob -or $script:pfQueue.Count -eq 0) { return }
    $id = $script:pfQueue[0]; $script:pfQueue.RemoveAt(0)
    $e = $script:pf[$id]; if (-not $e) { Start-NextPrefetch; return }
    $t = $e.Target
    $s = [hashtable]::Synchronized(@{ Status = ''; Detail = ''; Done = $false; Result = $null; Error = $null })
    $rs = [runspacefactory]::CreateRunspace(); $rs.ApartmentState = 'STA'; $rs.Open()
    $ps = [powershell]::Create(); $ps.Runspace = $rs
    [void]$ps.AddScript($ScanWork).AddArgument($s).AddArgument($CorePath).AddArgument(@{ Kind = $t.Kind; Root = $t.Root; Name = $t.Name })
    $e.State = 'running'; $e.Sync = $s
    $script:pfJob = @{ Id = $id; PS = $ps; RS = $rs; Handle = $ps.BeginInvoke(); Sync = $s; Start = Get-Date }
    Write-PfLog "começou a ler $($t.Name) [$($t.Kind)]"
    Update-Awake
    Show-DeviceHint
}

# texto do cartão de prévia para disco externo / celular, conforme a pré-leitura
function Show-DeviceHint {
    if ($script:session -or $script:busy -or $script:target.Kind -eq 'system') { return }
    $e = $script:pf[$script:target.Id]
    if ($e -and $e.State -eq 'ready') {
        $all = 0L; $sel = 0L
        foreach ($i in @($e.Items)) { $all += [long]$i.Size }
        foreach ($i in @($e.Items)) { $m = $script:LimpezaCategorias | Where-Object { $_.Key -eq $i.Category } | Select-Object -First 1; if (-not $i.Recent -and -not ($m -and $m.Off)) { $sel += [long]$i.Size } }
        $ui.StatFound.Text = '≈ ' + (Format-Size $all)
        $apps = if ($script:target.Kind -eq 'phone' -and -not @($e.Items | Where-Object { $_.Category -eq 'ext-apps' }).Count) { ' Para ver e desinstalar os aplicativos, ligue a Depuração USB no celular.' } else { '' }
        $ui.StatFoundSub.Text = "Já lido em segundo plano ($(@($e.Items).Count) itens). Clique em Avaliar para ver item por item.$apps"
        $ui.PageHome.DataContext = [pscustomobject]@{ SelectedSizeText = '≈ ' + (Format-Size $sel) }
        $ui.StatSelectedSub.Text = 'O que viria marcado'
    } elseif ($e -and $e.State -in 'queued', 'running') {
        $ui.StatFound.Text = '…'
        $d = if ($e.State -eq 'running' -and $e.Sync.Detail) { " · $($e.Sync.Detail)" } else { '' }
        $ui.StatFoundSub.Text = $(if ($e.State -eq 'running') { 'Lendo em segundo plano' } else { 'Na fila para ler em segundo plano' }) + $d
        $ui.PageHome.DataContext = [pscustomobject]@{ SelectedSizeText = '…' }
        $ui.StatSelectedSub.Text = 'Pode clicar em Avaliar: o app continua de onde a leitura está'
    } else { Show-DeviceHint }
}

$pfTimer = New-Object Windows.Threading.DispatcherTimer
$pfTimer.Interval = [TimeSpan]::FromMilliseconds(300)
$pfTimer.add_Tick({
    $j = $script:pfJob
    if (-not $j) { return }
    if ($script:pfWait -eq $j.Id) {
        # Avaliar está acompanhando esta leitura
        if ($j.Sync.Status) { $ui.BusyTitle.Text = $j.Sync.Status }
        $ui.BusyDetail.Text = [string]$j.Sync.Detail
    } elseif (-not $script:busy -and $script:target.Id -eq $j.Id) { Show-DeviceHint }
    if (-not $j.Sync.Done) { return }
    try { [void]$j.PS.EndInvoke($j.Handle) } catch {}
    $j.PS.Dispose(); $j.RS.Close()
    $script:pfJob = $null
    $e = $script:pf[$j.Id]
    if ($e) {
        if ($j.Sync.Error) { $e.State = 'error'; $e.Error = $j.Sync.Error; $e.Time = Get-Date } else { $e.State = 'ready'; $e.Items = @($j.Sync.Result); $e.Time = Get-Date }
    }
    Write-PfLog "terminou $($e.Target.Name): $($e.State) em $([int]((Get-Date) - $j.Start).TotalSeconds)s, $(@($e.Items).Count) itens $($e.Error)"
    if ($script:pfWait -eq $j.Id) {
        $script:pfWait = $null
        $sync.Result = $j.Sync.Result; $sync.Error = $j.Sync.Error
        Set-Busy $false
        & $script:onDone
    }
    Update-Awake
    if (-not $script:busy -and $script:target.Id -eq $j.Id) { Show-DeviceHint }
    Start-NextPrefetch
})
$pfTimer.Start()

# confere o que está conectado: o que é novo (ou ficou velho) entra na fila; o que saiu é esquecido
function Update-Prefetch {
    if ($SelfTest) { return }
    $now = @(Get-CleanTargets) + @(Get-PhoneTargets)
    $ids = @($now | ForEach-Object { $_.Id })
    foreach ($k in @($script:pf.Keys)) {
        if ($ids -notcontains $k -and -not ($script:pfJob -and $script:pfJob.Id -eq $k)) { $script:pf.Remove($k); [void]$script:pfQueue.Remove($k) }
    }
    foreach ($t in $now) {
        $e = $script:pf[$t.Id]
        if (-not $e -or ($e.State -eq 'error' -and ((Get-Date) - $e.Time).TotalMinutes -ge 1) -or ($e.State -eq 'ready' -and ((Get-Date) - $e.Time) -gt $PfMaxAge)) { Add-Prefetch $t }
    }
    # lista de dispositivos mudou: atualiza o menu
    if ((@($script:targets | ForEach-Object { $_.Id }) -join '|') -ne ($ids -join '|')) { Update-Devices }
}

# ---------- Dispositivos (disco do PC, pendrive, HD externo, celular, pasta de rede) ----------
$DevIcons = @{ system = 0xEDA2; fixed = 0xEDA2; external = 0xEDA2; removable = 0xE88E; network = 0xE8CE; folder = 0xF12B; phone = 0xE8EA }
$script:targets = @()
$script:target = [pscustomobject]@{ Id = ($env:SystemDrive + '\'); Root = ($env:SystemDrive + '\'); Kind = 'system'; Name = "Disco $($env:SystemDrive)"; TypeName = 'Disco'; HasRecycle = $true }

function Get-TargetSub($d) {
    $parts = @($d.TypeName)
    if ($d.Kind -ne 'phone' -and $d.Size -gt 0) { $parts += "$(Format-Size $d.Free) livres de $(Format-Size $d.Size)" }
    if ($d.Kind -eq 'phone') { $parts += 'sem Lixeira: o que apagar some de vez' }
    elseif (-not $d.HasRecycle) { $parts += 'sem Lixeira' }
    return ($parts -join '  ·  ')
}

function Update-Devices($Demo) {
    $list = if ($Demo) { @($Demo) } else { @(Get-CleanTargets) + @(Get-PhoneTargets) }
    $script:targets = $list
    $ui.DevList.Children.Clear()
    foreach ($d in $list) {
        $b = New-Object Windows.Controls.Button
        $b.Style = $window.FindResource('DevItem'); $b.Tag = $d.Id
        $sp = New-Object Windows.Controls.StackPanel; $sp.Orientation = 'Horizontal'
        $ic = New-Object Windows.Controls.TextBlock
        $ic.Text = [string][char]$DevIcons[$d.Kind]; $ic.FontFamily = $window.FindResource('Icons'); $ic.FontSize = 18; $ic.Width = 30; $ic.VerticalAlignment = 'Center'
        $tx = New-Object Windows.Controls.StackPanel; $tx.Margin = '8,0,0,0'
        $n = New-Object Windows.Controls.TextBlock; $n.Text = $d.Name; $n.FontWeight = 'SemiBold'
        $s = New-Object Windows.Controls.TextBlock; $s.Text = Get-TargetSub $d; $s.FontSize = 12
        $s.SetResourceReference([Windows.Controls.TextBlock]::ForegroundProperty, 'Muted')
        [void]$tx.Children.Add($n); [void]$tx.Children.Add($s)
        [void]$sp.Children.Add($ic); [void]$sp.Children.Add($tx)
        if ($d.Id -eq $script:target.Id) {
            $ck = New-Object Windows.Controls.TextBlock
            $ck.Text = [string][char]0xE73E; $ck.FontFamily = $window.FindResource('Icons'); $ck.FontSize = 12; $ck.Margin = '16,0,0,0'; $ck.VerticalAlignment = 'Center'
            [void]$sp.Children.Add($ck)
        }
        $b.Content = $sp
        $b.add_Click({ param($sender, $e) $ui.DevPopup.IsOpen = $false; Select-Target ($script:targets | Where-Object { $_.Id -eq $sender.Tag } | Select-Object -First 1) })
        [void]$ui.DevList.Children.Add($b)
    }
}

function Select-Target($d) {
    if (-not $d -or $script:busy) { return }
    $changed = $d.Id -ne $script:target.Id
    $script:target = $d
    $ui.DevIcon.Text = [string][char]$DevIcons[$d.Kind]
    $ui.HomeTitle.Text = switch ($d.Kind) {
        'system' { 'Limpeza do PC' } 'phone' { 'Limpeza do celular' } 'removable' { 'Limpeza do pendrive' }
        'network' { 'Limpeza da pasta de rede' } 'folder' { 'Limpeza da pasta' } default { 'Limpeza do disco' }
    }
    $ui.HomeHint.Text = switch ($d.Kind) {
        'system' { 'Avalie o PC para ver o que pode ser removido' } 'phone' { 'Avalie o celular para ver o que pode ser removido' }
        'removable' { 'Avalie o pendrive para ver o que pode ser removido' } default { 'Avalie para ver o que pode ser removido' }
    }
    Update-DiskInfo
    if (-not $changed) { return }
    # outro dispositivo: começa do zero
    $script:session = $null; $script:lastScan = $null
    $ui.PageItems.DataContext = $null
    $ui.NavItems.IsEnabled = $false
    Update-LastScanText
    Show-HomeState 'HomeIdle'
    Show-Page 'PageHome'
    if ($d.Kind -eq 'system') {
        if ($script:preview) { Show-PreviewStats $script:preview } else { Start-Preview }
    } else { Show-DeviceHint }
}

function Select-Folder {
    Add-Type -AssemblyName System.Windows.Forms
    $dlg = New-Object Windows.Forms.FolderBrowserDialog
    $dlg.Description = 'Escolha a pasta para avaliar (pode ser uma pasta compartilhada de outro computador, em Rede)'
    $dlg.ShowNewFolderButton = $false
    if ($dlg.ShowDialog() -ne 'OK') { return }
    $p = $dlg.SelectedPath
    if ($p.TrimEnd('\').Length -le 2 -and -not $p.StartsWith('\\')) {
        # escolheu um disco inteiro: usa a entrada normal dele
        Update-Devices
        Select-Target ($script:targets | Where-Object { $_.Root -ieq ($p.TrimEnd('\') + '\') } | Select-Object -First 1)
        return
    }
    $net = $p.StartsWith('\\')
    if (-not $net) { try { $net = ([IO.DriveInfo]::new($p.Substring(0, 3))).DriveType -eq 'Network' } catch {} }
    $sp = [WinFx]::Space($p)
    Select-Target ([pscustomobject]@{
        Id = $p; Root = $p; Kind = $(if ($net) { 'network' } else { 'folder' }); Name = (Split-Path $p -Leaf)
        TypeName = $(if ($net) { 'Pasta de rede' } else { 'Pasta' }); HasRecycle = (-not $net)
        Size = $(if ($sp) { $sp[1] } else { 0 }); Free = $(if ($sp) { $sp[0] } else { 0 })
    })
}

# ---------- Montar a lista ----------
function Build-Session($Items) {
    $Items = @($Items)
    $s = New-Object CleanSession
    foreach ($meta in $script:LimpezaCategorias) {
        $its = @($Items | Where-Object { $_.Category -eq $meta.Key })
        if ($its.Count -eq 0) { continue }
        $itemAction = @($its | Where-Object { $_.Action } | Select-Object -First 1)
        $icon = [string][char]$CatIcon[$meta.Key]
        $cat = New-Object CleanCategory
        $cat.Key = $meta.Key; $cat.Title = $meta.Title; $cat.Description = $meta.Description
        $cat.NeedsAdmin = [bool]$meta.Admin; $cat.Icon = $icon; $cat.Action = $meta.Action
        if ($itemAction.Count) { $cat.Action = $itemAction[0].Action }
        foreach ($it in ($its | Sort-Object { [long]$_.Size } -Descending)) {
            $ci = New-Object CleanItem
            $ci.Category = $meta.Key; $ci.CategoryTitle = $meta.Title
            $ci.Name = $it.Name; $ci.Path = $it.Path; $ci.Detail = $it.Detail; $ci.Kind = $it.Kind
            $ci.Size = [long]$it.Size; $ci.NeedsAdmin = [bool]$meta.Admin; $ci.Icon = $icon
            $ci.IsSelected = (-not $it.Recent) -and (-not $meta.Off)
            if ($it.Modified) { $ci.Modified = [DateTime]$it.Modified }
            $cat.Add($ci)
        }
        $cat.Refresh()
        $s.Add($cat)
    }
    $script:session = $s
    $ui.PageItems.DataContext = $s
    $ui.PageHome.DataContext = $s

    $ui.ChipPanel.Children.Clear()
    $chips = @(@{ Key = '*'; Text = 'Todas' }) + @($s.Categories | ForEach-Object { @{ Key = $_.Key; Text = $_.Title } })
    foreach ($c in $chips) {
        $rb = New-Object Windows.Controls.RadioButton
        $rb.Content = $c.Text; $rb.Tag = $c.Key; $rb.GroupName = 'chips'
        $rb.Style = $window.FindResource('Chip')
        if ($c.Key -eq '*') { $rb.IsChecked = $true }
        $rb.add_Checked({
            param($sender, $e)
            foreach ($cat in $script:session.Categories) { $cat.Visible = ($sender.Tag -eq '*' -or $cat.Key -eq $sender.Tag) }
        })
        [void]$ui.ChipPanel.Children.Add($rb)
    }

    $count = 0; foreach ($c in $s.Categories) { $count += $c.Items.Count }
    $ui.ItemsTotal.Text = "$count itens em $($s.Categories.Count) categorias"
    $ui.StatFound.Text = $s.TotalText
    $ui.StatFoundSub.Text = "$count itens em $($s.Categories.Count) categorias" + $(if ($script:target.Kind -eq 'system') { ' (inclui jogos, programas e pastas pessoais)' } else { '' })
    $ui.StatSelectedSub.Text = 'O que está marcado agora na lista'
    $ui.ScannedTitle.Text = if ($count) { "Encontramos $($s.TotalText) para remover" } else { 'Tudo limpo! Nada para remover agora.' }
    $ui.BtnGoItems.Visibility = if ($count) { 'Visible' } else { 'Collapsed' }
    $ui.NavItems.IsEnabled = $count -gt 0
}

# ---------- Ações ----------
function Start-Scan {
    if ($script:busy) { return }
    Set-Busy $true 'Avaliando o que pode ser removido' 0xE721
    $script:onDone = {
        if ($sync.Error) {
            Show-Ask 'Não deu para avaliar' $sync.Error $false @(@{ Text = 'OK'; Style = 'BtnDark' })
            return
        }
        $script:lastScan = Get-Date
        Update-LastScanText
        # guarda como leitura pronta (Avaliar de novo logo em seguida sai na hora)
        $script:pf[$script:target.Id] = @{ State = 'ready'; Target = $script:target; Items = @($sync.Result); Time = Get-Date }
        Build-Session $sync.Result
        Show-HomeState 'HomeScanned'
        if ($ui.NavItems.IsEnabled) { Show-Page 'PageItems' } else { Show-Page 'PageHome' }
    }
    $e = $script:pf[$script:target.Id]
    if ($e -and $e.State -eq 'ready' -and ((Get-Date) - $e.Time) -le $PfMaxAge) {
        # já lido em segundo plano: só a animação curta e mostra
        Start-Background $CachedWork @{ Items = $e.Items }
        return
    }
    if ($e -and $e.State -eq 'running') {
        # a pré-leitura deste dispositivo está no meio: acompanha ela em vez de começar outra
        $script:pfWait = $script:target.Id
        return
    }
    if ($e -and $e.State -eq 'queued') { $script:pf.Remove($script:target.Id); [void]$script:pfQueue.Remove($script:target.Id) }
    Start-Background $ScanWork @{ Kind = $script:target.Kind; Root = $script:target.Root; Name = $script:target.Name }
}

$CachedWork = {
    param($sync, $core, $arg)
    try {
        $sync.Status = 'Avaliando o que pode ser removido'; $sync.Detail = 'Usando a leitura feita em segundo plano'
        Start-Sleep -Milliseconds 900
        $sync.Result = @($arg.Items)
    } finally { $sync.Done = $true }
}.ToString()

function Start-Clean([bool]$IncludeAdmin) {
    $sel = @(foreach ($c in $script:session.Categories) { foreach ($i in $c.Items) { if ($i.IsSelected) { $i } } })
    $toJob = { param($i) @{ Category = $i.Category; CategoryTitle = $i.CategoryTitle; Name = $i.Name; Path = $i.Path; Kind = $i.Kind; Size = [long]$i.Size } }
    $job = @{
        Normal      = @($sel | Where-Object { -not $_.NeedsAdmin } | ForEach-Object { & $toJob $_ })
        Admin       = if ($IncludeAdmin) { @($sel | Where-Object { $_.NeedsAdmin } | ForEach-Object { & $toJob $_ }) } else { @() }
        AdminScript = $AdminPath
        WorkDir     = $DataDir
    }
    $script:cleanCount = $job.Normal.Count + $job.Admin.Count
    if ($script:cleanCount -eq 0) { return }
    Set-Busy $true 'Limpando' 0xE74D
    $script:onDone = { Show-Result }
    Start-Background $CleanWork $job
}

function Get-CleanSummary {
    $sel = @(foreach ($c in $script:session.Categories) { foreach ($i in $c.Items) { if ($i.IsSelected) { $i } } })
    $perm   = @($sel | Where-Object { $_.Kind -in 'entry', 'contents', 'recycle', 'dism', 'multi', 'drive-recycle', 'mtp' }).Count
    $trash  = @($sel | Where-Object { $_.Kind -eq 'trash' }).Count
    $uninst = @($sel | Where-Object { $_.Kind -in 'uninstall', 'steam', 'epic' }).Count
    $apps   = @($sel | Where-Object { $_.Kind -eq 'adb-uninstall' }).Count
    $l = New-Object System.Collections.Generic.List[string]
    $l.Add("Você escolheu $($sel.Count) itens ($($script:session.SelectedSizeText)):")
    if ($perm)   { $l.Add("•  $perm serão apagados de vez (não dá para recuperar)") }
    if ($trash)  { $l.Add("•  $trash vão para a Lixeira (dá para recuperar)") }
    if ($uninst) { $l.Add("•  $uninst programas ou jogos vão abrir o desinstalador, um de cada vez (alguns pedem permissão de administrador)") }
    if ($apps) { $l.Add("•  $apps aplicativos serão desinstalados do celular, junto com os dados deles") }
    return ($l -join "`n")
}

function Request-Clean {
    if ($script:busy -or -not $script:session -or -not $script:session.HasSelection) { return }
    $n = $script:session.SelectedCount
    $size = $script:session.SelectedSizeText
    Show-Ask 'Realizar a limpeza?' (Get-CleanSummary) $false @(
        @{ Text = 'Cancelar'; Style = 'BtnSoft' }
        @{ Text = 'Sim, limpar'; Style = 'BtnDark'; Action = { Confirm-Admin } }
    )
}

function Confirm-Admin {
    $adminCats = @(foreach ($c in $script:session.Categories) { if ($c.NeedsAdmin -and $c.SelectedCount -gt 0) { $c.Title } })
    if ($adminCats.Count -eq 0) { Start-Clean $true; return }
    $list = ($adminCats | ForEach-Object { "•  $_" }) -join "`n"
    $hasNormal = $false
    foreach ($c in $script:session.Categories) { if (-not $c.NeedsAdmin -and $c.SelectedCount -gt 0) { $hasNormal = $true } }
    $buttons = @(@{ Text = 'Cancelar'; Style = 'BtnSoft' })
    if ($hasNormal) { $buttons += @{ Text = 'Só o que não precisa'; Style = 'BtnSoft'; Action = { Start-Clean $false } } }
    $buttons += @{ Text = 'Continuar'; Style = 'BtnDark'; Action = { Start-Clean $true } }
    Show-Ask 'Precisa de permissão de administrador' ("Estes itens só podem ser limpos com permissão de administrador:`n$list`n`nQuando o Windows perguntar ""Deseja permitir que este app faça alterações?"", clique em Sim.") $true $buttons
}

function Show-Result {
    if ($sync.Error) {
        Show-Ask 'Algo deu errado na limpeza' $sync.Error $false @(@{ Text = 'OK'; Style = 'BtnDark' })
        return
    }
    $r = $sync.Result
    $ui.DoneTitle.Text = "$(Format-Size $r.Freed) liberados"
    $lines = New-Object System.Collections.Generic.List[string]
    foreach ($kv in ($r.PerCat.GetEnumerator() | Sort-Object Value -Descending)) { $lines.Add("•  $($kv.Key): $(Format-Size $kv.Value)") }
    if ($r.Trashed -gt 0) { $lines.Add(''); $lines.Add("$(Format-Size $r.Trashed) foram para a Lixeira. O espaço volta quando você esvaziar a Lixeira.") }
    foreach ($nt in $r.Notes) { $lines.Add(''); $lines.Add($nt) }
    if ($r.Failed -gt 0 -and $script:target.Kind -eq 'phone') { $lines.Add(''); $lines.Add("$($r.Failed) itens não puderam ser apagados no celular. Confira se a tela está desbloqueada e em ""Transferir arquivos"", e avalie de novo.") }
    elseif ($r.Failed -gt 0) { $lines.Add(''); $lines.Add("$($r.Failed) arquivos estavam em uso e foram pulados. Feche os programas abertos e avalie de novo, se quiser.") }
    if ($r.AdminSkipped) { $lines.Add(''); $lines.Add('A permissão de administrador foi recusada, então esses itens ficaram para depois.') }
    if ($r.AdminError) { $lines.Add(''); $lines.Add($r.AdminError) }
    if ($r.Errors.Count -gt 0) { $lines.Add(''); foreach ($e in ($r.Errors | Select-Object -First 4)) { $lines.Add($e) } }
    $ui.DoneDetail.Text = $lines -join "`n"

    $script:history = @(@($script:history | Where-Object { $_ }) + [pscustomobject]@{
        Date = (Get-Date).ToString('o'); Freed = [long]$r.Freed; Items = $script:cleanCount
        Categories = ($(if ($script:target.Kind -ne 'system') { "$($script:target.Name): " } else { '' }) + (@($r.PerCat.Keys) -join ', '))
    } | Select-Object -Last 100)
    Save-Json $HistoryFile $script:history
    Update-History
    Update-DiskInfo

    $script:session = $null
    $ui.PageItems.DataContext = $null
    $ui.PageHome.DataContext = $null
    $ui.NavItems.IsEnabled = $false
    # o que foi limpo mudou o dispositivo: lê de novo em segundo plano
    $script:pf.Remove($script:target.Id); Add-Prefetch $script:target
    if ($script:target.Kind -eq 'system') { Start-Preview } else { Show-DeviceHint }
    Show-HomeState 'HomeDone'
    Show-Page 'PageHome'
}

# ---------- Eventos ----------
$ui.BtnScanTop.add_Click({ Start-Scan })
$ui.BtnDevice.add_Click({ if ($script:busy) { return }; Update-Devices; $ui.DevPopup.IsOpen = $true })
$ui.BtnPickFolder.add_Click({ $ui.DevPopup.IsOpen = $false; Select-Folder })
$ui.BtnScanHome.add_Click({ Start-Scan })
$ui.BtnAgain.add_Click({ Start-Scan })
$ui.BtnGoItems.add_Click({ Show-Page 'PageItems' })
$ui.BtnClean.add_Click({ Request-Clean })
$ui.BtnAll.add_Click({ if ($script:session) { $script:session.SetAll($true) } })
$ui.BtnNone.add_Click({ if ($script:session) { $script:session.SetAll($false) } })
$ui.NavHome.add_Checked({ Show-Page 'PageHome' })
$ui.NavItems.add_Checked({ Show-Page 'PageItems' })
$ui.NavHistory.add_Checked({ Show-Page 'PageHistory' })
$ui.NavAbout.add_Checked({ Show-Page 'PageAbout' })
$ui.BtnTheme.add_Click({
    # troca só enquanto o app está aberto; ao abrir de novo ele segue o Windows
    Set-Theme $(if ($script:settings.Theme -eq 'dark') { 'light' } else { 'dark' })
})
$ui.BtnMin.add_Click({ $window.WindowState = 'Minimized' })
$ui.BtnMax.add_Click({ $window.WindowState = if ($window.WindowState -eq 'Maximized') { 'Normal' } else { 'Maximized' } })
$ui.BtnClose.add_Click({ $window.Close() })
$window.add_StateChanged({ Update-MaxButton })
$window.add_SourceInitialized({ [WinFx]::Round((New-Object Windows.Interop.WindowInteropHelper $window).Handle); Update-MaxButton })
$window.add_ContentRendered({ if (-not $SelfTest) { Start-Preview; Update-Prefetch } })
$window.add_Closing({
    param($s, $e)
    if ($script:busy) {
        $r = [Windows.MessageBox]::Show('A limpeza ainda está rodando. Fechar mesmo assim?', 'Limpa PC', 'YesNo', 'Warning')
        if ($r -ne 'Yes') { $e.Cancel = $true }
    } elseif ($script:pfJob -and $script:pf[$script:pfJob.Id].Target.Kind -eq 'phone') {
        $r = [Windows.MessageBox]::Show("O app ainda está lendo o celular em segundo plano.`n`nSe fechar agora, o celular pode desconectar do PC (aí é só tirar e pôr o cabo de novo). Fechar mesmo assim?", 'Limpa PC', 'YesNo', 'Warning')
        if ($r -ne 'Yes') { $e.Cancel = $true }
    }
})
$window.Dispatcher.add_UnhandledException({
    param($s, $e)
    [Windows.MessageBox]::Show($e.Exception.Message, 'Limpa PC - erro') | Out-Null
    $e.Handled = $true
})

# lista da página "Como funciona"
$ui.AboutList.ItemsSource = @(foreach ($m in $script:LimpezaCategorias) {
    [pscustomobject]@{ Title = $m.Title; Description = $m.Description; Action = $m.Action; NeedsAdmin = [bool]$m.Admin; Icon = [string][char]$CatIcon[$m.Key] }
})

[WinFx]::AppId('LimpaPC.App')
$script:winTheme = Get-WindowsTheme
Set-Theme $script:winTheme
Update-DiskInfo
Update-History
Update-LastScanText
Update-MaxButton
$clock.Start()

if ($Shots) {
    # Prints do README: tudo com dados de exemplo (nenhum arquivo, app ou aparelho de verdade aparece)
    [void][IO.Directory]::CreateDirectory($Shots)
    $now = Get-Date
    function New-Demo($cat, $name, $path, $kind, $size, $detail, $daysAgo, [bool]$recent = $false) {
        $it = New-ScanItem $cat $name $path $kind ([long]$size) $detail $recent
        if ($null -ne $daysAgo) { $it.Modified = $now.AddDays(-$daysAgo) }
        $it
    }
    $pcItems = @(
        New-Demo 'temp-user' 'setup-log-4f2a.tmp' 'C:\demo\a' 'entry' 18.4MB 'Pasta Temp' 400
        New-Demo 'temp-user' 'cache_7731' 'C:\demo\b' 'entry' 6.2MB 'Pasta Temp' 35
        New-Demo 'temp-user' 'report-today.tmp' 'C:\demo\c' 'entry' 2.1MB 'Usado nas últimas 24 horas · vem desmarcado por segurança' 0 $true
        New-Demo 'downloads' 'InstaladorDoPrograma.exe' 'C:\demo\d' 'entry' 212MB 'Downloads' 530
        New-Demo 'dev' 'Cache do npm' 'C:\demo\e' 'contents' 1.4GB 'C:\Users\voce\AppData\Local\npm-cache' 12
        New-Demo 'dev' 'Cache do Gradle' 'C:\demo\f' 'contents' 2.9GB 'C:\Users\voce\.gradle\caches' 90
        New-Demo 'browser' 'Cache do Chrome' 'C:\demo\g' 'contents' 640MB 'Chrome' 1
        New-Demo 'crash' 'Relatórios do Windows' 'C:\demo\h' 'contents' 85MB 'C:\ProgramData\Microsoft\Windows\WER' 200
        New-Demo 'recycle' 'Lixeira' '' 'recycle' 3.2GB '412 itens' $null
        New-Demo 'temp-win' 'Temp do Windows' 'C:\demo\i' 'contents' 410MB 'C:\Windows\Temp' 3
        New-Demo 'winupdate' 'Atualizações já instaladas' 'C:\demo\j' 'dism' 5.1GB 'Componentes antigos do sistema' $null
        New-Demo 'games' 'Jogo de Corrida' '1000' 'steam' 48GB 'Steam · D:\Steam\common\Corrida' 420
        New-Demo 'games' 'Jogo de Aventura' 'aventura' 'epic' 31GB 'Epic Games · C:\Jogos\Aventura' 60
        New-Demo 'programs' 'Editor de Fotos' 'x' 'uninstall' 2.4GB 'Empresa Exemplo · versão 3.2' 700
        New-Demo 'programs' 'Player de Música' 'y' 'uninstall' 380MB 'Outra Empresa · versão 9' 15
        New-Demo 'docs' 'Backup antigo do celular' 'C:\demo\k' 'trash' 7.8GB 'Pasta' 1100
        New-Demo 'desktop' 'Vídeo da viagem.mp4' 'C:\demo\l' 'trash' 1.2GB 'Arquivo' 250
        New-Demo 'pictures' 'Fotos 2021' 'C:\demo\m' 'trash' 4.6GB 'Pasta' 1500
        New-Demo 'videos' 'Gravações de tela' 'C:\demo\n' 'trash' 2.2GB 'Pasta' 45
    )
    $phoneItems = @(
        New-Demo 'ext-junk' 'Backup antigo do WhatsApp (01/12)' 'x' 'mtp' 430MB 'Arquivo · Armazenamento interno › Android › media › com.whatsapp › WhatsApp › Databases' 6
        New-Demo 'ext-junk' 'Lixeira da Galeria (fotos já apagadas)' 'x' 'mtp' 260MB 'Pasta · Armazenamento interno › Android › .Trash' 20
        New-Demo 'ext-junk' 'Miniaturas do Android (.thumbnails)' 'x' 'mtp' 98MB 'O Android cria de novo quando precisar' 2
        New-Demo 'ext-files' 'DCIM › Camera' 'x' 'mtp' 14.9GB 'Pasta · Armazenamento interno › DCIM › Camera' 1
        New-Demo 'ext-files' 'WhatsApp › Vídeos' 'x' 'mtp' 1.86GB 'Pasta · Armazenamento interno › Android › media › com.whatsapp › WhatsApp › Media › WhatsApp Video' 1
        New-Demo 'ext-files' 'DCIM › Viagem 2022' 'x' 'mtp' 1.5GB 'Pasta · Armazenamento interno › DCIM › Viagem 2022' 900
        New-Demo 'ext-files' 'Download' 'x' 'mtp' 16MB 'Pasta · Armazenamento interno › Download' 40
        New-Demo 'ext-apps' 'Jogo Grande' 'x|com.exemplo.jogogrande' 'adb-uninstall' 50.4GB 'App · com.exemplo.jogogrande' 19
        New-Demo 'ext-apps' 'Loja de Roupas' 'x|com.exemplo.loja' 'adb-uninstall' 7GB 'App · com.exemplo.loja' 1
        New-Demo 'ext-apps' 'Jogo de Cartas' 'x|com.exemplo.cartas' 'adb-uninstall' 3.5GB 'App · com.exemplo.cartas · sem registro de uso recente' 420
        New-Demo 'ext-apps' 'Rede Social' 'x|com.exemplo.social' 'adb-uninstall' 3.9GB 'App · com.exemplo.social' 0
        New-Demo 'ext-apps' 'Música' 'x|com.exemplo.musica' 'adb-uninstall' 1.8GB 'App · com.exemplo.musica' 1
    )
    $window.WindowState = 'Normal'; $window.WindowStartupLocation = 'Manual'
    $window.Width = 1280; $window.Height = 800
    $window.Left = -30000; $window.Top = -30000; $window.ShowInTaskbar = $false
    $window.Show()
    function Save-Shot($name, $el) {
        if (-not $el) { $el = $window.Content }
        $window.UpdateLayout(); $window.Dispatcher.Invoke([action]{}, 'Render')
        $bmp = New-Object Windows.Media.Imaging.RenderTargetBitmap ([int]$el.ActualWidth), ([int]$el.ActualHeight), 96, 96, ([Windows.Media.PixelFormats]::Pbgra32)
        $bmp.Render($el)
        $enc = New-Object Windows.Media.Imaging.PngBitmapEncoder; $enc.Frames.Add([Windows.Media.Imaging.BitmapFrame]::Create($bmp))
        $fs = [IO.File]::Create((Join-Path $Shots "$name.png")); $enc.Save($fs); $fs.Close()
    }
    $pc = [pscustomobject]@{ Id = 'C:\'; Root = 'C:\'; Kind = 'system'; Name = 'Disco C:'; TypeName = 'Disco'; HasRecycle = $true; Size = 512GB; Free = 96GB }
    $pen = [pscustomobject]@{ Id = 'E:\'; Root = 'E:\'; Kind = 'removable'; Name = 'Pendrive (E:)'; TypeName = 'Pendrive / cartão'; HasRecycle = $false; Size = 64GB; Free = 41GB }
    $cel = [pscustomobject]@{ Id = 'demo-phone'; Root = 'demo'; Kind = 'phone'; Name = 'Celular de exemplo'; TypeName = 'Celular / tablet'; HasRecycle = $false; Size = 256GB; Free = 58GB }
    function Set-DemoDisk($t) {
        $script:target = $t
        $used = $t.Size - $t.Free
        $ui.DiskInfo.Text = "$($t.Name)  ·  $(Format-Size $t.Free) livres de $(Format-Size $t.Size)"
        $ui.StatFree.Text = Format-Size $t.Free; $ui.StatBar.Value = [math]::Round($used * 100.0 / $t.Size, 1)
        $ui.StatFreeSub.Text = "$(([math]::Round($used * 100.0 / $t.Size, 1)).ToString('0.0', [Globalization.CultureInfo]::GetCultureInfo('pt-BR')))% $(if ($t.Kind -eq 'phone') { 'do celular' } else { 'do disco' }) usado ($(Format-Size $used) de $(Format-Size $t.Size))"
    }
    $script:history = @(
        [pscustomobject]@{ Date = $now.AddDays(-1).ToString('o'); Freed = [long]6.4GB; Items = 38; Categories = 'Arquivos temporários, Caches de programação, Lixeira' }
        [pscustomobject]@{ Date = $now.AddDays(-9).ToString('o'); Freed = [long]1.8GB; Items = 12; Categories = 'Celular de exemplo: Arquivos inúteis' }
        [pscustomobject]@{ Date = $now.AddDays(-30).ToString('o'); Freed = [long]12.2GB; Items = 54; Categories = 'Pendrive (E:): Pastas e arquivos, Arquivos inúteis' }
    )
    Update-History
    foreach ($theme in 'light', 'dark') {
        $sfx = if ($theme -eq 'dark') { '-escuro' } else { '' }
        Set-Theme $theme
        Set-DemoDisk $pc; $ui.DevIcon.Text = [string][char]$DevIcons['system']; $ui.HomeTitle.Text = 'Limpeza do PC'
        $script:session = $null; $ui.PageHome.DataContext = $null; $ui.NavItems.IsEnabled = $false
        $ui.LastScanText.Text = 'Nenhuma avaliação ainda'
        Show-PreviewStats @{ Found = [long]9.8GB; Selected = [long]9.6GB }
        Show-HomeState 'HomeIdle'; Show-Page 'PageHome'; Save-Shot "01-painel$sfx"
        $ui.BusyView.Visibility = 'Visible'; $ui.BusyTitle.Text = 'Avaliando caches de programação'; $ui.BusyDetail.Text = 'npm-cache › _cacache'; $ui.BusyIcon.Text = [string][char]0xE721
        Save-Shot "02-avaliando$sfx"; $ui.BusyView.Visibility = 'Collapsed'
        Build-Session $pcItems
        foreach ($c in $script:session.Categories) { $c.Expanded = ($c.Key -in 'temp-user', 'games') }
        $ui.LastScanText.Text = 'Avaliado agora'
        Show-HomeState 'HomeScanned'; Show-Page 'PageHome'; Save-Shot "03-avaliado$sfx"
        Show-Page 'PageItems'; Save-Shot "04-itens$sfx"
        Request-Clean; Save-Shot "05-confirmacao$sfx"; $ui.Overlay.Visibility = 'Collapsed'
        Confirm-Admin; Save-Shot "06-aviso-admin$sfx"; $ui.Overlay.Visibility = 'Collapsed'
        $script:session = $null; $ui.PageHome.DataContext = $null
        $ui.DoneTitle.Text = '9,62 GB liberados'
        $ui.DoneDetail.Text = "•  Caches de programação: 4,30 GB`n•  Lixeira: 3,20 GB`n•  Temporários do Windows: 410 MB`n•  Arquivos temporários: 24,6 MB"
        Show-HomeState 'HomeDone'; Show-Page 'PageHome'; Save-Shot "07-resultado$sfx"
        Show-Page 'PageHistory'; Save-Shot "08-historico$sfx"
        Show-Page 'PageAbout'; Save-Shot "09-como-funciona$sfx"
        # menu de dispositivos (é uma janelinha à parte: desenha só ela)
        Update-Devices @($pc, $pen, $cel)
        $pop = $ui.DevPopup.Child
        $pop.Measure([Windows.Size]::new(420, [double]::PositiveInfinity)); $pop.Arrange([Windows.Rect]::new(0, 0, 420, $pop.DesiredSize.Height)); $pop.UpdateLayout()
        Save-Shot "10-dispositivos$sfx" $pop
        # celular
        Set-DemoDisk $cel; $ui.DevIcon.Text = [string][char]$DevIcons['phone']; $ui.HomeTitle.Text = 'Limpeza do celular'
        $ui.HomeHint.Text = 'Avalie o celular para ver o que pode ser removido'
        $script:session = $null; $ui.PageHome.DataContext = $null
        $script:pf[$cel.Id] = @{ State = 'ready'; Target = $cel; Items = $phoneItems; Time = $now }
        $ui.LastScanText.Text = 'Nenhuma avaliação ainda'
        Show-HomeState 'HomeIdle'; Show-Page 'PageHome'; Show-DeviceHint; Save-Shot "11-celular-painel$sfx"
        Build-Session $phoneItems
        foreach ($c in $script:session.Categories) { $c.Expanded = ($c.Key -in 'ext-junk', 'ext-apps') }
        Show-Page 'PageItems'; Save-Shot "12-celular-itens$sfx"
        $chip = @($ui.ChipPanel.Children | Where-Object { $_.Tag -eq 'ext-apps' })[0]; if ($chip) { $chip.IsChecked = $true }
        foreach ($c in $script:session.Categories) { $c.Expanded = ($c.Key -eq 'ext-apps'); $c.Visible = ($c.Key -eq 'ext-apps') }
        Show-Page 'PageItems'; Save-Shot "13-celular-apps$sfx"
        Show-HomeState 'HomeIdle'
    }
    $window.Close()
    "Prints salvos em $Shots"
    return
}

if ($SelfTest) {
    # Teste sem apagar nada: avalia, monta as telas fora da vista e passa por todas as páginas e temas.
    $items = @(Invoke-Scan)
    Build-Session $items
    $window.WindowState = 'Normal'; $window.WindowStartupLocation = 'Manual'
    $window.Left = -30000; $window.Top = -30000; $window.ShowInTaskbar = $false
    $window.Show()
    if ($script:session.Categories.Count) { $script:session.Categories[0].Expanded = $true }
    foreach ($p in 'PageHome', 'PageItems', 'PageHistory', 'PageAbout') { Show-Page $p; $window.UpdateLayout() }
    foreach ($st in 'HomeIdle', 'HomeScanned', 'HomeDone') { Show-HomeState $st; $window.UpdateLayout() }
    Set-Theme 'dark'; $window.UpdateLayout(); Set-Theme 'light'; $window.UpdateLayout()
    $ui.BusyView.Visibility = 'Visible'; $window.UpdateLayout(); $ui.BusyView.Visibility = 'Collapsed'
    Show-Ask 'Teste' 'Texto' $true @(@{ Text = 'OK'; Style = 'BtnDark' }); $window.UpdateLayout()
    $window.Dispatcher.Invoke([action]{}, 'Background')
    "Categorias: $($ui.CatList.Items.Count) · $($script:session.SelectedText) · total $($script:session.TotalText)"
    $script:session.SetAll($false); "Desmarcado: $($script:session.SelectedText)"
    $script:session.SetAll($true);  "Tudo: $($script:session.SelectedText)"
    "Histórico: $($ui.HistorySub.Text)"
    "Disco: $($ui.DiskInfo.Text)"
    if ($SnapshotDir) {
        function Save-Snap($name) {
            $window.UpdateLayout(); $window.Dispatcher.Invoke([action]{}, 'Render')
            $el = $window.Content
            $bmp = New-Object Windows.Media.Imaging.RenderTargetBitmap ([int]$el.ActualWidth), ([int]$el.ActualHeight), 96, 96, ([Windows.Media.PixelFormats]::Pbgra32)
            $bmp.Render($el)
            $enc = New-Object Windows.Media.Imaging.PngBitmapEncoder; $enc.Frames.Add([Windows.Media.Imaging.BitmapFrame]::Create($bmp))
            $fs = [IO.File]::Create((Join-Path $SnapshotDir "$name.png")); $enc.Save($fs); $fs.Close()
        }
        $ui.Overlay.Visibility = 'Collapsed'
        Show-HomeState 'HomeIdle'; Show-Page 'PageHome'; Save-Snap 'painel'
        Show-Page 'PageItems'; Save-Snap 'itens'
        $ui.BusyView.Visibility = 'Visible'; $ui.BusyTitle.Text = 'Avaliando arquivos temporários'; $ui.BusyDetail.Text = 'flutter_tools.3eef9af8'; Save-Snap 'animacao'; $ui.BusyView.Visibility = 'Collapsed'
        Set-Theme 'dark'; Show-Page 'PageItems'; Save-Snap 'itens-escuro'
        Show-Page 'PageHome'; Show-HomeState 'HomeScanned'; Save-Snap 'painel-escuro'
        Confirm-Admin; Save-Snap 'aviso-admin-escuro'
        Set-Theme 'light'; $ui.Overlay.Visibility = 'Collapsed'
    }
    # dispositivos conectados (só avalia, não apaga)
    Update-Devices
    "Dispositivos: " + (($script:targets | ForEach-Object { "$($_.Name) [$($_.Kind)]" }) -join ', ')
    $ext = $script:targets | Where-Object { $_.Kind -ne 'system' } | Select-Object -First 1
    if ($ext) {
        Select-Target $ext
        $items = if ($ext.Kind -eq 'phone') { @(Invoke-ScanPhone -Name $ext.Name) } else { @(Invoke-ScanDevice -Root $ext.Root -Kind $ext.Kind -Name $ext.Name) }
        Build-Session $items; Show-HomeState 'HomeScanned'
        if ($script:session.Categories.Count) { $script:session.Categories[0].Expanded = $true }
        "Dispositivo $($ext.Name): $($ui.ItemsTotal.Text) · $($script:session.SelectedText) · total $($script:session.TotalText)"
        $script:session.SetAll($true); "  Resumo da confirmação: " + ((Get-CleanSummary) -replace "`n", ' | ')
        $script:session.SetAll($false); foreach ($c in $script:session.Categories) { if ($c.Key -eq 'ext-junk') { foreach ($i in $c.Items) { $i.IsSelected = $true } } }
        if ($SnapshotDir) {
            Show-Page 'PageHome'; Save-Snap 'dispositivo-painel'
            Show-Page 'PageItems'; Save-Snap 'dispositivo-itens'
            Set-Theme 'dark'; Save-Snap 'dispositivo-itens-escuro'; Set-Theme 'light'
        }
    }
    $window.Close()
    'SELFTEST OK'
    return
}

# Cria a entrada no Menu Iniciar (se ainda não existir) com o ícone do Limpa PC
function Set-StartMenuShortcut {
    try {
        $ico = Join-Path $Here 'assets\icone.ico'
        $ps1 = Join-Path $Here 'LimpezaPC.ps1'
        $conhost = Join-Path $env:WINDIR 'System32\conhost.exe'
        $psExe = Join-Path $env:WINDIR 'System32\WindowsPowerShell\v1.0\powershell.exe'
        $args = "--headless `"$psExe`" -NoProfile -ExecutionPolicy Bypass -STA -WindowStyle Hidden -File `"$ps1`""
        $lnkPath = Join-Path ([Environment]::GetFolderPath('Programs')) 'Limpa PC.lnk'
        $target = $conhost; $workDir = $Here
        # aberto pelo LimpaPC.exe: o atalho aponta para o .exe
        if ($env:LIMPAPC_EXE -and (Test-Path -LiteralPath $env:LIMPAPC_EXE)) {
            $target = $env:LIMPAPC_EXE; $args = ''; $ico = $env:LIMPAPC_EXE; $workDir = Split-Path -Parent $env:LIMPAPC_EXE
        }
        $sh = New-Object -ComObject WScript.Shell
        if (Test-Path -LiteralPath $lnkPath) {
            $cur = $sh.CreateShortcut($lnkPath)
            if ($cur.TargetPath -eq $target -and $cur.Arguments -eq $args) { return }
        }
        $lnk = $sh.CreateShortcut($lnkPath)
        $lnk.TargetPath = $target; $lnk.Arguments = $args; $lnk.WorkingDirectory = $workDir
        if (Test-Path -LiteralPath $ico) { $lnk.IconLocation = "$ico,0" }
        $lnk.Description = 'Limpa PC - libera espaço no disco'
        $lnk.Save()
    } catch {}
}
Set-StartMenuShortcut
[void]$window.ShowDialog()
