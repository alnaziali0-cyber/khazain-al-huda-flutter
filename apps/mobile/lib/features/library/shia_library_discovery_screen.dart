import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/open_library_repository.dart';
import '../../core/thaqalayn_repository.dart';
import '../../design/tokens/app_tokens.dart';

class ShiaLibraryDiscoveryScreen extends StatelessWidget {
  const ShiaLibraryDiscoveryScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 3,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('مكتبة الكتب والروايات'),
          bottom: const TabBar(
            isScrollable: true,
            tabs: [
              Tab(icon: Icon(Icons.auto_stories_outlined), text: 'كتب التراث الشيعي'),
              Tab(icon: Icon(Icons.menu_book_outlined), text: 'الكتب والروايات'),
              Tab(icon: Icon(Icons.verified_outlined), text: 'مصادر المكتبة'),
            ],
          ),
        ),
        body: const TabBarView(
          children: [
            _ThaqalaynBooksTab(),
            _OpenLibrarySearchTab(),
            _ExternalLibrarySourcesTab(),
          ],
        ),
      ),
    );
  }
}

class _ThaqalaynBooksTab extends StatefulWidget {
  const _ThaqalaynBooksTab();

  @override
  State<_ThaqalaynBooksTab> createState() => _ThaqalaynBooksTabState();
}

class _ThaqalaynBooksTabState extends State<_ThaqalaynBooksTab> {
  final ThaqalaynRepository _repository = ThaqalaynRepository();
  late Future<List<ThaqalaynBook>> _books;

  @override
  void initState() {
    super.initState();
    _books = _repository.fetchBooks();
  }

  Future<void> _refresh() async {
    final request = _repository.fetchBooks();
    setState(() => _books = request);
    await request;
  }

