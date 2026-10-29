import 'package:flutter/material.dart';

void main() => runApp(const TeamAPlusApp());

const mint = Color(0xFF9DAFBE);
const darkMint = Color(0xFF526B82);
const pale = Color(0xFFE4ECF2);
const canvas = Color(0xFFF6F1E9);
const ink = Color(0xFF293743);
const muted = Color(0xFF677581);

class TeamAPlusApp extends StatelessWidget {
  const TeamAPlusApp({super.key});
  @override
  Widget build(BuildContext context) => MaterialApp(
    title: '팀에이쁠 TeamA+', debugShowCheckedModeBanner: false,
    theme: ThemeData(useMaterial3: true, scaffoldBackgroundColor: canvas,
      colorScheme: ColorScheme.fromSeed(seedColor: darkMint, primary: darkMint, surface: canvas),
      appBarTheme: const AppBarTheme(backgroundColor: canvas, foregroundColor: ink, centerTitle: false, elevation: 0),
      navigationBarTheme: const NavigationBarThemeData(backgroundColor: Colors.white, indicatorColor: pale),
      inputDecorationTheme: InputDecorationTheme(border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)), filled: true, fillColor: Colors.white),
    ),
    home: const LoginScreen(),
  );
}

class Task {
  Task(this.name, this.owner, this.due, {this.status = 0, this.description = '', this.score});
  String name, owner, due, description;
  int status;
  int? score;
}

class Store extends ChangeNotifier {
  final List<Task> tasks = [
    Task('자료조사 정리', '나', '오늘'), Task('UI 디자인 완성하기', '나', 'D-1', status: 1),
    Task('발표 자료 정리', '팀원 B', 'D-6'), Task('보고서 최종 검토', '팀원 B', 'D-5', status: 1, score: 78),
    Task('주제 선정', '팀원 C', '완료', status: 2), Task('역할 분담', '나', '완료', status: 2),
    Task('자료 수집', '팀원 C', '완료', status: 2),
  ];
  final List<String> notifications = ['[업무 이름 A] 오늘 마감이에요', '팀장 C가 AI 제안을 승인했어요', '팀원 C가 수정 요청을 남겼어요', 'AI 평가가 끝났어요 · 78점', '[업무 이름 G] 마감이 하루 지났어요'];
  void updateTask(Task task, int status) { task.status = status; notifyListeners(); }
  void addTask(Task task) { tasks.add(task); notifyListeners(); }
  void notifyChange(String message) { notifications.insert(0, message); notifyListeners(); }
}
final store = Store();

Widget heading(String text, {double size = 19}) => Text(text, style: TextStyle(fontSize: size, fontWeight: FontWeight.w800, color: ink));
Widget small(String text, {Color color = muted}) => Text(text, style: TextStyle(color: color, fontSize: 12));
Widget panel(Widget child, {Color color = Colors.white, EdgeInsets padding = const EdgeInsets.all(16)}) => Container(
  width: double.infinity, padding: padding,
  decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(18), border: Border.all(color: const Color(0xFFE2E6E8))), child: child);
Widget primaryButton(String text, VoidCallback onTap) => SizedBox(width: double.infinity, height: 48, child: FilledButton(
  style: FilledButton.styleFrom(backgroundColor: darkMint, foregroundColor: Colors.white, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12))),
  onPressed: onTap, child: Text(text, style: const TextStyle(fontWeight: FontWeight.w700))));
Widget pill(String text, {Color bg = pale, Color fg = darkMint}) => Container(padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5), decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(20)), child: Text(text, style: TextStyle(fontSize: 11, color: fg, fontWeight: FontWeight.w700)));
void go(BuildContext context, Widget page) => Navigator.push(context, MaterialPageRoute(builder: (_) => page));

class LoginScreen extends StatelessWidget {
  const LoginScreen({super.key});
  @override
  Widget build(BuildContext context) => Scaffold(body: SafeArea(child: Center(child: SingleChildScrollView(padding: const EdgeInsets.all(28), child: Column(mainAxisSize: MainAxisSize.min, children: [
    const Icon(Icons.groups_rounded, color: darkMint, size: 75), const SizedBox(height: 16), heading('팀에이쁠', size: 34), const SizedBox(height: 8), small('팀 프로젝트를 더 똑똑하게'), const SizedBox(height: 42),
    primaryButton('Google로 계속하기', () => go(context, const TeamsScreen())), const SizedBox(height: 20), small('또는 이메일'), const SizedBox(height: 20),
    const TextField(decoration: InputDecoration(labelText: '이메일')), const SizedBox(height: 12), const TextField(obscureText: true, decoration: InputDecoration(labelText: '비밀번호')),
    const SizedBox(height: 10), Align(alignment: Alignment.centerRight, child: TextButton(onPressed: () => showDemo(context), child: const Text('비밀번호를 잊었어요'))),
    primaryButton('로그인', () => go(context, const TeamsScreen())), TextButton(onPressed: () => go(context, const TeamsScreen()), child: const Text('계정이 없나요? 회원가입')),
    const SizedBox(height: 10), small('데모 모드: 실제 로그인 인증은 아직 연결되지 않았습니다.'),
  ])))));
}
void showDemo(BuildContext context) => ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('UI 시제품입니다. 실제 서버 기능은 추후 연결합니다.')));

