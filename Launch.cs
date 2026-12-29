// SPDX-License-Identifier: GPL-3.0-or-later
// Windows x64. Only uses the installed game when the player starts it.
using System;
using System.Collections.Generic;
using System.Diagnostics;
using System.Drawing;
using System.IO;
using System.IO.Compression;
using System.Reflection;
using System.Text.RegularExpressions;
using System.Windows.Forms;
using Microsoft.Win32;

[assembly: AssemblyTitle("Marathon Achievements")]
[assembly: AssemblyProduct("Marathon Achievements")]
[assembly: AssemblyVersion("2.0.0.0")]

namespace MarathonGoals {
    internal static partial class Start {
        internal const string Product = "Marathon Achievements";
        internal static string Root { get { return AppDomain.CurrentDomain.BaseDirectory; } }
        internal static string Engine { get { return Path.Combine(Root, "Engine", "Marathon Goals.exe"); } }
        internal static string Plugins { get { return Path.Combine(Root, "Plugins"); } }
        internal static string Option { get { return Quoted(Application.ExecutablePath) + " %command%"; } }

        internal static string FindGame(Edition game) {
            var libraries = new List<string>();
            string steam = Registry.GetValue(@"HKEY_CURRENT_USER\Software\Valve\Steam", "SteamPath", null) as string;
            if (String.IsNullOrEmpty(steam)) steam = Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.ProgramFilesX86), "Steam");
            libraries.Add(steam);
            string vdf = Path.Combine(steam, "steamapps", "libraryfolders.vdf");
            if (File.Exists(vdf)) {
                try {
                    foreach (var line in File.ReadAllLines(vdf)) {
                        var m = Regex.Match(line, @"^\s*""path""\s+""([^""]+)""", RegexOptions.IgnoreCase);
                        if (m.Success) libraries.Add(m.Groups[1].Value.Replace(@"\\", @"\"));
                    }
                } catch (IOException) { }
                  catch (UnauthorizedAccessException) { }
            }
            foreach (string library in libraries) {
                try {
                    string root=Path.Combine(library,"steamapps");
                    string manifest=Path.Combine(root,"appmanifest_"+game.App+".acf");
                    string name=game.Folder;
                    if (File.Exists(manifest)) {
                        foreach (var line in File.ReadAllLines(manifest)) {
                            var m=Regex.Match(line,@"^\s*""installdir""\s+""([^""]+)""",RegexOptions.IgnoreCase);
                            if (m.Success && Path.GetFileName(m.Groups[1].Value)==m.Groups[1].Value)
                                name=m.Groups[1].Value;
                        }
                    }
                    string launcher=Path.Combine(root,"common",name,Stock);
                    if (File.Exists(launcher) && Edition.FromLauncher(launcher)==game)
                        return Path.GetFullPath(launcher);
                } catch (IOException) { }
                  catch (UnauthorizedAccessException) { }
                  catch (InvalidOperationException) { }
                  catch (ArgumentException) { }
            }
            return null;
        }

        internal static void Verify() {
            if (!File.Exists(Engine)) throw new FileNotFoundException("Extract the whole archive first. The Engine folder is missing.");
            string plugin = Path.Combine(Plugins, Product+".zip");
            if (File.Exists(plugin)) {
                using (var zip = ZipFile.OpenRead(plugin)) {
                    var xml = zip.GetEntry(Product+"/Plugin.xml");
                    if (xml != null && xml.Length<=65536) {
                        using (var r = new StreamReader(xml.Open())) {
                            if (r.ReadToEnd().Contains("campaign_goals=\"trilogy-2\"")) return;
                        }
                    }
                }
            }
            throw new FileNotFoundException("Extract the whole archive. Keep Plugins\\Marathon Achievements.zip zipped.");
        }

        internal static ProcessStartInfo Configure(string folder, string[] extra) {
            folder = Path.GetFullPath(folder);
            if (!Directory.Exists(folder)) throw new DirectoryNotFoundException("Choose the folder containing the scenario's map and shapes.");
            var args = new List<string>();
            foreach (string a in extra) args.Add(Quoted(a));
            args.Add(Quoted(folder));
            var info = new ProcessStartInfo(Engine, String.Join(" ", args));
            info.WorkingDirectory = Path.GetDirectoryName(Engine);
            info.UseShellExecute = false;
            info.EnvironmentVariables["MA_PLUGIN_PATH"] = Plugins;
            info.EnvironmentVariables.Remove("BA_OFFICIAL_LAUNCH");
            info.EnvironmentVariables.Remove("MA_STEAM_GAME");
            return info;
        }

        internal static int Run(string[] args) {
            Verify();
            string folder, launcher=null;
            int first=1;
            if (args.Length==0) return 0;
            var choice=Edition.FromFlag(args[0]);
            if (choice!=null) {
                string found=FindGame(choice);
                if (found==null) throw new FileNotFoundException("Install "+choice.Folder+" in Steam or choose its folder.");
                folder=Path.GetDirectoryName(CheckLauncher(found));
            } else if (args[0]=="--scenario" && args.Length>=2) {
                folder=args[1];
                first=2;
            } else if (Directory.Exists(args[0])) {
                folder=args[0];
            } else {
                launcher=CheckLauncher(args[0]);
                folder=Path.GetDirectoryName(launcher);
            }
            var info = Configure(folder, new List<string>(args).GetRange(first, args.Length-first).ToArray());
            using (var session = new SteamSession()) {
                if (launcher!=null && Edition.FromLauncher(launcher).Matches(info.EnvironmentVariables["SteamAppId"]))
                    session.Prepare(info,launcher);
                using (var proc=Process.Start(info)) {
                    proc.WaitForExit();
                    return proc.ExitCode;
                }
            }
        }
        [STAThread] static int Main(string[] args) {
            Application.EnableVisualStyles();
            Application.SetCompatibleTextRenderingDefault(false);
            try {
                if (args.Length==0) {
                    Verify();
                    using (var menu = new Front()) {
                        if (menu.ShowDialog()!=DialogResult.OK) return 0;
                        args=menu.Selection;
                    }
                }
                return Run(args);
            } catch (Exception e) {
#if TEST_LAUNCHER
                Console.Error.WriteLine(e.ToString());
#else
                MessageBox.Show(e.Message + "\r\n\r\nClear the Launch Options line in Steam to return to the stock launcher.",
                    Product, MessageBoxButtons.OK, MessageBoxIcon.Error);
#endif
                return 1;
            }
        }
    }

