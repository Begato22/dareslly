import 'dart:io';
import 'dart:typed_data';

import 'package:excel/excel.dart' as excel;
import 'package:file_selector/file_selector.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:shared_preferences/shared_preferences.dart';

import 'excel_import_utils.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const DarsellyApp());
}

const appLogoAsset = 'assets/images/darselly_logo.png';

const currentUserProfile = UserProfile(firstName: 'eslam', lastName: 'ramadan', phone: '01000000000', email: 'eslam@example.com');

final questionBank = ValueNotifier<List<Question>>([]);
final teacherSubjects = ValueNotifier<List<TeacherSubject>>([]);
final subjectQuestionBanks = ValueNotifier<List<SubjectQuestionBank>>([]);

class AccessPolicy {
  static final DateTime expiresAt = DateTime(2026, 6, 5, 23, 59, 59, 999);

  static bool get isExpired => DateTime.now().isAfter(expiresAt);

  static const expiredMessage = 'غير متاح استخدام التطبيق بعد تاريخ 5/6/2026.';
}

String capitalizeWords(String value) {
  return value.trim().split(RegExp(r'\s+')).where((word) => word.isNotEmpty).map((word) => word[0].toUpperCase() + word.substring(1).toLowerCase()).join(' ');
}

class DarsellyApp extends StatelessWidget {
  const DarsellyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'درسلي',
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFF0F766E), brightness: Brightness.light),
        scaffoldBackgroundColor: const Color(0xFFF7FAF9),
        appBarTheme: const AppBarTheme(
          backgroundColor: Color(0xFF0F766E),
          foregroundColor: Colors.white,
          surfaceTintColor: Colors.transparent,
          elevation: 0,
          scrolledUnderElevation: 0,
          toolbarHeight: 64,
          iconTheme: IconThemeData(color: Colors.white, size: 28),
          actionsIconTheme: IconThemeData(color: Colors.white, size: 24),
          titleTextStyle: TextStyle(color: Colors.white, fontSize: 22, fontWeight: FontWeight.w800),
        ),
        inputDecorationTheme: InputDecorationTheme(
          filled: true,
          fillColor: Colors.white,
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(8),
            borderSide: const BorderSide(color: Color(0xFFD6E3E0)),
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(8),
            borderSide: const BorderSide(color: Color(0xFFD6E3E0)),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(8),
            borderSide: const BorderSide(color: Color(0xFF0F766E), width: 2),
          ),
        ),
      ),
      builder: (context, child) => Directionality(textDirection: TextDirection.rtl, child: child ?? const SizedBox.shrink()),
      home: const SplashScreen(),
    );
  }
}

class AppLogo extends StatelessWidget {
  const AppLogo({super.key, required this.size});

  final double size;

  @override
  Widget build(BuildContext context) {
    return Image.asset(appLogoAsset, width: size, height: size, fit: BoxFit.contain);
  }
}

class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen> with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final Animation<double> _fadeAnimation;
  late final Animation<double> _scaleAnimation;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(vsync: this, duration: const Duration(milliseconds: 950));
    _fadeAnimation = CurvedAnimation(parent: _controller, curve: Curves.easeOut);
    _scaleAnimation = Tween<double>(begin: 0.82, end: 1).animate(CurvedAnimation(parent: _controller, curve: Curves.easeOutBack));
    _controller.forward();
    _openNextScreen();
  }

  Future<void> _openNextScreen() async {
    await Future<void>.delayed(const Duration(milliseconds: 1700));
    final isLoggedIn = await SessionStore.isLoggedIn();

    if (!mounted) {
      return;
    }

    Navigator.of(context).pushReplacement(MaterialPageRoute<void>(builder: (context) => isLoggedIn && !AccessPolicy.isExpired ? const DashboardScreen(profile: currentUserProfile) : const LoginScreen()));
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Center(
        child: FadeTransition(
          opacity: _fadeAnimation,
          child: ScaleTransition(scale: _scaleAnimation, child: const AppLogo(size: 220)),
        ),
      ),
    );
  }
}

class SessionStore {
  static const _isLoggedInKey = 'is_logged_in';

  static Future<bool> isLoggedIn() async {
    final preferences = await SharedPreferences.getInstance();
    return preferences.getBool(_isLoggedInKey) ?? false;
  }

  static Future<void> saveLogin() async {
    final preferences = await SharedPreferences.getInstance();
    await preferences.setBool(_isLoggedInKey, true);
  }