class TeamsScreen extends StatelessWidget {
  const TeamsScreen({super.key});
  @override
  Widget build(BuildContext context) => Scaffold(appBar: AppBar(title: const Text('팀에이쁠'), actions: [IconButton(onPressed: () => go(context, const NotificationsScreen()), icon: const Icon(Icons.notifications_outlined)), IconButton(onPressed: () => go(context, const ProfileScreen()), icon: const Icon(Icons.person_outline))]), body: ListView(padding: const EdgeInsets.all(20), children: [
    heading('오늘 마감 업무 1개가 있어요'), const SizedBox(height: 4), small('참여 중인 팀 2'), const SizedBox(height: 24),
    teamCard(context, '캡스톤 디자인', '데이터사이언스 · 팀원 3명 · 팀장', 'D-52'), const SizedBox(height: 14), teamCard(context, '국제교육 프로젝트', '교양 수업 · 팀원 4명', 'D-20'),
    const SizedBox(height: 22), primaryButton('+ 새 팀 만들기', () => go(context, const CreateTeamScreen())),
    TextButton(onPressed: () => showDemo(context), child: const Text('초대 코드로 참여')),
  ]));
  Widget teamCard(BuildContext context, String name, String desc, String due) => InkWell(onTap: () => go(context, const Shell()), child: panel(Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
    Row(children: [Expanded(child: heading(name)), pill(due)]), const SizedBox(height: 8), small(desc), const SizedBox(height: 16),
    Row(children: [Expanded(child: small('마감 준수율 86%', color: darkMint)), Expanded(child: small('AI 완성도 78점', color: darkMint))]),
    const SizedBox(height: 8), small('오늘 마감: [업무 이름]'),
  ])));
}

class CreateTeamScreen extends StatefulWidget { const CreateTeamScreen({super.key}); @override State<CreateTeamScreen> createState() => _CreateTeamScreenState(); }
class _CreateTeamScreenState extends State<CreateTeamScreen> {
  final name = TextEditingController(), subject = TextEditingController();
  DateTime? deadline;
  @override Widget build(BuildContext context) => Scaffold(appBar: AppBar(title: const Text('팀 만들기')), body: ListView(padding: const EdgeInsets.all(20), children: [
    const SizedBox(height: 10), TextField(controller: name, decoration: const InputDecoration(labelText: '팀 이름')), const SizedBox(height: 14),
    TextField(controller: subject, decoration: const InputDecoration(labelText: '과목명')), const SizedBox(height: 14),
    OutlinedButton.icon(onPressed: () async { final d = await showDatePicker(context: context, initialDate: DateTime.now().add(const Duration(days: 30)), firstDate: DateTime.now(), lastDate: DateTime(2035)); if(d != null) setState(() => deadline=d); }, icon: const Icon(Icons.calendar_today), label: Text(deadline == null ? '최종 마감일' : '${deadline!.year}-${deadline!.month}-${deadline!.day}')),
    const SizedBox(height: 16), small('만든 사람이 팀장이 돼요. 팀장은 평가 기준 확정, 업무 삭제, AI 제안 승인 권한을 가져요.'),
    const SizedBox(height: 22), panel(Column(children: [heading('초대 코드'), const SizedBox(height: 8), heading('A7K2Q9', size: 26), TextButton(onPressed: () => showDemo(context), child: const Text('코드 복사 · 카톡으로 공유 (데모)'))]), color: pale),
    const SizedBox(height: 22), primaryButton('팀 만들기', () => go(context, const RoleScreen())),
  ]));
}

class RoleScreen extends StatefulWidget { const RoleScreen({super.key}); @override State<RoleScreen> createState() => _RoleScreenState(); }
class _RoleScreenState extends State<RoleScreen> {
  final selected = <String>{};
  @override Widget build(BuildContext context) => Scaffold(appBar: AppBar(actions: [TextButton(onPressed: () => go(context, const BusyScreen()), child: const Text('건너뛰기'))]), body: ListView(padding: const EdgeInsets.all(22), children: [
    small('1 / 2 · 선택'), const SizedBox(height: 12), heading('팀플에서 주로 맡고 싶은\n역할은 뭔가요?', size: 25), const SizedBox(height: 8), small('여러 개 골라도 돼요'), const SizedBox(height: 25),
    Wrap(spacing: 9, runSpacing: 9, children: ['기획','디자인','개발','자료조사','데이터 분석','발표','문서 작성'].map((x) => FilterChip(label: Text(x), selected: selected.contains(x), onSelected: (v) => setState(() => v ? selected.add(x) : selected.remove(x)))).toList()),
    const SizedBox(height: 30), small('AI가 업무를 추천할 때 참고만 해요. 실력 점수가 아니고, 프로필에서 언제든 바꿀 수 있어요.'),
    const SizedBox(height: 30), primaryButton('다음', () => go(context, const BusyScreen())),
  ]));
}
class BusyScreen extends StatelessWidget { const BusyScreen({super.key}); @override Widget build(BuildContext context) => Scaffold(appBar: AppBar(actions: [TextButton(onPressed: () => go(context, const Shell()), child: const Text('나중에 할게요'))]), body: ListView(padding: const EdgeInsets.all(22), children: [
  small('2 / 2 · 선택'), const SizedBox(height: 12), heading('바쁜 시간을 알려주세요', size: 25), small('이 시간엔 회의·업무 배정을 피해요'), const SizedBox(height: 24),
  Wrap(spacing: 8, children: [ActionChip(label: const Text('+ 시험기간'), onPressed: () => showDemo(context)), ActionChip(label: const Text('+ 수업'), onPressed: () => showDemo(context)), ActionChip(label: const Text('+ 알바·기타'), onPressed: () => showDemo(context))]),
  const SizedBox(height: 22), panel(Column(children: [const ListTile(title: Text('시험  10/20 ~ 10/24'), trailing: Icon(Icons.close)), const ListTile(title: Text('반복  매주 월·목 14:00~18:00'), trailing: Icon(Icons.close))])),
  const SizedBox(height: 18), small('팀원에게는 개인 일정 제목 대신 “바쁨”으로만 표시할 수 있어요.'), const SizedBox(height: 30), primaryButton('완료하고 팀 홈으로', () => go(context, const Shell())),
])); }

