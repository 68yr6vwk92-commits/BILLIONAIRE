import 'screens/data_source_screen.dart';
import 'package:flutter/material.dart';
void main() => runApp(const App());
const bg = Color(0xFF080610), panel = Color(0xFF171126), purple = Color(0xFF9B5CFF), gold = Color(0xFFFFD36A), muted = Color(0xFF9B93AD);
class App extends StatelessWidget {
 const App({super.key});
 @override Widget build(BuildContext context) => MaterialApp(debugShowCheckedModeBanner:false,title:'BILLIONAIRE',theme:ThemeData.dark().copyWith(scaffoldBackgroundColor:bg,colorScheme:const ColorScheme.dark(primary:purple,secondary:gold)),home:const Home());
}
class Home extends StatelessWidget {
 const Home({super.key});
 @override Widget build(BuildContext context) => Scaffold(body:SafeArea(child:ListView(padding:const EdgeInsets.all(20),children:[
 const Row(children:[Icon(Icons.bolt,color:gold,size:34),SizedBox(width:10),Column(crossAxisAlignment:CrossAxisAlignment.start,children:[Text('BILLIONAIRE',style:TextStyle(fontSize:20,fontWeight:FontWeight.w900,letterSpacing:2)),Text('OTC SIGNAL COMPANION',style:TextStyle(color:muted,fontSize:9,letterSpacing:1.5))])]),
 const SizedBox(height:28),
 Container(padding:const EdgeInsets.all(22),decoration:BoxDecoration(borderRadius:BorderRadius.circular(24),gradient:const LinearGradient(colors:[Color(0xFF321B50),Color(0xFF120D20),panel]),border:Border.all(color:purple)),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
 const Text('SYSTEM STATUS  •  TEST MODE',style:TextStyle(color:gold,fontSize:10,letterSpacing:1.2)),const SizedBox(height:20),const Text('The hunt begins.',style:TextStyle(fontSize:26,fontWeight:FontWeight.bold)),const SizedBox(height:8),const Text('Your dashboard is ready. Live OTC data is not connected yet.',style:TextStyle(color:muted,height:1.5)),const SizedBox(height:18),Wrap(spacing:10,runSpacing:8,children:[OutlinedButton(onPressed:()=>Navigator.push(context,MaterialPageRoute(builder:(_)=>const Diagnostics())),child:const Text('OPEN DIAGNOSTICS')),OutlinedButton(onPressed:()=>Navigator.push(context,MaterialPageRoute(builder:(_)=>const DataSourceScreen())),child:const Text('DATA SOURCE'))])
 ])),
 const SizedBox(height:25),const Heading('STRATEGY PROFILE'),const SizedBox(height:12),
 const Info(Icons.multiline_chart,'Stochastic Oscillator','10 / 1 / 5'),const Info(Icons.schedule,'Timeframes','1H + 1M · Intrabar'),const Info(Icons.tune,'Trigger levels','95 / 5'),const Info(Icons.payments,'Minimum payout','85%'),
 const SizedBox(height:20),const Heading('MONITORING WINDOW'),const SizedBox(height:12),const Info(Icons.access_time,'Daily · Tunisia time','05:00 – 22:00'),
 const SizedBox(height:24),const Center(child:Text('READ-ONLY ALERTS · NO AUTOMATED TRADING',style:TextStyle(color:muted,fontSize:9,letterSpacing:1)))
 ])));
}
class Heading extends StatelessWidget { final String text; const Heading(this.text,{super.key}); @override Widget build(BuildContext context)=>Text(text,style:const TextStyle(color:gold,fontSize:11,fontWeight:FontWeight.bold,letterSpacing:1.5)); }
class Info extends StatelessWidget { final IconData icon; final String title,value; const Info(this.icon,this.title,this.value,{super.key}); @override Widget build(BuildContext context)=>Container(margin:const EdgeInsets.only(bottom:9),padding:const EdgeInsets.all(15),decoration:BoxDecoration(color:panel,borderRadius:BorderRadius.circular(15)),child:Row(children:[Icon(icon,color:purple,size:20),const SizedBox(width:12),Expanded(child:Text(title,style:const TextStyle(color:muted,fontSize:12))),Text(value,style:const TextStyle(fontWeight:FontWeight.bold,fontSize:12))])); }
class Diagnostics extends StatelessWidget { const Diagnostics({super.key}); @override Widget build(BuildContext context)=>Scaffold(appBar:AppBar(title:const Text('DIAGNOSTICS')),body:ListView(padding:const EdgeInsets.all(20),children:const[Heading('CONNECTION'),SizedBox(height:12),Info(Icons.cloud_off,'Market data','Not connected'),Info(Icons.notifications_none,'Local pair alerts','Enabled on connect · foreground only'),Info(Icons.radar,'Pair discovery','Awaiting data source'),SizedBox(height:20),Heading('STRATEGY'),SizedBox(height:12),Info(Icons.timer,'1H Stochastic','Waiting for feed'),Info(Icons.timer_outlined,'1M Stochastic','Waiting for feed'),Info(Icons.payments,'Payout filter','85% minimum'),SizedBox(height:20),Text('Live signals are disabled until a reliable Pocket Option OTC-compatible quote and payout source is verified. Test mode does not produce real trading alerts.',style:TextStyle(color:muted,height:1.6))])); }