  static Future<void> clearLogin() async {
    final preferences = await SharedPreferences.getInstance();
    await preferences.setBool(_isLoggedInKey, false);
  }
}

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  static const _validUsername = 'eslam';
  static const _validPassword = '123456';

  final _formKey = GlobalKey<FormState>();
  final _usernameController = TextEditingController();
  final _passwordController = TextEditingController();
  bool _isPasswordVisible = false;
  String? _errorMessage;

  @override
  void dispose() {
    _usernameController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _login() async {
    FocusScope.of(context).unfocus();

    if (AccessPolicy.isExpired) {
      setState(() {
        _errorMessage = AccessPolicy.expiredMessage;
      });
      await SessionStore.clearLogin();
      return;
    }

    if (!_formKey.currentState!.validate()) {
      return;
    }

    final username = _usernameController.text.trim();
    final password = _passwordController.text;

    if (username == _validUsername && password == _validPassword) {
      await SessionStore.saveLogin();
      if (!mounted) {
        return;
      }

      Navigator.of(context).pushReplacement(MaterialPageRoute<void>(builder: (context) => const DashboardScreen(profile: currentUserProfile)));
      return;
    }

    setState(() {
      _errorMessage = 'اسم المستخدم أو كلمة المرور غير صحيحة.';
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: Form(
                key: _formKey,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Align(alignment: Alignment.center, child: AppLogo(size: 150)),
                    const SizedBox(height: 24),
                    Text(
                      'أهلا بعودتك',
                      style: Theme.of(context).textTheme.headlineMedium?.copyWith(color: const Color(0xFF143C37), fontWeight: FontWeight.w800),
                    ),
                    const SizedBox(height: 8),
                    Text('سجل دخولك للمتابعة إلى درسلي.', style: Theme.of(context).textTheme.bodyLarge?.copyWith(color: const Color(0xFF526865))),
                    const SizedBox(height: 32),
                    TextFormField(
                      controller: _usernameController,
                      textInputAction: TextInputAction.next,
                      decoration: const InputDecoration(labelText: 'اسم المستخدم', prefixIcon: Icon(Icons.person_outline)),
                      validator: (value) {
                        if (value == null || value.trim().isEmpty) {
                          return 'اكتب اسم المستخدم.';
                        }
                        return null;
                      },
                      onChanged: (_) => setState(() => _errorMessage = null),
                    ),
                    const SizedBox(height: 16),
                    TextFormField(
                      controller: _passwordController,
                      obscureText: !_isPasswordVisible,
                      textInputAction: TextInputAction.done,
                      onFieldSubmitted: (_) => _login(),
                      decoration: InputDecoration(
                        labelText: 'كلمة المرور',
                        prefixIcon: const Icon(Icons.lock_outline),
                        suffixIcon: IconButton(
                          tooltip: _isPasswordVisible ? 'إخفاء كلمة المرور' : 'إظهار كلمة المرور',
                          onPressed: () {
                            setState(() {
                              _isPasswordVisible = !_isPasswordVisible;
                            });
                          },
                          icon: Icon(_isPasswordVisible ? Icons.visibility_off_outlined : Icons.visibility_outlined),
                        ),
                      ),
                      validator: (value) {
                        if (value == null || value.isEmpty) {
                          return 'اكتب كلمة المرور.';
                        }
                        return null;
                      },
                      onChanged: (_) => setState(() => _errorMessage = null),
                    ),
                    if (_errorMessage != null) ...[
                      const SizedBox(height: 14),
                      Text(
                        _errorMessage!,
                        style: const TextStyle(color: Color(0xFFB42318), fontWeight: FontWeight.w600),
                      ),
                    ],
                    const SizedBox(height: 24),
                    FilledButton.icon(
                      onPressed: _login,
                      icon: const Icon(Icons.login),
                      label: const Text('تسجيل الدخول'),
                      style: FilledButton.styleFrom(
                        minimumSize: const Size.fromHeight(52),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class DashboardScreen extends StatefulWidget {
  const DashboardScreen({super.key, required this.profile});

  final UserProfile profile;

  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen> {
  late UserProfile _profile;

  @override
  void initState() {
    super.initState();
    _profile = widget.profile;
  }

  @override
  Widget build(BuildContext context) {
    final drawerOptions = [
      DashboardOption(title: 'موادي', icon: Icons.menu_book_outlined, builder: (context) => const MySubjectsScreen()),
      DashboardOption(title: 'بنك الأسئلة', icon: Icons.quiz_outlined, builder: (context) => const QuestionBankScreen()),
    ];
    final dashboardOptions = [
      DashboardOption(title: 'موادي', icon: Icons.menu_book_outlined, builder: (context) => const MySubjectsScreen()),
      DashboardOption(title: 'إنشاء امتحان', icon: Icons.assignment_add, builder: (context) => const CreateExamScreen()),
    ];
    final displayName = _profile.displayName;

    return Scaffold(
      appBar: AppBar(title: const Text('درسلي')),
      drawer: AppDrawer(
        profile: _profile,
        options: drawerOptions,
        onProfileUpdated: (profile) {
          setState(() => _profile = profile);
          ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('تم حفظ بيانات المستخدم')));
        },
      ),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'لوحة التحكم',
                style: Theme.of(context).textTheme.headlineMedium?.copyWith(color: const Color(0xFF143C37), fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 8),
              Text('مرحبا، $displayName. اختر ما تريد عمله الآن.', style: Theme.of(context).textTheme.bodyLarge?.copyWith(color: const Color(0xFF526865))),
              const SizedBox(height: 24),
              Expanded(
                child: GridView.builder(
                  gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(maxCrossAxisExtent: 220, mainAxisSpacing: 16, crossAxisSpacing: 16, childAspectRatio: 1.15),
                  itemCount: dashboardOptions.length,
                  itemBuilder: (context, index) {
                    final option = dashboardOptions[index];
                    return Card(
                      elevation: 0,
                      color: Colors.white,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(8),
                        side: const BorderSide(color: Color(0xFFD6E3E0)),
                      ),
                      child: InkWell(
                        borderRadius: BorderRadius.circular(8),
                        onTap: () {
                          Navigator.of(context).push(MaterialPageRoute<void>(builder: option.builder));
                        },
                        child: Padding(
                          padding: const EdgeInsets.all(18),
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(option.icon, color: const Color(0xFF0F766E), size: 42),
                              const SizedBox(height: 14),
                              Text(
                                option.title,
                                textAlign: TextAlign.center,
                                style: Theme.of(context).textTheme.titleMedium?.copyWith(color: const Color(0xFF143C37), fontWeight: FontWeight.w700),
                              ),
                            ],
                          ),
                        ),
                      ),
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class DashboardOption {
  const DashboardOption({required this.title, required this.icon, required this.builder});

  final String title;
  final IconData icon;
  final WidgetBuilder builder;
}

class TeacherSubject {
  const TeacherSubject({required this.name, required this.grade, required this.term});

  final String name;
  final String grade;
  final String term;

  String get displayLabel => '$name - $grade - $term';
}

class SubjectQuestionBank {
  const SubjectQuestionBank({required this.subject, required this.questions});

  final TeacherSubject subject;
  final List<Question> questions;

  String get subjectKey => subject.displayLabel;
  int get questionCount => questions.length;
}

void syncQuestionBankFromSubjectBanks() {
  questionBank.value = subjectQuestionBanks.value.expand((bank) => bank.questions).toList();
}

class MySubjectsScreen extends StatefulWidget {
  const MySubjectsScreen({super.key});

  @override
  State<MySubjectsScreen> createState() => _MySubjectsScreenState();
}

class _MySubjectsScreenState extends State<MySubjectsScreen> {
  static const _grades = [
    'اولى ابتدائي',
    'تانية ابتدائي',
    'تالتة ابتدائي',
    'رابعة ابتدائي',
    'خامسة ابتدائي',
    'سادسة ابتدائي',
    'اولى اعدادي',
    'تانية اعدادي',
    'تالتة اعدادي',
    'اولى ثانوي',
    'تانية ثانوي',
    'تالتة ثانوي',
  ];

  static const _terms = ['الفصل الدراسي الاول', 'الفصل الدراسي الثاني'];

  final _formKey = GlobalKey<FormState>();
  final _subjectController = TextEditingController();
  String? _selectedGrade;
  String? _selectedTerm;

  @override
  void dispose() {
    _subjectController.dispose();
    super.dispose();
  }

  void _addSubject() {
    if (!_formKey.currentState!.validate()) {
      return;
    }

    final subject = TeacherSubject(name: _subjectController.text.trim(), grade: _selectedGrade!, term: _selectedTerm!);
    teacherSubjects.value = [...teacherSubjects.value, subject];
    _subjectController.clear();
    setState(() {
      _selectedGrade = null;
      _selectedTerm = null;
    });

    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('تمت إضافة المادة')));
  }

  void _deleteSubject(TeacherSubject subject) {
    teacherSubjects.value = teacherSubjects.value.where((item) => item != subject).toList();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 760),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    'موادي',
                    style: Theme.of(context).textTheme.headlineMedium?.copyWith(color: const Color(0xFF143C37), fontWeight: FontWeight.w800),
                  ),
                  const SizedBox(height: 8),
                  Text('أضف المواد والصفوف الدراسية التي تقوم بتدريسها.', style: Theme.of(context).textTheme.bodyLarge?.copyWith(color: const Color(0xFF526865))),
                  const SizedBox(height: 24),
                  Form(
                    key: _formKey,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        TextFormField(
                          controller: _subjectController,
                          textInputAction: TextInputAction.next,
                          decoration: const InputDecoration(labelText: 'اسم المادة', prefixIcon: Icon(Icons.book_outlined)),
                          validator: (value) {
                            if (value == null || value.trim().isEmpty) {
                              return 'اكتب اسم المادة.';
                            }
                            return null;
                          },
                        ),
                        const SizedBox(height: 14),
                        DropdownButtonFormField<String>(
                          key: ValueKey('grade-$_selectedGrade'),
                          initialValue: _selectedGrade,
                          decoration: const InputDecoration(labelText: 'الصف الدراسي', prefixIcon: Icon(Icons.school_outlined)),
                          items: _grades.map((grade) => DropdownMenuItem<String>(value: grade, child: Text(grade))).toList(),
                          onChanged: (value) => setState(() => _selectedGrade = value),
                          validator: (value) {
                            if (value == null) {
                              return 'اختار الصف الدراسي.';
                            }
                            return null;
                          },
                        ),
                        const SizedBox(height: 14),
                        DropdownButtonFormField<String>(
                          key: ValueKey('term-$_selectedTerm'),
                          initialValue: _selectedTerm,
                          decoration: const InputDecoration(labelText: 'الترم', prefixIcon: Icon(Icons.event_note_outlined)),
                          items: _terms.map((term) => DropdownMenuItem<String>(value: term, child: Text(term))).toList(),
                          onChanged: (value) => setState(() => _selectedTerm = value),
                          validator: (value) {
                            if (value == null) {
                              return 'اختار الترم.';
                            }
                            return null;
                          },
                        ),
                        const SizedBox(height: 18),
                        FilledButton.icon(
                          onPressed: _addSubject,
                          icon: const Icon(Icons.add),
                          label: const Text('إضافة المادة'),
                          style: FilledButton.styleFrom(
                            minimumSize: const Size.fromHeight(52),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 28),
                  ValueListenableBuilder<List<TeacherSubject>>(
                    valueListenable: teacherSubjects,
                    builder: (context, subjects, _) {
                      if (subjects.isEmpty) {
                        return Container(
                          padding: const EdgeInsets.all(18),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(color: const Color(0xFFD6E3E0)),
                          ),
                          child: Text(
                            'لم تتم إضافة مواد بعد',
                            textAlign: TextAlign.center,
                            style: Theme.of(context).textTheme.titleMedium?.copyWith(color: const Color(0xFF526865)),
                          ),
                        );
                      }

                      return Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Text(
                            'المواد الخاصة بك',
                            style: Theme.of(context).textTheme.titleLarge?.copyWith(color: const Color(0xFF143C37), fontWeight: FontWeight.w800),
                          ),
                          const SizedBox(height: 12),
                          ...subjects.map(
                            (subject) => Card(
                              elevation: 0,
                              color: Colors.white,
                              margin: const EdgeInsets.only(bottom: 10),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(8),
                                side: const BorderSide(color: Color(0xFFD6E3E0)),
                              ),
                              child: ListTile(
                                leading: const Icon(Icons.menu_book_outlined, color: Color(0xFF0F766E)),
                                title: Text(
                                  subject.displayLabel,
                                  style: const TextStyle(color: Color(0xFF143C37), fontWeight: FontWeight.w700),
                                ),
                                trailing: IconButton(tooltip: 'حذف المادة', onPressed: () => _deleteSubject(subject), icon: const Icon(Icons.delete_outline), color: const Color(0xFFB42318)),
                              ),
                            ),
                          ),
                        ],
                      );
                    },
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

enum QuestionType { mcq, trueFalse }

class Question {
  const Question({required this.text, required this.type, required this.options});

  final String text;
  final QuestionType type;
  final List<String> options;

  Question copyWith({String? text, QuestionType? type, List<String>? options}) {
    return Question(text: text ?? this.text, type: type ?? this.type, options: options ?? this.options);
  }

  String get typeLabel {
    return switch (type) {
      QuestionType.mcq => 'اختيار من متعدد',
      QuestionType.trueFalse => 'صح وخطأ',
    };
  }
}

enum QuestionBankFilter { all, mcq, trueFalse, damaged }

class QuestionBankScreen extends StatefulWidget {
  const QuestionBankScreen({super.key});

  @override
  State<QuestionBankScreen> createState() => _QuestionBankScreenState();
}

class _QuestionBankScreenState extends State<QuestionBankScreen> {
  final _searchController = TextEditingController();
  String? _importedFileName;
  String? _selectedSubjectBankKey;
  QuestionBankFilter _selectedFilter = QuestionBankFilter.all;

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  bool _isDamagedQuestion(Question question) {
    return question.type == QuestionType.mcq && question.options.length < 2;
  }

  String _filterLabel(QuestionBankFilter filter, List<Question> questions) {
    return switch (filter) {
      QuestionBankFilter.all => 'الكل (${questions.length})',
      QuestionBankFilter.mcq => 'اختيارات (${questions.where((question) => question.type == QuestionType.mcq).length})',
      QuestionBankFilter.trueFalse => 'صح وخطأ (${questions.where((question) => question.type == QuestionType.trueFalse).length})',
      QuestionBankFilter.damaged => 'أسئلة تالفة (${questions.where(_isDamagedQuestion).length})',
    };
  }

  List<Question> _questionsForSelectedBank(List<Question> allQuestions) {
    final selectedKey = _selectedSubjectBankKey;
    if (selectedKey == null) {
      return allQuestions;
    }

    final banks = subjectQuestionBanks.value.where((bank) => bank.subjectKey == selectedKey);
    if (banks.isEmpty) {
      return allQuestions;
    }

    return banks.first.questions;
  }

  Future<void> _importQuestions() async {
    try {
      final subjects = teacherSubjects.value;
      if (subjects.isEmpty) {
        final shouldAddSubject = await _showNoSubjectsDialog();
        if (shouldAddSubject == true && mounted) {
          await Navigator.of(context).push(MaterialPageRoute<void>(builder: (context) => const MySubjectsScreen()));
        }
        return;
      }

      final subject = await showDialog<TeacherSubject>(
        context: context,
        builder: (context) => SubjectPickerDialog(subjects: subjects),
      );

      if (subject == null) {
        return;
      }

      if (!mounted) {
        return;
      }

      final questionType = await showDialog<QuestionType>(context: context, builder: (context) => const QuestionTypeDialog());

      if (questionType == null) {
        return;
      }

      const excelGroup = XTypeGroup(label: 'ملفات Excel', extensions: ['xlsx']);
      final file = await openFile(acceptedTypeGroups: [excelGroup]);

      if (file == null) {
        return;
      }

      final bytes = await File(file.path).readAsBytes();
      final workbook = excel.Excel.decodeBytes(normalizeExcelWorkbookRelationships(bytes));
      final importedQuestions = <Question>[];
      final questionsWithoutAnswersRows = <int>[];

      for (final tableName in workbook.tables.keys) {
        final table = workbook.tables[tableName];
        if (table == null) {
          continue;
        }

        for (var rowIndex = 0; rowIndex < table.rows.length; rowIndex++) {
          final row = table.rows[rowIndex];
          if (row.isEmpty) {
            continue;
          }

          final cells = row.map((cell) => cell?.value?.toString().trim() ?? '').where((value) => value.isNotEmpty).toList();

          if (cells.isEmpty) {
            continue;
          }

          final text = cells.first;
          if (text.isEmpty || text == 'السؤال') {
            continue;
          }

          final options = questionType == QuestionType.mcq ? cells.skip(1).toList() : const ['صح', 'خطأ'];

          if (questionType == QuestionType.mcq && options.isEmpty) {
            questionsWithoutAnswersRows.add(rowIndex + 1);
          }

          importedQuestions.add(Question(text: text, type: questionType, options: options));
        }
        break;
      }

      if (importedQuestions.isEmpty) {
        await _showImportError('لم يتم العثور على أسئلة صالحة داخل ملف Excel. تأكد أن أول عمود يحتوي على نص السؤال وأن أسئلة الاختيار لها خياران على الأقل.');
        return;
      }

      if (questionsWithoutAnswersRows.isNotEmpty) {
        final shouldContinue = await _confirmImportQuestionsWithoutAnswers(questionsWithoutAnswersRows);
        if (shouldContinue != true) {
          return;
        }
      }

      final banks = [...subjectQuestionBanks.value];
      final bankIndex = banks.indexWhere((bank) => bank.subjectKey == subject.displayLabel);
      if (bankIndex == -1) {
        banks.add(SubjectQuestionBank(subject: subject, questions: importedQuestions));
      } else {
        final bank = banks[bankIndex];
        banks[bankIndex] = SubjectQuestionBank(subject: bank.subject, questions: [...bank.questions, ...importedQuestions]);
      }

      subjectQuestionBanks.value = banks;
      syncQuestionBankFromSubjectBanks();

      setState(() {
        _importedFileName = file.name;
        _selectedSubjectBankKey = subject.displayLabel;
      });

      if (!mounted) {
        return;
      }

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Row(
            children: [
              const Icon(Icons.check_circle_outline, color: Colors.white),
              const SizedBox(width: 10),
              Text('تم استيراد ${importedQuestions.length} سؤال'),
            ],
          ),
        ),
      );
    } on ArgumentError catch (error) {
      await _showImportError('تعذر قراءة ملف Excel. تأكد أن الملف بصيغة xlsx وغير تالف.', error);
    } on FileSystemException catch (error) {
      await _showImportError('تعذر فتح الملف من الجهاز. تأكد أن الملف موجود ولديك صلاحية قراءته.', error);
    } on FormatException catch (error) {
      await _showImportError('تنسيق الملف غير صحيح أو غير مدعوم. اختر ملف Excel بصيغة xlsx.', error);
    } catch (error) {
      await _showImportError('حدثت مشكلة أثناء استيراد ملف Excel.', error);
    }
  }

  Future<bool?> _confirmImportQuestionsWithoutAnswers(List<int> rowNumbers) async {
    if (!mounted) {
      return false;
    }

    final message = rowNumbers.length > 5
        ? 'يوجد العديد من الصفوف التي لا تحتوي على خيارات. هل تود استكمال الاستيراد؟'
        : 'خلي بالك، في سؤال في الصف رقم ${rowNumbers.join(', ')} لا يحتوي على خيارات. هل تريد الاستمرار؟';

    return showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('أسئلة بدون خيارات'),
        content: Text(message),
        actions: [
          TextButton(onPressed: () => Navigator.of(context).pop(false), child: const Text('لا')),
          FilledButton(onPressed: () => Navigator.of(context).pop(true), child: const Text('تمام')),
        ],
      ),
    );
  }

  Future<void> _showImportError(String message, [Object? error]) async {
    if (!mounted) {
      return;
    }

    await showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('مشكلة في استيراد ملف Excel'),
        content: Text(error == null ? message : '$message\n\nتفاصيل المشكلة: $error'),
        actions: [FilledButton(onPressed: () => Navigator.of(context).pop(), child: const Text('حسنا'))],
      ),
    );
  }

  Future<bool?> _showNoSubjectsDialog() async {
    if (!mounted) {
      return false;
    }

    return showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('لا توجد مواد'),
        content: const Text('لا توجد مواد حتى الآن. هل تود إضافة مادة الآن؟'),
        actions: [
          TextButton(onPressed: () => Navigator.of(context).pop(false), child: const Text('لا')),
          FilledButton(onPressed: () => Navigator.of(context).pop(true), child: const Text('نعم')),
        ],
      ),
    );
  }

  Future<void> _deleteQuestion(Question question) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('حذف السؤال'),
        content: const Text('هل أنت متأكد أنك تريد حذف هذا السؤال؟'),
        actions: [
          TextButton(onPressed: () => Navigator.of(context).pop(false), child: const Text('إلغاء')),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            style: FilledButton.styleFrom(backgroundColor: const Color(0xFFB42318), foregroundColor: Colors.white),
            child: const Text('حذف'),
          ),
        ],
      ),
    );

    if (confirmed != true) {
      return;
    }

    subjectQuestionBanks.value = subjectQuestionBanks.value
        .map((bank) => SubjectQuestionBank(subject: bank.subject, questions: bank.questions.where((item) => item != question).toList()))
        .where((bank) => bank.questions.isNotEmpty)
        .toList();
    syncQuestionBankFromSubjectBanks();
  }

  Future<void> _editQuestion(Question question) async {
    final updatedQuestion = await showDialog<Question>(
      context: context,
      builder: (context) => EditQuestionDialog(question: question),
    );

    if (updatedQuestion == null) {
      return;
    }

    subjectQuestionBanks.value = subjectQuestionBanks.value
        .map((bank) => SubjectQuestionBank(subject: bank.subject, questions: bank.questions.map((item) => identical(item, question) ? updatedQuestion : item).toList()))
        .toList();
    syncQuestionBankFromSubjectBanks();
  }

  Future<void> _addQuestion() async {
    final subjects = teacherSubjects.value;
    if (subjects.isEmpty) {
      final shouldAddSubject = await _showNoSubjectsDialog();
      if (shouldAddSubject == true && mounted) {
        await Navigator.of(context).push(MaterialPageRoute<void>(builder: (context) => const MySubjectsScreen()));
      }
      return;
    }

    TeacherSubject? subject;
    if (_selectedSubjectBankKey != null) {
      for (final bank in subjectQuestionBanks.value) {
        if (bank.subjectKey == _selectedSubjectBankKey) {
          subject = bank.subject;
          break;
        }
      }
      if (subject == null) {
        for (final item in subjects) {
          if (item.displayLabel == _selectedSubjectBankKey) {
            subject = item;
            break;
          }
        }
      }
    } else {
      subject = await showDialog<TeacherSubject>(
        context: context,
        builder: (context) => SubjectPickerDialog(subjects: subjects),
      );
    }

    if (subject == null || !mounted) {
      return;
    }

    final question = await showDialog<Question>(
      context: context,
      builder: (context) => const EditQuestionDialog(
        title: 'إضافة سؤال',
        actionLabel: 'إضافة',
        question: Question(text: '', type: QuestionType.mcq, options: []),
      ),
    );

    if (question == null) {
      return;
    }

    final subjectLabel = subject.displayLabel;
    final banks = [...subjectQuestionBanks.value];
    final bankIndex = banks.indexWhere((bank) => bank.subjectKey == subjectLabel);
    if (bankIndex == -1) {
      banks.add(SubjectQuestionBank(subject: subject, questions: [question]));
    } else {
      final bank = banks[bankIndex];
      banks[bankIndex] = SubjectQuestionBank(subject: bank.subject, questions: [...bank.questions, question]);
    }

    subjectQuestionBanks.value = banks;
    syncQuestionBankFromSubjectBanks();
    setState(() => _selectedSubjectBankKey = subjectLabel);
    if (!mounted) {
      return;
    }
    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('تمت إضافة السؤال')));
  }

  Widget _buildQuestionBanksGrid(List<SubjectQuestionBank> banks) {
    return GridView.builder(
      gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(maxCrossAxisExtent: 300, mainAxisSpacing: 16, crossAxisSpacing: 16, childAspectRatio: 1.15),
      itemCount: banks.length,
      itemBuilder: (context, index) {
        final bank = banks[index];
        return Card(
          elevation: 0,
          color: Colors.white,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(8),
            side: const BorderSide(color: Color(0xFFD6E3E0)),
          ),
          child: InkWell(
            borderRadius: BorderRadius.circular(8),
            onTap: () => setState(() => _selectedSubjectBankKey = bank.subjectKey),
            child: Padding(
              padding: const EdgeInsets.all(18),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Icon(Icons.folder_copy_outlined, color: Color(0xFF0F766E), size: 42),
                  const SizedBox(height: 14),
                  Text(
                    bank.subject.displayLabel,
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.titleMedium?.copyWith(color: const Color(0xFF143C37), fontWeight: FontWeight.w800),
                  ),
                  const SizedBox(height: 10),
                  Text(
                    '${bank.questionCount} سؤال',
                    style: Theme.of(context).textTheme.bodyLarge?.copyWith(color: const Color(0xFF526865), fontWeight: FontWeight.w700),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: _selectedSubjectBankKey == null,
      onPopInvokedWithResult: (didPop, result) {
        if (!didPop && _selectedSubjectBankKey != null) {
          setState(() => _selectedSubjectBankKey = null);
        }
      },
      child: Scaffold(
        appBar: AppBar(
          actions: [
            Padding(
              padding: const EdgeInsetsDirectional.only(end: 24),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  OutlinedButton.icon(
                    onPressed: _addQuestion,
                    icon: const Icon(Icons.add_circle_outline),
                    label: const Text('إضافة سؤال'),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: Colors.white,
                      side: const BorderSide(color: Colors.white70),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                    ),
                  ),
                  const SizedBox(width: 10),
                  FilledButton.icon(
                    onPressed: _importQuestions,
                    icon: const Icon(Icons.upload_file_outlined),
                    label: const Text('استيراد أسئلة'),
                    style: FilledButton.styleFrom(
                      backgroundColor: Colors.white,
                      foregroundColor: const Color(0xFF0F766E),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        body: SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            _selectedSubjectBankKey ?? 'بنك الأسئلة',
                            style: Theme.of(context).textTheme.headlineMedium?.copyWith(color: const Color(0xFF143C37), fontWeight: FontWeight.w800),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            _importedFileName == null ? 'استورد ملف Excel لإضافة الأسئلة.' : 'آخر ملف تم استيراده: $_importedFileName',
                            style: Theme.of(context).textTheme.bodyLarge?.copyWith(color: const Color(0xFF526865)),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 24),
                Expanded(
                  child: ValueListenableBuilder<List<Question>>(
                    valueListenable: questionBank,
                    builder: (context, questions, child) {
                      final banks = subjectQuestionBanks.value;
                      if (questions.isEmpty) {
                        return Center(
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(Icons.quiz_outlined, color: Color(0xFF0F766E), size: 64),
                              const SizedBox(height: 14),
                              Text(
                                'لا توجد أسئلة حتى الآن',
                                style: Theme.of(context).textTheme.titleLarge?.copyWith(color: const Color(0xFF143C37), fontWeight: FontWeight.w800),
                              ),
                              const SizedBox(height: 8),
                              Text(
                                'استخدم زر استيراد الأسئلة لإضافة أسئلة من ملف Excel.',
                                textAlign: TextAlign.center,
                                style: Theme.of(context).textTheme.bodyLarge?.copyWith(color: const Color(0xFF526865)),
                              ),
                            ],
                          ),
                        );
                      }

                      if (_selectedSubjectBankKey == null) {
                        return _buildQuestionBanksGrid(banks);
                      }

                      final selectedBanks = banks.where((bank) => bank.subjectKey == _selectedSubjectBankKey).toList();
                      if (selectedBanks.isEmpty) {
                        WidgetsBinding.instance.addPostFrameCallback((_) {
                          if (mounted) {
                            setState(() => _selectedSubjectBankKey = null);
                          }
                        });
                        return _buildQuestionBanksGrid(banks);
                      }

                      final sourceQuestions = _questionsForSelectedBank(questions);
                      final searchText = _searchController.text.trim();
                      final filteredQuestions = sourceQuestions.where((question) {
                        final matchesFilter = switch (_selectedFilter) {
                          QuestionBankFilter.all => true,
                          QuestionBankFilter.mcq => question.type == QuestionType.mcq,
                          QuestionBankFilter.trueFalse => question.type == QuestionType.trueFalse,
                          QuestionBankFilter.damaged => _isDamagedQuestion(question),
                        };
                        final matchesSearch = searchText.isEmpty || question.text.contains(searchText);
                        return matchesFilter && matchesSearch;
                      }).toList();

                      return Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Wrap(
                            spacing: 12,
                            runSpacing: 12,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            children: [
                              SizedBox(
                                width: 260,
                                child: DropdownButtonFormField<QuestionBankFilter>(
                                  key: ValueKey(_selectedFilter),
                                  initialValue: _selectedFilter,
                                  decoration: const InputDecoration(labelText: 'فلتر الأسئلة', prefixIcon: Icon(Icons.filter_list)),
                                  items: QuestionBankFilter.values.map((filter) => DropdownMenuItem<QuestionBankFilter>(value: filter, child: Text(_filterLabel(filter, sourceQuestions)))).toList(),
                                  onChanged: (value) {
                                    if (value == null) {
                                      return;
                                    }
                                    setState(() => _selectedFilter = value);
                                  },
                                ),
                              ),
                              SizedBox(
                                width: 360,
                                child: TextField(
                                  controller: _searchController,
                                  decoration: InputDecoration(
                                    labelText: 'بحث في الأسئلة',
                                    prefixIcon: const Icon(Icons.search),
                                    suffixIcon: searchText.isEmpty
                                        ? null
                                        : IconButton(
                                            tooltip: 'مسح البحث',
                                            onPressed: () {
                                              _searchController.clear();
                                              setState(() {});
                                            },
                                            icon: const Icon(Icons.close),
                                          ),
                                  ),
                                  onChanged: (_) => setState(() {}),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 18),
                          Expanded(
                            child: filteredQuestions.isEmpty
                                ? Center(
                                    child: Text('لا توجد أسئلة مطابقة لهذا الفلتر', style: Theme.of(context).textTheme.titleMedium?.copyWith(color: const Color(0xFF526865))),
                                  )
                                : GridView.builder(
                                    gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(maxCrossAxisExtent: 430, mainAxisSpacing: 16, crossAxisSpacing: 16, mainAxisExtent: 280),
                                    itemCount: filteredQuestions.length,
                                    itemBuilder: (context, index) {
                                      final question = filteredQuestions[index];
                                      final hasMissingOptions = question.type == QuestionType.mcq && question.options.length < 2;
                                      return Card(
                                        elevation: 0,
                                        color: hasMissingOptions ? const Color(0xFFFFF9DB) : Colors.white,
                                        shape: RoundedRectangleBorder(
                                          borderRadius: BorderRadius.circular(8),
                                          side: BorderSide(color: hasMissingOptions ? const Color(0xFFFACC15) : const Color(0xFFD6E3E0)),
                                        ),
                                        child: Padding(
                                          padding: const EdgeInsets.all(16),
                                          child: Column(
                                            crossAxisAlignment: CrossAxisAlignment.stretch,
                                            children: [
                                              Row(
                                                crossAxisAlignment: CrossAxisAlignment.start,
                                                children: [
                                                  Column(
                                                    children: [
                                                      CircleAvatar(
                                                        radius: 20,
                                                        backgroundColor: hasMissingOptions ? const Color(0xFFFEF3C7) : const Color(0xFFE0F2F1),
                                                        foregroundColor: hasMissingOptions ? const Color(0xFF92400E) : const Color(0xFF0F766E),
                                                        child: Text('${index + 1}'),
                                                      ),
                                                    ],
                                                  ),
                                                  const Spacer(),
                                                  if (hasMissingOptions)
                                                    const Padding(
                                                      padding: EdgeInsets.only(top: 10),
                                                      child: Icon(Icons.warning_amber_rounded, size: 22, color: Color(0xFFB45309)),
                                                    ),
                                                  IconButton(tooltip: 'تعديل السؤال', onPressed: () => _editQuestion(question), icon: const Icon(Icons.edit_outlined), color: const Color(0xFF0F766E)),
                                                  IconButton(tooltip: 'حذف السؤال', onPressed: () => _deleteQuestion(question), icon: const Icon(Icons.delete_outline), color: const Color(0xFFB42318)),
                                                ],
                                              ),
                                              Expanded(
                                                child: SingleChildScrollView(
                                                  child: Column(
                                                    crossAxisAlignment: CrossAxisAlignment.stretch,
                                                    children: [
                                                      Text(
                                                        question.text,
                                                        style: Theme.of(context).textTheme.titleMedium?.copyWith(color: const Color(0xFF143C37), fontWeight: FontWeight.w800),
                                                      ),
                                                      if (question.options.isNotEmpty) ...[
                                                        const SizedBox(height: 14),
                                                        Wrap(
                                                          spacing: 8,
                                                          runSpacing: 8,
                                                          children: question.options
                                                              .map(
                                                                (option) => Container(
                                                                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                                                                  decoration: BoxDecoration(
                                                                    color: const Color(0xFFF7FAF9),
                                                                    borderRadius: BorderRadius.circular(8),
                                                                    border: Border.all(color: const Color(0xFFD6E3E0)),
                                                                  ),
                                                                  child: Text(
                                                                    option,
                                                                    style: const TextStyle(color: Color(0xFF143C37), fontWeight: FontWeight.w600),
                                                                  ),
                                                                ),
                                                              )
                                                              .toList(),
                                                        ),
                                                      ],
                                                    ],
                                                  ),
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                      );
                                    },
                                  ),
                          ),
                        ],
                      );
                    },
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class SubjectPickerDialog extends StatelessWidget {
  const SubjectPickerDialog({super.key, required this.subjects});

  final List<TeacherSubject> subjects;

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('اختيار المادة'),
      content: SizedBox(
        width: 420,
        child: ListView.separated(
          shrinkWrap: true,
          itemCount: subjects.length,
          separatorBuilder: (context, index) => const SizedBox(height: 8),
          itemBuilder: (context, index) {
            final subject = subjects[index];
            return ListTile(
              leading: const Icon(Icons.menu_book_outlined, color: Color(0xFF0F766E)),
              title: Text(subject.name),
              subtitle: Text('${subject.grade} - ${subject.term}'),
              onTap: () => Navigator.of(context).pop(subject),
            );
          },
        ),
      ),
      actions: [TextButton(onPressed: () => Navigator.of(context).pop(), child: const Text('إلغاء'))],
    );
  }
}

class EditQuestionDialog extends StatefulWidget {
  const EditQuestionDialog({super.key, required this.question, this.title = 'تعديل السؤال', this.actionLabel = 'حفظ'});

  final Question question;
  final String title;
  final String actionLabel;

  @override
  State<EditQuestionDialog> createState() => _EditQuestionDialogState();
}

class _EditQuestionDialogState extends State<EditQuestionDialog> {
  late final TextEditingController _questionController;
  late final List<TextEditingController> _optionControllers;

  @override
  void initState() {
    super.initState();
    _questionController = TextEditingController(text: widget.question.text);
    _optionControllers = widget.question.options.map((option) => TextEditingController(text: option)).toList();
  }

  @override
  void dispose() {
    _questionController.dispose();
    for (final controller in _optionControllers) {
      controller.dispose();
    }
    super.dispose();
  }

  Future<void> _save() async {
    final questionText = _questionController.text.trim();
    final options = _optionControllers.map((controller) => controller.text.trim()).where((option) => option.isNotEmpty).toList();

    if (questionText.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('اكتب نص السؤال')));
      return;
    }

    if (options.length <= 1) {
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('تنبيه'),
          content: const Text('السؤال يحتوي على إجابة واحدة أو أقل، وهذا غير صحيح لأسئلة الاختيار. هل تريد الحفظ؟'),
          actions: [
            TextButton(onPressed: () => Navigator.of(context).pop(false), child: const Text('إلغاء')),
            FilledButton(onPressed: () => Navigator.of(context).pop(true), child: const Text('حفظ')),
          ],
        ),
      );

      if (confirmed != true || !mounted) {
        return;
      }
    }

    Navigator.of(context).pop(widget.question.copyWith(text: questionText, options: options));
  }

  void _addOption() {
    if (_optionControllers.length >= 4) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('الحد الأقصى 4 إجابات')));
      return;
    }

    setState(() => _optionControllers.add(TextEditingController()));
  }

  void _removeOption(int index) {
    final controller = _optionControllers.removeAt(index);
    controller.dispose();
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(widget.title),
      content: SizedBox(
        width: 520,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              TextField(
                controller: _questionController,
                maxLines: 4,
                minLines: 2,
                decoration: const InputDecoration(labelText: 'نص السؤال', prefixIcon: Icon(Icons.quiz_outlined)),
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  Expanded(
                    child: Text('الإجابات', style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800)),
                  ),
                  IconButton(tooltip: 'إضافة إجابة', onPressed: _optionControllers.length >= 4 ? null : _addOption, icon: const Icon(Icons.add_circle_outline)),
                ],
              ),
              const SizedBox(height: 8),
              if (_optionControllers.isEmpty)
                Text('لا توجد إجابات', style: Theme.of(context).textTheme.bodyMedium?.copyWith(color: const Color(0xFF526865)))
              else
                ..._optionControllers.asMap().entries.map((entry) {
                  final index = entry.key;
                  final controller = entry.value;
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: controller,
                            decoration: InputDecoration(labelText: 'إجابة ${index + 1}', prefixIcon: const Icon(Icons.check_circle_outline)),
                          ),
                        ),
                        const SizedBox(width: 8),
                        IconButton(tooltip: 'حذف الإجابة', onPressed: () => _removeOption(index), icon: const Icon(Icons.remove_circle_outline), color: const Color(0xFFB42318)),
                      ],
                    ),
                  );
                }),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.of(context).pop(), child: const Text('إلغاء')),
        FilledButton(onPressed: _save, child: Text(widget.actionLabel)),
      ],
    );
  }
}

