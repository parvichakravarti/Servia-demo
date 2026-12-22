// Servia desktop launcher (Windows .exe).
// Hosts the compiled Flutter web build inside a native WinForms window using
// the Microsoft Edge WebView2 control and serves the app assets from an
// embedded local HTTP server bound to 127.0.0.1 only.
//
// Target: .NET Framework 4.x (compiled with the built-in csc.exe, C# 5).

using System;
using System.Drawing;
using System.IO;
using System.Net;
using System.Net.Sockets;
using System.Text;
using System.Threading;
using System.Threading.Tasks;
using System.Windows.Forms;
using Microsoft.Web.WebView2.Core;
using Microsoft.Web.WebView2.WinForms;

namespace ServiaDesktop
{
    internal static class Program
    {
        [STAThread]
        private static void Main()
        {
            bool createdNew;
            using (var mutex = new Mutex(true, "Local\\ServiaDesktopSingleInstance", out createdNew))
            {
                if (!createdNew)
                {
                    MessageBox.Show(
                        "Servia is already running.",
                        "Servia",
                        MessageBoxButtons.OK,
                        MessageBoxIcon.Information);
                    return;
                }

                string baseDir = AppDomain.CurrentDomain.BaseDirectory;
                string webRoot = Path.Combine(baseDir, "web");
                if (!File.Exists(Path.Combine(webRoot, "index.html")))
                {
                    MessageBox.Show(
                        "The application files are missing.\n\nExpected folder:\n" + webRoot +
                        "\n\nPlease keep Servia.exe together with the 'web' folder.",
                        "Servia",
                        MessageBoxButtons.OK,
                        MessageBoxIcon.Error);
                    return;
                }

                Application.EnableVisualStyles();
                Application.SetCompatibleTextRenderingDefault(false);
                Application.Run(new MainForm(baseDir, webRoot));
            }
        }
    }

    internal sealed class MainForm : Form
    {
        private readonly string _baseDir;
        private readonly string _stateDir;
        private readonly WebServer _server;
        private readonly WebView2 _webView;
        private bool _failed;
        private bool _fullscreen;
        private Rectangle _restoreBounds;
        private FormBorderStyle _restoreBorderStyle = FormBorderStyle.Sizable;

        public MainForm(string baseDir, string webRoot)
        {
            _baseDir = baseDir;
            _stateDir = Path.Combine(
                Environment.GetFolderPath(Environment.SpecialFolder.LocalApplicationData),
                "Servia");

            Text = "Servia \u2014 Home services, made simple";
            BackColor = Color.FromArgb(0xF5, 0xFA, 0xF8);
            StartPosition = FormStartPosition.CenterScreen;
            Size = new Size(1280, 860);
            MinimumSize = new Size(380, 640);

            try
            {
                string ico = Path.Combine(baseDir, "servia.ico");
                if (File.Exists(ico)) Icon = new Icon(ico);
            }
            catch
            {
                // Non-fatal: keep the default window icon.
            }

            RestoreWindowBounds();

            _server = new WebServer(webRoot, 47831);
            _server.Start();

            _webView = new WebView2();
            _webView.Dock = DockStyle.Fill;
            _webView.DefaultBackgroundColor = Color.FromArgb(0xF5, 0xFA, 0xF8);
            Controls.Add(_webView);

            Load += async delegate { await InitializeBrowserAsync(); };
            FormClosing += delegate
            {
                try { SaveWindowBounds(); }
                catch { }
                try { _server.Stop(); }
                catch { }
            };
        }

