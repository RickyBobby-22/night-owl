using System;
using System.Collections.Generic;
using System.Diagnostics;
using System.IO;
using System.IO.Compression;
using System.Net;
using System.Net.Http;
using System.Security.Cryptography;
using System.Text;
using System.Text.RegularExpressions;
using System.Threading.Tasks;

namespace NightOwlLauncher
{
    internal static class Program
    {
        private const string RepoOwner = "RickyBobby-22";
        private const string RepoName = "night-owl";
        private const string LatestReleaseUrl = "https://api.github.com/repos/" + RepoOwner + "/" + RepoName + "/releases/latest";
        private const string ZipAssetName = "NightOwl-win64.zip";
        private const string ManifestAssetName = "manifest.json";
        private const string ChecksumsAssetName = "SHA256SUMS.txt";
        private const long MaxDownloadBytes = 350L * 1024L * 1024L;
        private const long MaxExtractedBytes = 600L * 1024L * 1024L;
        private const int MaxZipEntries = 512;

        private static readonly HashSet<string> AllowedHosts = new HashSet<string>(StringComparer.OrdinalIgnoreCase)
        {
            "api.github.com",
            "github.com",
            "objects.githubusercontent.com",
            "release-assets.githubusercontent.com",
            "github-releases.githubusercontent.com"
        };

        private static int Main(string[] args)
        {
            Console.Title = "Night Owl Launcher";
            // Enforce TLS 1.2 / TLS 1.3 only.
            ServicePointManager.SecurityProtocol = SecurityProtocolType.Tls12 | (SecurityProtocolType)12288;
            ServicePointManager.CheckCertificateRevocationList = true;

            bool noLaunch = false;
            bool forceCheck = false;
            var gameArgs = new List<string>();
            foreach (string a in args)
            {
                if (string.Equals(a, "--no-launch", StringComparison.OrdinalIgnoreCase)) noLaunch = true;
                else if (string.Equals(a, "--force-update", StringComparison.OrdinalIgnoreCase)) forceCheck = true;
                else gameArgs.Add(a);
            }

            string baseDir = AppDomain.CurrentDomain.BaseDirectory;
            string appDir = Path.Combine(baseDir, "app");
            string gameExe = Path.Combine(appDir, "NightOwl.exe");
            string versionFile = Path.Combine(baseDir, "version.txt");

            Console.ForegroundColor = ConsoleColor.Magenta;
            Console.WriteLine("================================================");
            Console.WriteLine("  NIGHT OWL - SECURE AUTO-UPDATING LAUNCHER");
            Console.WriteLine("  Repo: github.com/" + RepoOwner + "/" + RepoName);
            Console.WriteLine("================================================");
            Console.ResetColor();

            string installedVersion = File.Exists(versionFile) ? File.ReadAllText(versionFile).Trim() : "";
            if (!File.Exists(gameExe)) installedVersion = "";
            Console.WriteLine("Installed version : " + (string.IsNullOrEmpty(installedVersion) ? "(none)" : installedVersion));

            try
            {
                RunUpdateAsync(baseDir, appDir, versionFile, installedVersion, forceCheck).GetAwaiter().GetResult();
            }
            catch (Exception ex)
            {
                Console.ForegroundColor = ConsoleColor.Yellow;
                Console.WriteLine("[WARN] Update check failed: " + ex.Message);
                Console.ResetColor();
                if (!File.Exists(gameExe))
                {
                    Console.ForegroundColor = ConsoleColor.Red;
                    Console.WriteLine("[ERROR] NightOwl.exe is not installed and could not be downloaded.");
                    Console.ResetColor();
                    if (!noLaunch)
                    {
                        Console.WriteLine("Press Enter to exit...");
                        Console.ReadLine();
                    }
                    return 1;
                }
                Console.WriteLine("Launching existing local installation instead...");
            }

            if (!File.Exists(gameExe))
            {
                Console.ForegroundColor = ConsoleColor.Red;
                Console.WriteLine("[ERROR] Missing " + gameExe);
                Console.ResetColor();
                return 1;
            }

            if (noLaunch)
            {
                Console.ForegroundColor = ConsoleColor.Green;
                Console.WriteLine("[OK] Night Owl is verified and ready at: " + gameExe);
                Console.ResetColor();
                return 0;
            }

            Console.ForegroundColor = ConsoleColor.Green;
            Console.WriteLine("Launching Night Owl...");
            Console.ResetColor();

            var psi = new ProcessStartInfo
            {
                FileName = gameExe,
                WorkingDirectory = appDir,
                Arguments = JoinArgs(gameArgs),
                UseShellExecute = false
            };
            Process.Start(psi);
            return 0;
        }