class QuestionTypeDialog extends StatelessWidget {
  const QuestionTypeDialog({super.key});

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('نوع الأسئلة'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('اختار فورمات ملف Excel قبل الاستيراد.', style: Theme.of(context).textTheme.bodyMedium?.copyWith(color: const Color(0xFF526865))),
          const SizedBox(height: 16),
          ListTile(
            leading: const Icon(Icons.checklist_outlined),
            title: const Text('اختيار من متعدد'),
            subtitle: const Text('العمود الأول للسؤال، وباقي الأعمدة للاختيارات'),
            onTap: () => Navigator.of(context).pop(QuestionType.mcq),
          ),
          const SizedBox(height: 8),
          ListTile(
            leading: const Icon(Icons.rule_outlined),
            title: const Text('صح وخطأ'),
            subtitle: const Text('العمود الأول للسؤال، والاختيارات تضاف تلقائيا'),
            onTap: () => Navigator.of(context).pop(QuestionType.trueFalse),
          ),
        ],
      ),
      actions: [TextButton(onPressed: () => Navigator.of(context).pop(), child: const Text('إلغاء'))],
    );
  }
}

class CreateExamScreen extends StatefulWidget {
  const CreateExamScreen({super.key});

  @override
  State<CreateExamScreen> createState() => _CreateExamScreenState();
}