    // Draw the small medal on an integer grid, with no scenario assets.
    internal sealed class Front : Form {
        internal string[] Selection;
        static readonly Color mint = Color.FromArgb(94,250,201);
        static readonly Color ink = Color.FromArgb(5,19,24);
        static readonly Color amber = Color.FromArgb(255,197,88);
        static readonly Color white = Color.FromArgb(221,239,232);
        static readonly Color edge = Color.FromArgb(38,83,78);
        readonly Label status;
        internal Front() {
            Text=Start.Product+"   /   2.0";
            Icon=Icon.ExtractAssociatedIcon(Application.ExecutablePath);
            BackColor=ink;
            AutoScaleDimensions=new SizeF(96,96);
            AutoScaleMode=AutoScaleMode.Dpi;
            StartPosition=FormStartPosition.CenterScreen;
            ClientSize=new Size(584,483);
            FormBorderStyle=FormBorderStyle.FixedDialog;
            MaximizeBox=false;
            Font=new Font("Consolas",10.5f);
            DoubleBuffered=true;
            LabelAt("MARATHON",86,20,mint,18);
            LabelAt("A C H I E V E M E N T S     /     T R I L O G Y     2.0",88,54,white,10.5f);
            LabelAt("01   STEAM    /    ONE OPTION FOR ALL THREE GAMES",26,104,amber,11);
            LabelAt("Paste it into each game's Properties > General > Launch Options.",26,131,white,10.1f);
            LabelAt("Play in Steam. Turn on tracking in Preferences > Achievements.",26,152,white,10.1f);
            var button=MakeButton("&Copy Steam launch option",26,186,532);
            status=LabelAt("Keep this folder in place. Steam selects the game for you.",26,239,mint,10);
            button.Click+=delegate {
                try { Clipboard.SetText(Start.Option); status.Text="Copied. Save your old launch option before replacing it."; }
                catch (System.Runtime.InteropServices.ExternalException) { status.Text="Clipboard busy. Please try again."; }
            };
            LabelAt("02   LOCAL    /    NO STEAM AWARDS",26,285,amber,11);
            LabelAt("Keep your solo mods. Open the goals menu in play with Ctrl+F8.",26,311,white,10.2f);
            string[] titles={"&1  Marathon","&2  Durandal","&3  Infinity"};
            for(int n=0;n<Edition.All.Length;++n) {
                Edition game=Edition.All[n];
                if (Start.FindGame(game)==null) {
                    var missing=LabelAt(titles[n].Replace("&","")+"\r\nNot installed",26+n*181,342,Color.FromArgb(149,175,174),10);
                    missing.AutoSize=false;
                    missing.TextAlign=ContentAlignment.MiddleCenter;
                    missing.BackColor=Color.FromArgb(13,36,41);
                    missing.Size=new Size(170,43);
                    continue;
                }
                var play=MakeButton(titles[n],26+n*181,342,170);
                play.Click+=delegate { SelectAndClose(new string[]{game.Flag}); };
            }
            MakeButton("Choose &scenario folder...",26,396,532).Click+=delegate {
                using (var f=new FolderBrowserDialog()) {
                    f.Description="Choose the complete Aleph One scenario folder containing its map and shapes.";
                    f.ShowNewFolderButton=false;
                    if (f.ShowDialog(this)==DialogResult.OK)
                        SelectAndClose(new string[]{"--scenario",f.SelectedPath});
                }
            };
            AcceptButton=button;
        }
        void SelectAndClose(string[] args) { Selection=args; DialogResult=DialogResult.OK; }
        Label LabelAt(string line,int x,int y,Color color,float size) {
            var l=new Label { Text=line, AutoSize=true, Left=x, Top=y, ForeColor=color, UseMnemonic=false,
                Font=new Font("Consolas",size, size>=11 ? FontStyle.Bold : FontStyle.Regular) };
            Controls.Add(l);
            return l;
        }
        Button MakeButton(string title,int x,int y,int w) {
            var b=new Button { Text=title, Left=x, Top=y, Width=w, Height=43, FlatStyle=FlatStyle.Flat,
                ForeColor=mint, BackColor=Color.FromArgb(10,47,49), UseVisualStyleBackColor=false };
            b.FlatAppearance.BorderColor=mint;
            b.FlatAppearance.MouseOverBackColor=Color.FromArgb(22,84,75);
            Controls.Add(b);
            return b;
        }
        protected override void OnPaint(PaintEventArgs e) {
            base.OnPaint(e);
            string[] badge={
                ".HHHH....HHHH.",".GHHH....HHHG.","..GHHH..HHHG..","...GHHHHHHG...","....GWWWWG....",
                "...WWYYYYWW...","..WWYYWWYYYG..","..WYYYWWYYYG..","..WYWWWWWWYG..","..WYYYWWYYYG..",
                "..GYYYWWYYYG..","...GYYYYYYG...","....GGGGGG...."
            };
            float scale=e.Graphics.DpiX/96f;
            int step=(int)Math.Round(4*scale);
            using (var green=new SolidBrush(mint))
            using (var yellow=new SolidBrush(amber))
            using (var light=new SolidBrush(white))
            using (var shadow=new SolidBrush(Color.FromArgb(181,111,41)))
            using (var rule=new Pen(edge,scale)) {
                for(int y=0;y<badge.Length;++y) for(int x=0;x<badge[y].Length;++x) {
                    char c=badge[y][x];
                    if(c=='.') continue;
                    e.Graphics.FillRectangle(c=='G'?shadow:c=='H'?green:c=='W'?light:yellow,
                        (int)(26*scale)+x*step,(int)(22*scale)+y*step,step,step);
                }
                foreach (int y in new int[]{89,269}) e.Graphics.DrawLine(rule,26*scale,y*scale,558*scale,y*scale);
            }
        }
    }
}
