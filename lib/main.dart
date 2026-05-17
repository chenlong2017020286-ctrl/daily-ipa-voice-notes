import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const VoiceNotesApp());
}

class VoiceNotesApp extends StatelessWidget {
  const VoiceNotesApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: '语音笔记',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(
          seedColor: Colors.deepOrange,
          brightness: Brightness.light,
        ),
        useMaterial3: true,
        cardTheme: CardThemeData(
          elevation: 1,
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        ),
        inputDecorationTheme: InputDecorationTheme(
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
          filled: true,
        ),
      ),
      home: const HomeScreen(),
    );
  }
}

// ---------------------------------------------------------------------------
// Model
// ---------------------------------------------------------------------------

class Note {
  final String id;
  String title;
  String content;
  String category;
  final DateTime createdAt;
  DateTime updatedAt;

  Note({
    required this.id,
    required this.title,
    required this.content,
    required this.category,
    required this.createdAt,
    required this.updatedAt,
  });

  Map<String, dynamic> toJson() => {
        'id': id,
        'title': title,
        'content': content,
        'category': category,
        'createdAt': createdAt.toIso8601String(),
        'updatedAt': updatedAt.toIso8601String(),
      };

  factory Note.fromJson(Map<String, dynamic> json) => Note(
        id: json['id'] as String,
        title: json['title'] as String,
        content: json['content'] as String,
        category: json['category'] as String,
        createdAt: DateTime.parse(json['createdAt'] as String),
        updatedAt: DateTime.parse(json['updatedAt'] as String),
      );
}

// ---------------------------------------------------------------------------
// Storage
// ---------------------------------------------------------------------------

class NoteStorage {
  static const _key = 'voice_notes';

  static Future<List<Note>> loadAll() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_key);
    if (raw == null) return [];
    final list = jsonDecode(raw) as List<dynamic>;
    return list
        .map((e) => Note.fromJson(e as Map<String, dynamic>))
        .toList(growable: false);
  }

  static Future<void> saveAll(List<Note> notes) async {
    final prefs = await SharedPreferences.getInstance();
    final raw = jsonEncode(notes.map((e) => e.toJson()).toList());
    await prefs.setString(_key, raw);
  }
}

// ---------------------------------------------------------------------------
// Constants
// ---------------------------------------------------------------------------

const List<String> kCategories = ['工作', '学习', '生活', '灵感', '会议'];

const Map<String, IconData> kCategoryIcons = {
  '工作': Icons.work_outline,
  '学习': Icons.school_outlined,
  '生活': Icons.home_outlined,
  '灵感': Icons.lightbulb_outline,
  '会议': Icons.groups_outlined,
};

const Map<String, Color> kCategoryColors = {
  '工作': Color(0xFFE65100),
  '学习': Color(0xFF1565C0),
  '生活': Color(0xFF2E7D32),
  '灵感': Color(0xFF7B1FA2),
  '会议': Color(0xFFC62828),
};