        private async Task InitializeBrowserAsync()
        {
            try
            {
                string profileDir = Path.Combine(_stateDir, "WebView2");
                Directory.CreateDirectory(profileDir);

                CoreWebView2Environment env =
                    await CoreWebView2Environment.CreateAsync(null, profileDir);
                await _webView.EnsureCoreWebView2Async(env);

                CoreWebView2Settings settings = _webView.CoreWebView2.Settings;
                settings.AreDevToolsEnabled = false;
                settings.AreDefaultContextMenusEnabled = false;
                settings.IsStatusBarEnabled = false;
                settings.IsZoomControlEnabled = false;
                settings.IsPasswordAutosaveEnabled = false;
                settings.IsGeneralAutofillEnabled = false;
                settings.IsSwipeNavigationEnabled = false;

                _webView.CoreWebView2.NavigationCompleted += OnNavigationCompleted;
                _webView.CoreWebView2.Navigate(_server.Url);
            }
            catch (WebView2RuntimeNotFoundException ex)
            {
                ShowFatal(
                    "Servia needs the Microsoft Edge WebView2 Runtime to run.\n\n" +
                    "It is pre-installed on Windows 11 and up-to-date Windows 10. " +
                    "If it is missing, install it from:\n" +
                    "https://developer.microsoft.com/microsoft-edge/webview2/\n\n" +
                    ex.Message);
            }
            catch (Exception ex)
            {
                ShowFatal("Servia could not start its embedded browser.\n\n" + ex.Message);
            }
        }

        private void OnNavigationCompleted(object sender, CoreWebView2NavigationCompletedEventArgs e)
        {
            if (e.IsSuccess || _failed) return;
            _failed = true;
            MessageBox.Show(
                this,
                "The Servia page failed to load (" + e.WebErrorStatus + ").\n\n" +
                "Close this window and start Servia.exe again.",
                "Servia",
                MessageBoxButtons.OK,
                MessageBoxIcon.Error);
        }

        private void ShowFatal(string message)
        {
            MessageBox.Show(this, message, "Servia", MessageBoxButtons.OK, MessageBoxIcon.Error);
            Close();
        }

        protected override bool ProcessCmdKey(ref Message msg, Keys keyData)
        {
            if (keyData == Keys.F5)
            {
                if (_webView.CoreWebView2 != null) _webView.CoreWebView2.Reload();
                return true;
            }
            if (keyData == Keys.F11)
            {
                ToggleFullscreen();
                return true;
            }
            return base.ProcessCmdKey(ref msg, keyData);
        }

        private void ToggleFullscreen()
        {
            _fullscreen = !_fullscreen;
            if (_fullscreen)
            {
                _restoreBounds = Bounds;
                _restoreBorderStyle = FormBorderStyle;
                FormBorderStyle = FormBorderStyle.None;
                WindowState = FormWindowState.Maximized;
            }
            else
            {
                WindowState = FormWindowState.Normal;
                FormBorderStyle = _restoreBorderStyle;
                Bounds = _restoreBounds;
            }
        }

        private string BoundsFile
        {
            get { return Path.Combine(_stateDir, "window.txt"); }
        }

        private void RestoreWindowBounds()
        {
            try
            {
                if (!File.Exists(BoundsFile)) return;
                string[] parts = File.ReadAllText(BoundsFile).Split(',');
                if (parts.Length != 4) return;
                int x, y, w, h;
                if (!int.TryParse(parts[0], out x) || !int.TryParse(parts[1], out y) ||
                    !int.TryParse(parts[2], out w) || !int.TryParse(parts[3], out h))
                {
                    return;
                }
                Rectangle screen = SystemInformation.VirtualScreen;
                w = Math.Max(MinimumSize.Width, Math.Min(w, screen.Width));
                h = Math.Max(MinimumSize.Height, Math.Min(h, screen.Height));
                x = Math.Max(screen.Left, Math.Min(x, screen.Right - w));
                y = Math.Max(screen.Top, Math.Min(y, screen.Bottom - h));
                StartPosition = FormStartPosition.Manual;
                Bounds = new Rectangle(x, y, w, h);
            }
            catch
            {
                // Fall back to the default centered size.
            }
        }

