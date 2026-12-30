using System;
using System.Net;
using System.Net.Http;
using System.IO;
using System.Text;
using System.Windows.Forms;
using Microsoft.Web.WebView2.Core;
using Microsoft.Web.WebView2.WinForms;
[assembly:System.Reflection.AssemblyVersion("1.7.0.0")]
class SnowView:Form {
 const string root="https://snowview.local/";
 WebView2 view=new WebView2{Dock=DockStyle.Fill};
 HttpClient http=new HttpClient(new HttpClientHandler{AllowAutoRedirect=false,UseCookies=false,AutomaticDecompression=DecompressionMethods.GZip|DecompressionMethods.Deflate}){Timeout=TimeSpan.FromSeconds(15),MaxResponseContentBufferSize=32000000};
 bool test=Environment.GetCommandLineArgs().Length>1 && Environment.GetCommandLineArgs()[1]=="--test";
 [STAThread] static void Main(){
 Application.EnableVisualStyles(); ServicePointManager.SecurityProtocol=SecurityProtocolType.Tls12; ServicePointManager.DefaultConnectionLimit=32;
 Application.Run(new SnowView());
 }
 SnowView(){
 Text="SnowView 1.7   ·   스노우뷰"; Width=1250;Height=790;MinimumSize=new System.Drawing.Size(490,400);
 BackColor=System.Drawing.Color.FromArgb(10,18,30);Controls.Add(view);
 Shown+=async delegate{
 try{
 var env=await CoreWebView2Environment.CreateAsync(null,Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.LocalApplicationData),"SnowViewAndroid","Browser"));
 await view.EnsureCoreWebView2Async(env);
 var w=view.CoreWebView2;
 w.AddWebResourceRequestedFilter(root+"*",CoreWebView2WebResourceContext.All);
 w.WebResourceRequested+=Serve;
 w.NavigationStarting+=(s,e)=>e.Cancel=!e.Uri.StartsWith(root);
 w.NewWindowRequested+=(s,e)=>{e.Handled=true;if(e.Uri.StartsWith("https://")&&Asset("data.js").Contains("\""+e.Uri+"\""))System.Diagnostics.Process.Start(e.Uri);};
 if(test)w.WebMessageReceived+=(s,e)=>{if(e.Source.StartsWith(root)) File.AppendAllText("test.log",e.WebMessageAsJson+"\n");};
 w.WebMessageReceived+=(s,e)=>{if(e.Source.StartsWith(root)&&e.WebMessageAsJson=="1"){WindowState=FormWindowState.Normal;var area=Screen.FromControl(this).WorkingArea;bool wide=Width>Height;Width=wide?540:Math.Min(1250,area.Width);Height=Math.Min(wide?990:740,area.Height);CenterToScreen();}};
 w.Navigate(root+(test?"?test":""));
 }catch(Exception ex){MessageBox.Show("WebView2 실행 오류\n"+ex.Message);Close();}
 };
 }
 static bool Metered(){
 try{
 var type=Type.GetType("Windows.Networking.Connectivity.NetworkInformation, Windows.Networking.Connectivity, ContentType=WindowsRuntime");
 dynamic profile=type.GetMethod("GetInternetConnectionProfile").Invoke(null,null);
 dynamic cost=profile.GetConnectionCost();
 return profile.IsWwanConnectionProfile || (int)cost.NetworkCostType>=2 || cost.Roaming || cost.OverDataLimit;
 }catch{return false;}
 }
 string Asset(string key){using(var r=new StreamReader(typeof(SnowView).Assembly.GetManifestResourceStream(key)))return r.ReadToEnd();}
 async void Serve(object sender,CoreWebView2WebResourceRequestedEventArgs e){
 var d=e.GetDeferral();
 try{
 var uri=new Uri(e.Request.Uri);
 var key=uri.AbsolutePath.Substring(1);
 byte[] bytes;string mime="application/javascript";
 if(key=="fetch"){
 var url=new Uri(Uri.UnescapeDataString(uri.Query.Substring(1)));
 string[] hosts={"live.yongpyong.co.kr","live.wellihillipark.com","streaming.phoenixhnr.co.kr","ant.livecity.co.kr","59.30.12.195","www.mdysresort.com","muju.cache.cdn.cloudn.co.kr","konjiam.live.cdn.cloudn.co.kr"};
 if(Array.IndexOf(hosts,url.Host)<0||!(url.Scheme=="http"||url.Scheme=="https")||!(url.IsDefaultPort||url.Port==5443||url.Port==1935))throw new Exception();
 using(var req=new HttpRequestMessage(HttpMethod.Get,url)){
 req.Headers.UserAgent.ParseAdd("Mozilla/5.0 SnowView/1.7");
 var range=e.Request.Headers.Contains("Range")?e.Request.Headers.GetHeader("Range"):null;if(!String.IsNullOrEmpty(range))req.Headers.Add("Range",range);
 using(var res=await http.SendAsync(req)){
 if((int)res.StatusCode>=300)throw new Exception(res.StatusCode.ToString());
 bytes=await res.Content.ReadAsByteArrayAsync();
 }}
 mime="application/octet-stream";
 }else{
 if(key==""){key="index.html";mime="text/html; charset=utf-8";}
 else if(key!="app.js"&&key!="hls.js"&&key!="data.js")throw new Exception();
 bytes=Encoding.UTF8.GetBytes((key=="data.js"?"const metered="+(Metered()?"true":"false")+";":"")+Asset(key));
 }
 if(!IsDisposed)e.Response=view.CoreWebView2.Environment.CreateWebResourceResponse(new MemoryStream(bytes),200,"OK","Content-Type: "+mime+"\r\nCache-Control: no-store\r\nX-Content-Type-Options: nosniff");
 }catch(Exception ex){
 if(test)File.AppendAllText("test.log",ex.GetBaseException().Message+" "+e.Request.Uri+"\n");
 if(!IsDisposed)e.Response=view.CoreWebView2.Environment.CreateWebResourceResponse(null,502,"Unavailable","");
 }finally{d.Complete();}
 }
}




