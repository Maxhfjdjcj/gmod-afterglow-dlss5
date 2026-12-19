using System;
using System.IO;
using System.Windows;
using System.Windows.Controls;
using System.Windows.Media;
using System.Windows.Markup;
using System.Windows.Threading;
using System.Windows.Input;
using System.Reflection;
using System.Diagnostics;
using System.Threading;
using System.Text;
using System.Text.RegularExpressions;
using System.Globalization;
using Microsoft.Win32;

public class Afterglow {
    public Window win;
    string root, cache, prefs, game="", mode="", choice="RTX", log="", error="", step="";
    bool ru, busy, loading;
    int percent;
    DispatcherTimer timer;
    static readonly string[] files={"Install.ps1","Switch.ps1","GMod-Classic.cmd","GMod-RTX.cmd","profiles/Max-Base.conf","profiles/Max-FG2.conf","profiles/OptiScaler.example.ini"};
    T Get<T>(string id) where T:class {return (T)win.FindName(id);}
    Button B(string id){return Get<Button>(id);}
    TextBlock T(string id){return Get<TextBlock>(id);}
    string L(string a,string b){return ru?a:b;}
    Brush Color(string s){return (Brush)new BrushConverter().ConvertFromString(s);}
    bool Has(string path){return File.Exists(Path.Combine(game,path));}
    static Stream Resource(string name){return Assembly.GetExecutingAssembly().GetManifestResourceStream(name);}
    static bool Valid(string dir){return !String.IsNullOrWhiteSpace(dir) && File.Exists(Path.Combine(dir,"gmod_win64.exe")) && File.Exists(Path.Combine(dir,@"bin\win64\shaderapidx9.dll"));}
    string Detect(){
        if(File.Exists(prefs)){
            var a=File.ReadAllLines(prefs);
            if(a.Length>1) ru=a[1]=="ru";
            if(a.Length>0 && Valid(a[0])) return a[0];
        }
        string steam=Registry.GetValue(@"HKEY_CURRENT_USER\Software\Valve\Steam","SteamPath","") as string;
        if(!String.IsNullOrEmpty(steam)){
            string vdf=Path.Combine(steam,@"steamapps\libraryfolders.vdf");
            if(File.Exists(vdf)) foreach(var line in File.ReadLines(vdf)){
                var match=Regex.Match(line,"^\\s*\"path\"\\s+\"([^\"]+)\"");
                if(!match.Success) continue;
                string dir=Path.Combine(match.Groups[1].Value.Replace(@"\\",@"\"),@"steamapps\common\GarrysMod");
                if(Valid(dir))return dir;
            }
            var p=Path.Combine(steam,@"steamapps\common\GarrysMod");
            if(Valid(p))return p;
        }
        return "";
    }
    void Save(){try{File.WriteAllLines(prefs,new[]{game,ru?"ru":"en"});}catch(IOException){}}
    public Afterglow(){
        ru=CultureInfo.CurrentUICulture.TwoLetterISOLanguageName=="ru";
        var app=Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.LocalApplicationData),"GModAfterglow");
        Directory.CreateDirectory(app);
        cache=Path.Combine(app,"Downloads");
        prefs=Path.Combine(app,"preferences.txt");
        root=Path.Combine(Path.GetTempPath(),"Afterglow-"+Guid.NewGuid().ToString("N"));
        Directory.CreateDirectory(Path.Combine(root,"profiles"));
        foreach(var f in files) using(var input=Resource(f)) using(var output=File.Create(Path.Combine(root,f)))input.CopyTo(output);
        using(var stream=Resource("Main.xaml")) win=(Window)XamlReader.Load(stream);
        double scale=Math.Min(1,Math.Min(SystemParameters.WorkArea.Height/602,SystemParameters.WorkArea.Width/760));
        win.Width*=scale; win.Height*=scale;
        win.Closing+=(s,e)=>{if(busy){e.Cancel=true;MessageBox.Show(win,L("Дождись завершения операции.","Wait for the current operation to finish."),"Afterglow");}};
        win.Closed+=(s,e)=>Dispose();
        Get<FrameworkElement>("Hero").MouseLeftButtonDown+=(s,e)=>{if(e.LeftButton==MouseButtonState.Pressed)win.DragMove();};
        B("Min").Click+=(s,e)=>win.WindowState=WindowState.Minimized;
        B("Quit").Click+=(s,e)=>win.Close();
        B("Lang").Click+=(s,e)=>{ru=!ru; Labels(); Save();};
        B("Details").Click+=(s,e)=>MessageBox.Show(win,log.Length>0?log:L("Подробности появятся после проверки.","Run a check to see details."),"Afterglow");
        B("Classic").Click+=(s,e)=>{choice="Classic";Paint();};
        B("RTX").Click+=(s,e)=>{choice="RTX";Paint();};
        B("Action").Click+=(s,e)=>Act();
        B("Browse").Click+=(s,e)=>{
            using(var d=new System.Windows.Forms.FolderBrowserDialog()){
                d.Description=L("Выбери папку GarrysMod","Select your GarrysMod folder");
                d.ShowNewFolderButton=false;
                d.SelectedPath=game;
                if(d.ShowDialog()==System.Windows.Forms.DialogResult.OK) SetGame(d.SelectedPath);
            }
        };
        var box=Get<TextBox>("Folder");
        box.TextChanged+=(s,e)=>{if(!loading){mode="";error="";Paint();}};
        box.KeyDown+=(s,e)=>{if(e.Key==Key.Enter && !busy)SetGame(box.Text);};
        timer=new DispatcherTimer{Interval=TimeSpan.FromMilliseconds(300)};
        timer.Tick+=(s,e)=>Tick();
        Labels();
    }
    public void Start(){SetGame(Detect());}
    public void Dispose(){
        timer.Stop();
        try{foreach(string f in files)File.Delete(Path.Combine(root,f)); Directory.Delete(Path.Combine(root,"profiles"));Directory.Delete(root);}catch(IOException){}catch(UnauthorizedAccessException){}
    }
    void Labels(){
        B("Lang").Content=ru?"EN":"RU";
        B("Browse").Content=L("Обзор…","Browse…");
        T("FolderLabel").Text=L("ПАПКА ИГРЫ","GAME FOLDER");
        T("ModeLabel").Text=L("РЕЖИМ ГРАФИКИ","GRAPHICS MODE");
        T("ClassicText").Text=L("Обычная графика Source","Original Source graphics");
        T("RTXText").Text=L("Трассировка лучей и DLSS 5","Path tracing and DLSS 5");
        T("Note").Text=L("RTX 50  ·  Только одиночная игра  ·  Экспериментальная сборка","RTX 50  ·  Single-player only  ·  Experimental build");
        B("Details").Content=L("Журнал","Details");
        Paint();
    }
    void SetGame(string path){
        if(busy)return;
        loading=true;
        try{game=path.Trim().Trim('"'); if(game.Length>0)game=Path.GetFullPath(game).TrimEnd('\\');}
        catch(Exception){game="";}
        Get<TextBox>("Folder").Text=game; loading=false;
        error="";mode="";log="";choice="RTX";
        if(!Valid(game)){error=L("Выбери папку с gmod_win64.exe.","Choose the folder containing gmod_win64.exe.");Paint();return;}
        Save();
        if(Has(@"bin\win64\shaderapidx9_orig.dll")) Run("Status");
        else if(Has("winmm.dll")||Has("OptiScaler.dll")||Has(@"bin\win64\shaderapidx9.dll.remix-off")||Directory.Exists(Path.Combine(game,@"bin\win64\openremix"))){
            error=L("Обнаружена другая сборка. Файлы не изменены.","Existing graphics mod detected. No files changed.");log=error;Paint();
        }else{mode="Stock";log=L("Найдена папка GMod. Подпись рендера проверяется перед установкой.","Game folder found. The renderer signature is checked before installation.");Paint();}
    }
    void Progress(int n,string msg){
        percent=n;Get<Border>("Fill").Width=688*n/100.0;
        T("Pct").Text=n<0?"":n+"%";T("Info").Text=msg;
    }
    void Paint(){
        bool stock=mode=="Stock",ready=mode!="" && choice==(stock?"Classic":mode);
        T("State").Text=mode==""?"":L("Сейчас: ","Active: ")+(stock?"Classic":mode);
        foreach(var id in new[]{"Classic","RTX"}){
            bool on=id==choice;
            B(id).BorderBrush=Color(on?"#FFAC80":"#373B4B");
            B(id).Background=Color(on?"#33242B":"#1A1D29");
            T(id+"Mark").Text=on?"●":"○";
            T(id+"Mark").Foreground=Color(on?"#FFB085":"#8891A7");
        }
        B("Action").Content=busy?L("Подожди…","Working…"):mode==""?L("Проверить папку","Check folder"):ready?L("Запустить GMod","Play GMod"):stock?L("Установить RTX и DLSS 5","Install RTX and DLSS 5"):L("Переключить на ","Switch to ")+choice;
        foreach(var id in new[]{"Action","Browse","RTX","Classic","Lang","Details"})B(id).IsEnabled=!busy;
        Get<TextBox>("Folder").IsReadOnly=busy;
        if(busy)return;
        T("Info").Foreground=Color(error==""?"#E8E8F1":"#FFB58D");
        Progress(ready?100:0,error!=""?error:mode==""?L("Укажи папку игры.","Select a game folder."):ready?L("Готово к запуску через Steam","Ready to launch via Steam"):stock?L("Загрузка 1,83 ГБ  ·  SourcePT, OpenRemix и OptiScaler NR","1.83 GB download  ·  SourcePT, OpenRemix and OptiScaler NR"):L("Файлы уже на диске. Повторная загрузка не нужна.","Already installed. No download needed."));
        if(!ready || error!="") T("Pct").Text="";
    }
    void Act(){
        if(busy)return;
        if(mode==""){SetGame(Get<TextBox>("Folder").Text);return;}
        if(!Valid(game)){SetGame(game);return;}
        foreach(string name in new[]{"gmod_win64","gmod"})if(Process.GetProcessesByName(name).Length>0){
            MessageBox.Show(win,L("Сначала закрой Garry’s Mod.","Close Garry’s Mod first."),"Afterglow");return;
        }
        bool play=choice==(mode=="Stock"?"Classic":mode);
        if(play){
            if(mode=="Stock") Launch();else Run("Play");
            return;
        }
        if(mode=="Stock"){
            if(MessageBox.Show(win,L("Скачать 1,83 ГБ из трёх релизов GitHub и установить моды в папку игры?\n\nSourcePT + OpenRemix, OptiScaler NR и подписанная DLL NVIDIA из архива WoW Sidecar. Оригинальный рендер сохранится. Нужен совместимый драйвер NVIDIA. Только для одиночной игры.","Download 1.83 GB from three GitHub releases and install into the game folder?\n\nSourcePT + OpenRemix, OptiScaler NR and the NVIDIA-signed DLL from the WoW Sidecar archive. Your original renderer is preserved. Requires a compatible NVIDIA driver. Single-player only.")+"\n\n"+game,"Afterglow",MessageBoxButton.YesNo,MessageBoxImage.Question)!=MessageBoxResult.Yes)return;
            Run("Install");
        }else Run(choice);
    }
    void Launch(){
        try{Process.Start(new ProcessStartInfo(choice=="RTX"?"steam://run/4000//-nod3d9ex/":"steam://rungameid/4000"){UseShellExecute=true});}
        catch(Exception ex){MessageBox.Show(win,ex.Message,"Steam");}
    }
    void Tick(){
        int index=Array.IndexOf(new[]{"SourcePT","OptiScaler","Runtime"},step);
        if(index<0)return;
        long[] sizes={343582705,1127787937,355778868};
        long before=0;for(int j=0;j<index;j++)before+=sizes[j];
        long bytes=0;
        try{
            foreach(string f in Directory.GetFiles(cache,step+"-*.zip*")){
                long size=new FileInfo(f).Length;
                if(size<=sizes[index])bytes=Math.Max(size,bytes);
            }
        }catch(IOException){}catch(UnauthorizedAccessException){}
        Progress(2+(int)((before+bytes)*78/1827149510L),
            (bytes>=sizes[index]?L("Проверка ","Verifying "):L("Загрузка ","Downloading "))+
            (index==2?"NVIDIA NR":step)+"   "+(bytes/1000000)+" / "+(sizes[index]/1000000)+" MB");
    }
    void Stage(string name){
        step=name;
        switch(name){
            case "unpack-source":Progress(81,L("Распаковка SourcePT и OpenRemix","Extracting SourcePT and OpenRemix"));break;
            case "unpack-opti":Progress(85,L("Распаковка OptiScaler NR","Extracting OptiScaler NR"));break;
            case "unpack-nr":Progress(93,L("Проверка подписи NVIDIA","Checking NVIDIA signature"));break;
            case "configure":Progress(96,L("Настройка профилей","Configuring profiles"));break;
            case "apply":Progress(98,L("Сохранение оригинала и установка","Backing up renderer and installing"));break;
            default:Tick();break;
        }
    }
    void Run(string op){
        busy=true;step="";error="";Paint();timer.Start();
        T("Info").Foreground=Color("#E8E8F1");
        Progress(1,L("Проверка файлов…","Checking files…"));
        string target=game;
        System.Threading.Tasks.Task.Run(delegate{
            string result="",actual="";
            bool ok=false;
            try{
                string run=op=="Play"?"Status":op;
                if(run!="Status"){
                    result=Execute(run,target);
                    win.Dispatcher.Invoke(new Action(delegate{step="";Progress(99,L("Проверка результата…","Checking result…"));}));
                }
                var status=Execute("Status",target);
                result+=status;
                actual=status.Contains("MODE Classic")?"Classic":status.Contains("MODE RTX")?"RTX":"";
                ok=actual!="" && (op=="Status"||actual==choice);
            }catch(Exception ex){result+="\n"+ex.Message;}
            win.Dispatcher.Invoke(new Action(delegate{
                timer.Stop();busy=false;log=result.Trim();
                if(ok){mode=choice=actual;}
                else{
                    mode="";
                    error=log.Contains("Nightly changed")?L("У SourcePT новая версия. Нужна проверка сборки.","SourcePT nightly changed. Check for an update."):
                        L("Проверка не пройдена. Подробности в журнале.","Operation stopped. Open Details for the reason.");
                }
                Paint();
                if(ok && op=="Play")Launch();
            }));
        });
    }
    string Execute(string op,string target){
        var info=new ProcessStartInfo(Path.Combine(Environment.SystemDirectory,@"WindowsPowerShell\v1.0\powershell.exe"));
        info.WorkingDirectory=root;info.UseShellExecute=false;info.CreateNoWindow=true;
        info.RedirectStandardOutput=true;info.RedirectStandardError=true;
        info.Arguments="-NoLogo -NoProfile -NonInteractive -ExecutionPolicy Bypass -File "+
            (op=="Install"?"Install.ps1 -Yes -CacheDir \""+cache+"\"":"Switch.ps1 -Mode "+op)+" -GameDir \""+target+"\"";
        var text=new StringBuilder();
        using(var p=new Process{StartInfo=info}){
            p.Start();
            var err=p.StandardError.ReadToEndAsync();
            string line;
            while((line=p.StandardOutput.ReadLine())!=null){
                text.AppendLine(line);
                if(line.StartsWith("STEP ")){
                    string part=line.Substring(5).Trim();
                    win.Dispatcher.Invoke(new Action(delegate{Stage(part);}));
                }
            }
            p.WaitForExit();text.Append(err.Result);
            if(p.ExitCode!=0)throw new Exception(text.ToString());
        }
        return text.ToString();
    }
    [STAThread] public static void Main(){
        bool first;
        using(var guard=new Mutex(true,@"Local\GModAfterglowLauncher",out first)){
            if(!first){MessageBox.Show("Afterglow is already running.");return;}
            try{
                var app=new Application();
                var ui=new Afterglow();
                ui.win.Loaded+=(s,e)=>ui.Start();
                app.Run(ui.win);
            }catch(Exception e){MessageBox.Show(e.ToString(),"Afterglow");}
        }
    }
}
