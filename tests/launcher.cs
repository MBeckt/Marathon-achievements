// SPDX-License-Identifier: GPL-3.0-or-later
// Compile separately in the unpacked folder. Never starts Steam or the game.
using System;
using System.Diagnostics;
using System.IO;
using System.Security.Cryptography;
using System.Windows.Forms;

namespace MarathonGoals {
    internal static class TestLauncher {
        static int tests;
        static string Digest(string file) {
            using (var sha=SHA256.Create())
            using (var stream=File.OpenRead(file)) return Convert.ToBase64String(sha.ComputeHash(stream));
        }
        static void Check(bool test,string name) {
            if (!test) throw new Exception(name);
            Console.WriteLine("PASS "+name);
            ++tests;
        }
        [STAThread] static int Main(string[] args) {
            Application.EnableVisualStyles();
            string game=Path.GetFullPath(args[0]);
            string scratch=Path.GetFullPath(args[1]);
            string launcher=Path.Combine(game,Start.Stock);
            Start.Verify();
            Check(File.Exists(Start.Engine),"engine and portable plug-in found");
            Check(Start.CheckLauncher(launcher)==launcher,"installed launcher recognized");
            bool refused=false;
            try { Start.CheckLauncher(Start.Engine); } catch(InvalidOperationException){ refused=true; }
            Check(refused,"unrelated launcher rejected");
            Check(Start.Quoted("a\"b")=="\"a\\\"b\"","embedded quotes");
            Check(Start.Quoted("a\\")=="\"a\\\\\"","trailing slash");
            Check(Start.Option==Start.Quoted(Application.ExecutablePath)+" %command%","Steam option is relocatable");
            ProcessStartInfo direct=Start.Configure(game,new string[]{"-w","file with spaces"});
            Check(direct.FileName==Start.Engine && !direct.UseShellExecute,"no command shell");
            Check(direct.Arguments=="\"-w\" \"file with spaces\" "+Start.Quoted(game),"argument order");
            Check(!direct.EnvironmentVariables.ContainsKey("BA_OFFICIAL_LAUNCH"),"offline launch is offline");
            Check(direct.EnvironmentVariables["MA_PLUGIN_PATH"]==Start.Plugins,"private plug-in directory");
            string temp=null;
            string library=Path.Combine(game,"steam_api64.dll");
            string source=Digest(launcher), dll=Digest(library);
            direct.EnvironmentVariables["SteamAppId"]=Edition.FromLauncher(launcher).App;
            using (var session=new SteamSession()) {
                session.Prepare(direct,launcher);
                temp=direct.WorkingDirectory;
                Check(Directory.Exists(temp) && !temp.StartsWith(game,StringComparison.OrdinalIgnoreCase),"isolated session");
                Check(Digest(direct.FileName)==source,"launcher copied intact");
                Check(Digest(Path.Combine(temp,"steam_api64.dll"))==dll,"player library copied intact");
                Check(Digest(Path.Combine(temp,"Classic Marathon - Marathon Achievements.exe"))==Digest(Start.Engine),"separate engine");
                Check(Directory.GetFiles(temp).Length==3,"only three session files");
                Check(direct.EnvironmentVariables["BA_OFFICIAL_LAUNCH"]=="1","installed launcher route");
            }
            Check(!Directory.Exists(temp),"private files cleaned up");
            Check(Digest(launcher)==source && Digest(library)==dll,"installed files intact");
            using (Form menu=new Front()) {
                int buttons=0;
                foreach(Control c in menu.Controls) {
                    if(c is Button) ++buttons;
                    if(c.Right>menu.ClientRectangle.Width || c.Bottom>menu.ClientRectangle.Height)
                        throw new Exception("Launcher layout exceeds client area");
                }
                Check(buttons>=2 && buttons<=5 && menu.AcceptButton!=null,"launch actions fit installed games");
            }
            foreach (var title in Edition.All) {
                string folder=Path.Combine(scratch,Guid.NewGuid().ToString("N"));
                Directory.CreateDirectory(folder);
                // Empty sentinels only. No child process is ever created.
                string[] names={Start.Stock,title.Engine,title.Map,title.Shapes};
                foreach (var name in names) File.WriteAllText(Path.Combine(folder,name),"");
                string input=Path.Combine(folder,Start.Stock);
                Check(Edition.FromLauncher(input)==title,"sibling "+title.App);
                Check(Edition.FromFlag(title.Flag)==title,"flag "+title.Flag);
                Check(title.Matches(title.App) && !title.Matches(null),"direct launch "+title.Folder);
                foreach (var wrong in Edition.All) {
                    if (wrong==title) continue;
                    bool rejected=false;
                    try { title.Matches(wrong.App); } catch(InvalidOperationException) { rejected=true; }
                    Check(rejected,"cross-game route denied");
                    string extra=Path.Combine(folder,wrong.Engine);
                    File.WriteAllText(extra,"");
                    rejected=false;
                    try { Edition.FromLauncher(input); } catch(InvalidOperationException) { rejected=true; }
                    Check(rejected,"ambiguous install rejected");
                    File.Delete(extra);
                }
                foreach (var name in names) File.Delete(Path.Combine(folder,name));
                Directory.Delete(folder,false);
            }
            Console.WriteLine("DONE "+tests);
            return 0;
        }
    }
}
