using System;
using System.Diagnostics;
using System.Globalization;
using System.IO;
using System.IO.Compression;
using System.Reflection;
using System.Windows.Forms;

[assembly: AssemblyTitle("SCR Scope Setup")]
[assembly: AssemblyProduct("SCR Scope")]
[assembly: AssemblyVersion("1.0.0.0")]
[assembly: AssemblyFileVersion("1.0.0.0")]

// Small Windows setup host. The application payload is the tested ZIP package.
internal static class Bootstrapper
{
    private static string Localized(string zh, string en, string ko)
    {
        string language = CultureInfo.CurrentUICulture.TwoLetterISOLanguageName;
        return language == "zh" ? zh : language == "ko" ? ko : en;
    }

    private static void Extract(string output)
    {
        Directory.CreateDirectory(output);
        using (Stream payload = Assembly.GetExecutingAssembly().GetManifestResourceStream("ScrScopePayload"))
        {
            if (payload == null) throw new InvalidDataException("Missing application payload.");
            using (ZipArchive archive = new ZipArchive(payload, ZipArchiveMode.Read))
            {
                string boundary = Path.GetFullPath(output).TrimEnd(Path.DirectorySeparatorChar) + Path.DirectorySeparatorChar;
                foreach (ZipArchiveEntry entry in archive.Entries)
                {
                    string destination = Path.GetFullPath(Path.Combine(output, entry.FullName));
                    if (!destination.StartsWith(boundary, StringComparison.OrdinalIgnoreCase))
                        throw new InvalidDataException("Invalid archive path.");
                    if (String.IsNullOrEmpty(entry.Name)) Directory.CreateDirectory(destination);
                    else
                    {
                        Directory.CreateDirectory(Path.GetDirectoryName(destination));
                        entry.ExtractToFile(destination, false);
                    }
                }
            }
        }
    }

    [STAThread]
    private static int Main(string[] args)
    {
        if (args.Length == 2 && args[0] == "--extract")
        {
            try { Extract(args[1]); return 0; }
            catch { return 1; }
        }
        Application.EnableVisualStyles();
        const string title = "SCR Scope 1.0.0";
        if (MessageBox.Show(Localized("将 SCR Scope 安装到当前用户的程序目录？", "Install SCR Scope for the current user?", "현재 사용자에게 SCR Scope를 설치하시겠습니까?"),
            title, MessageBoxButtons.OKCancel, MessageBoxIcon.Question) != DialogResult.OK) return 0;
        string root = Path.GetFullPath(Path.GetTempPath()).TrimEnd(Path.DirectorySeparatorChar) + Path.DirectorySeparatorChar;
        string stage = Path.Combine(root, "SCRScopeSetup-" + Guid.NewGuid().ToString("N"));
        try
        {
            Extract(stage);
            ProcessStartInfo start = new ProcessStartInfo("powershell.exe");
            start.Arguments = "-NoProfile -ExecutionPolicy Bypass -File \"" + Path.Combine(stage, "Install.ps1") + "\"";
            start.WorkingDirectory = stage;
            start.UseShellExecute = false;
            start.CreateNoWindow = true;
            start.RedirectStandardError = true;
            using (Process process = Process.Start(start))
            {
                if (process == null) throw new InvalidOperationException("Unable to start the installer.");
                string error = process.StandardError.ReadToEnd();
                process.WaitForExit();
                if (process.ExitCode != 0) throw new InvalidOperationException(error);
            }
            return 0;
        }
        catch (Exception ex)
        {
            MessageBox.Show(Localized("安装未完成。", "Installation did not complete.", "설치를 완료하지 못했습니다.") + "\r\n\r\n" + ex.Message, title, MessageBoxButtons.OK, MessageBoxIcon.Error);
            return 1;
        }
        finally
        {
            if (Path.GetFullPath(stage).StartsWith(root, StringComparison.OrdinalIgnoreCase) && Directory.Exists(stage))
                Directory.Delete(stage, true);
        }
    }
}