  String _arabicTitle(ThaqalaynBook book) {
    final id = book.id.toLowerCase();
    if (id.startsWith('al-kafi')) return 'الكافي';
    if (id.contains('al-amali-mufid')) return 'الأمالي — الشيخ المفيد';
    if (id.contains('al-amali-saduq')) return 'الأمالي — الشيخ الصدوق';
    if (id.contains('al-khisal')) return 'الخصال';
    if (id.contains('al-tawhid')) return 'التوحيد';
    if (id.contains('fada') && id.contains('shia')) return 'فضائل الشيعة';
    if (id.contains('kamal-al-din')) return 'كمال الدين وتمام النعمة';
    if (id.contains('kamil-al-ziyarat')) return 'كامل الزيارات';
    if (id.contains('ghayba-numani')) return 'الغيبة — النعماني';
    if (id.contains('ghayba-tusi')) return 'الغيبة — الشيخ الطوسي';
    if (id.contains('mumin')) return 'المؤمن';
    if (id.contains('zuhd')) return 'الزهد';
    if (id.contains('maani-al-akhbar')) return 'معاني الأخبار';
    if (id.contains('man-la-yahduruh')) return 'من لا يحضره الفقيه';
    if (id.contains('mujam-al-ahadith')) return 'معجم الأحاديث المعتبرة';
    if (id.contains('nahj-al-balagha')) return 'نهج البلاغة';
    if (id.contains('risalat-al-huquq')) return 'رسالة الحقوق';
    if (id.contains('sifat-al-shia')) return 'صفات الشيعة';
    if (id.contains('thawab-al-amal')) return 'ثواب الأعمال وعقاب الأعمال';
    if (id.contains('uyun-akhbar-al-rida')) return 'عيون أخبار الرضا';
    return book.name;
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return FutureBuilder<List<ThaqalaynBook>>(
      future: _books,
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done && !snapshot.hasData) {
          return const Center(child: CircularProgressIndicator());
        }
        if (snapshot.hasError && !snapshot.hasData) {
          return _ErrorState(
            message: 'تعذر تحميل فهرس كتب الحديث. تأكد من الإنترنت ثم أعد المحاولة.',
            onRetry: _refresh,
          );
        }
        final books = snapshot.data ?? const <ThaqalaynBook>[];
        return RefreshIndicator(
          onRefresh: _refresh,
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 28),
            children: [
              _RightsNotice(
                icon: Icons.cloud_sync_outlined,
                title: 'فهرس حي من خدمة الثقلين',
                body: 'يجلب التطبيق أسماء الكتب والبيانات عند الطلب، ويعرض نص الرواية مباشرة من المصدر. لا تُنزّل قاعدة الكتب ولا تُخزّن نصوص الخدمة دون ترخيص مستقل.',
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      '${books.length} عنواناً في الفهرس المتاح',
                      style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800),
                    ),
                  ),
                  IconButton(
                    tooltip: 'تحديث الفهرس',
                    onPressed: _refresh,
                    icon: const Icon(Icons.refresh_rounded),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              for (final book in books)
                Card(
                  margin: const EdgeInsets.only(bottom: 9),
                  child: ListTile(
                    contentPadding: const EdgeInsetsDirectional.fromSTEB(13, 7, 14, 7),
                    leading: const _BookIcon(accent: KhazainColors.accentHadith),
                    title: Text(_arabicTitle(book), style: const TextStyle(fontWeight: FontWeight.w800)),
                    subtitle: Text(
                      [
                        if (book.author.isNotEmpty) book.author,
                        if (book.volume != null) 'الجزء ${book.volume}',
                        if (book.name.isNotEmpty && book.name != _arabicTitle(book)) book.name,
                      ].join(' • '),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                    trailing: const Icon(Icons.chevron_left_rounded),
                    onTap: () => context.push('/hadith?book=${Uri.encodeQueryComponent(book.id)}'),
                  ),
                ),
              const SizedBox(height: 8),
              const Text(
                'ملاحظة علمية: الفهرسة ووجود الرواية لا يثبتان صحتها. أي درجات تظهر داخل صفحة الرواية هي منقولة عن بيانات المصدر وليست حكماً صادراً عن التطبيق.',
                style: TextStyle(fontSize: 12, height: 1.6),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _OpenLibrarySearchTab extends StatefulWidget {
  const _OpenLibrarySearchTab();

  @override
  State<_OpenLibrarySearchTab> createState() => _OpenLibrarySearchTabState();
}

class _OpenLibrarySearchTabState extends State<_OpenLibrarySearchTab> {
  final OpenLibraryRepository _repository = OpenLibraryRepository();
  final TextEditingController _controller = TextEditingController();
  OpenLibrarySearchResult? _result;
  Object? _error;
  bool _loading = false;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _search() async {
    final query = _controller.text.trim();
    if (query.isEmpty || _loading) return;
    FocusScope.of(context).unfocus();
    setState(() {
      _loading = true;
      _error = null;
      _result = null;
    });
    try {
      final result = await _repository.searchArabicBooks(query);
      if (!mounted) return;
      setState(() {
        _result = result;
        _loading = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _error = error;
        _loading = false;
      });
    }
  }

  Future<void> _openBook(OpenLibraryBook book) async {
    final uri = book.sourceUri;
    if (uri == null) return;
    final opened = await launchUrl(uri, mode: LaunchMode.externalApplication);
    if (!opened && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('تعذر فتح سجل الكتاب في المصدر.')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 28),
      children: [
        const _RightsNotice(
          icon: Icons.manage_search_rounded,
          title: 'اكتشاف الكتب والروايات العربية',
          body: 'هذا بحث ببليوغرافي في Open Library. يعرض العنوان والمؤلف وسنة النشر عند توفرها، ولا يسحب نص الرواية أو ملف PDF إلى التطبيق. افتح سجل الكتاب لدى المصدر لمعرفة خيارات القراءة وشروط كل نسخة.',
        ),
        const SizedBox(height: 14),
        TextField(
          controller: _controller,
          textDirection: TextDirection.rtl,
          textInputAction: TextInputAction.search,
          onSubmitted: (_) => _search(),
          decoration: InputDecoration(
            hintText: 'اسم الرواية أو الكتاب أو المؤلف',
            prefixIcon: const Icon(Icons.search_rounded),
            suffixIcon: IconButton(
              tooltip: 'بحث',
              onPressed: _loading ? null : _search,
              icon: const Icon(Icons.arrow_forward_rounded),
            ),
          ),
        ),
        const SizedBox(height: 8),
        Text(
          'اكتب كلمة بحث لبدء طلب واحد إلى الفهرس. النتائج محدودة بـ20 سجلاً لكل بحث.',
          style: theme.textTheme.bodySmall,
        ),
        if (_loading) ...[
          const SizedBox(height: 24),
          const Center(child: CircularProgressIndicator()),
        ],
        if (_error != null) ...[
          const SizedBox(height: 14),
          _MessageCard(
            icon: Icons.wifi_off_rounded,
            message: 'تعذر البحث الآن. تحقق من الاتصال وحاول مجدداً.',
            action: TextButton.icon(onPressed: _search, icon: const Icon(Icons.refresh_rounded), label: const Text('إعادة البحث')),
          ),
        ],
        if (_result != null) ...[
          const SizedBox(height: 14),
          Text(
            '${_result!.total} نتيجة في الفهرس · عُرض ${_result!.books.length}',
            style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 8),
          if (_result!.books.isEmpty)
            const _MessageCard(icon: Icons.search_off_rounded, message: 'لم تظهر نتائج عربية مطابقة. جرّب عنواناً آخر أو اسم المؤلف.'),
          for (final book in _result!.books)
            Card(
              margin: const EdgeInsets.only(bottom: 8),
              child: ListTile(
                leading: const _BookIcon(accent: KhazainColors.accentBooks),
                title: Text(book.title, maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w800)),
                subtitle: Text(
                  [book.authorLine, if (book.firstPublishYear != null) 'سنة النشر الأولى: ${book.firstPublishYear}', if (!book.hasArabicLanguageMetadata) 'لغة النسخة غير محددة في السجل'].join(' • '),
                  maxLines: 3,
                  overflow: TextOverflow.ellipsis,
                ),
                trailing: const Icon(Icons.open_in_new_rounded, size: 19),
                onTap: () => _openBook(book),
              ),
            ),
        ],
      ],
    );
  }
}

class _ExternalLibrarySourcesTab extends StatelessWidget {
  const _ExternalLibrarySourcesTab();

  static const _sources = <_ExternalSource>[
    _ExternalSource(
      name: 'Turath — تراث',
      description: 'فهرس بحثي كبير للكتب العربية القديمة مع صفحات وبيانات مؤلفين. مشروع turath-mcp مفتوح برخصة MIT، لكن ذلك لا يرخص تلقائياً كل طبعة أو كتاب يعرضه الموقع.',
      url: 'https://app.turath.io/',
      icon: Icons.account_balance_outlined,
      status: 'فتح خارجي · تحقق من حقوق الطبعة',
    ),
    _ExternalSource(
      name: 'مكتبة أهل البيت — Al-Islam.org',
      description: 'مرجع شيعي للكتب والمقالات. شروطه تذكر أن كثيراً من المواد منشورة بإذن أصحاب الحقوق لغرض الموقع، لذا لا تُنسخ إلى التطبيق دون إذن صاحب الحق.',
      url: 'https://al-islam.org/',
      icon: Icons.menu_book_outlined,
      status: 'مرجع للقراءة · إذن إعادة النشر غير متوفر',
    ),
    _ExternalSource(
      name: 'مكتبة الثقلين',
      description: 'فهرس خارجي للكتب الشيعية. يعرض الموقع عبارة جميع الحقوق محفوظة؛ استخدمه للتعرف إلى العناوين ولا تستخرج محتواه آلياً.',
      url: 'https://thaqalaynlibrary.com/',
      icon: Icons.library_books_outlined,
      status: 'فهرس خارجي فقط',
    ),
    _ExternalSource(
      name: 'Shia Library — Ghadir Project',
      description: 'مكتبة بحثية للروايات والنصوص. شروطها تمنع الكشط وإعادة نشر أجزاء جوهرية دون إذن كتابي مسبق.',
      url: 'https://shialibrary.com/terms',
      icon: Icons.policy_outlined,
      status: 'لا كشط ولا نسخ جماعي',
    ),
    _ExternalSource(
      name: 'Shia Research Library',
      description: 'مرجع للبحث والتحقق من الكتب والطبعات. شروطه لا تمنح ترخيصاً لإعادة توزيع نصوص الأطراف الثالثة ولا تعلن API عاماً للاستخدام الخارجي.',
      url: 'https://shiaresearch.org/terms',
      icon: Icons.science_outlined,
      status: 'بحث مرجعي فقط',
    ),
    _ExternalSource(
      name: 'شبكة الفكر — مكتبة أهل البيت',
      description: 'أرشيف وفهرس لعناوين تراثية. لا يوجد إذن شامل ظاهر لكل كتاب داخل الأرشيف؛ يجب التحقق من الناشر والطبعة والمالك قبل تضمين أي ملف.',
      url: 'https://alfeker.net/b/804/',
      icon: Icons.archive_outlined,
      status: 'لا تنزيل جماعي',
    ),
  ];

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 28),
      children: [
        const _RightsNotice(
          icon: Icons.gavel_rounded,
          title: 'المصدر المفتوح لا يعني أن كل كتاب مفتوح الحقوق',
          body: 'الرخصة البرمجية تخص الشيفرة عادةً، بينما الكتاب والترجمة والتحقيق والطبعة قد تكون لها حقوق مستقلة. هذه الروابط تفتح المواقع الأصلية ولا تنسخ محتواها.',
        ),
        const SizedBox(height: 12),
        for (final source in _sources)
          Card(
            margin: const EdgeInsets.only(bottom: 9),
            child: ListTile(
              leading: Icon(source.icon, size: 25),
              title: Text(source.name, style: const TextStyle(fontWeight: FontWeight.w800)),
              subtitle: Padding(
                padding: const EdgeInsets.only(top: 5),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(source.description, style: const TextStyle(height: 1.5)),
                    const SizedBox(height: 5),
                    Text(source.status, style: Theme.of(context).textTheme.labelSmall?.copyWith(color: Theme.of(context).colorScheme.secondary)),
                  ],
                ),
              ),
              trailing: const Icon(Icons.open_in_new_rounded, size: 18),
              onTap: () => launchUrl(Uri.parse(source.url), mode: LaunchMode.externalApplication),
            ),
          ),
      ],
    );
  }
}