class _CreateExamScreenState extends State<CreateExamScreen> {
  final Set<int> _selectedIndexes = {};
  QuestionType? _selectedFilter;
  String? _selectedBankKey;

  SubjectQuestionBank? _selectedBankFrom(List<SubjectQuestionBank> banks) {
    final selectedKey = _selectedBankKey;
    if (selectedKey == null) {
      return null;
    }

    for (final bank in banks) {
      if (bank.subjectKey == selectedKey) {
        return bank;
      }
    }

    return null;
  }

  void _selectBank(SubjectQuestionBank bank) {
    setState(() {
      _selectedBankKey = bank.subjectKey;
      _selectedIndexes.clear();
      _selectedFilter = null;
    });
  }

  Future<void> _confirmQuestions() async {
    final selectedBank = _selectedBankFrom(subjectQuestionBanks.value);
    if (selectedBank == null) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('اختار بنك الأسئلة الأول')));
      return;
    }

    if (_selectedIndexes.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('اختار سؤال واحد على الأقل')));
      return;
    }

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('تأكيد عدد الأسئلة'),
        content: Text('هل أنت متأكد من اختيار ${_selectedIndexes.length} سؤال؟'),
        actions: [
          TextButton(onPressed: () => Navigator.of(context).pop(false), child: const Text('إلغاء')),
          FilledButton(onPressed: () => Navigator.of(context).pop(true), child: const Text('متأكد')),
        ],
      ),
    );

    if (confirmed != true || !mounted) {
      return;
    }

    final examDetails = await showDialog<ExamDetails>(
      context: context,
      builder: (context) => ExamDetailsDialog(subject: selectedBank.subject.displayLabel, term: selectedBank.subject.term),
    );

    if (examDetails == null || !mounted) {
      return;
    }

    await _exportExamPdf(examDetails, selectedBank.questions);
  }

  Future<void> _exportExamPdf(ExamDetails details, List<Question> questions) async {
    final selectedQuestions = _selectedIndexes.toList()..sort();
    final fileName = '${_safeFileName(details.subject)}_exam.pdf';
    final saveLocation = await getSaveLocation(suggestedName: fileName);

    if (saveLocation == null) {
      return;
    }

    final document = pw.Document();
    final font = await _loadArabicFont();
    final logoBytes = await rootBundle.load(appLogoAsset);
    final logoImage = pw.MemoryImage(logoBytes.buffer.asUint8List());
    final selectedQuestionModels = selectedQuestions.map((index) => questions[index]).toList();
    final mcqQuestions = selectedQuestionModels.where((question) => question.type == QuestionType.mcq).toList();
    final trueFalseQuestions = selectedQuestionModels.where((question) => question.type == QuestionType.trueFalse).toList();

    document.addPage(
      pw.MultiPage(
        pageTheme: pw.PageTheme(
          pageFormat: PdfPageFormat.a4,
          margin: const pw.EdgeInsets.all(42),
          textDirection: pw.TextDirection.rtl,
          theme: pw.ThemeData.withFont(base: font, bold: font),
          buildBackground: (context) => pw.Container(
            decoration: pw.BoxDecoration(border: pw.Border.all(color: PdfColors.grey700, width: 1.2)),
          ),
        ),
        maxPages: 100,
        build: (context) => [_buildExamHeader(details, logoImage), pw.SizedBox(height: 18), ..._buildQuestionSections(mcqQuestions, trueFalseQuestions)],
      ),
    );

    await File(saveLocation.path).writeAsBytes(await document.save());

    if (!mounted) {
      return;
    }

    final exportedFileName = saveLocation.path.split(Platform.pathSeparator).last;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('تم إنشاء ملف الامتحان: $exportedFileName')));
  }

  pw.Widget _buildExamHeader(ExamDetails details, pw.ImageProvider logoImage) {
    return pw.Container(
      decoration: pw.BoxDecoration(border: pw.Border.all(color: PdfColors.grey700, width: 1)),
      child: pw.Column(
        children: [
          pw.Row(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              pw.Expanded(
                flex: 5,
                child: pw.Column(
                  children: [
                    pw.Container(
                      height: 88,
                      padding: const pw.EdgeInsets.all(8),
                      child: pw.Column(
                        mainAxisAlignment: pw.MainAxisAlignment.center,
                        children: [
                          pw.Text(details.subject, style: pw.TextStyle(fontSize: 22, fontWeight: pw.FontWeight.bold)),
                          pw.SizedBox(height: 8),
                          pw.Text('مدة الامتحان: ${formatDuration(details.durationMinutes)}', style: const pw.TextStyle(fontSize: 12)),
                        ],
                      ),
                    ),
                    pw.Container(height: 1, color: PdfColors.grey700),
                    pw.Container(
                      height: 44,
                      padding: const pw.EdgeInsets.symmetric(horizontal: 12),
                      alignment: pw.Alignment.centerRight,
                      child: pw.Text('الاسم:', style: pw.TextStyle(fontSize: 15, fontWeight: pw.FontWeight.bold)),
                    ),
                  ],
                ),
              ),
              pw.Expanded(
                flex: 3,
                child: pw.Column(
                  children: [
                    pw.Container(
                      height: 88,
                      padding: const pw.EdgeInsets.all(8),
                      child: pw.Column(
                        mainAxisAlignment: pw.MainAxisAlignment.center,
                        children: [
                          pw.Text(details.term, style: pw.TextStyle(fontSize: 11, fontWeight: pw.FontWeight.bold)),
                          pw.SizedBox(height: 4),
                          pw.Text('2025 / 2026', style: const pw.TextStyle(fontSize: 10)),
                        ],
                      ),
                    ),
                    pw.Container(height: 1, color: PdfColors.grey700),
                    pw.Container(
                      height: 44,
                      padding: const pw.EdgeInsets.symmetric(horizontal: 12),
                      decoration: const pw.BoxDecoration(
                        border: pw.Border(right: pw.BorderSide(color: PdfColors.grey700, width: 1)),
                      ),
                      alignment: pw.Alignment.centerRight,
                      child: pw.Text('الدرجة:', style: pw.TextStyle(fontSize: 15, fontWeight: pw.FontWeight.bold)),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  List<pw.Widget> _buildQuestionSections(List<Question> mcqQuestions, List<Question> trueFalseQuestions) {
    final widgets = <pw.Widget>[];
    var questionNumber = 1;

    if (mcqQuestions.isNotEmpty) {
      widgets.add(_buildSectionTitle('أولا: أسئلة الاختيار من متعدد'));
      for (final question in mcqQuestions) {
        widgets.add(_buildExamQuestion(questionNumber, question));
        questionNumber++;
      }
    }

    if (trueFalseQuestions.isNotEmpty) {
      widgets.add(_buildSectionTitle('ثانيا: أسئلة الصح والخطأ'));
      for (final question in trueFalseQuestions) {
        widgets.add(_buildExamQuestion(questionNumber, question));
        questionNumber++;
      }
    }

    return widgets;
  }

  pw.Widget _buildSectionTitle(String title) {
    return pw.Padding(
      padding: const pw.EdgeInsets.only(bottom: 10, top: 4, right: 12),
      child: pw.Text('$title:', style: pw.TextStyle(fontSize: 14, fontWeight: pw.FontWeight.bold)),
    );
  }

  pw.Widget _buildExamQuestion(int number, Question question) {
    return pw.Padding(
      padding: const pw.EdgeInsets.only(bottom: 14, right: 14, left: 14),
      child: pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.stretch,
        children: [
          pw.Row(
            crossAxisAlignment: pw.CrossAxisAlignment.center,
            children: [pw.Expanded(child: pw.Text('$number. ${question.text}', style: const pw.TextStyle(fontSize: 11.5)))],
          ),
          pw.SizedBox(height: 10),
          _buildExamOptions(question.options),
          pw.SizedBox(height: 12),
          pw.Container(height: .7, color: PdfColors.grey300),
        ],
      ),
    );
  }

  pw.Widget _buildExamOptions(List<String> options) {
    return pw.Row(
      mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
      crossAxisAlignment: pw.CrossAxisAlignment.start,
      children: options.asMap().entries.map((entry) {
        return pw.Expanded(
          child: pw.Padding(
            padding: const pw.EdgeInsets.symmetric(horizontal: 3),
            child: pw.Row(
              mainAxisSize: pw.MainAxisSize.min,
              children: [
                _buildOptionNumber(entry.key + 1),
                pw.SizedBox(width: 5),
                pw.Expanded(child: pw.Text(entry.value, style: const pw.TextStyle(fontSize: 11), maxLines: 2)),
              ],
            ),
          ),
        );
      }).toList(),
    );
  }

  pw.Widget _buildOptionNumber(int number) {
    return pw.Container(
      width: 16,
      height: 16,
      padding: const pw.EdgeInsets.only(bottom: 1),
      alignment: pw.Alignment.center,
      decoration: pw.BoxDecoration(
        shape: pw.BoxShape.circle,
        border: pw.Border.all(color: PdfColors.grey800, width: .8),
      ),
      child: pw.Center(
        child: pw.Text('$number', textAlign: pw.TextAlign.center, style: const pw.TextStyle(fontSize: 8)),
      ),
    );
  }

  Future<pw.Font> _loadArabicFont() async {
    final windowsFont = File(r'C:\Windows\Fonts\arial.ttf');
    if (await windowsFont.exists()) {
      final bytes = await windowsFont.readAsBytes();
      return pw.Font.ttf(ByteData.sublistView(bytes));
    }
    return pw.Font.helvetica();
  }

  String _safeFileName(String value) {
    final name = value.trim().replaceAll(RegExp(r'[\\/:*?"<>|]+'), '_');
    return name.isEmpty ? 'exam' : name;
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: _selectedBankKey == null,
      onPopInvokedWithResult: (didPop, result) {
        if (!didPop && _selectedBankKey != null) {
          setState(() {
            _selectedBankKey = null;
            _selectedIndexes.clear();
            _selectedFilter = null;
          });
        }
      },
      child: Scaffold(
        appBar: AppBar(),
        body: SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: ValueListenableBuilder<List<SubjectQuestionBank>>(
              valueListenable: subjectQuestionBanks,
              builder: (context, banks, child) {
                final availableBanks = banks.where((bank) => bank.questions.isNotEmpty).toList();
                if (availableBanks.isEmpty) {
                  return Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(Icons.quiz_outlined, color: Color(0xFF0F766E), size: 64),
                        const SizedBox(height: 14),
                        Text(
                          'لا توجد بنوك أسئلة',
                          style: Theme.of(context).textTheme.titleLarge?.copyWith(color: const Color(0xFF143C37), fontWeight: FontWeight.w800),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          'استورد أسئلة من شاشة بنك الأسئلة قبل إنشاء امتحان.',
                          textAlign: TextAlign.center,
                          style: Theme.of(context).textTheme.bodyLarge?.copyWith(color: const Color(0xFF526865)),
                        ),
                      ],
                    ),
                  );
                }

                final selectedBank = _selectedBankFrom(availableBanks);
                if (selectedBank == null) {
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        'اختار بنك الأسئلة',
                        style: Theme.of(context).textTheme.headlineMedium?.copyWith(color: const Color(0xFF143C37), fontWeight: FontWeight.w800),
                      ),
                      const SizedBox(height: 8),
                      Text('اختار المادة التي تريد إنشاء الامتحان منها.', style: Theme.of(context).textTheme.bodyLarge?.copyWith(color: const Color(0xFF526865))),
                      const SizedBox(height: 24),
                      Expanded(
                        child: GridView.builder(
                          gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(maxCrossAxisExtent: 300, mainAxisSpacing: 16, crossAxisSpacing: 16, childAspectRatio: 1.15),
                          itemCount: availableBanks.length,
                          itemBuilder: (context, index) {
                            final bank = availableBanks[index];
                            return Card(
                              elevation: 0,
                              color: Colors.white,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(8),
                                side: const BorderSide(color: Color(0xFFD6E3E0)),
                              ),
                              child: InkWell(
                                borderRadius: BorderRadius.circular(8),
                                onTap: () => _selectBank(bank),
                                child: Padding(
                                  padding: const EdgeInsets.all(18),
                                  child: Column(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    children: [
                                      const Icon(Icons.folder_copy_outlined, color: Color(0xFF0F766E), size: 42),
                                      const SizedBox(height: 14),
                                      Text(
                                        bank.subject.displayLabel,
                                        textAlign: TextAlign.center,
                                        style: Theme.of(context).textTheme.titleMedium?.copyWith(color: const Color(0xFF143C37), fontWeight: FontWeight.w800),
                                      ),
                                      const SizedBox(height: 10),
                                      Text(
                                        '${bank.questionCount} سؤال',
                                        style: Theme.of(context).textTheme.bodyLarge?.copyWith(color: const Color(0xFF526865), fontWeight: FontWeight.w700),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            );
                          },
                        ),
                      ),
                    ],
                  );
                }

                final questions = selectedBank.questions;
                if (questions.isEmpty) {
                  return Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(Icons.quiz_outlined, color: Color(0xFF0F766E), size: 64),
                        const SizedBox(height: 14),
                        Text(
                          'لا توجد أسئلة في بنك الأسئلة',
                          style: Theme.of(context).textTheme.titleLarge?.copyWith(color: const Color(0xFF143C37), fontWeight: FontWeight.w800),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          'استورد الأسئلة من بنك الأسئلة قبل إنشاء امتحان.',
                          textAlign: TextAlign.center,
                          style: Theme.of(context).textTheme.bodyLarge?.copyWith(color: const Color(0xFF526865)),
                        ),
                      ],
                    ),
                  );
                }

                final visibleEntries = questions.asMap().entries.where((entry) {
                  return _selectedFilter == null || entry.value.type == _selectedFilter;
                }).toList();

                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      selectedBank.subject.displayLabel,
                      style: Theme.of(context).textTheme.headlineMedium?.copyWith(color: const Color(0xFF143C37), fontWeight: FontWeight.w800),
                    ),
                    const SizedBox(height: 8),
                    Text('تم اختيار ${_selectedIndexes.length} من ${questions.length} سؤال', style: Theme.of(context).textTheme.bodyLarge?.copyWith(color: const Color(0xFF526865))),
                    const SizedBox(height: 18),
                    Wrap(
                      spacing: 10,
                      runSpacing: 10,
                      children: [
                        ChoiceChip(label: Text('الكل (${questions.length})'), selected: _selectedFilter == null, onSelected: (_) => setState(() => _selectedFilter = null)),
                        ChoiceChip(
                          label: Text('اختيارات (${questions.where((question) => question.type == QuestionType.mcq).length})'),
                          selected: _selectedFilter == QuestionType.mcq,
                          onSelected: (_) => setState(() => _selectedFilter = QuestionType.mcq),
                        ),
                        ChoiceChip(
                          label: Text('صح وخطأ (${questions.where((question) => question.type == QuestionType.trueFalse).length})'),
                          selected: _selectedFilter == QuestionType.trueFalse,
                          onSelected: (_) => setState(() => _selectedFilter = QuestionType.trueFalse),
                        ),
                      ],
                    ),
                    const SizedBox(height: 18),
                    Expanded(
                      child: visibleEntries.isEmpty
                          ? Center(
                              child: Text('لا توجد أسئلة مطابقة لهذا الفلتر', style: Theme.of(context).textTheme.titleMedium?.copyWith(color: const Color(0xFF526865))),
                            )
                          : ListView.separated(
                              itemCount: visibleEntries.length,
                              separatorBuilder: (context, index) => const SizedBox(height: 10),
                              itemBuilder: (context, index) {
                                final originalIndex = visibleEntries[index].key;
                                final question = visibleEntries[index].value;
                                final isSelected = _selectedIndexes.contains(originalIndex);

                                return Card(
                                  elevation: 0,
                                  color: Colors.white,
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(8),
                                    side: BorderSide(color: isSelected ? const Color(0xFF0F766E) : const Color(0xFFD6E3E0)),
                                  ),
                                  child: CheckboxListTile(
                                    value: isSelected,
                                    onChanged: (value) {
                                      setState(() {
                                        if (value == true) {
                                          _selectedIndexes.add(originalIndex);
                                        } else {
                                          _selectedIndexes.remove(originalIndex);
                                        }
                                      });
                                    },
                                    title: Text(question.text),
                                    subtitle: Padding(padding: const EdgeInsets.only(top: 8), child: Text(question.options.join(' - '))),
                                    controlAffinity: ListTileControlAffinity.leading,
                                  ),
                                );
                              },
                            ),
                    ),
                    const SizedBox(height: 16),
                    FilledButton.icon(
                      onPressed: _confirmQuestions,
                      icon: const Icon(Icons.picture_as_pdf_outlined),
                      label: const Text('إنشاء الامتحان PDF'),
                      style: FilledButton.styleFrom(
                        minimumSize: const Size.fromHeight(52),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                      ),
                    ),
                  ],
                );
              },
            ),
          ),
        ),
      ),
    );
  }
}