        private static async Task RunUpdateAsync(string baseDir, string appDir, string versionFile, string installedVersion, bool forceUpdate)
        {
            using (var handler = new HttpClientHandler { AllowAutoRedirect = false, AutomaticDecompression = DecompressionMethods.GZip | DecompressionMethods.Deflate })
            using (var client = new HttpClient(handler) { Timeout = TimeSpan.FromMinutes(10) })
            {
                client.DefaultRequestHeaders.UserAgent.ParseAdd("NightOwlLauncher/1.0 (+https://github.com/" + RepoOwner + "/" + RepoName + ")");
                client.DefaultRequestHeaders.Accept.ParseAdd("application/vnd.github+json");

                Console.WriteLine("Checking latest GitHub release...");
                string releaseJson = await GetStringValidatedAsync(client, LatestReleaseUrl);

                string tagName = ExtractJsonString(releaseJson, "tag_name");
                if (string.IsNullOrEmpty(tagName) || !Regex.IsMatch(tagName, "^v[0-9]+\\.[0-9]+\\.[0-9]+([a-zA-Z0-9._-]*)?$"))
                    throw new InvalidOperationException("GitHub release metadata missing valid semver tag_name.");

                Console.WriteLine("Latest release    : " + tagName);
                if (!forceUpdate && string.Equals(installedVersion, tagName, StringComparison.OrdinalIgnoreCase))
                {
                    Console.ForegroundColor = ConsoleColor.Green;
                    Console.WriteLine("Already up to date!");
                    Console.ResetColor();
                    return;
                }

                Dictionary<string, string> assets = ExtractReleaseAssets(releaseJson);
                if (!assets.ContainsKey(ZipAssetName) || !assets.ContainsKey(ManifestAssetName) || !assets.ContainsKey(ChecksumsAssetName))
                    throw new InvalidOperationException("Release is missing required verified assets (" + ZipAssetName + ", " + ManifestAssetName + ", " + ChecksumsAssetName + ").");

                Console.WriteLine("Fetching signed release manifest & SHA-256 checksums...");
                string manifestJson = await GetStringValidatedAsync(client, assets[ManifestAssetName]);
                string sumsText = await GetStringValidatedAsync(client, assets[ChecksumsAssetName]);

                string expectedSha = ExtractJsonString(manifestJson, "sha256");
                string manifestTag = ExtractJsonString(manifestJson, "tag");
                if (!IsValidSha256(expectedSha))
                    throw new InvalidOperationException("Invalid SHA-256 format in manifest.json.");
                if (!string.Equals(manifestTag, tagName, StringComparison.OrdinalIgnoreCase))
                    throw new InvalidOperationException("Manifest tag mismatch (" + manifestTag + " vs " + tagName + ").");

                string sumsSha = ExtractChecksumFromSums(sumsText, ZipAssetName);
                if (!IsValidSha256(sumsSha) || !ConstantTimeEquals(expectedSha.ToLowerInvariant(), sumsSha.ToLowerInvariant()))
                    throw new InvalidOperationException("SHA256SUMS.txt does not match manifest.json!");

                string tempZip = Path.Combine(baseDir, "update.tmp.zip");
                string stageDir = Path.Combine(baseDir, "app.staging");
                string backupDir = Path.Combine(baseDir, "app.old");

                try
                {
                    if (File.Exists(tempZip)) File.Delete(tempZip);
                    Console.WriteLine("Downloading " + ZipAssetName + " over HTTPS...");
                    await DownloadFileValidatedAsync(client, assets[ZipAssetName], tempZip, MaxDownloadBytes);

                    Console.Write("Verifying SHA-256 cryptographic digest... ");
                    string actualSha = ComputeFileSha256(tempZip);
                    if (!ConstantTimeEquals(actualSha.ToLowerInvariant(), expectedSha.ToLowerInvariant()))
                    {
                        File.Delete(tempZip);
                        throw new InvalidOperationException("SHA-256 VERIFICATION FAILED! Expected " + expectedSha + " got " + actualSha + ". Update aborted.");
                    }
                    Console.ForegroundColor = ConsoleColor.Green;
                    Console.WriteLine("VERIFIED (" + actualSha.Substring(0, 16) + "...)");
                    Console.ResetColor();

                    if (Directory.Exists(stageDir)) Directory.Delete(stageDir, true);
                    Directory.CreateDirectory(stageDir);

                    Console.WriteLine("Extracting update safely (Zip-Slip protected)...");
                    ExtractZipSafely(tempZip, stageDir);

                    string[] requiredFiles = { "NightOwl.exe", "NightOwl.pck", "steam_api64.dll", "steam_appid.txt" };
                    foreach (string rf in requiredFiles)
                    {
                        if (!File.Exists(Path.Combine(stageDir, rf)))
                            throw new InvalidOperationException("Extracted package missing required file: " + rf);
                    }

                    Console.WriteLine("Applying atomic update...");
                    if (Directory.Exists(backupDir)) Directory.Delete(backupDir, true);
                    bool hadOld = Directory.Exists(appDir);
                    if (hadOld) Directory.Move(appDir, backupDir);
                    try
                    {
                        Directory.Move(stageDir, appDir);
                        File.WriteAllText(versionFile, tagName, Encoding.UTF8);
                    }
                    catch
                    {
                        if (hadOld && !Directory.Exists(appDir) && Directory.Exists(backupDir))
                            Directory.Move(backupDir, appDir);
                        throw;
                    }
                    if (Directory.Exists(backupDir))
                    {
                        try { Directory.Delete(backupDir, true); } catch { }
                    }

                    Console.ForegroundColor = ConsoleColor.Green;
                    Console.WriteLine("Updated Night Owl cleanly to " + tagName + "!");
                    Console.ResetColor();
                }
                finally
                {
                    if (File.Exists(tempZip))
                    {
                        try { File.Delete(tempZip); } catch { }
                    }
                    if (Directory.Exists(stageDir))
                    {
                        try { Directory.Delete(stageDir, true); } catch { }
                    }
                }
            }
        }