class Shell extends StatefulWidget { const Shell({super.key}); @override State<Shell> createState() => _ShellState(); }
class _ShellState extends State<Shell> {
  int index = 0;
  @override Widget build(BuildContext context) => Scaffold(body: SafeArea(child: IndexedStack(index: index, children: const [TeamHomeScreen(), TasksScreen(), AssistantScreen(), CalendarScreen(), MetricsScreen()])),
    bottomNavigationBar: NavigationBar(selectedIndex: index, onDestinationSelected: (i) => setState(() => index=i), destinations: const [
      NavigationDestination(icon: Icon(Icons.home_outlined), selectedIcon: Icon(Icons.home), label: '홈'),
      NavigationDestination(icon: Icon(Icons.checklist_outlined), label: '업무'),
      NavigationDestination(icon: Icon(Icons.auto_awesome_outlined), label: 'AI'),
      NavigationDestination(icon: Icon(Icons.calendar_month_outlined), label: '일정'),
      NavigationDestination(icon: Icon(Icons.bar_chart_outlined), label: '지표'),
    ]));
}

class TeamHomeScreen extends StatelessWidget {
  const TeamHomeScreen({super.key});
  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: store,
    builder: (context, _) {
      final pending = store.tasks.where((t) => t.status != 2).toList();
      final urgent = pending.where((t) => t.due == '오늘' || t.due == 'D-1').toList();
      return ListView(padding: const EdgeInsets.all(20), children: [
        Row(children: [Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [heading('캡스톤 디자인', size: 24), const SizedBox(height: 5), small('최종 마감 D-52 · 팀원 3명')])), IconButton(tooltip: '알림', onPressed: () => go(context, const NotificationsScreen()), icon: const Icon(Icons.notifications_none)), IconButton(tooltip: '프로필', onPressed: () => go(context, const ProfileScreen()), icon: const Icon(Icons.person_outline))]),
        const SizedBox(height: 18),
        panel(Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          small('오늘 가장 중요한 일', color: darkMint), const SizedBox(height: 10),
          if (urgent.isEmpty) const Text('급한 업무가 없어요. 잘하고 있어요!')
          else ...urgent.take(2).map((t) => ListTile(contentPadding: EdgeInsets.zero, title: Text(t.name, style: const TextStyle(fontWeight: FontWeight.w700)), subtitle: Text('담당 ${t.owner}'), trailing: pill(t.due, bg: const Color(0xFFFFF1E5), fg: const Color(0xFF9A592F)), onTap: () => go(context, TaskDetailScreen(task: t)))),
          if (urgent.isNotEmpty) TextButton(onPressed: () => go(context, TaskDetailScreen(task: urgent.first)), child: const Text('지금 확인하기 →')),
        ]), color: pale),
        const SizedBox(height: 14),
        Row(children: [
          Expanded(child: panel(Column(crossAxisAlignment: CrossAxisAlignment.start, children: [small('마감 준수율'), const SizedBox(height: 8), heading('86%', size: 28), const SizedBox(height: 5), small('기한 내 완료 6건')]))),
          const SizedBox(width: 10),
          Expanded(child: panel(Column(crossAxisAlignment: CrossAxisAlignment.start, children: [small('AI 완성도'), const SizedBox(height: 8), heading('78점', size: 28), const SizedBox(height: 5), small('AI 추정치 · v2')]))),
        ]),
        const SizedBox(height: 14),
        panel(Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Row(children: [Expanded(child: heading('전체 진행률', size: 15)), heading('42%', size: 16)]), const SizedBox(height: 12), const LinearProgressIndicator(value: .42, minHeight: 9, color: darkMint, backgroundColor: pale, borderRadius: BorderRadius.all(Radius.circular(8)))])),
        const SizedBox(height: 22),
        Row(children: [Expanded(child: heading('내 업무', size: 18)), TextButton(onPressed: () => go(context, const TasksScreen()), child: const Text('전체 보기'))]),
        ...pending.where((t) => t.owner == '나').take(3).map((t) => Padding(padding: const EdgeInsets.only(bottom: 8), child: InkWell(onTap: () => go(context, TaskDetailScreen(task: t)), child: panel(Row(children: [const Icon(Icons.radio_button_unchecked, color: darkMint), const SizedBox(width: 12), Expanded(child: Text(t.name, style: const TextStyle(fontWeight: FontWeight.w600))), pill(t.due)]))))),
        const SizedBox(height: 14),
        panel(Column(crossAxisAlignment: CrossAxisAlignment.start, children: [heading('✦ AI 도우미의 제안', size: 16), const SizedBox(height: 8), small('이번 주 팀원 일정이 겹쳐요. 변경 전후를 비교해 보세요.'), const SizedBox(height: 12), primaryButton('제안 검토하기', () => go(context, const SuggestionScreen()))]), color: pale),
        const SizedBox(height: 14), panel(Column(crossAxisAlignment: CrossAxisAlignment.start, children: [heading('이번 주 팀 일정', size: 16), const SizedBox(height: 8), small('정기 회의 · 중간 점검'), TextButton(onPressed: () => go(context, const AddEventScreen()), child: const Text('일정 추가하기'))])),
        const SizedBox(height: 18), small('화면의 점수와 일부 일정은 시연용 예시 데이터입니다.'),
      ]);
    },
  );
}