// ---------------------------------------------------------------------------
// Home Screen
// ---------------------------------------------------------------------------

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  List<Note> _notes = [];
  List<Note> _filtered = [];
  bool _loading = true;
  String _query = '';
  final _searchController = TextEditingController();
  String? _filterCategory;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final notes = await NoteStorage.loadAll();
    setState(() {
      _notes = notes;
      _applyFilters();
      _loading = false;
    });
  }

  void _applyFilters() {
    var list = _notes.toList();
    if (_query.isNotEmpty) {
      list = list
          .where((n) =>
              n.title.toLowerCase().contains(_query.toLowerCase()) ||
              n.content.toLowerCase().contains(_query.toLowerCase()))
          .toList();
    }
    if (_filterCategory != null) {
      list = list.where((n) => n.category == _filterCategory).toList();
    }
    list.sort((a, b) => b.updatedAt.compareTo(a.updatedAt));
    _filtered = list;
  }

  void _onSearch(String value) {
    setState(() {
      _query = value;
      _applyFilters();
    });
  }

  void _onCategoryFilter(String? category) {
    setState(() {
      _filterCategory = _filterCategory == category ? null : category;
      _applyFilters();
    });
  }

  Future<void> _openAddEdit({Note? note}) async {
    final result = await Navigator.push<bool>(
      context,
      MaterialPageRoute(
        builder: (_) => AddEditScreen(existing: note),
      ),
    );
    if (result == true) _load();
  }

  Future<void> _deleteNote(Note note) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('删除笔记'),
        content: Text('确定要删除「${note.title}」吗？'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('取消')),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('删除', style: TextStyle(color: Colors.red)),
          ),
        ],
      ),
    );
    if (confirm == true) {
      _notes.removeWhere((n) => n.id == note.id);
      await NoteStorage.saveAll(_notes);
      _load();
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    return Scaffold(
      appBar: AppBar(
        title: const Text('语音笔记'),
        centerTitle: true,
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : Column(
              children: [
                // -- search bar
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
                  child: TextField(
                    controller: _searchController,
                    onChanged: _onSearch,
                    decoration: InputDecoration(
                      hintText: '搜索笔记...',
                      prefixIcon: const Icon(Icons.search),
                      suffixIcon: _query.isNotEmpty
                          ? IconButton(
                              icon: const Icon(Icons.clear),
                              onPressed: () {
                                _searchController.clear();
                                _onSearch('');
                              },
                            )
                          : null,
                    ),
                  ),
                ),
                // -- category chips
                SizedBox(
                  height: 44,
                  child: ListView.separated(
                    scrollDirection: Axis.horizontal,
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    itemCount: kCategories.length,
                    separatorBuilder: (_, _) => const SizedBox(width: 8),
                    itemBuilder: (ctx, i) {
                      final cat = kCategories[i];
                      final selected = _filterCategory == cat;
                      return FilterChip(
                        label: Text(cat),
                        selected: selected,
                        onSelected: (_) => _onCategoryFilter(cat),
                        selectedColor: scheme.primaryContainer,
                        checkmarkColor: scheme.onPrimaryContainer,
                      );
                    },
                  ),
                ),
                const SizedBox(height: 8),
                // -- note list
                Expanded(
                  child: _filtered.isEmpty
                      ? ListView(
                          children: [
                            SizedBox(
                              height: MediaQuery.of(context).size.height * 0.3,
                              child: Center(
                                child: Column(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Icon(Icons.mic_none,
                                        size: 64,
                                        color: scheme.onSurfaceVariant),
                                    const SizedBox(height: 12),
                                    Text(
                                      _notes.isEmpty ? '还没有笔记，点击下方按钮开始' : '没有匹配的笔记',
                                      style: TextStyle(
                                          color: scheme.onSurfaceVariant),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ],
                        )
                      : ListView.builder(
                          padding: const EdgeInsets.symmetric(horizontal: 16),
                          itemCount: _filtered.length,
                          itemBuilder: (ctx, i) => _NoteCard(
                            note: _filtered[i],
                            onTap: () => _openAddEdit(note: _filtered[i]),
                            onDelete: () => _deleteNote(_filtered[i]),
                          ),
                        ),
                ),
              ],
            ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _openAddEdit(),
        icon: const Icon(Icons.add),
        label: const Text('新建笔记'),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Note Card
// ---------------------------------------------------------------------------

class _NoteCard extends StatelessWidget {
  final Note note;
  final VoidCallback onTap;
  final VoidCallback onDelete;

  const _NoteCard({
    required this.note,
    required this.onTap,
    required this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final catColor = kCategoryColors[note.category] ?? scheme.primary;

    return Card(
      margin: const EdgeInsets.symmetric(vertical: 6),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(kCategoryIcons[note.category] ?? Icons.note,
                      size: 18, color: catColor),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      note.title.isEmpty ? '（无标题）' : note.title,
                      style: Theme.of(context)
                          .textTheme
                          .titleMedium
                          ?.copyWith(fontWeight: FontWeight.w600),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                    decoration: BoxDecoration(
                      color: catColor.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Text(
                      note.category,
                      style: TextStyle(fontSize: 12, color: catColor),
                    ),
                  ),
                ],
              ),
              if (note.content.isNotEmpty) ...[
                const SizedBox(height: 8),
                Text(
                  note.content,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(color: scheme.onSurfaceVariant),
                ),
              ],
              const SizedBox(height: 10),
              Row(
                children: [
                  Icon(Icons.access_time, size: 13, color: scheme.outline),
                  const SizedBox(width: 4),
                  Text(
                    _formatDate(note.updatedAt),
                    style: TextStyle(fontSize: 12, color: scheme.outline),
                  ),
                  const Spacer(),
                  InkWell(
                    onTap: onDelete,
                    borderRadius: BorderRadius.circular(20),
                    child: Padding(
                      padding: const EdgeInsets.all(6),
                      child: Icon(Icons.delete_outline,
                          size: 18, color: scheme.error),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  String _formatDate(DateTime dt) {
    final now = DateTime.now();
    final diff = now.difference(dt);
    if (diff.inMinutes < 1) return '刚刚';
    if (diff.inHours < 1) return '${diff.inMinutes} 分钟前';
    if (diff.inDays < 1) return '${diff.inHours} 小时前';
    if (diff.inDays < 7) return '${diff.inDays} 天前';
    return '${dt.year}-${dt.month.toString().padLeft(2, '0')}-${dt.day.toString().padLeft(2, '0')}';
  }
}

// ---------------------------------------------------------------------------
// Add / Edit Screen
// ---------------------------------------------------------------------------

class AddEditScreen extends StatefulWidget {
  final Note? existing;

  const AddEditScreen({super.key, this.existing});

  @override
  State<AddEditScreen> createState() => _AddEditScreenState();
}

class _AddEditScreenState extends State<AddEditScreen> {
  final _titleController = TextEditingController();
  final _contentController = TextEditingController();
  late String _category;
  bool _isRecording = false;

  bool get _isEditing => widget.existing != null;

  @override
  void initState() {
    super.initState();
    _category = widget.existing?.category ?? kCategories.first;
    _titleController.text = widget.existing?.title ?? '';
    _contentController.text = widget.existing?.content ?? '';
  }

  @override
  void dispose() {
    _titleController.dispose();
    _contentController.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final title = _titleController.text.trim();
    final content = _contentController.text.trim();

    if (title.isEmpty && content.isEmpty) {
      Navigator.pop(context, false);
      return;
    }

    final notes = await NoteStorage.loadAll();
    final now = DateTime.now();

    if (_isEditing) {
      final idx = notes.indexWhere((n) => n.id == widget.existing!.id);
      if (idx != -1) {
        notes[idx].title = title;
        notes[idx].content = content;
        notes[idx].category = _category;
        notes[idx].updatedAt = now;
      }
    } else {
      notes.add(Note(
        id: now.millisecondsSinceEpoch.toString(),
        title: title,
        content: content,
        category: _category,
        createdAt: now,
        updatedAt: now,
      ));
    }

    await NoteStorage.saveAll(notes);
    if (!mounted) return;
    Navigator.pop(context, true);
  }

  void _showVoiceDialog() {
    final voiceController = TextEditingController();

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setSheetState) {
            return Padding(
              padding: EdgeInsets.fromLTRB(
                24,
                24,
                24,
                24 + MediaQuery.of(ctx).viewInsets.bottom,
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      const Icon(Icons.mic, color: Colors.deepOrange),
                      const SizedBox(width: 8),
                      Text('语音输入',
                          style: Theme.of(ctx).textTheme.titleMedium),
                      const Spacer(),
                      IconButton(
                        icon: const Icon(Icons.close),
                        onPressed: () => Navigator.pop(ctx),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  if (!_isRecording) ...[
                    OutlinedButton.icon(
                      onPressed: () {
                        setSheetState(() => _isRecording = true);
                        Future.delayed(const Duration(seconds: 2), () {
                          if (ctx.mounted) {
                            setSheetState(() => _isRecording = false);
                            voiceController.text = '这是一段模拟语音识别结果。实际使用时将自动转换语音为文字。';
                          }
                        });
                      },
                      icon: const Icon(Icons.mic),
                      label: const Text('开始录音'),
                      style: OutlinedButton.styleFrom(
                        padding: const EdgeInsets.symmetric(vertical: 16),
                      ),
                    ),
                  ] else ...[
                    Column(
                      children: [
                        const SizedBox(
                          height: 60,
                          child: _RecordingAnimation(),
                        ),
                        const SizedBox(height: 8),
                        const Text('正在聆听...',
                            style: TextStyle(color: Colors.deepOrange)),
                      ],
                    ),
                  ],
                  const SizedBox(height: 16),
                  TextField(
                    controller: voiceController,
                    maxLines: 3,
                    decoration: const InputDecoration(
                      hintText: '或直接输入文字...',
                      labelText: '识别结果',
                    ),
                  ),
                  const SizedBox(height: 16),
                  FilledButton(
                    onPressed: () {
                      final text = voiceController.text.trim();
                      if (text.isNotEmpty) {
                        _contentController.text +=
                            (_contentController.text.isEmpty ? '' : '\n') +
                                text;
                      }
                      Navigator.pop(ctx);
                    },
                    child: const Text('插入到笔记'),
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(_isEditing ? '编辑笔记' : '新建笔记'),
        actions: [
          TextButton(
            onPressed: _save,
            child: const Text('保存'),
          ),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // -- voice input button
            SizedBox(
              height: 48,
              child: OutlinedButton.icon(
                onPressed: _showVoiceDialog,
                icon: const Icon(Icons.mic_outlined, color: Colors.deepOrange),
                label: const Text('语音输入',
                    style: TextStyle(color: Colors.deepOrange)),
                style: OutlinedButton.styleFrom(
                  side: const BorderSide(color: Colors.deepOrange),
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12)),
                ),
              ),
            ),
            const SizedBox(height: 16),
            // -- category selector
            DropdownButtonFormField<String>(
              initialValue: _category,
              decoration: const InputDecoration(labelText: '分类'),
              items: kCategories
                  .map((c) =>
                      DropdownMenuItem(value: c, child: Text(c)))
                  .toList(),
              onChanged: (v) {
                if (v != null) setState(() => _category = v);
              },
            ),
            const SizedBox(height: 16),
            // -- title
            TextField(
              controller: _titleController,
              decoration: const InputDecoration(
                labelText: '标题',
                hintText: '输入笔记标题',
              ),
            ),
            const SizedBox(height: 16),
            // -- content
            TextField(
              controller: _contentController,
              maxLines: 8,
              decoration: const InputDecoration(
                labelText: '内容',
                hintText: '输入笔记内容...',
                alignLabelWithHint: true,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Recording animation widget
// ---------------------------------------------------------------------------

class _RecordingAnimation extends StatefulWidget {
  const _RecordingAnimation();

  @override
  State<_RecordingAnimation> createState() => _RecordingAnimationState();
}

class _RecordingAnimationState extends State<_RecordingAnimation>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 800),
    )..repeat(reverse: true);
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _ctrl,
      builder: (ctx, child) {
        final scale = 1.0 + (_ctrl.value * 0.4);
        final opacity = 1.0 - (_ctrl.value * 0.5);
        return Opacity(
          opacity: opacity,
          child: Transform.scale(
            scale: scale,
            child: Container(
              width: 48,
              height: 48,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: Colors.deepOrange.withValues(alpha: 0.15),
              ),
              child: const Icon(Icons.mic, color: Colors.deepOrange),
            ),
          ),
        );
      },
    );
  }
}