class _ExternalSource {
  const _ExternalSource({required this.name, required this.description, required this.url, required this.icon, required this.status});

  final String name;
  final String description;
  final String url;
  final IconData icon;
  final String status;
}

class _RightsNotice extends StatelessWidget {
  const _RightsNotice({required this.icon, required this.title, required this.body});

  final IconData icon;
  final String title;
  final String body;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: theme.colorScheme.secondaryContainer.withOpacity(.38),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: theme.colorScheme.outlineVariant.withOpacity(.55)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: theme.colorScheme.secondary),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w800)),
                const SizedBox(height: 5),
                Text(body, style: theme.textTheme.bodySmall?.copyWith(height: 1.6)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _BookIcon extends StatelessWidget {
  const _BookIcon({required this.accent});

  final Color accent;

  @override
  Widget build(BuildContext context) => Container(
        width: 44,
        height: 44,
        decoration: BoxDecoration(
          color: accent.withOpacity(.12),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Icon(Icons.menu_book_rounded, color: accent),
      );
}

class _ErrorState extends StatelessWidget {
  const _ErrorState({required this.message, required this.onRetry});

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) => Center(
        child: Padding(
          padding: const EdgeInsets.all(26),
          child: _MessageCard(
            icon: Icons.cloud_off_outlined,
            message: message,
            action: TextButton.icon(onPressed: onRetry, icon: const Icon(Icons.refresh_rounded), label: const Text('إعادة المحاولة')),
          ),
        ),
      );
}

class _MessageCard extends StatelessWidget {
  const _MessageCard({required this.icon, required this.message, this.action});

  final IconData icon;
  final String message;
  final Widget? action;

  @override
  Widget build(BuildContext context) => Card(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            children: [
              Icon(icon, size: 30, color: Theme.of(context).colorScheme.secondary),
              const SizedBox(height: 9),
              Text(message, textAlign: TextAlign.center, style: const TextStyle(height: 1.6)),
              if (action != null) ...[const SizedBox(height: 7), action!],
            ],
          ),
        ),
      );
}