class TasksScreen extends StatefulWidget { const TasksScreen({super.key}); @override State<TasksScreen> createState() => _TasksScreenState(); }
class _TasksScreenState extends State<TasksScreen> {
  bool onlyMine = false;
  int selectedStatus = 0;
  String query = '';
  @override Widget build(BuildContext context) => AnimatedBuilder(animation: store, builder: (context, _) {
    final tasks = store.tasks.where((t) => t.status == selectedStatus && (!onlyMine || t.owner == '나') && t.name.toLowerCase().contains(query.toLowerCase())).toList();
    final counts = List.generate(3, (i) => store.tasks.where((t) => t.status == i).length);
    return Scaffold(
      appBar: AppBar(automaticallyImplyLeading: false, title: const Text('업무'), actions: [IconButton(tooltip: '업무 추가', onPressed: () => go(context, const EditTaskScreen()), icon: const Icon(Icons.add))]),
      body: ListView(padding: const EdgeInsets.all(20), children: [
        heading('프로젝트 업무 ${store.tasks.length}개', size: 16), const SizedBox(height: 14),
        SegmentedButton<int>(showSelectedIcon: false, segments: [ButtonSegment(value: 0, label: Text('할 일 ${counts[0]}')), ButtonSegment(value: 1, label: Text('진행 중 ${counts[1]}')), ButtonSegment(value: 2, label: Text('완료 ${counts[2]}'))], selected: {selectedStatus}, onSelectionChanged: (v) => setState(() => selectedStatus = v.first)),
        const SizedBox(height: 14), TextField(onChanged: (v) => setState(() => query = v), decoration: const InputDecoration(prefixIcon: Icon(Icons.search), hintText: '업무 이름 검색')),
        SwitchListTile(contentPadding: EdgeInsets.zero, title: const Text('내 업무만 보기'), value: onlyMine, onChanged: (v) => setState(() => onlyMine = v)),
        const SizedBox(height: 5), small('상태별로 분류 · 업무 카드를 눌러 상세 확인'), const SizedBox(height: 14),
        if (tasks.isEmpty) panel(const Padding(padding: EdgeInsets.all(16), child: Center(child: Text('해당하는 업무가 없어요.')))),
        ...tasks.map((t) => Padding(padding: const EdgeInsets.only(bottom: 10), child: InkWell(onTap: () => go(context, TaskDetailScreen(task: t)), child: panel(Row(children: [IconButton(tooltip: t.status == 2 ? '완료 취소' : '완료 처리', onPressed: () => store.updateTask(t, t.status == 2 ? 0 : 2), icon: Icon(t.status == 2 ? Icons.check_circle : Icons.circle_outlined, color: darkMint)), Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(t.name, style: const TextStyle(fontWeight: FontWeight.w700)), const SizedBox(height: 5), small('담당 ${t.owner} · ${['할 일','진행 중','완료'][t.status]}')])), pill(t.due)]))))),
        const SizedBox(height: 70),
      ]), floatingActionButton: FloatingActionButton.extended(onPressed: () => go(context, const EditTaskScreen()), icon: const Icon(Icons.add), label: const Text('업무 추가')),
    );
  });
}

class EditTaskScreen extends StatefulWidget { final Task? task; const EditTaskScreen({super.key, this.task}); @override State<EditTaskScreen> createState() => _EditTaskScreenState(); }
class _EditTaskScreenState extends State<EditTaskScreen> {
  late final name = TextEditingController(text: widget.task?.name ?? '');
  late final desc = TextEditingController(text: widget.task?.description ?? '');
  String owner = '나'; String due = 'D-3';
  @override void initState() { super.initState(); owner=widget.task?.owner ?? '나'; due=widget.task?.due ?? 'D-3'; }
  @override Widget build(BuildContext context) => Scaffold(appBar: AppBar(title: Text(widget.task == null ? '새 업무' : '업무 수정')), body: ListView(padding: const EdgeInsets.all(20), children: [
    TextField(controller: name, decoration: const InputDecoration(labelText: '업무명')), const SizedBox(height: 12), TextField(controller: desc, maxLines: 3, decoration: const InputDecoration(labelText: '설명 · 요구사항')),
    const SizedBox(height: 20), heading('담당자', size: 16), const SizedBox(height: 10), Wrap(spacing: 8, children: ['나','팀원 B','팀원 C'].map((o) => ChoiceChip(label: Text(o), selected: owner==o, onSelected: (_) => setState(() => owner=o))).toList()),
    const SizedBox(height: 12), OutlinedButton(onPressed: () => showDialog(context: context, builder: (c) => AlertDialog(title: const Text('AI 담당자 추천 · 데모'), content: const Text('팀원 B · 선호 역할 “데이터 분석”, 현재 업무가 가장 적음. 추천은 참고용이며 직접 선택해야 합니다.'), actions: [TextButton(onPressed: () => Navigator.pop(c), child: const Text('확인'))])), child: const Text('AI 추천 받기 (선택)')),
    const SizedBox(height: 16), heading('마감일 / 리마인드', size: 16), const SizedBox(height: 8), DropdownButtonFormField<String>(initialValue: due, items: ['오늘','D-1','D-3','D-6','D-7','10/19'].map((x)=>DropdownMenuItem(value:x, child:Text(x))).toList(), onChanged: (v) => setState(() => due=v ?? due)),
    const SizedBox(height: 10), small('리마인드: D-3 · D-1 · 당일 · 지연 (알림 발송은 미연결)'), const SizedBox(height: 25), primaryButton('저장', () { if(name.text.trim().isEmpty) { ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('업무명을 입력해 주세요.'))); return; } if(widget.task==null) { store.addTask(Task(name.text.trim(), owner, due, description: desc.text)); } else { widget.task!..name=name.text.trim()..owner=owner..due=due..description=desc.text; store.notifyListeners(); } Navigator.pop(context); }),
  ]));
}