class ExamDetails {
  const ExamDetails({required this.subject, required this.term, required this.durationMinutes});

  final String subject;
  final String term;
  final int durationMinutes;
}

class ExamDetailsDialog extends StatefulWidget {
  const ExamDetailsDialog({super.key, required this.subject, required this.term});

  final String subject;
  final String term;

  @override
  State<ExamDetailsDialog> createState() => _ExamDetailsDialogState();
}

class _ExamDetailsDialogState extends State<ExamDetailsDialog> {
  int _durationMinutes = 60;
  late final FixedExtentScrollController _durationController;

  List<int> get _durations => List<int>.generate(24, (index) => (index + 1) * 15);

  @override
  void initState() {
    super.initState();
    _durationController = FixedExtentScrollController(initialItem: 3);
  }

  @override
  void dispose() {
    _durationController.dispose();
    super.dispose();
  }

  void _confirm() {
    Navigator.of(context).pop(ExamDetails(subject: widget.subject, term: widget.term, durationMinutes: _durationMinutes));
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('بيانات الامتحان'),
      content: SizedBox(
        width: 420,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: const Color(0xFFF7FAF9),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: const Color(0xFFD6E3E0)),
              ),
              child: Row(
                children: [
                  const Icon(Icons.menu_book_outlined, color: Color(0xFF0F766E)),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      widget.subject,
                      style: Theme.of(context).textTheme.titleMedium?.copyWith(color: const Color(0xFF143C37), fontWeight: FontWeight.w800),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 18),
            Text('مدة الامتحان', style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800)),
            const SizedBox(height: 8),
            Container(
              height: 150,
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: const Color(0xFFD6E3E0)),
              ),
              child: ListWheelScrollView.useDelegate(
                controller: _durationController,
                itemExtent: 44,
                physics: const FixedExtentScrollPhysics(),
                onSelectedItemChanged: (index) {
                  setState(() => _durationMinutes = _durations[index]);
                },
                childDelegate: ListWheelChildBuilderDelegate(
                  childCount: _durations.length,
                  builder: (context, index) {
                    final minutes = _durations[index];
                    final isSelected = minutes == _durationMinutes;

                    return Center(
                      child: Text(
                        formatDuration(minutes),
                        style: Theme.of(
                          context,
                        ).textTheme.titleMedium?.copyWith(color: isSelected ? const Color(0xFF0F766E) : const Color(0xFF526865), fontWeight: isSelected ? FontWeight.w800 : FontWeight.w500),
                      ),
                    );
                  },
                ),
              ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.of(context).pop(), child: const Text('إلغاء')),
        FilledButton(onPressed: _confirm, child: const Text('إنشاء PDF')),
      ],
    );
  }
}