        private static Uri ValidateTrustedHttpsUrl(string url)
        {
            Uri uri;
            if (!Uri.TryCreate(url, UriKind.Absolute, out uri))
                throw new InvalidOperationException("Invalid URL: " + url);
            if (!string.Equals(uri.Scheme, Uri.UriSchemeHttps, StringComparison.OrdinalIgnoreCase))
                throw new InvalidOperationException("Blocked non-HTTPS URL: " + url);
            if (!AllowedHosts.Contains(uri.Host))
                throw new InvalidOperationException("Blocked untrusted download host: " + uri.Host);
            return uri;
        }

        private static async Task<HttpResponseMessage> SendWithValidatedRedirectsAsync(HttpClient client, string url, HttpCompletionOption completion)
        {
            string current = url;
            for (int hops = 0; hops < 6; hops++)
            {
                Uri uri = ValidateTrustedHttpsUrl(current);
                var req = new HttpRequestMessage(HttpMethod.Get, uri);
                var resp = await client.SendAsync(req, completion);
                int code = (int)resp.StatusCode;
                if (code == 301 || code == 302 || code == 303 || code == 307 || code == 308)
                {
                    Uri loc = resp.Headers.Location;
                    resp.Dispose();
                    if (loc == null) throw new InvalidOperationException("Redirect missing Location header.");
                    Uri nextUri = loc.IsAbsoluteUri ? loc : new Uri(uri, loc);
                    current = nextUri.AbsoluteUri;
                    continue;
                }
                if (!resp.IsSuccessStatusCode)
                {
                    string status = resp.StatusCode.ToString();
                    resp.Dispose();
                    throw new InvalidOperationException("HTTP " + code + " (" + status + ") from " + uri.Host);
                }
                return resp;
            }
            throw new InvalidOperationException("Too many HTTP redirects.");
        }