class TaskDetailScreen extends StatelessWidget { final Task task; const TaskDetailScreen({super.key, required this.task}); @override Widget build(BuildContext context) => AnimatedBuilder(animation: store, builder: (context, _) => Scaffold(appBar: AppBar(title: const Text('업무 상세'), actions: [TextButton(onPressed: () => go(context, EditTaskScreen(task: task)), child: const Text('수정')), PopupMenuButton(itemBuilder: (c) => [const PopupMenuItem(value: 'history', child: Text('변경 이력'))], onSelected: (_) => go(context, const HistoryScreen()))]), body: ListView(padding: const EdgeInsets.all(20), children: [
  heading(task.name, size: 24), const SizedBox(height: 16), SegmentedButton<int>(segments: const [ButtonSegment(value: 0,label: Text('할 일')),ButtonSegment(value: 1,label: Text('진행 중')),ButtonSegment(value: 2,label: Text('완료'))], selected: {task.status}, onSelectionChanged: (v) => store.updateTask(task,v.first)),
  const SizedBox(height: 18), panel(Column(children: [ListTile(title: const Text('담당자'), trailing: Text(task.owner)), ListTile(title: const Text('마감'), trailing: Text(task.due)), ListTile(title: const Text('설명'), subtitle: Text(task.description.isEmpty ? '[업무 설명·요구사항 텍스트]' : task.description))])),
  const SizedBox(height: 12), small('담당자·마감 변경 시 사유 입력 → 변경 이력에 저장 (서버 연결 시 구현)'), const SizedBox(height: 20),
  detailLink(context, '과제물', '보고서_v2.pdf · 최신', const FilesScreen()), detailLink(context, '팀원 피드백', '미해결 수정 요청 1개', const FeedbackScreen()), detailLink(context, 'AI 완성도 78점', 'v2 파일 · 기준 v2 · 개선점 2개', const EvaluationScreen()), detailLink(context, '변경 이력', '최근: 담당자 A → B (10/12)', const HistoryScreen()),
]))); }
Widget detailLink(BuildContext c, String title, String subtitle, Widget screen) => Padding(padding: const EdgeInsets.only(bottom: 10), child: InkWell(onTap: () => go(c, screen), child: panel(ListTile(contentPadding: EdgeInsets.zero, title: Text(title, style: const TextStyle(fontWeight: FontWeight.w700)), subtitle: Text(subtitle), trailing: const Icon(Icons.chevron_right)))));

class FilesScreen extends StatelessWidget { const FilesScreen({super.key}); @override Widget build(BuildContext context) => Scaffold(appBar: AppBar(title: const Text('과제물')), body: ListView(padding: const EdgeInsets.all(20), children: [heading('[업무 이름 D]'), const SizedBox(height: 18), panel(Column(children: [const Icon(Icons.cloud_upload_outlined, size: 45, color: darkMint), const SizedBox(height: 8), const Text('파일 올리기'), small('PDF · DOCX · PPTX · 최대 20MB'), const SizedBox(height: 8), OutlinedButton(onPressed: () => showDemo(context), child: const Text('파일 선택 (추후 연결)'))]), color: pale), const SizedBox(height: 20), heading('올린 파일 2', size: 17), const SizedBox(height: 12), panel(const ListTile(leading: Icon(Icons.picture_as_pdf_outlined), title: Text('보고서_v2.pdf  · 최신'), subtitle: Text('v2 · 팀원 B · 10/14 21:30 · 2.1MB'))), const SizedBox(height: 10), panel(const ListTile(leading: Icon(Icons.picture_as_pdf_outlined), title: Text('보고서_v1.pdf'), subtitle: Text('v1 · 팀원 B · 10/12 · AI 64점'))), const SizedBox(height: 16), small('같은 업무에 다시 올리면 자동으로 v3이 돼요. 실제 파일 업로드/버전 관리는 추후 구현.'), const SizedBox(height: 20), Row(children: [Expanded(child: OutlinedButton(onPressed: () => go(context, const FeedbackScreen()), child: const Text('피드백 보기'))), const SizedBox(width: 8), Expanded(child: FilledButton(onPressed: () => go(context, const EvaluationScreen()), child: const Text('AI 평가 요청')))])])); }
class FeedbackScreen extends StatefulWidget { const FeedbackScreen({super.key}); @override State<FeedbackScreen> createState()=>_FeedbackScreenState(); }
class _FeedbackScreenState extends State<FeedbackScreen> { final input=TextEditingController(); final comments=['팀원 C · 수정 요청: 표 2의 단위가 빠져 있어요. 출처도 같이 적어주세요.','나 · 의견: 결론 부분 흐름 좋아요!','팀원 C · 수정 요청 · 해결됨: 그래프 축 이름 추가 부탁해요.']; @override Widget build(BuildContext context)=>Scaffold(appBar:AppBar(title:const Text('피드백')),body:ListView(padding:const EdgeInsets.all(20),children:[small('보고서_v2.pdf'),const SizedBox(height:12),panel(const SizedBox(height:110,child:Center(child:Text('파일 미리보기 · 추후 연결'))),color:pale),const SizedBox(height:18),const Text('전체     미해결 1     해결됨'),const SizedBox(height:14),...comments.map((c)=>Padding(padding:const EdgeInsets.only(bottom:10),child:panel(Text(c)))),const SizedBox(height:12),TextField(controller:input,decoration:const InputDecoration(labelText:'의견 또는 수정 요청')),const SizedBox(height:12),primaryButton('등록',(){if(input.text.trim().isNotEmpty){setState((){comments.insert(0,'나 · 의견: ${input.text.trim()}');input.clear();});}})])); }
class HistoryScreen extends StatelessWidget { const HistoryScreen({super.key}); @override Widget build(BuildContext context)=>Scaffold(appBar:AppBar(title:const Text('변경 이력')),body:ListView(padding:const EdgeInsets.all(20),children:[heading('[업무 이름 D]'),const SizedBox(height:16),...['10/14 21:30 · 팀원 B\n상태: 할 일 → 진행 중\n사유: 작업 시작','10/12 14:03 · 팀장 C · AI 제안 승인\n마감일: 10/21 → 10/19\n사유: 시험기간 전 완료','10/12 14:03 · 팀장 C · AI 제안 승인\n담당자: 나(A) → 팀원 B\n사유: A 업무 4개로 과다','10/9 10:15 · 나\n업무 생성: 없음 → 할 일\n사유: 최초 생성'].map((x)=>Padding(padding:const EdgeInsets.only(bottom:12),child:panel(Text(x)))),small('이력은 수정·삭제 불가 (실제 영구 저장은 DB 연결 후 구현)')])); }