        private void SaveWindowBounds()
        {
            if (WindowState != FormWindowState.Normal || _fullscreen) return;
            Directory.CreateDirectory(_stateDir);
            File.WriteAllText(
                BoundsFile,
                Bounds.X + "," + Bounds.Y + "," + Bounds.Width + "," + Bounds.Height);
        }
    }

    /// <summary>
    /// Minimal static-file HTTP server bound to 127.0.0.1. Flutter's web loader
    /// needs real HTTP (not file://) for WebAssembly, workers and service workers.
    /// </summary>
    internal sealed class WebServer
    {
        private readonly string _root;
        private readonly int _preferredPort;
        private TcpListener _listener;
        private volatile bool _running;

        public int Port { get; private set; }

        public string Url
        {
            get { return "http://127.0.0.1:" + Port + "/"; }
        }

        public WebServer(string root, int preferredPort)
        {
            _root = Path.GetFullPath(root);
            _preferredPort = preferredPort;
        }

        public void Start()
        {
            Exception last = null;
            for (int p = _preferredPort; p < _preferredPort + 30; p++)
            {
                try
                {
                    var listener = new TcpListener(IPAddress.Loopback, p);
                    listener.Start(64);
                    _listener = listener;
                    Port = p;
                    break;
                }
                catch (Exception ex)
                {
                    last = ex;
                }
            }
            if (_listener == null)
            {
                throw new InvalidOperationException(
                    "No free local port was found for the Servia asset server.", last);
            }
            _running = true;
            var thread = new Thread(AcceptLoop);
            thread.IsBackground = true;
            thread.Start();
        }

        public void Stop()
        {
            _running = false;
            try
            {
                if (_listener != null) _listener.Stop();
            }
            catch
            {
            }
        }

        private void AcceptLoop()
        {
            while (_running)
            {
                try
                {
                    TcpClient client = _listener.AcceptTcpClient();
                    ThreadPool.QueueUserWorkItem(HandleClient, client);
                }
                catch
                {
                    if (!_running) break;
                }
            }
        }

        private void HandleClient(object state)
        {
            var client = (TcpClient)state;
            try
            {
                using (client)
                {
                    client.ReceiveTimeout = 10000;
                    client.SendTimeout = 15000;
                    using (NetworkStream stream = client.GetStream())
                    {
                        byte[] requestHead = ReadHeaders(stream);
                        if (requestHead == null) return;

                        string text = Encoding.ASCII.GetString(requestHead);
                        string[] lines = text.Split(new[] { "\r\n" }, StringSplitOptions.None);
                        if (lines.Length == 0) return;
                        string[] parts = lines[0].Split(' ');
                        if (parts.Length < 2) return;

                        string method = parts[0];
                        string target = parts[1];
                        bool head = method == "HEAD";
                        if (method != "GET" && !head)
                        {
                            Send(stream, 405, "Method Not Allowed", "text/plain; charset=utf-8",
                                Encoding.UTF8.GetBytes("Method Not Allowed"), false);
                            return;
                        }

                        string rawPath = target;
                        int cut = rawPath.IndexOfAny(new[] { '?', '#' });
                        if (cut >= 0) rawPath = rawPath.Substring(0, cut);
                        string decoded;
                        try
                        {
                            decoded = Uri.UnescapeDataString(rawPath);
                        }
                        catch
                        {
                            decoded = rawPath;
                        }

                        if (string.IsNullOrEmpty(decoded) || decoded == "/") decoded = "/index.html";
                        if (decoded.EndsWith("/")) decoded += "index.html";

                        string relative = decoded.TrimStart('/')
                            .Replace('/', Path.DirectorySeparatorChar);
                        string full = Path.GetFullPath(Path.Combine(_root, relative));
                        string rootPrefix = _root.EndsWith(Path.DirectorySeparatorChar.ToString())
                            ? _root
                            : _root + Path.DirectorySeparatorChar;
                        if (!full.StartsWith(rootPrefix, StringComparison.OrdinalIgnoreCase))
                        {
                            Send(stream, 403, "Forbidden", "text/plain; charset=utf-8",
                                Encoding.UTF8.GetBytes("Forbidden"), head);
                            return;
                        }

                        if (Directory.Exists(full)) full = Path.Combine(full, "index.html");
                        if (!File.Exists(full))
                        {
                            // SPA fallback: unknown extension-less routes return index.html.
                            if (Path.GetExtension(full).Length == 0)
                            {
                                full = Path.Combine(_root, "index.html");
                            }
                            else
                            {
                                Send(stream, 404, "Not Found", "text/plain; charset=utf-8",
                                    Encoding.UTF8.GetBytes("Not found"), head);
                                return;
                            }
                        }

                        byte[] body;
                        try
                        {
                            body = File.ReadAllBytes(full);
                        }
                        catch
                        {
                            Send(stream, 500, "Internal Server Error", "text/plain; charset=utf-8",
                                Encoding.UTF8.GetBytes("Read error"), head);
                            return;
                        }

                        Send(stream, 200, "OK", MimeFor(full), body, head);
                    }
                }
            }
            catch
            {
                // Client disconnected or timed out; nothing to do.
            }
        }