String formatDuration(int minutes) {
  if (minutes < 60) {
    return '$minutes دقيقة';
  }

  final hours = minutes ~/ 60;
  final remainingMinutes = minutes % 60;
  final hourText = hours == 1 ? 'ساعة' : '$hours ساعات';

  if (remainingMinutes == 0) {
    return hourText;
  }

  return '$hourText و$remainingMinutes دقيقة';
}

class UserProfile {
  const UserProfile({required this.firstName, required this.lastName, required this.phone, required this.email, this.imagePath});

  final String firstName;
  final String lastName;
  final String phone;
  final String email;
  final String? imagePath;

  String get displayName => capitalizeWords('$firstName $lastName');

  UserProfile copyWith({String? firstName, String? lastName, String? phone, String? email, String? imagePath}) {
    return UserProfile(firstName: firstName ?? this.firstName, lastName: lastName ?? this.lastName, phone: phone ?? this.phone, email: email ?? this.email, imagePath: imagePath ?? this.imagePath);
  }
}

class UserAvatar extends StatelessWidget {
  const UserAvatar({super.key, required this.profile, required this.radius});

  final UserProfile profile;
  final double radius;

  @override
  Widget build(BuildContext context) {
    final displayName = profile.displayName;
    final userInitial = displayName.isNotEmpty ? displayName[0].toUpperCase() : '?';
    final imagePath = profile.imagePath;

    return CircleAvatar(
      radius: radius,
      backgroundColor: const Color(0xFFE0F2F1),
      backgroundImage: imagePath == null ? null : FileImage(File(imagePath)),
      child: imagePath == null
          ? Text(
              userInitial,
              style: Theme.of(context).textTheme.headlineMedium?.copyWith(color: const Color(0xFF0F766E), fontWeight: FontWeight.w800),
            )
          : null,
    );
  }
}