class MetricsScreen extends StatelessWidget { const MetricsScreen({super.key}); @override Widget build(BuildContext context)=>ListView(padding:const EdgeInsets.all(20),children:[Row(children:[Expanded(child:heading('평가지표')),TextButton(onPressed:()=>go(context,const RubricScreen()),child:const Text('평가 기준 v2 ›'))]),const SizedBox(height:20),heading('공식 지표',size:17),const SizedBox(height:12),panel(Column(crossAxisAlignment:CrossAxisAlignment.start,children:[Row(children:[Expanded(child:heading('마감 준수율',size:17)),heading('86%',size:24)]),small('기한 내 완료 6 ÷ 완료 업무 7 · 지연 1건')])),const SizedBox(height:12),panel(Column(crossAxisAlignment:CrossAxisAlignment.start,children:[Row(children:[Expanded(child:heading('AI 완성도',size:17)),heading('78점',size:24)]),small('평가된 업무별 최신 점수 평균 · AI 추정치'),const Divider(),const Text('[업무 이름 D]                          78'),const Text('[업무 이름 F]                          82'),const Text('[업무 이름 G]                          74'),TextButton(onPressed:()=>go(context,const EvaluationScreen()),child:const Text('AI 평가 결과 보기'))])),const SizedBox(height:20),heading('참고 지표',size:17),const SizedBox(height:12),panel(Column(crossAxisAlignment:CrossAxisAlignment.start,children:[heading('진행률 42% (9개 중 4개)',size:16),const SizedBox(height:8),const LinearProgressIndicator(value:.42,color:darkMint,backgroundColor:pale,minHeight:9),const SizedBox(height:20),heading('팀원별 업무량 (완료 / 전체)',size:16),const SizedBox(height:8),const Text('나                           2/4\nB                            1/3\nC                            1/2')])),const SizedBox(height:12),small('표시된 공식 지표는 와이어프레임의 예시 값입니다. 실시간 집계는 추후 연결.')]); }
class RubricScreen extends StatefulWidget { const RubricScreen({super.key}); @override State<RubricScreen> createState()=>_RubricScreenState(); }
class _RubricScreenState extends State<RubricScreen> { final weights=[25,20,15,15,25]; final names=['문제 정의','분석 과정','결과 해석','데이터 출처','한계점 서술']; @override Widget build(BuildContext context)=>Scaffold(appBar:AppBar(title:const Text('평가 기준 설정'),actions:[TextButton(onPressed:()=>showDemo(context),child:const Text('현재 v2'))]),body:ListView(padding:const EdgeInsets.all(20),children:[heading('① 과제 유형 → 기본 루브릭',size:17),const SizedBox(height:10),const Wrap(spacing:8,children:[Chip(label:Text('보고서')),Chip(label:Text('발표자료')),Chip(label:Text('코드·앱'))]),const SizedBox(height:20),heading('② 교수님 강조사항',size:17),const SizedBox(height:10),OutlinedButton(onPressed:()=>showDemo(context),child:const Text('PDF로 올리기 / AI로 기준 뽑기 (데모)')),const SizedBox(height:20),heading('③ 항목 · 비중    합계 ${weights.reduce((a,b)=>a+b)}%',size:17),const SizedBox(height:12),...List.generate(names.length,(i)=>Padding(padding:const EdgeInsets.only(bottom:10),child:panel(Row(children:[Expanded(child:Text(names[i])),IconButton(onPressed:()=>setState(()=>weights[i]=(weights[i]-5).clamp(0,100)),icon:const Icon(Icons.remove_circle_outline)),Text('${weights[i]}%'),IconButton(onPressed:()=>setState(()=>weights[i]=(weights[i]+5).clamp(0,100)),icon:const Icon(Icons.add_circle_outline))])))),const SizedBox(height:12),small('저장하면 새 기준 버전(v3). 팀장 승인과 실제 저장은 추후 연결.'),const SizedBox(height:18),primaryButton('팀장 확인 후 저장 (v3)',()=>showDemo(context))])); }
class EvaluationScreen extends StatelessWidget { const EvaluationScreen({super.key}); @override Widget build(BuildContext context)=>Scaffold(appBar:AppBar(title:const Text('AI 완성도 평가')),body:ListView(padding:const EdgeInsets.all(20),children:[heading('평가할 파일',size:17),const SizedBox(height:10),panel(const Column(children:[ListTile(title:Text('보고서_v2.pdf · 최신'),leading:Icon(Icons.description_outlined)),ListTile(title:Text('보고서_v1.pdf · 이미 평가됨 64점'),leading:Icon(Icons.description_outlined))])),const SizedBox(height:20),heading('적용할 기준 · v2',size:17),const SizedBox(height:8),small('문제 정의 25 · 분석 과정 20 · 결과 해석 15\n데이터 출처 15 · 한계점 서술 25'),const SizedBox(height:20),heading('평가 원칙',size:17),const SizedBox(height:8),const Text('· 파일에 있는 내용만 근거로 삼아요\n· 근거를 못 찾으면 “확인 불가”로 표시해요\n· 점수는 AI 추정치예요. 최종 판단은 팀이 해요'),const SizedBox(height:25),primaryButton('평가 요청 · 결과 예시 보기',()=>go(context,const EvaluationResultScreen()))])); }
class EvaluationResultScreen extends StatelessWidget { const EvaluationResultScreen({super.key}); @override Widget build(BuildContext context)=>Scaffold(appBar:AppBar(title:const Text('AI 평가 결과')),body:ListView(padding:const EdgeInsets.all(20),children:[panel(Column(children:[heading('78점',size:36),small('보고서_v2.pdf · 기준 v2 · AI 추정치'),small('지난 v1 대비 +14')]),color:pale),const SizedBox(height:18),heading('기준별 점수 · 근거',size:17),const SizedBox(height:12),...['문제 정의 · 비중 25% · 9/10\n“지역별 차이를 규명하는 것을 목적으로 한다” (p.1)','분석 과정 · 비중 20% · 8/10\n“회귀분석을 선택한 이유는 …” (p.3)','결과 해석 · 비중 15% · 8/10\n“그림 4에서 보듯 …” (p.6)','데이터 출처 · 비중 15% · 5/10\n근거 확인 불가: 표 2·3에 출처 표기 없음','한계점 서술 · 비중 25% · 7/10\n한계 서술이 짧음'].map((s)=>Padding(padding:const EdgeInsets.only(bottom:10),child:panel(Text(s)))),const SizedBox(height:15),heading('개선 제안',size:17),const Text('1. 표 2·3에 데이터 출처(기관명, 연도)를 적어주세요\n2. 결론 앞에 분석 한계 1문단을 추가해 보세요'),const SizedBox(height:15),small('이 결과는 PDF에 기재된 예시이며 실제 AI 분석 결과가 아닙니다.'),const SizedBox(height:15),primaryButton('팀 피드백에 공유',()=>showDemo(context))])); }

