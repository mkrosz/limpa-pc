// LimpaPC.exe: leva os arquivos do app dentro dele, copia para
// %LOCALAPPDATA%\LimpezaPC\app e abre o app no PowerShell do Windows, sem janela preta.
// Compilado por build.ps1 (usa o compilador C# que já vem no Windows).
using System;
using System.Diagnostics;
using System.IO;
using System.Reflection;
using System.Windows.Forms;

[assembly: AssemblyTitle("Limpa PC")]
[assembly: AssemblyProduct("Limpa PC")]
[assembly: AssemblyDescription("Libera espaço no disco do Windows")]
[assembly: AssemblyVersion("2.0.0.0")]
[assembly: AssemblyFileVersion("2.0.0.0")]

static class Program {
    const string Prefix = "app/";

    [STAThread]
    static int Main() {
        try {
            string exe = Assembly.GetExecutingAssembly().Location;
            string dir = Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.LocalApplicationData), "LimpezaPC", "app");
            Directory.CreateDirectory(dir);
            Assembly asm = Assembly.GetExecutingAssembly();
            foreach (string name in asm.GetManifestResourceNames()) {
                if (!name.StartsWith(Prefix)) continue;
                string rel = name.Substring(Prefix.Length).Replace('/', Path.DirectorySeparatorChar);
                string target = Path.Combine(dir, rel);
                Directory.CreateDirectory(Path.GetDirectoryName(target));
                byte[] data;
                using (Stream s = asm.GetManifestResourceStream(name))
                using (MemoryStream ms = new MemoryStream()) { s.CopyTo(ms); data = ms.ToArray(); }
                if (File.Exists(target) && SameBytes(File.ReadAllBytes(target), data)) continue;
                File.WriteAllBytes(target, data);
            }

            string ps = Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.System), @"WindowsPowerShell\v1.0\powershell.exe");
            ProcessStartInfo psi = new ProcessStartInfo(ps,
                "-NoProfile -ExecutionPolicy Bypass -STA -WindowStyle Hidden -File \"" + Path.Combine(dir, "LimpezaPC.ps1") + "\"");
            psi.UseShellExecute = false;
            psi.CreateNoWindow = true;
            psi.WorkingDirectory = dir;
            psi.EnvironmentVariables["LIMPAPC_EXE"] = exe;
            Process.Start(psi);
            return 0;
        } catch (Exception ex) {
            MessageBox.Show("Não deu para abrir o Limpa PC:\n\n" + ex.Message, "Limpa PC", MessageBoxButtons.OK, MessageBoxIcon.Error);
            return 1;
        }
    }

    static bool SameBytes(byte[] a, byte[] b) {
        if (a.Length != b.Length) return false;
        for (int i = 0; i < a.Length; i++) if (a[i] != b[i]) return false;
        return true;
    }
}