        private static byte[] ReadHeaders(NetworkStream stream)
        {
            var buffer = new byte[8192];
            using (var collected = new MemoryStream())
            {
                while (collected.Length < 65536)
                {
                    int read;
                    try
                    {
                        read = stream.Read(buffer, 0, buffer.Length);
                    }
                    catch
                    {
                        return null;
                    }
                    if (read <= 0) return null;
                    collected.Write(buffer, 0, read);

                    byte[] data = collected.ToArray();
                    int end = IndexOfHeaderEnd(data);
                    if (end >= 0)
                    {
                        var head = new byte[end];
                        Array.Copy(data, head, end);
                        return head;
                    }
                }
            }
            return null;
        }

        private static int IndexOfHeaderEnd(byte[] data)
        {
            for (int i = 0; i + 3 < data.Length; i++)
            {
                if (data[i] == 13 && data[i + 1] == 10 && data[i + 2] == 13 && data[i + 3] == 10)
                {
                    return i;
                }
            }
            return -1;
        }

        private static void Send(Stream stream, int status, string reason, string mime, byte[] body, bool head)
        {
            string headerText =
                "HTTP/1.1 " + status + " " + reason + "\r\n" +
                "Content-Type: " + mime + "\r\n" +
                "Content-Length: " + body.Length + "\r\n" +
                "Cache-Control: no-cache\r\n" +
                "X-Content-Type-Options: nosniff\r\n" +
                "Connection: close\r\n\r\n";
            byte[] headerBytes = Encoding.ASCII.GetBytes(headerText);
            try
            {
                stream.Write(headerBytes, 0, headerBytes.Length);
                if (!head && body.Length > 0) stream.Write(body, 0, body.Length);
                stream.Flush();
            }
            catch
            {
            }
        }

        private static string MimeFor(string file)
        {
            switch (Path.GetExtension(file).ToLowerInvariant())
            {
                case ".html":
                case ".htm": return "text/html; charset=utf-8";
                case ".js":
                case ".mjs": return "text/javascript; charset=utf-8";
                case ".json": return "application/json; charset=utf-8";
                case ".wasm": return "application/wasm";
                case ".css": return "text/css; charset=utf-8";
                case ".png": return "image/png";
                case ".jpg":
                case ".jpeg": return "image/jpeg";
                case ".webp": return "image/webp";
                case ".svg": return "image/svg+xml";
                case ".ico": return "image/x-icon";
                case ".ttf": return "font/ttf";
                case ".otf": return "font/otf";
                case ".woff": return "font/woff";
                case ".woff2": return "font/woff2";
                case ".txt":
                case ".map": return "text/plain; charset=utf-8";
                case ".mp4": return "video/mp4";
                case ".mp3": return "audio/mpeg";
                default: return "application/octet-stream";
            }
        }
    }
}