class CalendarScreen extends StatefulWidget { const CalendarScreen({super.key}); @override State<CalendarScreen> createState()=>_CalendarScreenState(); }
class _CalendarScreenState extends State<CalendarScreen> { DateTime month=DateTime(2026,10), selected=DateTime(2026,10,21); @override Widget build(BuildContext context) { final first=DateTime(month.year,month.month,1); final days=DateTime(month.year,month.month+1,0).day; final offset=first.weekday%7; return ListView(padding:const EdgeInsets.all(20),children:[Row(children:[IconButton(onPressed:()=>setState(()=>month=DateTime(month.year,month.month-1)),icon:const Icon(Icons.chevron_left)),Expanded(child:Center(child:heading('${month.year}년 ${month.month}월'))),IconButton(onPressed:()=>setState(()=>month=DateTime(month.year,month.month+1)),icon:const Icon(Icons.chevron_right)),TextButton(onPressed:()=>go(context,const AddEventScreen()),child:const Text('+ 일정'))]),const SizedBox(height:12),small('● 팀 일정     ○ 내 일정     ▨ 팀원 바쁨'),const SizedBox(height:18),GridView.count(crossAxisCount:7,shrinkWrap:true,physics:const NeverScrollableScrollPhysics(),childAspectRatio:.9,children:[...['일','월','화','수','목','금','토'].map((d)=>Center(child:Text(d,style:const TextStyle(fontWeight:FontWeight.bold)))),...List.generate(offset,(_)=>const SizedBox()),...List.generate(days,(i){final d=i+1;final active=selected.year==month.year&&selected.month==month.month&&selected.day==d;return InkWell(onTap:()=>setState(()=>selected=DateTime(month.year,month.month,d)),child:Container(margin:const EdgeInsets.all(3),decoration:BoxDecoration(color:active?mint:Colors.white,borderRadius:BorderRadius.circular(10)),child:Center(child:Text('$d'))));})]),const SizedBox(height:24),heading('${selected.month}월 ${selected.day}일',size:18),const SizedBox(height:12),panel(const ListTile(title:Text('자료 공유 회의'),subtitle:Text('18:00 · 팀장 제안'))),const SizedBox(height:10),panel(const ListTile(title:Text('팀원 B 바쁨'),subtitle:Text('내용 비공개'))),const SizedBox(height:14),small('⚠ 팀원 B 바쁨과 겹치는 팀 일정이 있어요.'),const SizedBox(height:18),primaryButton('AI로 모두 되는 시간 찾기',()=>go(context,const AssistantScreen()))]); } }
class AddEventScreen extends StatefulWidget { const AddEventScreen({super.key}); @override State<AddEventScreen> createState()=>_AddEventScreenState(); }
class _AddEventScreenState extends State<AddEventScreen> { bool team=true; final title=TextEditingController(); @override Widget build(BuildContext context)=>Scaffold(appBar:AppBar(title:const Text('일정 추가')),body:ListView(padding:const EdgeInsets.all(20),children:[SwitchListTile(title:Text(team?'팀 일정':'개인 일정'),value:team,onChanged:(v)=>setState(()=>team=v)),const SizedBox(height:12),TextField(controller:title,decoration:const InputDecoration(labelText:'제목')),const SizedBox(height:12),OutlinedButton(onPressed:()=>showDemo(context),child:const Text('시작 · 종료 시간 선택 (데모)')),const SizedBox(height:12),const Text('반복: 안함'),const SizedBox(height:20),panel(const Text('⚠ 충돌 안내\n팀원 B가 이 시간에 바빠요. 그래도 저장하거나 AI에게 다른 시간을 물어볼 수 있어요.'),color:pale),const SizedBox(height:18),primaryButton('저장',(){store.notifyChange('일정 등록 요청: ${title.text} (데모)');Navigator.pop(context);})])); }

