// SPDX-License-Identifier: GPL-3.0-or-later
// No user-specific paths or Steam settings changes.
using System;
using System.Collections.Generic;
using System.Diagnostics;
using System.IO;
using System.Text;

namespace MarathonGoals {
    // All three Steam launches use the same parent filename. Check the actual
    // engine beside it and match the selection against Steam's app context.
    internal sealed class Edition {
        internal readonly string App, Folder, Flag, Map, Shapes;
        internal Edition(string app, string folder, string flag, bool first) {
            App=app; Folder=folder; Flag=flag;
            Map=first ? "Map.scen" : "Map.sceA";
            Shapes=first ? "Shapes.shps" : "Shapes.shpA";
        }
        internal static readonly Edition[] All={
            new Edition("2398450","Classic Marathon","--classic",true),
            new Edition("2398490","Classic Marathon 2","--durandal",false),
            new Edition("2398520","Classic Marathon Infinity","--infinity",false)
        };
        internal string Engine { get { return Folder+" Steam.exe"; } }
        internal static Edition FromFlag(string flag) {
            foreach(var game in All) if (game.Flag==flag) return game;
            return null;
        }
        internal static Edition FromLauncher(string input) {
            string path=Path.GetFullPath(input);
            if (!String.Equals(Path.GetFileName(path),Start.Stock,StringComparison.OrdinalIgnoreCase) || !File.Exists(path))
                throw new InvalidOperationException("Use the copied Steam launch option or choose a scenario folder.");
            var dir=Path.GetDirectoryName(path);
            Edition result=null;
            foreach(var game in All) {
                if (!File.Exists(Path.Combine(dir,game.Engine))) continue;
                if (result!=null) throw new InvalidOperationException("Two games share this directory. Use separate Steam installs.");
                result=game;
            }
            if (result==null || !File.Exists(Path.Combine(dir,result.Map)) || !File.Exists(Path.Combine(dir,result.Shapes)))
                throw new InvalidOperationException("The game files are incomplete. Verify this game in Steam.");
            return result;
        }
        internal bool Matches(string id) {
            if (String.IsNullOrEmpty(id)) return false;
            if (App!=id) throw new InvalidOperationException("Steam launched a different game. Copy the same option into each game's own Properties.");
            return true;
        }
    }

    internal static partial class Start {
        internal const string Stock = "Classic Marathon Launcher.exe";
        // CommandLineToArgvW-compatible quoting, including final backslashes.
        internal static string Quoted(string value) {
            var s = new StringBuilder("\"");
            int n = 0;
            foreach (char c in value) {
                if (c == '\\') { ++n; continue; }
                s.Append('\\', c == '"' ? n*2+1 : n).Append(c);
                n = 0;
            }
            return s.Append('\\', n*2).Append('"').ToString();
        }

        internal static string CheckLauncher(string input) {
            string exe=Path.GetFullPath(input);
            Edition.FromLauncher(exe);
            return exe;
        }
    }

    // Classic Marathon's own launcher looks for a sibling Classic Marathon*.exe.
    // A private per-launch directory keeps the Steam installation, the plug-in
    // and any concurrent launches completely separate. No Steam files ship.
    internal sealed class SteamSession : IDisposable {
        string directory;
        readonly List<string> created=new List<string>();
        string Copy(string source, string name) {
            string dest=Path.Combine(directory,name);
            File.Copy(source,dest,false);
            created.Add(dest);
            // The game library may itself be read-only. Clear the attribute
            // only on our private copies so cleanup can always remove them.
            var flags=File.GetAttributes(dest);
            if ((flags&FileAttributes.ReadOnly)!=0) File.SetAttributes(dest,flags&~FileAttributes.ReadOnly);
            return dest;
        }
        internal void Prepare(ProcessStartInfo info,string original) {
            if (directory!=null || info.UseShellExecute || info.FileName!=Start.Engine)
                throw new InvalidOperationException("Expected one game launch.");
            string launcher=Path.GetFullPath(original);
            Edition game=Edition.FromLauncher(launcher);
            if (!game.Matches(info.EnvironmentVariables["SteamAppId"]))
                throw new InvalidOperationException("Start this game through Steam to connect its achievements.");
            string dll=Path.Combine(Path.GetDirectoryName(launcher),"steam_api64.dll");
            if (!File.Exists(dll)) throw new FileNotFoundException("Verify this game in Steam. Its Steam library is missing.");
            string parent=Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.LocalApplicationData),
                                       Start.Product, "Sessions");
            directory=Path.Combine(parent,Guid.NewGuid().ToString("N"));
            Directory.CreateDirectory(directory);
            if ((File.GetAttributes(directory)&FileAttributes.ReparsePoint)!=0 || Directory.GetFileSystemEntries(directory).Length!=0)
                throw new IOException("Could not create a private Marathon session.");
            string exe=Copy(launcher,Start.Stock);
            Copy(dll,"steam_api64.dll");
            Copy(Start.Engine,"Classic Marathon - "+Start.Product+".exe");
            info.FileName=exe;
            info.WorkingDirectory=directory;
            info.EnvironmentVariables["MA_STEAM_GAME"]=game.App;
            info.EnvironmentVariables["BA_OFFICIAL_LAUNCH"]="1";
        }
        public void Dispose() {
            if (directory==null) return;
            // The Windows parent may exit just ahead of its child's final
            // process teardown. Retry locked files, never recurse or glob.
            for (int i=0;i<30;++i) {
                try {
                    foreach (string file in created) File.Delete(file);
                    Directory.Delete(directory,false);
                    directory=null;
                    return;
                } catch (IOException) { }
                  catch (UnauthorizedAccessException) { }
                System.Threading.Thread.Sleep(50);
            }
        }
    }
}