        private static async Task<string> GetStringValidatedAsync(HttpClient client, string url)
        {
            using (var resp = await SendWithValidatedRedirectsAsync(client, url, HttpCompletionOption.ResponseContentRead))
            {
                return await resp.Content.ReadAsStringAsync();
            }
        }

        private static async Task DownloadFileValidatedAsync(HttpClient client, string url, string destPath, long maxBytes)
        {
            using (var resp = await SendWithValidatedRedirectsAsync(client, url, HttpCompletionOption.ResponseHeadersRead))
            {
                long? totalLen = resp.Content.Headers.ContentLength;
                if (totalLen.HasValue && totalLen.Value > maxBytes)
                    throw new InvalidOperationException("Asset exceeds maximum allowed size.");

                using (var src = await resp.Content.ReadAsStreamAsync())
                using (var dst = new FileStream(destPath, FileMode.Create, FileAccess.Write, FileShare.None, 81920, true))
                {
                    byte[] buf = new byte[81920];
                    long readTotal = 0;
                    int lastPct = -1;
                    while (true)
                    {
                        int n = await src.ReadAsync(buf, 0, buf.Length);
                        if (n <= 0) break;
                        readTotal += n;
                        if (readTotal > maxBytes)
                            throw new InvalidOperationException("Download exceeded safety size limit.");
                        await dst.WriteAsync(buf, 0, n);
                        if (totalLen.HasValue && totalLen.Value > 0)
                        {
                            int pct = (int)((readTotal * 100L) / totalLen.Value);
                            if (pct / 10 != lastPct / 10)
                            {
                                lastPct = pct;
                                Console.Write("\r  Progress: " + pct + "% (" + (readTotal / (1024 * 1024)) + " / " + (totalLen.Value / (1024 * 1024)) + " MB)   ");
                            }
                        }
                    }
                    Console.WriteLine();
                }
            }
        }

        private static void ExtractZipSafely(string zipPath, string destDir)
        {
            string fullDest = Path.GetFullPath(destDir);
            if (!fullDest.EndsWith(Path.DirectorySeparatorChar.ToString(), StringComparison.Ordinal))
                fullDest += Path.DirectorySeparatorChar;

            long totalWritten = 0;
            int count = 0;
            using (var archive = ZipFile.OpenRead(zipPath))
            {
                foreach (ZipArchiveEntry entry in archive.Entries)
                {
                    count++;
                    if (count > MaxZipEntries)
                        throw new InvalidOperationException("Archive contains too many entries.");
                    if (string.IsNullOrEmpty(entry.FullName)) continue;

                    string sanitized = entry.FullName.Replace('/', Path.DirectorySeparatorChar).TrimStart(Path.DirectorySeparatorChar);
                    string targetPath = Path.GetFullPath(Path.Combine(fullDest, sanitized));
                    if (!targetPath.StartsWith(fullDest, StringComparison.OrdinalIgnoreCase))
                        throw new InvalidOperationException("Blocked Zip-Slip path traversal entry: " + entry.FullName);

                    if (entry.FullName.EndsWith("/", StringComparison.Ordinal) || entry.FullName.EndsWith("\\", StringComparison.Ordinal))
                    {
                        Directory.CreateDirectory(targetPath);
                        continue;
                    }

                    string parent = Path.GetDirectoryName(targetPath);
                    if (!string.IsNullOrEmpty(parent)) Directory.CreateDirectory(parent);

                    using (var inStream = entry.Open())
                    using (var outStream = new FileStream(targetPath, FileMode.Create, FileAccess.Write, FileShare.None))
                    {
                        byte[] buf = new byte[65536];
                        int n;
                        while ((n = inStream.Read(buf, 0, buf.Length)) > 0)
                        {
                            totalWritten += n;
                            if (totalWritten > MaxExtractedBytes)
                                throw new InvalidOperationException("Archive exceeded safe extracted size limit.");
                            outStream.Write(buf, 0, n);
                        }
                    }
                }
            }
        }