class AssistantScreen extends StatefulWidget { const AssistantScreen({super.key}); @override State<AssistantScreen> createState()=>_AssistantScreenState(); }
class _AssistantScreenState extends State<AssistantScreen> { final controller=TextEditingController(); final messages=<String>['AI 도우미\n바꾸기 전엔 항상 확인을 받아요','다음 주에 시험 피해서 회의 잡아줘','팀원 B의 바쁜 시간을 피해 후보 2개를 찾았어요.\n① 10/16 (금) 19:00 · 3명 가능\n② 10/17 (토) 14:00 · 3명 가능']; void send(String msg){setState((){messages.add(msg);messages.add('시제품 응답: 실제 AI API 연결 전입니다. 제안 내용은 반드시 팀장이 확인하고 승인해야 합니다.');controller.clear();});} @override Widget build(BuildContext context)=>Scaffold(appBar:AppBar(automaticallyImplyLeading:false,title:const Text('AI 도우미')),body:Column(children:[Expanded(child:ListView(padding:const EdgeInsets.all(16),children:[...messages.asMap().entries.map((e)=>Align(alignment:e.key.isOdd?Alignment.centerRight:Alignment.centerLeft,child:Container(margin:const EdgeInsets.only(bottom:12),constraints:const BoxConstraints(maxWidth:310),child:panel(Text(e.value),color:e.key.isOdd?pale:Colors.white)))),TextButton(onPressed:()=>go(context,const SuggestionScreen()),child:const Text('① 선택 → 확인하기'))])),SingleChildScrollView(scrollDirection:Axis.horizontal,child:Row(children:['회의 잡기','역할 추천','진행 현황 요약'].map((x)=>Padding(padding:const EdgeInsets.all(4),child:ActionChip(label:Text(x),onPressed:()=>send(x)))).toList())),Padding(padding:const EdgeInsets.all(12),child:Row(children:[Expanded(child:TextField(controller:controller,decoration:const InputDecoration(hintText:'AI에게 물어보세요'))),IconButton(onPressed:()=>send(controller.text),icon:const Icon(Icons.send,color:darkMint))]))])); }
class SuggestionScreen extends StatelessWidget { const SuggestionScreen({super.key}); @override Widget build(BuildContext context)=>Scaffold(appBar:AppBar(title:const Text('AI 제안 · 이렇게 바꿀까요?')),body:ListView(padding:const EdgeInsets.all(20),children:[panel(const Column(crossAxisAlignment:CrossAxisAlignment.start,children:[Text('항목                 지금               제안',style:TextStyle(fontWeight:FontWeight.bold)),Divider(),Text('업무                  [업무 이름 D]      변경 없음'),SizedBox(height:12),Text('담당자               나(A)              팀원 B'),SizedBox(height:12),Text('마감                  10/21             10/19')])),const SizedBox(height:16),panel(const Text('근거\n· A 업무 4개(가장 많음)\n· B 선호 역할 “데이터 분석”\n· B 바쁨 10/20~24라 마감을 앞당김'),color:pale),const SizedBox(height:18),small('승인하면 변경 이력에 기록되고 관련 팀원에게 알림이 가요 · 팀장만 승인 가능'),const SizedBox(height:22),Row(children:[Expanded(child:OutlinedButton(onPressed:()=>Navigator.pop(context),child:const Text('취소'))),const SizedBox(width:8),Expanded(child:OutlinedButton(onPressed:()=>showDemo(context),child:const Text('고쳐서 적용'))),const SizedBox(width:8),Expanded(child:FilledButton(onPressed:()=>{store.notifyChange('AI 제안 승인 (데모)'),Navigator.pop(context)},child:const Text('승인')))])])); }
class NotificationsScreen extends StatelessWidget { const NotificationsScreen({super.key}); @override Widget build(BuildContext context)=>Scaffold(appBar:AppBar(title:const Text('알림'),actions:[TextButton(onPressed:()=>showDemo(context),child:const Text('모두 읽음'))]),body:AnimatedBuilder(animation:store,builder:(context,_)=>ListView(padding:const EdgeInsets.all(20),children:[const Wrap(spacing:8,children:[Chip(label:Text('전체')),Chip(label:Text('마감')),Chip(label:Text('변경')),Chip(label:Text('피드백·AI'))]),const SizedBox(height:15),...store.notifications.map((x)=>Padding(padding:const EdgeInsets.only(bottom:10),child:panel(ListTile(leading:const Icon(Icons.notifications_none,color:darkMint),title:Text(x),subtitle:const Text('예시 알림 · 서버 푸시 미연결'))))),const SizedBox(height:14),small('마감 리마인드: D-3 → D-1 → 당일 → 지연. 업무를 완료하면 이후 알림 중지 (추후 구현).')]))); }
class ProfileScreen extends StatelessWidget { const ProfileScreen({super.key}); @override Widget build(BuildContext context)=>Scaffold(appBar:AppBar(title:const Text('내 프로필')),body:ListView(padding:const EdgeInsets.all(20),children:[panel(const ListTile(leading:CircleAvatar(backgroundColor:pale,child:Icon(Icons.person,color:darkMint)),title:Text('[이름]'),subtitle:Text('[이메일]'),trailing:Text('편집'))),const SizedBox(height:16),panel(const Column(crossAxisAlignment:CrossAxisAlignment.start,children:[Text('선호 역할',style:TextStyle(fontWeight:FontWeight.bold)),SizedBox(height:8),Text('데이터 분석    발표'),Divider(),Text('고정 일정 · 시험기간',style:TextStyle(fontWeight:FontWeight.bold)),SizedBox(height:8),Text('시험 10/20 ~ 10/24\n매주 월·목 14:00 알바')])),const SizedBox(height:15),panel(const Column(children:[SwitchListTile(title:Text('개인 일정 제목 공개'),subtitle:Text('끄면 팀원에게 “바쁨”만 보여요'),value:false,onChanged:null),SwitchListTile(title:Text('마감 리마인드'),subtitle:Text('D-3 · D-1 · 당일 · 지연'),value:true,onChanged:null),SwitchListTile(title:Text('팀 변경 알림'),value:true,onChanged:null),SwitchListTile(title:Text('피드백·AI 평가 알림'),value:true,onChanged:null)])),const SizedBox(height:24),primaryButton('로그아웃',()=>Navigator.popUntil(context,(r)=>r.isFirst))])); }