class AppDrawer extends StatelessWidget {
  const AppDrawer({super.key, required this.profile, required this.options, required this.onProfileUpdated});

  final UserProfile profile;
  final List<DashboardOption> options;
  final ValueChanged<UserProfile> onProfileUpdated;

  Future<void> _logout(BuildContext context) async {
    await SessionStore.clearLogin();
    if (!context.mounted) {
      return;
    }

    Navigator.of(context).pushReplacement(MaterialPageRoute<void>(builder: (context) => const LoginScreen()));
  }

  Future<void> _openUpdateUser(BuildContext context) async {
    Navigator.of(context).pop();
    final updatedProfile = await Navigator.of(context).push<UserProfile>(MaterialPageRoute<UserProfile>(builder: (context) => UpdateUserScreen(profile: profile)));

    if (updatedProfile != null) {
      onProfileUpdated(updatedProfile);
    }
  }

  @override
  Widget build(BuildContext context) {
    final displayName = profile.displayName;

    return Drawer(
      child: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 24, 20, 18),
              child: Column(
                children: [
                  InkWell(
                    borderRadius: BorderRadius.circular(48),
                    onTap: () => _openUpdateUser(context),
                    child: UserAvatar(profile: profile, radius: 42),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    displayName,
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.titleLarge?.copyWith(color: const Color(0xFF143C37), fontWeight: FontWeight.w800),
                  ),
                ],
              ),
            ),
            const Divider(height: 1),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 18, 16, 8),
              child: Text(
                'الخيارات',
                style: Theme.of(context).textTheme.labelLarge?.copyWith(color: const Color(0xFF526865), fontWeight: FontWeight.w700),
              ),
            ),
            ...options.map(
              (option) => ListTile(
                leading: Icon(option.icon, color: const Color(0xFF0F766E)),
                title: Text(option.title),
                onTap: () {
                  Navigator.of(context).pop();
                  Navigator.of(context).push(MaterialPageRoute<void>(builder: option.builder));
                },
              ),
            ),
            const Spacer(),
            Padding(
              padding: const EdgeInsets.all(16),
              child: FilledButton.icon(
                onPressed: () => _logout(context),
                icon: const Icon(Icons.logout),
                label: const Text('تسجيل الخروج'),
                style: FilledButton.styleFrom(
                  backgroundColor: const Color(0xFFB42318),
                  foregroundColor: Colors.white,
                  minimumSize: const Size.fromHeight(50),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class UpdateUserScreen extends StatefulWidget {
  const UpdateUserScreen({super.key, required this.profile});

  final UserProfile profile;

  @override
  State<UpdateUserScreen> createState() => _UpdateUserScreenState();
}

class _UpdateUserScreenState extends State<UpdateUserScreen> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _firstNameController;
  late final TextEditingController _lastNameController;
  late final TextEditingController _phoneController;
  late final TextEditingController _emailController;
  late String? _imagePath;

  @override
  void initState() {
    super.initState();
    _firstNameController = TextEditingController(text: capitalizeWords(widget.profile.firstName));
    _lastNameController = TextEditingController(text: capitalizeWords(widget.profile.lastName));
    _phoneController = TextEditingController(text: widget.profile.phone);
    _emailController = TextEditingController(text: widget.profile.email);
    _imagePath = widget.profile.imagePath;
  }

  @override
  void dispose() {
    _firstNameController.dispose();
    _lastNameController.dispose();
    _phoneController.dispose();
    _emailController.dispose();
    super.dispose();
  }

  Future<void> _pickImage() async {
    const imageGroup = XTypeGroup(label: 'الصور', extensions: ['jpg', 'jpeg', 'png', 'webp']);
    final file = await openFile(acceptedTypeGroups: [imageGroup]);

    if (file == null) {
      return;
    }

    setState(() => _imagePath = file.path);
  }

  void _save() {
    if (!_formKey.currentState!.validate()) {
      return;
    }

    final updatedProfile = widget.profile.copyWith(
      firstName: _firstNameController.text.trim(),
      lastName: _lastNameController.text.trim(),
      phone: _phoneController.text.trim(),
      email: _emailController.text.trim(),
      imagePath: _imagePath,
    );

    Navigator.of(context).pop(updatedProfile);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 520),
              child: Form(
                key: _formKey,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Align(
                      alignment: Alignment.center,
                      child: Column(
                        children: [
                          UserAvatar(profile: widget.profile.copyWith(imagePath: _imagePath), radius: 52),
                          const SizedBox(height: 12),
                          OutlinedButton.icon(
                            onPressed: _pickImage,
                            icon: const Icon(Icons.add_photo_alternate_outlined),
                            label: const Text('إضافة صورة من الجهاز'),
                            style: OutlinedButton.styleFrom(shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8))),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 24),
                    TextFormField(
                      controller: _firstNameController,
                      textInputAction: TextInputAction.next,
                      decoration: const InputDecoration(labelText: 'الاسم الأول', prefixIcon: Icon(Icons.person_outline)),
                      validator: (value) {
                        if (value == null || value.trim().isEmpty) {
                          return 'اكتب الاسم الأول.';
                        }
                        return null;
                      },
                    ),
                    const SizedBox(height: 16),
                    TextFormField(
                      controller: _lastNameController,
                      textInputAction: TextInputAction.next,
                      decoration: const InputDecoration(labelText: 'الاسم الثاني', prefixIcon: Icon(Icons.person_outline)),
                      validator: (value) {
                        if (value == null || value.trim().isEmpty) {
                          return 'اكتب الاسم الثاني.';
                        }
                        return null;
                      },
                    ),
                    const SizedBox(height: 16),
                    TextFormField(
                      controller: _phoneController,
                      keyboardType: TextInputType.phone,
                      textInputAction: TextInputAction.next,
                      decoration: const InputDecoration(labelText: 'رقم الموبايل', prefixIcon: Icon(Icons.phone_outlined)),
                      validator: (value) {
                        if (value == null || value.trim().isEmpty) {
                          return 'اكتب رقم الموبايل.';
                        }
                        return null;
                      },
                    ),
                    const SizedBox(height: 16),
                    TextFormField(
                      controller: _emailController,
                      keyboardType: TextInputType.emailAddress,
                      textInputAction: TextInputAction.done,
                      decoration: const InputDecoration(labelText: 'البريد الإلكتروني', prefixIcon: Icon(Icons.email_outlined)),
                      validator: (value) {
                        if (value == null || value.trim().isEmpty) {
                          return 'اكتب البريد الإلكتروني.';
                        }
                        if (!value.contains('@')) {
                          return 'اكتب بريد إلكتروني صحيح.';
                        }
                        return null;
                      },
                    ),
                    const SizedBox(height: 24),
                    FilledButton.icon(
                      onPressed: _save,
                      icon: const Icon(Icons.save_outlined),
                      label: const Text('حفظ التعديلات'),
                      style: FilledButton.styleFrom(
                        minimumSize: const Size.fromHeight(52),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