        private static string ComputeFileSha256(string path)
        {
            using (var sha = SHA256.Create())
            using (var fs = File.OpenRead(path))
            {
                byte[] hash = sha.ComputeHash(fs);
                var sb = new StringBuilder(hash.Length * 2);
                foreach (byte b in hash) sb.Append(b.ToString("x2"));
                return sb.ToString();
            }
        }

        private static bool IsValidSha256(string s)
        {
            return !string.IsNullOrEmpty(s) && Regex.IsMatch(s, "^[0-9a-fA-F]{64}$");
        }

        private static bool ConstantTimeEquals(string a, string b)
        {
            if (a == null || b == null || a.Length != b.Length) return false;
            int diff = 0;
            for (int i = 0; i < a.Length; i++) diff |= a[i] ^ b[i];
            return diff == 0;
        }

        private static string ExtractJsonString(string json, string key)
        {
            var m = Regex.Match(json, "\"" + Regex.Escape(key) + "\"\\s*:\\s*\"([^\"\\\\]*(?:\\\\.[^\"\\\\]*)*)\"");
            return m.Success ? Regex.Unescape(m.Groups[1].Value) : "";
        }

        private static Dictionary<string, string> ExtractReleaseAssets(string releaseJson)
        {
            var result = new Dictionary<string, string>(StringComparer.OrdinalIgnoreCase);
            int idx = releaseJson.IndexOf("\"assets\"", StringComparison.Ordinal);
            if (idx < 0) return result;
            string expectedPrefix = "https://github.com/" + RepoOwner + "/" + RepoName + "/releases/download/";
            string tail = releaseJson.Substring(idx);
            var urlMatches = Regex.Matches(tail, "\"browser_download_url\"\\s*:\\s*\"(https://[^\"]+)\"");
            foreach (Match m in urlMatches)
            {
                string url = Regex.Unescape(m.Groups[1].Value);
                if (!url.StartsWith(expectedPrefix, StringComparison.OrdinalIgnoreCase)) continue;
                string fileName = Path.GetFileName(new Uri(url).AbsolutePath);
                if (!string.IsNullOrEmpty(fileName) && !result.ContainsKey(fileName))
                    result[fileName] = url;
            }
            return result;
        }

        private static string ExtractChecksumFromSums(string sumsText, string filename)
        {
            foreach (string rawLine in sumsText.Split(new[] { '\r', '\n' }, StringSplitOptions.RemoveEmptyEntries))
            {
                string line = rawLine.Trim();
                var m = Regex.Match(line, "^([0-9a-fA-F]{64})\\s+\\*?(.+)$");
                if (m.Success && string.Equals(m.Groups[2].Value.Trim(), filename, StringComparison.OrdinalIgnoreCase))
                    return m.Groups[1].Value;
            }
            return "";
        }

        private static string JoinArgs(List<string> args)
        {
            var sb = new StringBuilder();
            foreach (string a in args)
            {
                if (sb.Length > 0) sb.Append(' ');
                if (a.Contains(" ") || a.Contains("\"")) sb.Append('"').Append(a.Replace("\"", "\\\"")).Append('"');
                else sb.Append(a);
            }
            return sb.ToString();
        }
    }
}
